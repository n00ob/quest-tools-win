
$ErrorActionPreference = "Stop"

$SDK = if ($env:ANDROID_HOME) {
    $env:ANDROID_HOME
} else {
    "$env:LOCALAPPDATA\Android\Sdk"
}

# Newest installed build-tools and platform
$BT = Get-ChildItem (Join-Path $SDK "build-tools") -Directory -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -match '^\d+\.\d+\.\d+$' -and (Test-Path (Join-Path $_.FullName "aapt2.exe")) } |
    Sort-Object { [version]$_.Name } | Select-Object -Last 1 -ExpandProperty FullName
if (!$BT) { throw "No Android build-tools found in $SDK" }

$Platform = Get-ChildItem (Join-Path $SDK "platforms") -Directory -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -match '^android-\d+(\.\d+)?$' -and (Test-Path (Join-Path $_.FullName "android.jar")) } |
    Sort-Object { [double]::Parse($_.Name.Substring(8), [cultureinfo]::InvariantCulture) } |
    Select-Object -Last 1 -ExpandProperty FullName
if (!$Platform) { throw "No Android platform found in $SDK" }
$JAR = Join-Path $Platform "android.jar"

$Aapt2 = Join-Path $BT "aapt2.exe"
$D8 = Join-Path $BT "d8.bat"
$Zipalign = Join-Path $BT "zipalign.exe"
$Apksigner = Join-Path $BT "apksigner.bat"

foreach ($file in @($Aapt2, $D8, $Zipalign, $Apksigner, $JAR)) {
    if (!(Test-Path $file)) {
        throw "Missing Android SDK file: $file"
    }
}

# Find a JDK: JAVA_HOME, then PATH, then common install folders
$JdkBin = $null
if ($env:JAVA_HOME -and (Test-Path (Join-Path $env:JAVA_HOME "bin\javac.exe"))) {
    $JdkBin = Join-Path $env:JAVA_HOME "bin"
} elseif ($cmd = Get-Command javac.exe -ErrorAction SilentlyContinue) {
    $JdkBin = Split-Path $cmd.Source
} else {
    $found = Get-Item @(
        "$env:ProgramFiles\Android\Android Studio\jbr\bin\javac.exe",
        "$env:ProgramFiles\Java\*\bin\javac.exe",
        "$env:ProgramFiles\Eclipse Adoptium\*\bin\javac.exe",
        "$env:ProgramFiles\Microsoft\jdk*\bin\javac.exe"
    ) -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($found) { $JdkBin = $found.DirectoryName }
}
if (!$JdkBin) { throw "No JDK found. Install one or set JAVA_HOME." }

# d8.bat and apksigner.bat need to see the same JDK
$env:JAVA_HOME = Split-Path $JdkBin
$env:PATH = "$JdkBin;$env:PATH"

$version = "$(& "$JdkBin\javac.exe" -version)"
if ($version -notmatch 'javac (\d+)') { throw "Could not read JDK version: $version" }
$Release = [Math]::Min([int]$Matches[1], 17)
if ($Release -lt 11) { throw "JDK 11 or newer is required, found: $version" }

Write-Host "Build-tools: $BT"
Write-Host "Platform:    $Platform"
Write-Host "JDK:         $env:JAVA_HOME ($version)"

$Root = $PSScriptRoot
Set-Location $Root

Remove-Item build -Recurse -Force -ErrorAction SilentlyContinue
New-Item build/classes -ItemType Directory -Force | Out-Null
New-Item build/dex -ItemType Directory -Force | Out-Null

Write-Host "[1/6] Linking Android manifest..."

& $Aapt2 link -o build/unsigned.apk --manifest AndroidManifest.xml -I $JAR --min-sdk-version 34 --target-sdk-version 34
if ($LASTEXITCODE -ne 0) { throw "aapt2 failed" }

Write-Host "[2/6] Compiling Java..."

$JavaFiles = @(Get-ChildItem src -Filter *.java -Recurse | ForEach-Object { $_.FullName })

& javac --release $Release -classpath $JAR -d build/classes $JavaFiles
if ($LASTEXITCODE -ne 0) { throw "javac failed" }

Write-Host "[3/6] Converting to DEX..."

$ClassFiles = @(Get-ChildItem build/classes -Filter *.class -Recurse | ForEach-Object {
    Resolve-Path -Relative $_.FullName
})

& $D8 --release --min-api 34 --lib "$JAR" --output build/dex $ClassFiles
if ($LASTEXITCODE -ne 0) { throw "d8 failed" }

Write-Host "[4/6] Packaging APK..."

& jar uf build/unsigned.apk -C build/dex classes.dex
if ($LASTEXITCODE -ne 0) { throw "jar packaging failed" }

Write-Host "[5/6] Aligning APK..."

& $Zipalign -f -p 4 build/unsigned.apk build/aligned.apk
if ($LASTEXITCODE -ne 0) { throw "zipalign failed" }

Write-Host "[6/6] Signing APK..."

if (!(Test-Path debug.keystore)) {
    & keytool -genkeypair -keystore debug.keystore -alias questtools -keyalg RSA -keysize 2048 -validity 10000 -storepass android -keypass android -dname "CN=Quest Tools Local"
    if ($LASTEXITCODE -ne 0) { throw "keytool failed" }
}

& $Apksigner sign --ks debug.keystore --ks-pass pass:android --out quest-tools.apk build/aligned.apk
if ($LASTEXITCODE -ne 0) { throw "APK signing failed" }

& $Apksigner verify quest-tools.apk
if ($LASTEXITCODE -ne 0) { throw "APK verification failed" }

Write-Host ""
Write-Host "BUILD SUCCESSFUL!"
Write-Host "APK: $Root\quest-tools.apk"

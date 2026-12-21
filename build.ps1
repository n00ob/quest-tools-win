
$ErrorActionPreference = "Stop"

$SDK = if ($env:ANDROID_HOME) {
    $env:ANDROID_HOME
} else {
    "$env:LOCALAPPDATA\Android\Sdk"
}

$BT = Join-Path $SDK "build-tools\35.0.0"
$JAR = Join-Path $SDK "platforms\android-34\android.jar"

$Aapt2 = Join-Path $BT "aapt2.exe"
$D8 = Join-Path $BT "d8.bat"
$Zipalign = Join-Path $BT "zipalign.exe"
$Apksigner = Join-Path $BT "apksigner.bat"

foreach ($file in @($Aapt2, $D8, $Zipalign, $Apksigner, $JAR)) {
    if (!(Test-Path $file)) {
        throw "Missing Android SDK file: $file"
    }
}

if (!(Get-Command javac -ErrorAction SilentlyContinue)) {
    throw "JDK 17 is missing or not in PATH."
}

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

& javac --release 17 -classpath $JAR -d build/classes $JavaFiles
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

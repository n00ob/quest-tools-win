# Quest Tools

A tiny Android utility for Meta Quest that opens Android Developer Options, highlighting the **Wireless debugging** setting.

## Features

- Opens Android Developer Options.
- Attempts to navigate directly to Wireless debugging.
- Falls back to the Wireless debugging Quick Settings tile preferences.
- Closes itself after launching Settings.
- Displays an error if Developer Options cannot be accessed.

## Requirements

- Windows 10/11
- JDK 17
- Android SDK Platform 34
- Android SDK Build-Tools 35.0.0
- A Meta Quest headset with Developer Mode enabled

## Project Structure

```text
quest-tools/
├── src/
│   └── local/
│       └── questtools/
│           └── OpenWirelessDebugging.java
├── .gitignore
├── AndroidManifest.xml
├── build.ps1
├── debug.keystore
├── quest-tools.apk
└── README.md
```

## Configuration

The build script uses the following SDK location by default:

```text
%LOCALAPPDATA%\Android\Sdk
```

If your Android SDK is installed elsewhere, set `ANDROID_HOME` before building:

```powershell
$env:ANDROID_HOME = "C:\Program Files (x86)\Android\android-sdk"
```

Required SDK components:

```text
build-tools/
└── 35.0.0/

platforms/
└── android-34/
    └── android.jar
```

Make sure `javac`, `jar`, and `keytool` are available through your PATH.

## Building

Open PowerShell in the project directory.

Run:

```powershell
.\build.ps1
```

The build script performs these steps:

1. Links the Android manifest using AAPT2.
2. Compiles Java source files.
3. Converts compiled classes into DEX.
4. Packages the DEX file into an APK.
5. Aligns the APK.
6. Signs and verifies the APK.

A successful build produces:

```text
quest-tools.apk
```

## Installing

Connect your Meta Quest headset with ADB enabled.

Install the APK:

```powershell
adb install -r .\quest-tools.apk
```

Launch it from your headset's app library.

## Signing

The project uses a local `debug.keystore`.

**Keep this file if you intend to update an existing installation.**

Deleting or replacing the keystore changes the signing identity. Android will not accept an update signed with a different certificate unless the existing app is uninstalled first.

The keystore is for local development and testing, not production release signing.

## Troubleshooting

### Developer Options cannot be opened

Make sure Developer Mode is enabled on your Quest headset.

### Android SDK files are missing

Check that Android SDK Platform 34 and Build-Tools 35.0.0 are installed and that `ANDROID_HOME` points to the correct SDK directory.

### JDK not found

Install JDK 17 and make sure `javac`, `jar`, and `keytool` are available in PATH.

### APK installation fails

Check that ADB detects your headset:

```powershell
adb devices
```

If an older version was signed with a different certificate, uninstall it before installing the new build.

## License

See the repository's license information, if applicable.

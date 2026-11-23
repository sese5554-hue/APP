@echo off
setlocal
cd /d "%~dp0"
title Clean Plate Today - Android

where flutter >nul 2>nul
if errorlevel 1 (
  echo Flutter SDK was not found on PATH. Install Flutter and restart this window.
  pause
  exit /b 1
)

if not exist "android\gradlew.bat" (
  echo Android Gradle files are missing. Generating the Android platform...
  call flutter create --platforms=android --no-pub .
  if errorlevel 1 (
    echo Could not generate Android files. Check Flutter installation and folder permissions.
    pause
    exit /b 1
  )
)

echo Resolving Flutter packages...
call flutter pub get
if errorlevel 1 (
  echo Flutter package resolution failed. Check the error above for version conflicts or pub.dev connection errors.
  echo Resolve the reported issue, then run this file again.
  pause
  exit /b 1
)

echo Available devices:
call flutter devices
set "ANDROID_DEVICE_ID="
set /p "ANDROID_DEVICE_ID=Enter the ID of your Android phone or emulator: "
if not defined ANDROID_DEVICE_ID (
  echo No Android device ID was entered.
  echo Connect a phone with USB debugging enabled or start an Android emulator, then run this file again.
  pause
  exit /b 1
)

echo Starting the app on %ANDROID_DEVICE_ID%...
call flutter run -d "%ANDROID_DEVICE_ID%"
if errorlevel 1 (
  echo Android launch failed. Run "flutter doctor -v" to see SDK or device setup issues.
  pause
  exit /b 1
)

pause

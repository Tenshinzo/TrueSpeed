@echo off
setlocal
cd /d "%~dp0"
title TrueSpeed
set "VER=4.8-stable"
set "DIR=%~dp0_godot"
set "EXE=%DIR%\Godot_v%VER%_win64.exe"
set "ZIP=%DIR%\godot.zip"
set "SUM=77434f7784af1cdec189904028a8ba1fe491c101d95eed480f9fe09d960eb33c06bd1115b03f5ad70a644315973b869296eb1cc9b8be45940b0acce4a0dd9b7a"

if exist "%EXE%" goto run
rem Testversion im Unterordner: das schon geladene Godot mitbenutzen
for %%D in (.. ..\..) do if exist "%~dp0%%D\_godot\Godot_v%VER%_win64.exe" set "EXE=%~dp0%%D\_godot\Godot_v%VER%_win64.exe"
if exist "%EXE%" goto run

echo Downloading Godot 4.8 once, about 70 MB ...
if not exist "%DIR%" mkdir "%DIR%"
curl.exe -L --fail -o "%ZIP%" "https://github.com/godotengine/godot/releases/download/%VER%/Godot_v%VER%_win64.exe.zip"
if errorlevel 1 goto fail
certutil -hashfile "%ZIP%" SHA512 | findstr /i "%SUM%" >nul
if errorlevel 1 goto badsum
"%SystemRoot%\System32\tar.exe" -xf "%ZIP%" -C "%DIR%"
if not exist "%EXE%" goto fail
del "%ZIP%"

:run
echo Preparing the project ...
start "" /wait "%EXE%" --headless --path . --import
if /i "%~1"=="editor" (
  start "" "%EXE%" --path . --editor
) else (
  start "" "%EXE%" --path .
)
exit /b 0

:badsum
del "%ZIP%"
echo The checksum does not match. Please start again.
pause
exit /b 1

:fail
echo The download failed. Please check your internet connection and start again.
pause
exit /b 1

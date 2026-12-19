@echo off
setlocal
cd /d "%~dp0\.."
title WRECKSMITH - 8 players and 8 enemies
rem Prefer a supplied console binary. Also accept an executable dragged onto this script.
set "G=%GODOT%"
if not "%~1"=="" set "G=%~1"
if not defined G for %%f in ("%CD%\Godot_v4.7*win64_console.exe" "%CD%\..\Godot_v4.7*win64_console.exe" "%CD%\Godot_v4.7*win64.exe" "%CD%\..\Godot_v4.7*win64.exe") do if exist "%%~f" if not defined G set "G=%%~f"
if not defined G for %%f in (godot.exe) do set "G=%%~$PATH:f"
if not exist "%G%" (
    echo Drag the Godot 4.7.2 executable onto this script or set GODOT to its path.
    pause
    exit /b 1
)
if not exist ".godot\global_script_class_cache.cfg" (
    echo Importing project assets...
    "%G%" --headless --editor --import --path .
    if errorlevel 1 goto failed
)
if not defined PARTY_FRAMES set "PARTY_FRAMES=48"
if not defined PARTY_WARMUP set "PARTY_WARMUP=2"
if not defined PARTY_OUT set "PARTY_OUT=%CD%\build\party-bench"
if not exist "%PARTY_OUT%" mkdir "%PARTY_OUT%"
echo The arena stays dark while the script sets up the fight.
echo The game clock advances two physics steps per frame. See RESULT for wall-clock FPS.
"%G%" --path . --rendering-method forward_plus --rendering-driver vulkan --resolution 1280x720 --fixed-fps 60 --audio-driver Dummy --disable-vsync --disable-render-loop --log-file "%PARTY_OUT%\run.log" -- --probe perf_party --keep-window
if errorlevel 1 goto failed
findstr /B /C:"PARTY " /C:"RESULT " "%PARTY_OUT%\run.log"
findstr /B /C:"RESULT " "%PARTY_OUT%\run.log" >nul || goto failed
echo Log and screenshots saved to "%PARTY_OUT%"
pause
exit /b 0
:failed
echo Could not finish the rendered benchmark. Check the Godot log for errors.
pause
exit /b 1

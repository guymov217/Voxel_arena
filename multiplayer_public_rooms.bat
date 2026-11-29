@echo off
rem WRECKSMITH: see the list of public rooms on one PC, without Steam. No command line needed.
rem Double-click this file. It finds Godot 4.7, imports the project if that was never done and opens TWO windows, Aulus and
rem Brutus, with Steam standing in for itself (a folder the two windows share; the bytes go over localhost): what the game
rem does with Steam's lobbies is what runs here. In one window open a public room, in the other find it in the list.
setlocal EnableDelayedExpansion
cd /d "%~dp0"
title WRECKSMITH public rooms

rem ---- 1. Find Godot 4.7 (the editor exe), as the playtest does.
set "G="
if not "%GODOT%"=="" if exist "%GODOT%" set "G=%GODOT%"
for %%v in (4.7 4.6 4.5) do (
	if "!G!"=="" for %%f in ("%~dp0Godot_v%%v*win64*.exe" "%~dp0..\Godot_v%%v*win64*.exe" "%USERPROFILE%\Downloads\Godot_v%%v*win64*.exe" "%USERPROFILE%\Desktop\Godot_v%%v*win64*.exe" "%USERPROFILE%\Downloads\Godot*\Godot_v%%v*win64*.exe") do (
		if "!G!"=="" if exist "%%~f" set "G=%%~f"
	)
)
if "!G!"=="" (
	echo Could not find Godot 4.7. Download Godot 4.7.2 ^(Windows, 64-bit, the plain build^) from
	echo https://godotengine.org/download/windows/ , unzip it and put Godot_v4.7.2-stable_win64.exe
	echo in this folder. Or drag that exe onto this window now and press Enter:
	set /p "G=> "
	set "G=!G:"=!"
)
if not exist "!G!" (
	echo "!G!" is not there. Put Godot_v4.7.2-stable_win64.exe next to this file and run again.
	pause
	exit /b 1
)
echo Godot: !G!
echo.

rem ---- 2. Import the project once.
if not exist ".godot\global_script_class_cache.cfg" (
	echo First run: importing the project. This takes a minute or two, please wait...
	"!G!" --headless --path . --import >nul 2>&1
	echo Done.
	echo.
)

rem ---- 3. The folder that plays Steam's servers, empty each time, and the two windows.
set "FAKE=%TEMP%\wrecksmith_fake_steam"
if exist "%FAKE%" rmdir /s /q "%FAKE%"
mkdir "%FAKE%"
echo Opening two windows: Aulus and Brutus...
start "WRECKSMITH Aulus" "!G!" --path . --position 20,40 --resolution 1000x640 -- --fake-steam "%FAKE%" Aulus 17777
start "WRECKSMITH Brutus" "!G!" --path . --position 1040,40 --resolution 1000x640 -- --fake-steam "%FAKE%" Brutus 17777
echo.
echo In Aulus: Multiplayer, give the room a name, press "Public room".
echo In Brutus: Multiplayer. The room is in PUBLIC ROOMS under its name ^(within ten seconds, or press "Refresh rooms"^); press "Join".
echo In Aulus's lobby, "Who can find this room" takes it out of Brutus's list ^(Friends only, Invite only^) and puts it back.
echo One room at a time: the two windows share one port. Close this window when done.
pause
endlocal

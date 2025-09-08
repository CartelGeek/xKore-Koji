@echo off
TITLE OpenKore Manager 1.2.0
mode con: cols=101 lines=31
setlocal enabledelayedexpansion

:: Auto-detect base path
set "BASE=%~dp0"
if "%BASE:~-1%"=="\" set "BASE=%BASE:~0,-1%"

:: Executable to launch bots
set "STARTER=start.exe"

:: Bot paths file
set "botListFile=bot_paths.txt"

:: Load bot paths into array
set "botCount=0"
for /f "usebackq tokens=* delims=" %%A in ("%botListFile%") do (
	set /a botCount+=1
	set "BOT[!botCount!]=%%A"
)

:MENU
cls
echo =============================================================================
echo ==========================    OpenKore Manager    ===========================
echo =============================================================================
echo.
echo   Q. Run All Bots         E. End All Bots
echo.

:: === CONFIG ===
set /a botsPerColumn=20

:: === Calculate number of columns and rows ===
set /a columns=(botCount + botsPerColumn - 1) / botsPerColumn
set /a rows=botsPerColumn

:: === Display bots in multiple columns ===
for /L %%r in (1,1,%rows%) do (
    set "line="
    for /L %%c in (0,1,%columns%) do (
        set /a index=%%r + %%c * botsPerColumn
        set /a menuNum=index

        call :GET_BOT_LINE !index! !menuNum! line
    )
    if defined line echo !line!
)

echo.
echo =============================================================================
echo (Use spaces or hyphens to select multiple bots or ranges (e.g. 3 4 7-9 16-12)
echo.

:: Read user input
set "choice="
set /p choice=Enter your choice: 

:: Normalize input: replace commas with spaces
set "choice=%choice:,= %"

:: Trim leading/trailing spaces
for /f "tokens=* delims= " %%A in ("%choice%") do set "choice=%%A"

:: Check if input is empty or only delimiters
if "%choice%"=="" (
	echo No valid input entered. Returning to menu...
	timeout /t 2 /nobreak >nul
	goto MENU
)

:: Process each input
set "validInput=false"
for %%c in (%choice%) do (
	set "opt=%%c"

	:: Handle quick keys
	if /i "!opt!"=="q" (
		call :RUN_ALL
		set "validInput=true"
	) else if /i "!opt!"=="e" (
		call :END_ALL
		set "validInput=true"
	) else (
		:: Check for range
		echo !opt! | find "-" >nul
		if !errorlevel! == 0 (
			for /f "tokens=1,2 delims=-" %%x in ("!opt!") do (
				set /a rangeStart=%%x
				set /a rangeEnd=%%y
				
				:: Check if range should go forward or backward
				if !rangeStart! LSS !rangeEnd! (
					:: Forward range (default)
					for /L %%r in (!rangeStart!,1,!rangeEnd!) do (
						set "opt=%%r"
						call :PROCESS_OPTION
					)
				) else (
					:: Backward range
					for /L %%r in (!rangeStart!,-1,!rangeEnd!) do (
						set "opt=%%r"
						call :PROCESS_OPTION
					)
				)
			)
		) else (
			call :PROCESS_OPTION
		)
	)
)

:: If no valid input was processed
if not "!validInput!"=="true" (
	echo No valid options found in input. Returning to menu...
)

timeout /t 2 /nobreak >nul
goto MENU

:PROCESS_OPTION
for /f "tokens=* delims= " %%A in ("!opt!") do set "opt=%%A"

:: Check if input is a valid number
set /a "check=opt+0" 2>nul
if "%check%"=="-1" (
	echo Invalid input: !opt!
	goto :eof
)

:: Check range
if !opt! LSS 1 (
	echo Invalid option: !opt!
	goto :eof
)
if !opt! GTR !botCount! (
	echo Invalid option: !opt!
	goto :eof
)

:: Mark this as a valid input
set "validInput=true"

:: Execute option
if /i "!opt!"=="q" (
	call :RUN_ALL
) else if /i "!opt!"=="w" (
	call :END_ALL
) else (
	call :RUN_ONE !opt!
)
goto :eof

:RUN_ALL
for /L %%i in (1,1,%botCount%) do (
	call :RUN_ONE %%i
)
echo Done running all bots.
goto :eof

:END_ALL
taskkill /IM %STARTER% /f >nul 2>&1
echo All bots terminated.
goto :eof

:RUN_ONE
set "botPath=!BOT[%1]!"
set "botName=!botPath:bot_creation\=!"
set "botName=!botName:bot_support\=!"
set "botName=!botName:bot\=!"
echo Starting bot: !botName!
start "" "%BASE%\%STARTER%" --control="%BASE%\!botPath!"
timeout /t 0 /nobreak >nul
goto :eof

:GET_BOT_LINE
setlocal
set "idx=%~1"
set "num=%~2"
set "lineVar=%~3"

if defined BOT[%idx%] (
    set "botName=!BOT[%idx%]!"
    set "botName=!botName:bot_creation\=!"
    set "botName=!botName:bot_support\=!"
    set "botName=!botName:bot\=!"
	if !menuNum! LSS 10 (
		set "entry=  %num%. !botName!"
	) else if !menuNum! LSS 100 (
		set "entry= %num%. !botName!"
	) else (
		set "entry=%num%. !botName!"
	)
    set "entry=!entry!                          "  :: pad for column spacing
    for %%Z in ("!entry:~0,24!") do endlocal & set "%lineVar%=!%lineVar%!%%~Z"
) else (
    endlocal
)
goto :eof

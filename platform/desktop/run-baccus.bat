@echo off
setlocal
set HERE=%~dp0
set REPO=%HERE%..\..
if "%BACCUS_PROFILE%"=="" set BACCUS_PROFILE=%LOCALAPPDATA%\Baccus\profile
if "%BACCUS_FIREFOX%"=="" set BACCUS_FIREFOX=%HERE%..\..\core\firefox.exe
if not exist "%BACCUS_FIREFOX%" set BACCUS_FIREFOX=%ProgramFiles%\Mozilla Firefox\firefox.exe
if not exist "%BACCUS_PROFILE%\chrome" mkdir "%BACCUS_PROFILE%\chrome"
if not exist "%BACCUS_PROFILE%\extensions" mkdir "%BACCUS_PROFILE%\extensions"
if not exist "%BACCUS_PROFILE%\welcome" mkdir "%BACCUS_PROFILE%\welcome"
if not exist "%BACCUS_PROFILE%\tor\data" mkdir "%BACCUS_PROFILE%\tor\data"
copy /y "%REPO%\profile\user.js" "%BACCUS_PROFILE%\user.js" >nul
copy /y "%REPO%\profile\chrome\userChrome.css" "%BACCUS_PROFILE%\chrome\userChrome.css" >nul
copy /y "%REPO%\profile\chrome\userContent.css" "%BACCUS_PROFILE%\chrome\userContent.css" >nul
copy /y "%REPO%\profile\welcome\*" "%BACCUS_PROFILE%\welcome\" >nul
copy /y "%REPO%\profile\extensions\*.xpi" "%BACCUS_PROFILE%\extensions\" >nul
set TOR_TARGET=windows-x86_64
if /i "%PROCESSOR_ARCHITECTURE%"=="ARM64" set TOR_TARGET=windows-aarch64
if /i "%PROCESSOR_ARCHITECTURE%"=="x86" set TOR_TARGET=windows-i686
if exist "%REPO%\platform\desktop\tor\%TOR_TARGET%\tor.exe" copy /y "%REPO%\platform\desktop\tor\%TOR_TARGET%\*" "%BACCUS_PROFILE%\tor\" >nul
if exist "%REPO%\platform\desktop\tor\data\geoip" copy /y "%REPO%\platform\desktop\tor\data\*" "%BACCUS_PROFILE%\tor\data\" >nul
start "" "%BACCUS_FIREFOX%" -profile "%BACCUS_PROFILE%" -no-remote %*

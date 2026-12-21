@echo off

rem
rem build only the Catalina browser IDE (bin\catalina_ide_host.exe). The
rem IDE's Lua scripts and web pages in %LCCDIR%\catalina_ide need no building.
rem
rem To also rebuild the editor bundle (catalina_ide\www\codemirror.js),
rem which needs Node.js, use:  build_ide editor
rem

rem
rem check LCCDIR is set
rem
set TMP_LCCDIR=%LCCDIR%
if "%TMP_LCCDIR%"=="" set TMP_LCCDIR=C:\Program Files (x86)\Catalina
if EXIST "%TMP_LCCDIR%\bin\catalina_env.bat" goto found_catalina
echo.
echo   ERROR: Catalina does not appear to be installed in %TMP_LCCDIR%
echo.
echo   Set the environment variable LCCDIR to where Catalina is installed.
echo.
goto done

:found_catalina

call ..\use_catalina

cd %LCCDIR%\source

cd catalina_ide
call build_all
if /I NOT "%1"=="editor" goto built
cd editor
call npm install
call npm run build
cd ..
:built
cd ..

:done

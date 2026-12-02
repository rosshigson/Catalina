@echo off

set TMP_RAM=

if "%1" == "P2_EVAL" goto p2_eval
if "%1" == "P2_EDGE" goto p2_edge
@echo ERROR: ONLY P2_EDGE AND P2_EVAL ARE SUPPORTED
goto done

:p2_eval
set TMP_RAM=HYPER
if "%2" == "PSRAM" set TMP_RAM=ERROR
goto check_ram

:p2_edge
set TMP_RAM=PSRAM
if "%2" == "HYPER" set TMP_RAM=HYPER
goto check_ram

:check_ram
if "%TMP_RAM%" == "HYPER" goto check_zip
if "%TMP_RAM%" == "PSRAM" goto check_zip
@echo ERROR: XMM TYPE NOT SUPPORTED
goto done

:check_zip
if EXIST "%ProgramFiles%"\7-Zip\7z.exe goto check_define
@echo 7 ZIP ARCHIVE MANAGER NOT FOUND - INSTALL IT AND TRY AGAIN!
goto done

:check_define
if "%CATALINA_DEFINE%" == "" goto start

@echo CATALINA_DEFINE MUST NOT BE SET - UNSET IT AND TRY AGAIN!
goto done

:start

@echo.
@echo building %1_300.ZIP ...
@echo.

call build_all %* SIMPLE VT100 USE_COLOR OPTIMIZE MHZ_300 NO_INTERRUPTS RTC

rem create the expected directory structure
call mk_cat_dirs image >NUL:

cd catalina
call build_all  %* SIMPLE VT100 USE_COLOR OPTIMIZE MHZ_300 NO_INTERRUPTS
cat CATALYST.ENV %1.ENV > ..\image\CATALYST.ENV
cd ..

cd cake
call build_all  %* SIMPLE VT100 USE_COLOR OPTIMIZE MHZ_300 NO_INTERRUPTS
copy %LCCDIR%\source\cake\src\propeller-catalina\cake.bin ..\image\bin\cake.bin
copy cake.jsn ..\image\cake.jsn
copy hello_99.c ..\image\hello_99.c
cd ..

cd elua
call build_all  %* SIMPLE VT100 USE_COLOR OPTIMIZE MHZ_300 NO_INTERRUPTS
call copy_all ../image
cd ..

cd xvi-2.51
call build_all %* SIMPLE VT100 USE_COLOR OPTIMIZE MHZ_300 NO_INTERRUPTS LARGE
copy src\xvi.bin ..\image\bin\xl_vi.bin
cd ..

cd lua-5.4.8
call build_all %* SIMPLE VT100 USE_COLOR OPTIMIZE MHZ_300 NO_INTERRUPTS SMALL
copy src\lua.bin ..\image\bin\xs_lua.bin
copy src\luac.bin ..\image\bin\xs_luac.bin
copy src\luax.bin ..\image\bin\xs_luax.bin
cd ..

cd lua-5.4.8
call build_all %* SIMPLE VT100 USE_COLOR OPTIMIZE MHZ_300 NO_INTERRUPTS LARGE
copy src\lua.bin ..\image\bin\xl_lua.bin
copy src\luac.bin ..\image\bin\xl_luac.bin
copy src\luax.bin ..\image\bin\xl_luax.bin
cd ..

del /q %1_300.ZIP
cd image
"%ProgramFiles%"\7-Zip\7z.exe a ..\%1_300.ZIP *
cd ..

@echo.
@echo building %1_VGA_300.ZIP ...
@echo.

call build_all %* VGA COLOR_4 OPTIMIZE MHZ_300 NO_INTERRUPTS RTC NO_LINENOISE

rem create the expected directory structure
call mk_cat_dirs image >NUL:

cd catalina
call build_all %* VGA COLOR_4 OPTIMIZE MHZ_300 NO_INTERRUPTS
cat CATALYST.ENV %1_VGA.ENV > ..\image\CATALYST.ENV
cd ..

cd cake
rem NOTE: cannot currently use OPTIMIZE with Cake ...
call build_all  %* VGA COLOR_4 MHZ_300 NO_INTERRUPTS
copy %LCCDIR%\source\cake\src\catalina\cake.bin ..\image\bin\cake.bin
copy cake.jsn ..\image\cake.jsn
copy hello_99.c ..\image\hello_99.c
cd ..

cd elua
call build_all  %* VGA COLOR_4 OPTIMIZE MHZ_300 NO_INTERRUPTS
call copy_all ../image
cd ..

cd xvi-2.51
call build_all  %* VGA COLOR_4 OPTIMIZE MHZ_300 NO_INTERRUPTS LARGE
copy src\xvi.bin ..\image\bin\xl_vi.bin
cd ..

cd lua-5.4.8
call build_all  %* VGA COLOR_4 OPTIMIZE MHZ_300 NO_INTERRUPTS SMALL
copy src\lua.bin ..\image\bin\xs_lua.bin
copy src\luac.bin ..\image\bin\xs_luac.bin
copy src\luax.bin ..\image\bin\xs_luax.bin
cd ..

cd lua-5.4.8
call build_all  %* VGA COLOR_4 OPTIMIZE MHZ_300 NO_INTERRUPTS LARGE
copy src\lua.bin ..\image\bin\xl_lua.bin
copy src\luac.bin ..\image\bin\xl_luac.bin
copy src\luax.bin ..\image\bin\xl_luax.bin
cd ..

del /q %1_VGA_300.ZIP
cd image
"%ProgramFiles%"\7-Zip\7z.exe a ..\%1_VGA_300.ZIP *
cd ..

:done


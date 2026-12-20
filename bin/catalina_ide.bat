@echo off
rem
rem Start the Catalina browser-based IDE. Usage:
rem
rem    catalina_ide [options] [project | file | directory]
rem
rem If "project.geany" exists, "catalina_ide project" opens it (as for
rem catalina_geany). Use "catalina_ide -h" to see the options.
rem
if NOT "%LCCDIR%"=="" goto lccdir_defined
   set LCCDIR=%CD%
   call use_catalina
:lccdir_defined
rem check if LCCDIR is already in our path
for %%p in (catalina_env.bat) do set "catpath=%%~$PATH:p"
if not defined catpath (
   call use_catalina
)
"%LCCDIR%\bin\catalina_ide_host.exe" -L "%LCCDIR%\catalina_ide\lua" %*

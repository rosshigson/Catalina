@echo off
rem
rem build and install the Catalina IDE host program (Windows, MinGW/MSYS2)
rem
set path=.;%PATH%

make clean -f Makefile.mgw
make all -f Makefile.mgw
make install -f Makefile.mgw BINDIR=..\..\bin

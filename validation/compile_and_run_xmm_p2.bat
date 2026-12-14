@echo VALIDATING: XMM %1 %2 %3 %4 %5 %6 %7 %8 %9
@echo VALIDATING: XMM %1 %2 %3 %4 %5 %6 %7 %8 %9 >>results_serial.%1 2>&1
@echo PARAMETERS: XMM %CATALINA_DEFINE% >>results_serial.%1 2>&1
@echo. >>results_serial.%1 2>&1
catalina -p2 -k %2.c %3 %4 %5 %6 %7 %8 %9 >>results_serial.%1 2>&1
payload -o2 XMM %2 -y -L %2.lua >>results_serial.%1 2>&1
del %2.bin

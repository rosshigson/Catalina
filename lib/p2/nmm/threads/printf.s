' Catalina Code

DAT ' code segment
'
' LCC 4.2 for Parallax Propeller
' (Catalina v3.15 Code Generator by Ross Higson)
'

' Catalina Export _thread_printf

 alignl ' align long
C__thread_printf ' <symbol:_thread_printf>
 calld PA,#NEWF
 sub SP, #8
 calld PA,#PSHM
 long $400000 ' save registers
 mov RI, FP
 add RI, #8
 sub BC, #4
 cmp BC, RI wcz
 if_ae wrlong r2, BC ' spill reg (varadic)
 sub BC, #4
 cmp BC, RI wcz
 if_ae wrlong r3, BC ' spill reg (varadic)
 sub BC, #4
 cmp BC, RI wcz
 if_ae wrlong r4, BC ' spill reg (varadic)
 sub BC, #4
 cmp BC, RI wcz
 if_ae wrlong r5, BC ' spill reg (varadic)
 jmp #\@C__thread_printf_4 ' JUMPV addrg
C__thread_printf_3
 mov BC, #0 ' arg size, rpsize = 0, spsize = 0
 calld PA,#CALA
 long @C__thread_yield ' CALL addrg
C__thread_printf_4
 rdlong r2, PTRB[12/4] ' reg <- INDIRI4 addrf4
 rdlong r3, PTRB[8/4] ' reg <- INDIRP4 addrf4
 mov BC, #8 ' arg size, rpsize = 8, spsize = 8
 sub SP, #4 ' stack space for reg ARGs
 calld PA,#CALA
 long @C__thread_lockset
 add SP, #4 ' CALL addrg
 cmps r0,  #0 wz
 if_z jmp #\C__thread_printf_3 ' EQI4
 mov r22, ##20
 adds r22, FP
 ' reg <- addrl
 wrlong r22, PTRB[-8/4] ' ASGNP4 addrl4 reg
 rdlong r2, PTRB[-8/4] ' reg <- INDIRP4 addrl4
 rdlong r3, PTRB[16/4] ' reg <- INDIRP4 addrf4
 mov BC, #8 ' arg size, rpsize = 8, spsize = 8
 sub SP, #4 ' stack space for reg ARGs
 calld PA,#CALA
 long @C_t_vprintf
 add SP, #4 ' CALL addrg
 wrlong r0, PTRB[-12/4] ' ASGNI4 addrl4 reg
 rdlong r2, PTRB[12/4] ' reg <- INDIRI4 addrf4
 rdlong r3, PTRB[8/4] ' reg <- INDIRP4 addrf4
 mov BC, #8 ' arg size, rpsize = 8, spsize = 8
 sub SP, #4 ' stack space for reg ARGs
 calld PA,#CALA
 long @C__thread_lockclr
 add SP, #4 ' CALL addrg
 rdlong r0, PTRB[-12/4] ' reg <- INDIRI4 addrl4
' C__thread_printf_2 ' (symbol refcount = 0)
 calld PA,#POPM ' restore registers
 add SP, #8 ' framesize
 calld PA,#RETF


' Catalina Import t_vprintf

' Catalina Import _thread_lockset

' Catalina Import _thread_lockclr

' Catalina Import _thread_yield
' end

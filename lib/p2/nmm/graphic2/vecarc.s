' Catalina Code

DAT ' code segment
'
' LCC 4.2 for Parallax Propeller
' (Catalina v3.15 Code Generator by Ross Higson)
'

' Catalina Export g_vecarc

 alignl ' align long
C_g_vecarc ' <symbol:g_vecarc>
 calld PA,#NEWF
 sub SP, #32
 calld PA,#PSHM
 long $fa8000 ' save registers
 mov r23, r5 ' reg var <- reg arg
 mov r21, r4 ' reg var <- reg arg
 mov r19, r3 ' reg var <- reg arg
 mov r17, r2 ' reg var <- reg arg
 mov r15, ##-36
 adds r15, FP
 ' reg <- addrl
 mov r22, r15 ' CVI, CVU or LOAD
 mov r15, r22
 adds r15, #4 ' ADDP4 coni
 rdlong r20, PTRB[8/4] ' reg <- INDIRI4 addrf4
 wrlong r20, r22 ' ASGNI4 reg reg
 mov r22, r15 ' CVI, CVU or LOAD
 mov r15, r22
 adds r15, #4 ' ADDP4 coni
 rdlong r20, PTRB[12/4] ' reg <- INDIRI4 addrf4
 wrlong r20, r22 ' ASGNI4 reg reg
 mov r22, r15 ' CVI, CVU or LOAD
 mov r15, r22
 adds r15, #4 ' ADDP4 coni
 rdlong r20, PTRB[16/4] ' reg <- INDIRI4 addrf4
 wrlong r20, r22 ' ASGNI4 reg reg
 mov r22, r15 ' CVI, CVU or LOAD
 mov r15, r22
 adds r15, #4 ' ADDP4 coni
 rdlong r20, PTRB[20/4] ' reg <- INDIRI4 addrf4
 wrlong r20, r22 ' ASGNI4 reg reg
 mov r22, r15 ' CVI, CVU or LOAD
 mov r15, r22
 adds r15, #4 ' ADDP4 coni
 wrlong r23, r22 ' ASGNI4 reg reg
 mov r22, r15 ' CVI, CVU or LOAD
 mov r15, r22
 adds r15, #4 ' ADDP4 coni
 wrlong r21, r22 ' ASGNI4 reg reg
 mov r22, r15 ' CVI, CVU or LOAD
 mov r15, r22
 adds r15, #4 ' ADDP4 coni
 wrlong r19, r22 ' ASGNI4 reg reg
 mov r22, r17 ' CVI, CVU or LOAD
 wrlong r22, r15 ' ASGNI4 reg reg
 mov r22, ##-36
 adds r22, FP
 ' reg <- addrl
 mov r2, r22 ' CVI, CVU or LOAD
 mov r3, #8 ' reg ARG coni
 mov BC, #8 ' arg size, rpsize = 8, spsize = 8
 sub SP, #4 ' stack space for reg ARGs
 calld PA,#CALA
 long @C__setcommand
 add SP, #4 ' CALL addrg
' C_g_vecarc_4 ' (symbol refcount = 0)
 calld PA,#POPM ' restore registers
 add SP, #32 ' framesize
 calld PA,#RETF


' Catalina Import _setcommand
' end

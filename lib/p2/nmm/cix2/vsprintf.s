' Catalina Code

DAT ' code segment
'
' LCC 4.2 for Parallax Propeller
' (Catalina v3.15 Code Generator by Ross Higson)
'

' Catalina Export vsprintf

 alignl ' align long
C_vsprintf ' <symbol:vsprintf>
 calld PA,#NEWF
 sub SP, #28
 calld PA,#PSHM
 long $e80000 ' save registers
 mov r23, r4 ' reg var <- reg arg
 mov r21, r3 ' reg var <- reg arg
 mov r19, r2 ' reg var <- reg arg
 mov r22, ##-1 ' reg <- con
 wrlong r22, PTRB[-24/4] ' ASGNI4 addrl4 reg
 mov r22, #262 ' reg <- coni
 wrlong r22, PTRB[-20/4] ' ASGNI4 addrl4 reg
 wrlong r23, PTRB[-12/4] ' ASGNP4 addrl4 reg
 wrlong r23, PTRB[-8/4] ' ASGNP4 addrl4 reg
 mov r22, ##2147483647 ' reg <- con
 wrlong r22, PTRB[-28/4] ' ASGNI4 addrl4 reg
 mov r2, FP
 sub r2, #-(-28) ' reg ARG ADDRLi
 mov r3, r19 ' CVI, CVU or LOAD
 mov r4, r21 ' CVI, CVU or LOAD
 mov BC, #12 ' arg size, rpsize = 12, spsize = 12
 sub SP, #8 ' stack space for reg ARGs
 calld PA,#CALA
 long @C__doprnt
 add SP, #8 ' CALL addrg
 wrlong r0, PTRB[-32/4] ' ASGNI4 addrl4 reg
 mov r2, FP
 sub r2, #-(-28) ' reg ARG ADDRLi
 mov r3, #0 ' reg ARG coni
 mov BC, #8 ' arg size, rpsize = 8, spsize = 8
 sub SP, #4 ' stack space for reg ARGs
 calld PA,#CALA
 long @C_putc
 add SP, #4 ' CALL addrg
 rdlong r0, PTRB[-32/4] ' reg <- INDIRI4 addrl4
' C_vsprintf_1 ' (symbol refcount = 0)
 calld PA,#POPM ' restore registers
 add SP, #28 ' framesize
 calld PA,#RETF


' Catalina Import _doprnt

' Catalina Import putc
' end

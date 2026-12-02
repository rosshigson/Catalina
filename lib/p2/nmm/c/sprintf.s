' Catalina Code

DAT ' code segment
'
' LCC 4.2 for Parallax Propeller
' (Catalina v3.15 Code Generator by Ross Higson)
'

' Catalina Export sprintf

 alignl ' align long
C_sprintf ' <symbol:sprintf>
 calld PA,#NEWF
 sub SP, #32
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
 mov r22, ##16
 adds r22, FP
 ' reg <- addrl
 wrlong r22, PTRB[-32/4] ' ASGNP4 addrl4 reg
 mov r22, ##-1 ' reg <- con
 wrlong r22, PTRB[-24/4] ' ASGNI4 addrl4 reg
 mov r22, #262 ' reg <- coni
 wrlong r22, PTRB[-20/4] ' ASGNI4 addrl4 reg
 rdlong r22, PTRB[8/4] ' reg <- INDIRP4 addrf4
 wrlong r22, PTRB[-12/4] ' ASGNP4 addrl4 reg
 rdlong r22, PTRB[8/4] ' reg <- INDIRP4 addrf4
 wrlong r22, PTRB[-8/4] ' ASGNP4 addrl4 reg
 mov r22, ##2147483647 ' reg <- con
 wrlong r22, PTRB[-28/4] ' ASGNI4 addrl4 reg
 mov r2, FP
 sub r2, #-(-28) ' reg ARG ADDRLi
 rdlong r3, PTRB[-32/4] ' reg <- INDIRP4 addrl4
 rdlong r4, PTRB[12/4] ' reg <- INDIRP4 addrf4
 mov BC, #12 ' arg size, rpsize = 12, spsize = 12
 sub SP, #8 ' stack space for reg ARGs
 calld PA,#CALA
 long @C__doprnt
 add SP, #8 ' CALL addrg
 wrlong r0, PTRB[-36/4] ' ASGNI4 addrl4 reg
 mov r2, FP
 sub r2, #-(-28) ' reg ARG ADDRLi
 mov r3, #0 ' reg ARG coni
 mov BC, #8 ' arg size, rpsize = 8, spsize = 8
 sub SP, #4 ' stack space for reg ARGs
 calld PA,#CALA
 long @C_putc
 add SP, #4 ' CALL addrg
 rdlong r0, PTRB[-36/4] ' reg <- INDIRI4 addrl4
' C_sprintf_1 ' (symbol refcount = 0)
 calld PA,#POPM ' restore registers
 add SP, #32 ' framesize
 calld PA,#RETF


' Catalina Import _doprnt

' Catalina Import putc
' end

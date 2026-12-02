' Catalina Code

DAT ' code segment
'
' LCC 4.2 for Parallax Propeller
' (Catalina v3.15 Code Generator by Ross Higson)
'

' Catalina Export tiny_scanf

 alignl ' align long
C_tiny_scanf ' <symbol:tiny_scanf>
 calld PA,#NEWF
 sub SP, #88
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
 mov r2, #80 ' reg ARG coni
 mov r3, FP
 sub r3, #-(-88) ' reg ARG ADDRLi
 mov BC, #8 ' arg size, rpsize = 8, spsize = 8
 sub SP, #4 ' stack space for reg ARGs
 calld PA,#CALA
 long @C_safe_gets
 add SP, #4 ' CALL addrg
 mov r22, ##12
 adds r22, FP
 ' reg <- addrl
 wrlong r22, PTRB[-8/4] ' ASGNP4 addrl4 reg
 rdlong r2, PTRB[-8/4] ' reg <- INDIRP4 addrl4
 rdlong r3, PTRB[8/4] ' reg <- INDIRP4 addrf4
 mov r4, FP
 sub r4, #-(-88) ' reg ARG ADDRLi
 mov BC, #12 ' arg size, rpsize = 12, spsize = 12
 sub SP, #8 ' stack space for reg ARGs
 calld PA,#CALA
 long @C__doscanf
 add SP, #8 ' CALL addrg
 wrlong r0, PTRB[-92/4] ' ASGNI4 addrl4 reg
 rdlong r0, PTRB[-92/4] ' reg <- INDIRI4 addrl4
' C_tiny_scanf_1 ' (symbol refcount = 0)
 calld PA,#POPM ' restore registers
 add SP, #88 ' framesize
 calld PA,#RETF


' Catalina Import _doscanf

' Catalina Import safe_gets
' end

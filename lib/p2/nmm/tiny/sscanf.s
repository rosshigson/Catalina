' Catalina Code

DAT ' code segment
'
' LCC 4.2 for Parallax Propeller
' (Catalina v3.15 Code Generator by Ross Higson)
'

' Catalina Export tiny_sscanf

 alignl ' align long
C_tiny_sscanf ' <symbol:tiny_sscanf>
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
 mov r22, ##16
 adds r22, FP
 ' reg <- addrl
 wrlong r22, PTRB[-8/4] ' ASGNP4 addrl4 reg
 rdlong r2, PTRB[-8/4] ' reg <- INDIRP4 addrl4
 rdlong r3, PTRB[12/4] ' reg <- INDIRP4 addrf4
 rdlong r4, PTRB[8/4] ' reg <- INDIRP4 addrf4
 mov BC, #12 ' arg size, rpsize = 12, spsize = 12
 sub SP, #8 ' stack space for reg ARGs
 calld PA,#CALA
 long @C__doscanf
 add SP, #8 ' CALL addrg
 wrlong r0, PTRB[-12/4] ' ASGNI4 addrl4 reg
 rdlong r0, PTRB[-12/4] ' reg <- INDIRI4 addrl4
' C_tiny_sscanf_1 ' (symbol refcount = 0)
 calld PA,#POPM ' restore registers
 add SP, #8 ' framesize
 calld PA,#RETF


' Catalina Import _doscanf
' end

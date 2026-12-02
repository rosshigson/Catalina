' Catalina Code

DAT ' code segment
'
' LCC 4.2 for Parallax Propeller
' (Catalina v3.15 Code Generator by Ross Higson)
'

' Catalina Export ldiv

 alignl ' align long
C_ldiv ' <symbol:ldiv>
 calld PA,#NEWF
 sub SP, #8
 calld PA,#PSHM
 long $f00000 ' save registers
 mov r0, r3 ' setup r0/r1 (2)
 mov r1, r2 ' setup r0/r1 (2)
 calld PA,#DIVS ' DIVI
 wrlong r0, PTRB[-12/4] ' ASGNI4 addrl4 reg
 mov r0, r3 ' setup r0/r1 (2)
 mov r1, r2 ' setup r0/r1 (2)
 calld PA,#DIVS ' DIVI
 wrlong r1, PTRB[-8/4] ' ASGNI4 addrl4 reg
 mov r22, #0 ' reg <- coni
 rdlong r20, PTRB[-8/4] ' reg <- INDIRI4 addrl4
 cmps r20, r22 wz
 if_z jmp #\C_ldiv_6 ' EQI4
 cmps r3, r22 wcz
 if_be jmp #\C_ldiv_12 ' LEI4
 mov r23, #1 ' reg <- coni
 jmp #\@C_ldiv_13 ' JUMPV addrg
C_ldiv_12
 mov r23, #0 ' reg <- coni
C_ldiv_13
 rdlong r22, PTRB[-8/4] ' reg <- INDIRI4 addrl4
 cmps r22,  #0 wcz
 if_be jmp #\C_ldiv_14 ' LEI4
 mov r21, #1 ' reg <- coni
 jmp #\@C_ldiv_15 ' JUMPV addrg
C_ldiv_14
 mov r21, #0 ' reg <- coni
C_ldiv_15
 cmps r23, r21 wz
 if_z jmp #\C_ldiv_6 ' EQI4
 rdlong r22, PTRB[-12/4] ' reg <- INDIRI4 addrl4
 adds r22, #1 ' ADDI4 coni
 wrlong r22, PTRB[-12/4] ' ASGNI4 addrl4 reg
 rdlong r22, PTRB[-8/4] ' reg <- INDIRI4 addrl4
 subs r22, r2 ' SUBI/P (1)
 wrlong r22, PTRB[-8/4] ' ASGNI4 addrl4 reg
C_ldiv_6
 mov r0, r4 ' CVI, CVU or LOAD
 mov r1, ##-12
 adds r1, FP
 ' reg <- addrl
 calld PA,#CPYB
 long 8 ' ASGNB
' C_ldiv_3 ' (symbol refcount = 0)
 calld PA,#POPM ' restore registers
 add SP, #8 ' framesize
 calld PA,#RETF

' end

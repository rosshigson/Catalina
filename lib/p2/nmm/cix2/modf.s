' Catalina Code

DAT ' code segment
'
' LCC 4.2 for Parallax Propeller
' (Catalina v3.15 Code Generator by Ross Higson)
'

' Catalina Export modf

 alignl ' align long
C_modf ' <symbol:modf>
 calld PA,#NEWF
 sub SP, #16
 calld PA,#PSHM
 long $d50000 ' save registers
 wrlong r3, PTRB[-8/4] ' ASGNF4 addrl4 reg
 wrlong r3, PTRB[-12/4] ' ASGNF4 addrl4 reg
 mov r22, #255 ' reg <- coni
 rdlong r20, PTRB[-8/4] ' reg <- INDIRU4 addrl4
 shr r20, #23 ' RSHU4 coni
 and r20, #255 ' BANDU4 coni
 mov r18, r20
 sub r18, #127 ' SUBU4 coni
 wrlong r18, PTRB[-16/4] ' ASGNI4 addrl4 reg
 cmp r20, r22 wz
 if_nz jmp #\C_modf_2  ' NEU4
 rdlong r22, PTRB[-8/4] ' reg <- INDIRU4 addrl4
 mov r20, ##$807fffff ' reg <- con
 and r22, r20 ' BANDI/U (1)
 wrlong r22, PTRB[-8/4] ' ASGNU4 addrl4 reg
 rdlong r22, PTRB[-8/4] ' reg <- INDIRU4 addrl4
 mov r20, ##$ff800000 ' reg <- con
 and r22, r20 ' BANDI/U (1)
 wrlong r22, PTRB[-8/4] ' ASGNU4 addrl4 reg
 rdlong r22, PTRB[-8/4] ' reg <- INDIRU4 addrl4
 mov r20, ##$7fffff ' reg <- con
 and r22, r20 ' BANDI/U (1)
 cmp r22,  #0 wz
 if_z jmp #\C_modf_3 ' EQU4
 rdlong r22, PTRB[-12/4] ' reg <- INDIRU4 addrl4
 mov r20, ##$807fffff ' reg <- con
 and r22, r20 ' BANDI/U (1)
 wrlong r22, PTRB[-12/4] ' ASGNU4 addrl4 reg
 rdlong r22, PTRB[-12/4] ' reg <- INDIRU4 addrl4
 mov r20, ##$ff800000 ' reg <- con
 and r22, r20 ' BANDI/U (1)
 wrlong r22, PTRB[-12/4] ' ASGNU4 addrl4 reg
 jmp #\@C_modf_3 ' JUMPV addrg
C_modf_2
 rdlong r22, PTRB[-16/4] ' reg <- INDIRI4 addrl4
 cmps r22,  #0 wcz
 if_ae jmp #\C_modf_6 ' GEI4
 rdlong r22, PTRB[-12/4] ' reg <- INDIRU4 addrl4
 mov r20, ##$807fffff ' reg <- con
 and r22, r20 ' BANDI/U (1)
 wrlong r22, PTRB[-12/4] ' ASGNU4 addrl4 reg
 rdlong r22, PTRB[-12/4] ' reg <- INDIRU4 addrl4
 mov r20, ##$ff800000 ' reg <- con
 and r22, r20 ' BANDI/U (1)
 wrlong r22, PTRB[-12/4] ' ASGNU4 addrl4 reg
 jmp #\@C_modf_7 ' JUMPV addrg
C_modf_6
 mov r22, ##8388607 ' reg <- con
 rdlong r20, PTRB[-16/4] ' reg <- INDIRI4 addrl4
 sar r22, r20 ' RSHI (1)
 wrlong r22, PTRB[-20/4] ' ASGNU4 addrl4 reg
 rdlong r22, PTRB[-16/4] ' reg <- INDIRI4 addrl4
 cmps r22,  #23 wcz
 if_ae jmp #\C_modf_11 ' GEI4
 rdlong r22, PTRB[-20/4] ' reg <- INDIRU4 addrl4
 cmp r22,  #0 wz
 if_nz jmp #\C_modf_12  ' NEU4
 mov r23, #1 ' reg <- coni
 jmp #\@C_modf_13 ' JUMPV addrg
C_modf_12
 mov r23, #0 ' reg <- coni
C_modf_13
 rdlong r22, PTRB[-8/4] ' reg <- INDIRU4 addrl4
 mov r20, ##$7fffff ' reg <- con
 and r22, r20 ' BANDI/U (1)
 mov r20, r23 ' CVI, CVU or LOAD
 and r22, r20 ' BANDI/U (1)
 cmp r22,  #0 wz
 if_z jmp #\C_modf_8 ' EQU4
C_modf_11
 rdlong r22, PTRB[-8/4] ' reg <- INDIRU4 addrl4
 mov r20, ##$807fffff ' reg <- con
 and r22, r20 ' BANDI/U (1)
 wrlong r22, PTRB[-8/4] ' ASGNU4 addrl4 reg
 rdlong r22, PTRB[-8/4] ' reg <- INDIRU4 addrl4
 mov r20, ##$ff800000 ' reg <- con
 and r22, r20 ' BANDI/U (1)
 wrlong r22, PTRB[-8/4] ' ASGNU4 addrl4 reg
 jmp #\@C_modf_9 ' JUMPV addrg
C_modf_8
 rdlong r22, PTRB[-12/4] ' reg <- INDIRU4 addrl4
 mov r20, ##$7fffff ' reg <- con
 mov r18, ##$ff800000 ' reg <- con
 and r18, r22 ' BANDI/U (2)
 and r22, r20 ' BANDI/U (1)
 rdlong r16, PTRB[-20/4] ' reg <- INDIRU4 addrl4
 xor r16, all_1s ' BCOMU4
 and r22, r16 ' BANDI/U (1)
 and r22, r20 ' BANDI/U (1)
 and r22, r20 ' BANDI/U (1)
 or r22, r18 ' BORI/U (2)
 wrlong r22, PTRB[-12/4] ' ASGNU4 addrl4 reg
 rdlong r22, PTRB[-8/4] ' reg <- INDIRF4 addrl4
 rdlong r20, PTRB[-12/4] ' reg <- INDIRF4 addrl4
 mov r0, r22 ' setup r0/r1 (2)
 mov r1, r20 ' setup r0/r1 (2)
 calld PA,#FSUB ' SUBF4
 wrlong r0, PTRB[-8/4] ' ASGNF4 addrl4 reg
C_modf_9
C_modf_7
C_modf_3
 rdlong r22, PTRB[-12/4] ' reg <- INDIRF4 addrl4
 wrlong r22, r2 ' ASGNF4 reg reg
 rdlong r0, PTRB[-8/4] ' reg <- INDIRF4 addrl4
' C_modf_1 ' (symbol refcount = 0)
 calld PA,#POPM ' restore registers
 add SP, #16 ' framesize
 calld PA,#RETF

' end

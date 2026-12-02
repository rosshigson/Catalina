' Catalina Code

DAT ' code segment
'
' LCC 4.2 for Parallax Propeller
' (Catalina v3.15 Code Generator by Ross Higson)
'

' Catalina Export DFS_RenameFile

 alignl ' align long
C_D_F_S__R_enameF_ile ' <symbol:DFS_RenameFile>
 calld PA,#NEWF
 sub SP, #136
 calld PA,#PSHM
 long $fea000 ' save registers
 mov r23, r5 ' reg var <- reg arg
 mov r21, r4 ' reg var <- reg arg
 mov r19, r3 ' reg var <- reg arg
 mov r17, r2 ' reg var <- reg arg
 mov r13, #0 ' reg <- coni
 mov r2, #64 ' reg ARG coni
 mov r3, r21 ' CVI, CVU or LOAD
 mov r4, FP
 sub r4, #-(-100) ' reg ARG ADDRLi
 mov BC, #12 ' arg size, rpsize = 12, spsize = 12
 sub SP, #8 ' stack space for reg ARGs
 calld PA,#CALA
 long @C_strncpy
 add SP, #8 ' CALL addrg
 mov r22, ##-37
 adds r22, FP
 ' reg <- addrl
 mov r20, #0 ' reg <- coni
 wrbyte r20, r22 ' ASGNU1 reg reg
 mov r2, FP
 sub r2, #-(-100) ' reg ARG ADDRLi
 mov r3, r21 ' CVI, CVU or LOAD
 mov BC, #8 ' arg size, rpsize = 8, spsize = 8
 sub SP, #4 ' stack space for reg ARGs
 calld PA,#CALA
 long @C_strcmp
 add SP, #4 ' CALL addrg
 cmps r0,  #0 wz
 if_z jmp #\C_D_F_S__R_enameF_ile_9 ' EQI4
 mov r0, #4 ' reg <- coni
 jmp #\@C_D_F_S__R_enameF_ile_4 ' JUMPV addrg
C_D_F_S__R_enameF_ile_8
 mov r2, FP
 sub r2, #-(-99) ' reg ARG ADDRLi
 mov r3, FP
 sub r3, #-(-100) ' reg ARG ADDRLi
 mov BC, #8 ' arg size, rpsize = 8, spsize = 8
 sub SP, #4 ' stack space for reg ARGs
 calld PA,#CALA
 long @C_strcpy
 add SP, #4 ' CALL addrg
C_D_F_S__R_enameF_ile_9
 mov r22, ##-100
 adds r22, FP
 ' reg <- addrl
 rdbyte r22, r22 ' reg <- CVUI4 INDIRU1 reg
 cmps r22,  #47 wz
 if_z jmp #\C_D_F_S__R_enameF_ile_8 ' EQI4
 mov r15, ##-100
 adds r15, FP
 ' reg <- addrl
C_D_F_S__R_enameF_ile_12
' C_D_F_S__R_enameF_ile_13 ' (symbol refcount = 0)
 mov r22, r15 ' CVI, CVU or LOAD
 mov r15, r22
 adds r15, #1 ' ADDP4 coni
 rdbyte r22, r22 ' reg <- CVUI4 INDIRU1 reg
 cmps r22,  #0 wz
 if_nz jmp #\C_D_F_S__R_enameF_ile_12 ' NEI4
 mov r22, ##-1 ' reg <- con
 adds r15, r22 ' ADDI/P (1)
 jmp #\@C_D_F_S__R_enameF_ile_16 ' JUMPV addrg
C_D_F_S__R_enameF_ile_15
 mov r22, ##-1 ' reg <- con
 adds r15, r22 ' ADDI/P (1)
C_D_F_S__R_enameF_ile_16
 mov r22, r15 ' CVI, CVU or LOAD
 mov r20, ##-100
 adds r20, FP
 ' reg <- addrl
 cmp r22, r20 wcz 
 if_be jmp #\C_D_F_S__R_enameF_ile_18 ' LEU4
 rdbyte r22, r15 ' reg <- CVUI4 INDIRU1 reg
 cmps r22,  #47 wz
 if_nz jmp #\C_D_F_S__R_enameF_ile_15 ' NEI4
C_D_F_S__R_enameF_ile_18
 rdbyte r22, r15 ' reg <- CVUI4 INDIRU1 reg
 cmps r22,  #47 wz
 if_nz jmp #\C_D_F_S__R_enameF_ile_19 ' NEI4
 adds r15, #1 ' ADDP4 coni
C_D_F_S__R_enameF_ile_19
 mov r2, r15 ' CVI, CVU or LOAD
 mov r3, FP
 sub r3, #-(-140) ' reg ARG ADDRLi
 mov BC, #8 ' arg size, rpsize = 8, spsize = 8
 sub SP, #4 ' stack space for reg ARGs
 calld PA,#CALA
 long @C_D_F_S__C_anonicalT_oD_ir
 add SP, #4 ' CALL addrg
 mov r2, r19 ' CVI, CVU or LOAD
 mov r3, FP
 sub r3, #-(-128) ' reg ARG ADDRLi
 mov BC, #8 ' arg size, rpsize = 8, spsize = 8
 sub SP, #4 ' stack space for reg ARGs
 calld PA,#CALA
 long @C_D_F_S__C_anonicalT_oD_ir
 add SP, #4 ' CALL addrg
 mov r22, r15 ' CVI, CVU or LOAD
 mov r20, ##-100
 adds r20, FP
 ' reg <- addrl
 cmp r22, r20 wcz 
 if_be jmp #\C_D_F_S__R_enameF_ile_21 ' LEU4
 mov r22, ##-1 ' reg <- con
 adds r15, r22 ' ADDI/P (1)
C_D_F_S__R_enameF_ile_21
 rdbyte r22, r15 ' reg <- CVUI4 INDIRU1 reg
 cmps r22,  #47 wz
 if_z jmp #\C_D_F_S__R_enameF_ile_25 ' EQI4
 mov r22, r15 ' CVI, CVU or LOAD
 mov r20, ##-100
 adds r20, FP
 ' reg <- addrl
 cmp r22, r20 wz
 if_nz jmp #\C_D_F_S__R_enameF_ile_23  ' NEU4
C_D_F_S__R_enameF_ile_25
 mov r22, #0 ' reg <- coni
 wrbyte r22, r15 ' ASGNU1 reg reg
C_D_F_S__R_enameF_ile_23
 wrlong r17, PTRB[-108/4] ' ASGNP4 addrl4 reg
 mov r2, FP
 sub r2, #-(-116) ' reg ARG ADDRLi
 mov r3, FP
 sub r3, #-(-100) ' reg ARG ADDRLi
 mov r4, r23 ' CVI, CVU or LOAD
 mov BC, #12 ' arg size, rpsize = 12, spsize = 12
 sub SP, #8 ' stack space for reg ARGs
 calld PA,#CALA
 long @C_D_F_S__O_penD_ir
 add SP, #8 ' CALL addrg
 cmp r0,  #0 wz
 if_z jmp #\C_D_F_S__R_enameF_ile_30 ' EQU4
 mov r0, #3 ' reg <- coni
 jmp #\@C_D_F_S__R_enameF_ile_4 ' JUMPV addrg
C_D_F_S__R_enameF_ile_29
 mov r2, #11 ' reg ARG coni
 mov r3, FP
 sub r3, #-(-128) ' reg ARG ADDRLi
 mov r4, FP
 sub r4, #-(-36) ' reg ARG ADDRLi
 mov BC, #12 ' arg size, rpsize = 12, spsize = 12
 sub SP, #8 ' stack space for reg ARGs
 calld PA,#CALA
 long @C_memcmp
 add SP, #8 ' CALL addrg
 cmps r0,  #0 wz
 if_nz jmp #\C_D_F_S__R_enameF_ile_32 ' NEI4
 mov r0, #6 ' reg <- coni
 jmp #\@C_D_F_S__R_enameF_ile_4 ' JUMPV addrg
C_D_F_S__R_enameF_ile_32
C_D_F_S__R_enameF_ile_30
 mov r2, FP
 sub r2, #-(-36) ' reg ARG ADDRLi
 mov r3, FP
 sub r3, #-(-116) ' reg ARG ADDRLi
 mov r4, r23 ' CVI, CVU or LOAD
 mov BC, #12 ' arg size, rpsize = 12, spsize = 12
 sub SP, #8 ' stack space for reg ARGs
 calld PA,#CALA
 long @C_D_F_S__G_etN_ext
 add SP, #8 ' CALL addrg
 cmp r0,  #0 wz
 if_z jmp #\C_D_F_S__R_enameF_ile_29 ' EQU4
 mov r2, FP
 sub r2, #-(-116) ' reg ARG ADDRLi
 mov r3, FP
 sub r3, #-(-100) ' reg ARG ADDRLi
 mov r4, r23 ' CVI, CVU or LOAD
 mov BC, #12 ' arg size, rpsize = 12, spsize = 12
 sub SP, #8 ' stack space for reg ARGs
 calld PA,#CALA
 long @C_D_F_S__O_penD_ir
 add SP, #8 ' CALL addrg
 cmp r0,  #0 wz
 if_z jmp #\C_D_F_S__R_enameF_ile_37 ' EQU4
 mov r0, #3 ' reg <- coni
 jmp #\@C_D_F_S__R_enameF_ile_4 ' JUMPV addrg
C_D_F_S__R_enameF_ile_36
 mov r2, #11 ' reg ARG coni
 mov r3, FP
 sub r3, #-(-140) ' reg ARG ADDRLi
 mov r4, FP
 sub r4, #-(-36) ' reg ARG ADDRLi
 mov BC, #12 ' arg size, rpsize = 12, spsize = 12
 sub SP, #8 ' stack space for reg ARGs
 calld PA,#CALA
 long @C_memcmp
 add SP, #8 ' CALL addrg
 cmps r0,  #0 wz
 if_nz jmp #\C_D_F_S__R_enameF_ile_39 ' NEI4
 rdbyte r22, PTRB[-25]   ' reg <- INDIRU1 addrl1
 and r22, cviu_m1 ' zero extend
 and r22, #16 ' BANDI4 coni
 cmps r22,  #0 wz
 if_z jmp #\C_D_F_S__R_enameF_ile_41 ' EQI4
 mov r0, #3 ' reg <- coni
 jmp #\@C_D_F_S__R_enameF_ile_4 ' JUMPV addrg
C_D_F_S__R_enameF_ile_41
 mov r2, #11 ' reg ARG coni
 mov r3, FP
 sub r3, #-(-128) ' reg ARG ADDRLi
 mov r4, FP
 sub r4, #-(-36) ' reg ARG ADDRLi
 mov BC, #12 ' arg size, rpsize = 12, spsize = 12
 sub SP, #8 ' stack space for reg ARGs
 calld PA,#CALA
 long @C_memcpy
 add SP, #8 ' CALL addrg
 mov r22, #17 ' reg <- coni
 wrbyte r22, PTRB[-18]   ' ASGNU1 addrl1 reg
 mov r22, #52 ' reg <- coni
 wrbyte r22, PTRB[-17]   ' ASGNU1 addrl1 reg
 mov r22, #32 ' reg <- coni
 wrbyte r22, PTRB[-14]   ' ASGNU1 addrl1 reg
 mov r22, #8 ' reg <- coni
 wrbyte r22, PTRB[-13]   ' ASGNU1 addrl1 reg
 mov r22, #17 ' reg <- coni
 wrbyte r22, PTRB[-12]   ' ASGNU1 addrl1 reg
 mov r22, #52 ' reg <- coni
 wrbyte r22, PTRB[-11]   ' ASGNU1 addrl1 reg
 rdlong r22, PTRB[-116/4] ' reg <- INDIRU4 addrl4
 cmp r22,  #0 wz
 if_nz jmp #\C_D_F_S__R_enameF_ile_50  ' NEU4
 mov r22, r23
 adds r22, #44 ' ADDP4 coni
 rdlong r22, r22 ' reg <- INDIRU4 reg
 mov r20, ##-112
 adds r20, FP
 ' reg <- addrl
 rdbyte r20, r20 ' reg <- CVUI4 INDIRU1 reg
 mov r13, r22 ' ADDU
 add r13, r20 ' ADDU (3)
 jmp #\@C_D_F_S__R_enameF_ile_51 ' JUMPV addrg
C_D_F_S__R_enameF_ile_50
 mov r22, r23
 adds r22, #48 ' ADDP4 coni
 rdlong r22, r22 ' reg <- INDIRU4 reg
 rdlong r20, PTRB[-116/4] ' reg <- INDIRU4 addrl4
 sub r20, #2 ' SUBU4 coni
 mov r18, r23
 adds r18, #20 ' ADDP4 coni
 rdbyte r18, r18 ' reg <- CVUI4 INDIRU1 reg
 #ifndef NO_INTERRUPTS
  stalli
 #endif
 qmul r20, r18 ' MULU4
 getqx r0
 #ifndef NO_INTERRUPTS
  allowi
 #endif
 add r22, r0 ' ADDU (1)
 mov r20, ##-112
 adds r20, FP
 ' reg <- addrl
 rdbyte r20, r20 ' reg <- CVUI4 INDIRU1 reg
 mov r13, r22 ' ADDU
 add r13, r20 ' ADDU (3)
C_D_F_S__R_enameF_ile_51
 mov r2, #32 ' reg ARG coni
 mov r3, FP
 sub r3, #-(-36) ' reg ARG ADDRLi
 mov r22, ##-111
 adds r22, FP
 ' reg <- addrl
 rdbyte r22, r22 ' reg <- CVUI4 INDIRU1 reg
 shl r22, #5 ' LSHI4 coni
 subs r22, #32 ' SUBI4 coni
 mov r4, r22 ' ADDI/P
 adds r4, r17 ' ADDI/P (3)
 mov BC, #12 ' arg size, rpsize = 12, spsize = 12
 sub SP, #8 ' stack space for reg ARGs
 calld PA,#CALA
 long @C_memcpy
 add SP, #8 ' CALL addrg
 mov r2, #1 ' reg ARG coni
 mov r3, r13 ' CVI, CVU or LOAD
 mov r4, r17 ' CVI, CVU or LOAD
 rdbyte r5, r23 ' reg <- CVUI4 INDIRU1 reg
 mov BC, #16 ' arg size, rpsize = 16, spsize = 16
 sub SP, #12 ' stack space for reg ARGs
 calld PA,#CALA
 long @C_D_F_S__W_riteS_ector
 add SP, #12 ' CALL addrg
 cmp r0,  #0 wz
 if_z jmp #\C_D_F_S__R_enameF_ile_55 ' EQU4
 mov r0, ##$ffffffff ' RET con
 jmp #\@C_D_F_S__R_enameF_ile_4 ' JUMPV addrg
C_D_F_S__R_enameF_ile_55
 mov r0, #0 ' reg <- coni
 jmp #\@C_D_F_S__R_enameF_ile_4 ' JUMPV addrg
C_D_F_S__R_enameF_ile_39
C_D_F_S__R_enameF_ile_37
 mov r2, FP
 sub r2, #-(-36) ' reg ARG ADDRLi
 mov r3, FP
 sub r3, #-(-116) ' reg ARG ADDRLi
 mov r4, r23 ' CVI, CVU or LOAD
 mov BC, #12 ' arg size, rpsize = 12, spsize = 12
 sub SP, #8 ' stack space for reg ARGs
 calld PA,#CALA
 long @C_D_F_S__G_etN_ext
 add SP, #8 ' CALL addrg
 cmp r0,  #0 wz
 if_z jmp #\C_D_F_S__R_enameF_ile_36 ' EQU4
 mov r0, #3 ' reg <- coni
C_D_F_S__R_enameF_ile_4
 calld PA,#POPM ' restore registers
 add SP, #136 ' framesize
 calld PA,#RETF


' Catalina Import DFS_CanonicalToDir

' Catalina Import DFS_GetNext

' Catalina Import DFS_OpenDir

' Catalina Import DFS_WriteSector

' Catalina Import strcmp

' Catalina Import memcmp

' Catalina Import strncpy

' Catalina Import strcpy

' Catalina Import memcpy
' end

' Catalina Code

DAT ' code segment
'
' LCC 4.2 for Parallax Propeller
' (Catalina v3.15 Code Generator by Ross Higson)
'

' Catalina Export rhll_STRDEC

 alignl ' align long
C_rhll_S_T_R_D_E_C_ ' <symbol:rhll_STRDEC>
 calld PA,#NEWF
 sub SP, #40
 calld PA,#PSHM
 long $fea000 ' save registers
 mov r23, r3 ' reg var <- reg arg
 mov r21, r2 ' reg var <- reg arg
 wrlong r21, PTRB[-20/4] ' ASGNP4 addrl4 reg
 mov r19, r21 ' CVI, CVU or LOAD
 mov r22, #0 ' reg <- coni
 wrlong r22, PTRB[-16/4] ' ASGNI4 addrl4 reg
 mov r22, #10 ' reg <- coni
 wrlong r22, PTRB[-12/4] ' ASGNU4 addrl4 reg
 mov r22, #0 ' reg <- coni
 wrlong r22, PTRB[-8/4] ' ASGNU4 addrl4 reg
 mov r22, #0 ' reg <- coni
 wrlong r22, r23 ' ASGNU4 reg reg
 mov r22, r23
 adds r22, #4 ' ADDP4 coni
 mov r20, #0 ' reg <- coni
 wrlong r20, r22 ' ASGNU4 reg reg
 rdbyte r22, r19 ' reg <- CVUI4 INDIRU1 reg
 cmps r22,  #43 wz
 if_nz jmp #\C_rhll_S_T_R_D_E_C__4 ' NEI4
 adds r19, #1 ' ADDP4 coni
 jmp #\@C_rhll_S_T_R_D_E_C__9 ' JUMPV addrg
C_rhll_S_T_R_D_E_C__4
 rdbyte r22, r19 ' reg <- CVUI4 INDIRU1 reg
 cmps r22,  #45 wz
 if_nz jmp #\C_rhll_S_T_R_D_E_C__9 ' NEI4
 mov r22, #1 ' reg <- coni
 wrlong r22, PTRB[-16/4] ' ASGNI4 addrl4 reg
 adds r19, #1 ' ADDP4 coni
 jmp #\@C_rhll_S_T_R_D_E_C__9 ' JUMPV addrg
C_rhll_S_T_R_D_E_C__8
 rdbyte r22, r19 ' reg <- CVUI4 INDIRU1 reg
 subs r22, #48 ' SUBI4 coni
 mov r15, r22 ' CVI, CVU or LOAD
 mov r2, #8 ' reg ARG coni
 mov r3, #0 ' reg ARG coni
 mov r4, FP
 sub r4, #-(-28) ' reg ARG ADDRLi
 mov BC, #12 ' arg size, rpsize = 12, spsize = 12
 sub SP, #8 ' stack space for reg ARGs
 calld PA,#CALA
 long @C_s2es_6b1cad4c___cake_memset_L000001
 add SP, #8 ' CALL addrg
 mov r0, ##-36
 adds r0, FP
 ' reg <- addrl
 mov r1, ##-12
 adds r1, FP
 ' reg <- addrl
 calld PA,#CPYB
 long 8 ' ASGNB
 mov r2, FP
 sub r2, #-(-36) ' reg ARG ADDRLi
 mov r0, ##-44
 adds r0, FP
 ' reg <- addrl
 mov r1, r23 ' CVI, CVU or LOAD
 calld PA,#CPYB
 long 8 ' ASGNB
 mov r3, FP
 sub r3, #-(-44) ' reg ARG ADDRLi
 mov r4, FP
 sub r4, #-(-28) ' reg ARG ADDRLi
 mov BC, #12 ' arg size, rpsize = 12, spsize = 12
 sub SP, #8 ' stack space for reg ARGs
 calld PA,#CALA
 long @C_jsll_mul
 add SP, #8 ' CALL addrg
 rdlong r22, PTRB[-28/4] ' reg <- INDIRU4 addrl4
 mov r17, r22 ' ADDU
 add r17, r15 ' ADDU (3)
 cmp r17, r22 wcz 
 if_ae jmp #\C_rhll_S_T_R_D_E_C__13 ' GEU4
 mov r13, #1 ' reg <- coni
 jmp #\@C_rhll_S_T_R_D_E_C__14 ' JUMPV addrg
C_rhll_S_T_R_D_E_C__13
 mov r13, #0 ' reg <- coni
C_rhll_S_T_R_D_E_C__14
 mov r22, r23
 adds r22, #4 ' ADDP4 coni
 rdlong r20, PTRB[-24/4] ' reg <- INDIRU4 addrl4
 mov r18, r13 ' CVI, CVU or LOAD
 add r20, r18 ' ADDU (1)
 wrlong r20, r22 ' ASGNU4 reg reg
 wrlong r17, r23 ' ASGNU4 reg reg
 adds r19, #1 ' ADDP4 coni
C_rhll_S_T_R_D_E_C__9
 rdbyte r22, r19 ' reg <- CVUI4 INDIRU1 reg
 subs r22, #48 ' SUBI4 coni
 cmp r22,  #10 wcz 
 if_b jmp #\C_rhll_S_T_R_D_E_C__8 ' LTU4
 rdlong r22, PTRB[-16/4] ' reg <- INDIRI4 addrl4
 cmps r22,  #0 wz
 if_z jmp #\C_rhll_S_T_R_D_E_C__15 ' EQI4
 rdlong r22, r23 ' reg <- INDIRU4 reg
 neg r22, r22 ' NEGI4
 wrlong r22, PTRB[-24/4] ' ASGNI4 addrl4 reg
 rdlong r22, r23 ' reg <- INDIRU4 reg
 neg r22, r22 ' NEGI4
 wrlong r22, r23 ' ASGNU4 reg reg
 rdlong r22, PTRB[-24/4] ' reg <- INDIRI4 addrl4
 cmps r22,  #0 wz
 if_z jmp #\C_rhll_S_T_R_D_E_C__18 ' EQI4
 mov r17, #1 ' reg <- coni
 jmp #\@C_rhll_S_T_R_D_E_C__19 ' JUMPV addrg
C_rhll_S_T_R_D_E_C__18
 mov r17, #0 ' reg <- coni
C_rhll_S_T_R_D_E_C__19
 mov r22, r23
 adds r22, #4 ' ADDP4 coni
 rdlong r20, r22 ' reg <- INDIRU4 reg
 neg r20, r20 ' NEGI4
 subs r20, r17 ' SUBI/P (1)
 wrlong r20, r22 ' ASGNU4 reg reg
C_rhll_S_T_R_D_E_C__15
 mov r22, r19 ' CVI, CVU or LOAD
 mov r20, r21 ' CVI, CVU or LOAD
 sub r22, r20 ' SUBU (1)
 mov r0, r22 ' CVI, CVU or LOAD
' C_rhll_S_T_R_D_E_C__2 ' (symbol refcount = 0)
 calld PA,#POPM ' restore registers
 add SP, #40 ' framesize
 calld PA,#RETF


' Catalina Export rhll_STRHEX

 alignl ' align long
C_rhll_S_T_R_H_E_X_ ' <symbol:rhll_STRHEX>
 calld PA,#NEWF
 calld PA,#PSHM
 long $faa800 ' save registers
 mov r23, r3 ' reg var <- reg arg
 mov r21, r2 ' reg var <- reg arg
 mov r19, r21 ' CVI, CVU or LOAD
 mov r22, #0 ' reg <- coni
 wrlong r22, r23 ' ASGNU4 reg reg
 mov r22, r23
 adds r22, #4 ' ADDP4 coni
 mov r20, #0 ' reg <- coni
 wrlong r20, r22 ' ASGNU4 reg reg
 jmp #\@C_rhll_S_T_R_H_E_X__22 ' JUMPV addrg
C_rhll_S_T_R_H_E_X__21
 rdbyte r22, r19 ' reg <- CVUI4 INDIRU1 reg
 mov r17, r22 ' CVI, CVU or LOAD
 cmp r17,  #57 wcz 
 if_a jmp #\C_rhll_S_T_R_H_E_X__26 ' GTU4
 mov r11, r17
 sub r11, #48 ' SUBU4 coni
 jmp #\@C_rhll_S_T_R_H_E_X__27 ' JUMPV addrg
C_rhll_S_T_R_H_E_X__26
 mov r2, r17 ' CVI, CVU or LOAD
 mov BC, #4 ' arg size, rpsize = 4, spsize = 4
 calld PA,#CALA
 long @C_toupper ' CALL addrg
 mov r22, r0
 subs r22, #65 ' SUBI4 coni
 adds r22, #10 ' ADDI4 coni
 mov r11, r22 ' CVI, CVU or LOAD
C_rhll_S_T_R_H_E_X__27
 mov r15, r11 ' CVI, CVU or LOAD
 rdlong r22, r23 ' reg <- INDIRU4 reg
 mov r13, r22
 shr r13, #28 ' RSHU4 coni
 mov r22, r23
 adds r22, #4 ' ADDP4 coni
 rdlong r20, r22 ' reg <- INDIRU4 reg
 shl r20, #4 ' LSHU4 coni
 add r20, r13 ' ADDU (1)
 wrlong r20, r22 ' ASGNU4 reg reg
 rdlong r22, r23 ' reg <- INDIRU4 reg
 shl r22, #4 ' LSHU4 coni
 add r22, r15 ' ADDU (1)
 wrlong r22, r23 ' ASGNU4 reg reg
 adds r19, #1 ' ADDP4 coni
C_rhll_S_T_R_H_E_X__22
 rdbyte r22, r19 ' reg <- CVUI4 INDIRU1 reg
 mov r20, ##@C___ctype+1 ' reg <- addrg
 adds r22, r20 ' ADDI/P (1)
 rdbyte r22, r22 ' reg <- CVUI4 INDIRU1 reg
 and r22, #68 ' BANDI4 coni
 cmps r22,  #0 wz
 if_nz jmp #\C_rhll_S_T_R_H_E_X__21 ' NEI4
 mov r22, r19 ' CVI, CVU or LOAD
 mov r20, r21 ' CVI, CVU or LOAD
 sub r22, r20 ' SUBU (1)
 mov r0, r22 ' CVI, CVU or LOAD
' C_rhll_S_T_R_H_E_X__20 ' (symbol refcount = 0)
 calld PA,#POPM ' restore registers
 calld PA,#RETF


 alignl ' align long
C_s2es_6b1cad4c___cake_memset_L000001 ' <symbol:__cake_memset>
 calld PA,#PSHM
 long $e00000 ' save registers
 mov r23, r4 ' CVI, CVU or LOAD
 mov r22, r3 ' CVI, CVU or LOAD
 mov r21, r22 ' CVI, CVU or LOAD
 jmp #\@C_s2es_6b1cad4c___cake_memset_L000001_30 ' JUMPV addrg
C_s2es_6b1cad4c___cake_memset_L000001_29
 mov r22, r23 ' CVI, CVU or LOAD
 mov r23, r22
 adds r23, #1 ' ADDP4 coni
 wrbyte r21, r22 ' ASGNU1 reg reg
C_s2es_6b1cad4c___cake_memset_L000001_30
 mov r22, r2 ' CVI, CVU or LOAD
 mov r2, r22
 sub r2, #1 ' SUBU4 coni
 cmp r22,  #0 wz
 if_nz jmp #\C_s2es_6b1cad4c___cake_memset_L000001_29  ' NEU4
 mov r0, r4 ' CVI, CVU or LOAD
' C_s2es_6b1cad4c___cake_memset_L000001_28 ' (symbol refcount = 0)
 calld PA,#POPM ' restore registers
 calld PA,#RETN


' Catalina Import toupper

' Catalina Import __ctype

' Catalina Import jsll_mul
' end

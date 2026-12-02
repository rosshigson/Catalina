' Catalina Code

DAT ' code segment
'
' LCC 4.2 for Parallax Propeller
' (Catalina v3.15 Code Generator by Ross Higson)
'

' Catalina Export g_tri

 alignl ' align long
C_g_tri ' <symbol:g_tri>
 calld PA,#NEWF
 sub SP, #8
 calld PA,#PSHM
 long $ffea00 ' save registers
 mov r23, r5 ' reg var <- reg arg
 mov r21, r4 ' reg var <- reg arg
 mov r19, r3 ' reg var <- reg arg
 mov r17, r2 ' reg var <- reg arg
 rdlong r22, PTRB[12/4] ' reg <- INDIRI4 addrf4
 cmps r22, r21 wcz
 if_b jmp #\C_g_tri_11 ' LTI4
 mov r13, #4 ' reg <- coni
 jmp #\@C_g_tri_12 ' JUMPV addrg
C_g_tri_11
 mov r13, #0 ' reg <- coni
C_g_tri_12
 cmps r21, r17 wcz
 if_b jmp #\C_g_tri_13 ' LTI4
 mov r11, #2 ' reg <- coni
 jmp #\@C_g_tri_14 ' JUMPV addrg
C_g_tri_13
 mov r11, #0 ' reg <- coni
C_g_tri_14
 rdlong r22, PTRB[12/4] ' reg <- INDIRI4 addrf4
 cmps r22, r17 wcz
 if_b jmp #\C_g_tri_15 ' LTI4
 mov r9, #1 ' reg <- coni
 jmp #\@C_g_tri_16 ' JUMPV addrg
C_g_tri_15
 mov r9, #0 ' reg <- coni
C_g_tri_16
 mov r22, r13 ' BORI/U
 or r22, r11 ' BORI/U (3)
 mov r15, r22 ' BORI/U
 or r15, r9 ' BORI/U (3)
 cmps r15,  #0 wcz
 if_b jmp #\C_g_tri_5 ' LTI4
 cmps r15,  #5 wcz
 if_a jmp #\C_g_tri_5 ' GTI4
 mov r22, r15
 shl r22, #2 ' LSHI4 coni
 mov r20, ##@C_g_tri_22_L000024 ' reg <- addrg
 adds r22, r20 ' ADDI/P (1)
 rdlong RI, r22
 jmp RI ' JUMPV INDIR reg

' Catalina Cnst

DAT ' const data segment

 alignl ' align long
C_g_tri_22_L000024 ' <symbol:22>
 long @C_g_tri_17
 long @C_g_tri_5
 long @C_g_tri_18
 long @C_g_tri_19
 long @C_g_tri_20
 long @C_g_tri_21

' Catalina Code

DAT ' code segment
C_g_tri_17
 rdlong r22, PTRB[8/4] ' reg <- INDIRI4 addrf4
 wrlong r22, PTRB[-8/4] ' ASGNI4 addrl4 reg
 rdlong r22, PTRB[12/4] ' reg <- INDIRI4 addrf4
 wrlong r22, PTRB[-12/4] ' ASGNI4 addrl4 reg
 wrlong r19, PTRB[8/4] ' ASGNI4 addrf4 reg
 wrlong r17, PTRB[12/4] ' ASGNI4 addrf4 reg
 rdlong r19, PTRB[-8/4] ' reg <- INDIRI4 addrl4
 rdlong r17, PTRB[-12/4] ' reg <- INDIRI4 addrl4
 jmp #\@C_g_tri_6 ' JUMPV addrg
C_g_tri_18
 rdlong r22, PTRB[8/4] ' reg <- INDIRI4 addrf4
 wrlong r22, PTRB[-8/4] ' ASGNI4 addrl4 reg
 rdlong r20, PTRB[12/4] ' reg <- INDIRI4 addrf4
 wrlong r20, PTRB[-12/4] ' ASGNI4 addrl4 reg
 mov r19, r23 ' CVI, CVU or LOAD
 mov r17, r21 ' CVI, CVU or LOAD
 mov r23, r22 ' CVI, CVU or LOAD
 mov r21, r20 ' CVI, CVU or LOAD
 rdlong r19, PTRB[-8/4] ' reg <- INDIRI4 addrl4
 rdlong r17, PTRB[-12/4] ' reg <- INDIRI4 addrl4
 jmp #\@C_g_tri_6 ' JUMPV addrg
C_g_tri_19
 rdlong r22, PTRB[8/4] ' reg <- INDIRI4 addrf4
 wrlong r22, PTRB[-8/4] ' ASGNI4 addrl4 reg
 rdlong r22, PTRB[12/4] ' reg <- INDIRI4 addrf4
 wrlong r22, PTRB[-12/4] ' ASGNI4 addrl4 reg
 wrlong r23, PTRB[8/4] ' ASGNI4 addrf4 reg
 wrlong r21, PTRB[12/4] ' ASGNI4 addrf4 reg
 rdlong r23, PTRB[-8/4] ' reg <- INDIRI4 addrl4
 rdlong r21, PTRB[-12/4] ' reg <- INDIRI4 addrl4
 jmp #\@C_g_tri_6 ' JUMPV addrg
C_g_tri_20
 wrlong r19, PTRB[-8/4] ' ASGNI4 addrl4 reg
 wrlong r17, PTRB[-12/4] ' ASGNI4 addrl4 reg
 mov r17, r21 ' CVI, CVU or LOAD
 rdlong r23, PTRB[8/4] ' reg <- INDIRI4 addrf4
 rdlong r21, PTRB[12/4] ' reg <- INDIRI4 addrf4
 rdlong r22, PTRB[-8/4] ' reg <- INDIRI4 addrl4
 wrlong r22, PTRB[8/4] ' ASGNI4 addrf4 reg
 rdlong r22, PTRB[-12/4] ' reg <- INDIRI4 addrl4
 wrlong r22, PTRB[12/4] ' ASGNI4 addrf4 reg
 jmp #\@C_g_tri_6 ' JUMPV addrg
C_g_tri_21
 wrlong r23, PTRB[-8/4] ' ASGNI4 addrl4 reg
 wrlong r21, PTRB[-12/4] ' ASGNI4 addrl4 reg
 mov r23, r19 ' CVI, CVU or LOAD
 mov r21, r17 ' CVI, CVU or LOAD
 rdlong r19, PTRB[-8/4] ' reg <- INDIRI4 addrl4
 rdlong r17, PTRB[-12/4] ' reg <- INDIRI4 addrl4
C_g_tri_5
C_g_tri_6
 rdlong r22, PTRB[12/4] ' reg <- INDIRI4 addrf4
 mov r20, r22 ' SUBI/P
 subs r20, r17 ' SUBI/P (3)
 mov r2, r20 ' CVI, CVU or LOAD
 mov r18, r22 ' SUBI/P
 subs r18, r21 ' SUBI/P (3)
 mov r3, r18 ' CVI, CVU or LOAD
 mov r16, r19 ' SUBI/P
 subs r16, r23 ' SUBI/P (3)
 shl r16, #16 ' LSHI4 coni
 mov r14, r21 ' SUBI/P
 subs r14, r17 ' SUBI/P (3)
 adds r14, #1 ' ADDI4 coni
 mov r0, r16 ' setup r0/r1 (2)
 mov r1, r14 ' setup r0/r1 (2)
 calld PA,#DIVS ' DIVI
 mov r4, r0 ' CVI, CVU or LOAD
 rdlong r16, PTRB[8/4] ' reg <- INDIRI4 addrf4
 mov r14, r23 ' SUBI/P
 subs r14, r16 ' SUBI/P (3)
 shl r14, #16 ' LSHI4 coni
 adds r18, #1 ' ADDI4 coni
 mov r0, r14 ' setup r0/r1 (2)
 mov r1, r18 ' setup r0/r1 (2)
 calld PA,#DIVS ' DIVI
 mov r5, r0 ' CVI, CVU or LOAD
 mov r18, r19 ' SUBI/P
 subs r18, r16 ' SUBI/P (3)
 shl r18, #16 ' LSHI4 coni
 adds r20, #1 ' ADDI4 coni
 mov r0, r18 ' setup r0/r1 (2)
 mov r1, r20 ' setup r0/r1 (2)
 calld PA,#DIVS ' DIVI
 sub SP, #16 ' stack space for reg ARGs
 mov RI, r0
 wrlong RI, --PTRA ' stack ARG
 mov RI, r22
 wrlong RI, --PTRA ' stack ARG
 mov RI, r16
 wrlong RI, --PTRA ' stack ARG
 mov BC, #28 ' arg size, rpsize = 0, spsize = 28
 add SP, #4 ' correct for new kernel !!! 
 calld PA,#CALA
 long @C_g_fill
 add SP, #24 ' CALL addrg
' C_g_tri_4 ' (symbol refcount = 0)
 calld PA,#POPM ' restore registers
 add SP, #8 ' framesize
 calld PA,#RETF


' Catalina Import g_fill
' end

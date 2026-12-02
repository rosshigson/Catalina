' Catalina Code

DAT ' code segment
'
' LCC 4.2 for Parallax Propeller
' (Catalina v3.15 Code Generator by Ross Higson)
'

' Catalina Export g_palette

 alignl ' align long
C_g_palette ' <symbol:g_palette>
 calld PA,#NEWF
 sub SP, #32
 calld PA,#PSHM
 long $faaa80 ' save registers
 mov r23, r3 ' reg var <- reg arg
 mov r21, r2 ' reg var <- reg arg
 mov r22, #255 ' reg <- coni
 mov r20, #3 ' reg <- coni
 subs r20, r23 ' SUBI/P (1)
 and r20, #3 ' BANDI4 coni
 shl r20, #3 ' LSHI4 coni
 shl r22, r20 ' LSHI/U (1)
 xor r22, all_1s ' BCOMI4
 wrlong r22, PTRB[-12/4] ' ASGNU4 addrl4 reg
 mov r22, r21
 and r22, #255 ' BANDI4 coni
 shl r22, r20 ' LSHI/U (1)
 wrlong r22, PTRB[-16/4] ' ASGNU4 addrl4 reg
 mov BC, #0 ' arg size, rpsize = 0, spsize = 0
 calld PA,#CALA
 long @C_cgi_x_offs ' CALL addrg
 wrlong r0, PTRB[-24/4] ' ASGNI4 addrl4 reg
 mov BC, #0 ' arg size, rpsize = 0, spsize = 0
 calld PA,#CALA
 long @C_cgi_y_offs ' CALL addrg
 mov r9, r0 ' CVI, CVU or LOAD
 mov BC, #0 ' arg size, rpsize = 0, spsize = 0
 calld PA,#CALA
 long @C_cgi_x_tiles ' CALL addrg
 wrlong r0, PTRB[-28/4] ' ASGNI4 addrl4 reg
 mov BC, #0 ' arg size, rpsize = 0, spsize = 0
 calld PA,#CALA
 long @C_cgi_y_tiles ' CALL addrg
 mov r7, r0 ' CVI, CVU or LOAD
 mov BC, #0 ' arg size, rpsize = 0, spsize = 0
 calld PA,#CALA
 long @C_cgi_x_total ' CALL addrg
 wrlong r0, PTRB[-8/4] ' ASGNI4 addrl4 reg
 mov BC, #0 ' arg size, rpsize = 0, spsize = 0
 calld PA,#CALA
 long @C_cgi_y_total ' CALL addrg
 wrlong r0, PTRB[-32/4] ' ASGNI4 addrl4 reg
 mov r2, #0 ' reg ARG coni
 mov BC, #4 ' arg size, rpsize = 4, spsize = 4
 calld PA,#CALA
 long @C_cgi_screen_data ' CALL addrg
 wrlong r0, PTRB[-36/4] ' ASGNP4 addrl4 reg
 mov r2, #0 ' reg ARG coni
 mov BC, #4 ' arg size, rpsize = 4, spsize = 4
 calld PA,#CALA
 long @C_cgi_color_data ' CALL addrg
 mov r13, r0 ' CVI, CVU or LOAD
 mov r22, #0 ' reg <- coni
 wrlong r22, PTRB[-20/4] ' ASGNI4 addrl4 reg
 jmp #\@C_g_palette_8 ' JUMPV addrg
C_g_palette_5
 rdlong r22, PTRB[-20/4] ' reg <- INDIRI4 addrl4
 rdlong r20, PTRB[-24/4] ' reg <- INDIRI4 addrl4
 mov r11, r22 ' ADDI/P
 adds r11, r20 ' ADDI/P (3)
 mov r17, #0 ' reg <- coni
 jmp #\@C_g_palette_12 ' JUMPV addrg
C_g_palette_9
 mov r22, r17 ' ADDI/P
 adds r22, r9 ' ADDI/P (3)
 rdlong r20, PTRB[-8/4] ' reg <- INDIRI4 addrl4
 #ifndef NO_INTERRUPTS
  stalli
 #endif
 qmul r22, r20 ' MULI4
 getqx r0
 #ifndef NO_INTERRUPTS
  allowi
 #endif
 mov r15, r0 ' ADDI/P
 adds r15, r11 ' ADDI/P (3)
 mov r22, r15
 shl r22, #2 ' LSHI4 coni
 adds r22, r13 ' ADDI/P (1)
 rdlong r19, r22 ' reg <- INDIRU4 reg
 rdlong r20, PTRB[-12/4] ' reg <- INDIRU4 addrl4
 and r19, r20 ' BANDI/U (1)
 rdlong r20, PTRB[-16/4] ' reg <- INDIRU4 addrl4
 or r19, r20 ' BORI/U (1)
 wrlong r19, r22 ' ASGNU4 reg reg
' C_g_palette_10 ' (symbol refcount = 0)
 adds r17, #1 ' ADDI4 coni
C_g_palette_12
 cmps r17, r7 wcz
 if_b jmp #\C_g_palette_9 ' LTI4
' C_g_palette_6 ' (symbol refcount = 0)
 rdlong r22, PTRB[-20/4] ' reg <- INDIRI4 addrl4
 adds r22, #1 ' ADDI4 coni
 wrlong r22, PTRB[-20/4] ' ASGNI4 addrl4 reg
C_g_palette_8
 rdlong r22, PTRB[-20/4] ' reg <- INDIRI4 addrl4
 rdlong r20, PTRB[-28/4] ' reg <- INDIRI4 addrl4
 cmps r22, r20 wcz
 if_b jmp #\C_g_palette_5 ' LTI4
 mov BC, #0 ' arg size, rpsize = 0, spsize = 0
 calld PA,#CALA
 long @C_cgi_palette ' CALL addrg
 mov r22, r0 ' CVI, CVU or LOAD
 mov r0, r22 ' CVI, CVU or LOAD
' C_g_palette_4 ' (symbol refcount = 0)
 calld PA,#POPM ' restore registers
 add SP, #32 ' framesize
 calld PA,#RETF


' Catalina Import cgi_color_data

' Catalina Import cgi_screen_data

' Catalina Import cgi_palette

' Catalina Import cgi_y_total

' Catalina Import cgi_x_total

' Catalina Import cgi_y_tiles

' Catalina Import cgi_x_tiles

' Catalina Import cgi_y_offs

' Catalina Import cgi_x_offs
' end

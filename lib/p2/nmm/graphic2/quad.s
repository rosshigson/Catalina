' Catalina Code

DAT ' code segment
'
' LCC 4.2 for Parallax Propeller
' (Catalina v3.15 Code Generator by Ross Higson)
'

' Catalina Export g_quad

 alignl ' align long
C_g_quad ' <symbol:g_quad>
 calld PA,#NEWF
 calld PA,#PSHM
 long $ea0000 ' save registers
 mov r23, r5 ' reg var <- reg arg
 mov r21, r4 ' reg var <- reg arg
 mov r19, r3 ' reg var <- reg arg
 mov r17, r2 ' reg var <- reg arg
 mov r2, r21 ' CVI, CVU or LOAD
 mov r3, r23 ' CVI, CVU or LOAD
 rdlong r4, PTRB[20/4] ' reg <- INDIRI4 addrf4
 rdlong r5, PTRB[16/4] ' reg <- INDIRI4 addrf4
 rdlong r22, PTRB[12/4] ' reg <- INDIRI4 addrf4
 sub SP, #16 ' stack space for reg ARGs
 calld PA, #PSHF
 long 12 ' stack ARG INDIR ADDRFi
 rdlong r22, PTRB[8/4] ' reg <- INDIRI4 addrf4
 calld PA, #PSHF
 long 8 ' stack ARG INDIR ADDRFi
 mov BC, #24 ' arg size, rpsize = 0, spsize = 24
 add SP, #4 ' correct for new kernel !!! 
 calld PA,#CALA
 long @C_g_tri
 add SP, #20 ' CALL addrg
 rdlong r2, PTRB[12/4] ' reg <- INDIRI4 addrf4
 rdlong r3, PTRB[8/4] ' reg <- INDIRI4 addrf4
 mov r4, r17 ' CVI, CVU or LOAD
 mov r5, r19 ' CVI, CVU or LOAD
 sub SP, #16 ' stack space for reg ARGs
 mov RI, r21
 wrlong RI, --PTRA ' stack ARG
 mov RI, r23
 wrlong RI, --PTRA ' stack ARG
 mov BC, #24 ' arg size, rpsize = 0, spsize = 24
 add SP, #4 ' correct for new kernel !!! 
 calld PA,#CALA
 long @C_g_tri
 add SP, #20 ' CALL addrg
' C_g_quad_4 ' (symbol refcount = 0)
 calld PA,#POPM ' restore registers
 calld PA,#RETF


' Catalina Import g_tri
' end

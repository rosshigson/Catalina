' Catalina Code

DAT ' code segment
'
' LCC 4.2 for Parallax Propeller
' (Catalina v3.15 Code Generator by Ross Higson)
'

' Catalina Cnst

DAT ' const data segment

 alignl ' align long
C__getticks_3_L000004 ' <symbol:3>
 long $0
 long $0

' Catalina Export _getticks

' Catalina Code

DAT ' code segment

 alignl ' align long
C__getticks ' <symbol:_getticks>
 calld PA,#NEWF
 sub SP, #12
 calld PA,#PSHM
 long $f00000 ' save registers
 mov r23, r3 ' reg var <- reg arg
 mov r21, r2 ' reg var <- reg arg
 mov r0, ##-12
 adds r0, FP
 ' reg <- addrl
 mov r1, ##@C__getticks_3_L000004 ' reg <- addrg
 calld PA,#CPYB
 long 8 ' ASGNB
 mov r22, ##-12
 adds r22, FP
 ' reg <- addrl
 mov r20, ##16777215 ' reg <- con
 mov r2, r22 ' BANDI/U
 and r2, r20 ' BANDI/U (3)
 mov r3, ##-67 ' reg ARG con
 mov BC, #8 ' arg size, rpsize = 8, spsize = 8
 sub SP, #4 ' stack space for reg ARGs
 calld PA,#CALA
 long @C__sys_plugin
 add SP, #4 ' CALL addrg
 wrlong r0, PTRB[-16/4] ' ASGNI4 addrl4 reg
 rdlong r22, PTRB[-12/4] ' reg <- INDIRU4 addrl4
 wrlong r22, r23 ' ASGNU4 reg reg
 rdlong r22, PTRB[-8/4] ' reg <- INDIRU4 addrl4
 wrlong r22, r21 ' ASGNU4 reg reg
 rdlong r22, PTRB[-16/4] ' reg <- INDIRI4 addrl4
 mov r0, r22 ' CVI, CVU or LOAD
' C__getticks_2 ' (symbol refcount = 0)
 calld PA,#POPM ' restore registers
 add SP, #12 ' framesize
 calld PA,#RETF


' Catalina Import _sys_plugin
' end

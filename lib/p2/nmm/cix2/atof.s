' Catalina Code

DAT ' code segment
'
' LCC 4.2 for Parallax Propeller
' (Catalina v3.15 Code Generator by Ross Higson)
'

' Catalina Export atof

 alignl ' align long
C_atof ' <symbol:atof>
 calld PA,#NEWF
 sub SP, #8
 calld PA,#PSHM
 long $c00000 ' save registers
 mov r23, r2 ' reg var <- reg arg
 mov r22, ##@C_errno
 rdlong r22, r22 ' reg <- INDIRI4 addrg
 wrlong r22, PTRB[-12/4] ' ASGNI4 addrl4 reg
 mov r2, ##0 ' reg ARG con
 mov r3, r23 ' CVI, CVU or LOAD
 mov BC, #8 ' arg size, rpsize = 8, spsize = 8
 sub SP, #4 ' stack space for reg ARGs
 calld PA,#CALA
 long @C_strtod
 add SP, #4 ' CALL addrg
 wrlong r0, PTRB[-8/4] ' ASGNF4 addrl4 reg
 rdlong r22, PTRB[-12/4] ' reg <- INDIRI4 addrl4
 wrlong r22, ##@C_errno ' ASGNI4 addrg reg
 rdlong r0, PTRB[-8/4] ' reg <- INDIRF4 addrl4
' C_atof_3 ' (symbol refcount = 0)
 calld PA,#POPM ' restore registers
 add SP, #8 ' framesize
 calld PA,#RETF


' Catalina Import errno

' Catalina Import strtod
' end

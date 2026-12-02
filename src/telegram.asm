*****************************************************************
* The win telegram (Greg, Nov 2026): his wording laid out for the 32
* columns, TOP SECRET centered in red, the sender and PRESS ENTER in
* cyan (the game's light blue), the rest in the font's white. A colored
* character gets a pattern of its own (160 on: the stamps' patterns,
* free on this screen) with the font's pixels and the color.
*****************************************************************
WINTEL DECT R10
       MOV  R11,*R10
       LI   R9,WINTXT
       LI   R5,160*8           the next pattern of our own (its address)
WT1    MOV  *R9+,R7           where: row * 32 + column
       JLT  WTX
       MOV  *R9+,R4           the color (high byte; 0: the font's white)
WT2    CLR  R1
       MOVB *R9+,R1
       JEQ  WT6
       AI   R1,>2000           its pattern: character + 32
       MOV  R4,R4
       JEQ  WT4
       CI   R1,>4000           (a space stays a space)
       JEQ  WT4
       MOV  R1,R0              the font's pixels: pattern * 8
       SRL  R0,5
       SWPB R0
       MOVB R0,@VDPWA
       SWPB R0
       MOVB R0,@VDPWA
       LI   R2,STBUF
       LI   R3,8
WT3    MOVB @VDPRD0,*R2+
       DEC  R3
       JNE  WT3
       MOV  R5,R0              into our pattern
       BL   @VWADR
       LI   R2,STBUF
       LI   R3,8
WT3W   MOVB *R2+,@VDPWD
       DEC  R3
       JNE  WT3W
       MOV  R5,R0              and its colors
       AI   R0,>2000
       BL   @VWADR
       LI   R3,8
WT3C   MOVB R4,@VDPWD
       DEC  R3
       JNE  WT3C
       MOV  R5,R1              R1 high = the pattern's number
       SLA  R1,5
       AI   R5,8
WT4    MOV  R7,R0              the name
       AI   R0,>1800
       BL   @VWADR
       MOVB R1,@VDPWD
       INC  R7
       JMP  WT2
WT6    INC  R9
       ANDI R9,>FFFE
       JMP  WT1
WTX    BL   @FARCAL            TI: into the 2nd and 3rd thirds
       DATA PAT3A,>6006
       MOV  *R10+,R11
       RT
* WINTXT: row * 32 + column, color, the text; -1 at the end
WINTXT DATA 0*32+11,>8100
       TEXT 'TOP SECRET'
       BYTE 0
       EVEN
       DATA 1*32,>7100
       TEXT 'FROM ALLIED HEADQUARTERS:'
       BYTE 0
       EVEN
       DATA 3*32,0
       TEXT 'MISSION REPORTED SUCCESSFUL.'
       BYTE 0
       EVEN
       DATA 4*32,0
       TEXT '-STOP-'
       BYTE 0
       EVEN
       DATA 6*32,0
       TEXT 'HITLER AND MOST OF CABINET DEAD.'
       BYTE 0
       EVEN
       DATA 7*32,0
       TEXT '-STOP-'
       BYTE 0
       EVEN
       DATA 9*32,0
       TEXT 'AWAITING SAFE RETURN OF YOUR'
       BYTE 0
       EVEN
       DATA 10*32,0
       TEXT 'AGENT. -STOP-'
       BYTE 0
       EVEN
       DATA 12*32,0
       TEXT 'RECOMMENDATION FOR PROMOTION'
       BYTE 0
       EVEN
       DATA 13*32,0
       TEXT 'ENCLOSED. -STOP-'
       BYTE 0
       EVEN
       DATA 15*32,0
       TEXT 'THIS COULD BE THE TURNING POINT'
       BYTE 0
       EVEN
       DATA 16*32,0
       TEXT 'OF THE WAR. -STOP-'
       BYTE 0
       EVEN
       DATA 18*32,0
       TEXT 'CONGRATULATIONS ON YOUR CHOICE'
       BYTE 0
       EVEN
       DATA 19*32,0
       TEXT 'OF AGENT. -STOP-'
       BYTE 0
       EVEN
       DATA 21*32,0
       TEXT 'IT''S DOUBTFUL THAT ANY OTHER'
       BYTE 0
       EVEN
       DATA 22*32,0
       TEXT 'COULD HAVE SUCCEEDED. -STOP-'
       BYTE 0
       EVEN
       DATA 23*32,>7100
       TEXT 'PRESS ENTER TO SAVE AND CONTINUE'
       BYTE 0
       EVEN
       DATA -1

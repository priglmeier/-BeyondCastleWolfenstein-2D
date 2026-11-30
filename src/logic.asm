*****************************************************************
* Small game routines: marks, health, guard flags, the message
* queue, positions (bcw-rust: items.rs, guards.rs, core.rs,
* main_loop.rs). Registers as described in rooms.asm; a returned
* carry flag is in FCF (0 or 1), a Rust return value in R0.
*****************************************************************

SETCF  LI   R13,>0100
       MOVB R13,@FCF
       RT
CLRCF  CLR  R13
       MOVB R13,@FCF
       RT

*---------------------------------------------------------------
* ADDMRK (add_marks): add DL marks (max 100); DL = what doesn't
* fit; carry set if everything fitted
*---------------------------------------------------------------
ADDMRK CLR  R0
       MOVB @C_MARKS,R0
       CI   R0,101*256
       JHE  CLRCF
       AB   @DL,R0
       MOVB R0,@C_MARKS
       SB   @DL,@DL
       CI   R0,101*256
       JL   SETCF
       AI   R0,-100*256
       MOVB R0,@DL
       LI   R0,100*256
       MOVB R0,@C_MARKS
       JMP  CLRCF

*---------------------------------------------------------------
* GETSCR (get_screen_pos): BL = cell -> DI = screen offset of the
* row, DX = byte column (original CGA values, also in xpos/ypos)
*---------------------------------------------------------------
GETSCR DECT R10
       MOV  R11,*R10
       BL   @DECBCD
       CLR  R0
       MOVB @DL,R0
       SRL  R0,8
       SLA  R0,2
       AI   R0,5
       ANDI R0,>FF             dl = dl*4 + 5
       CLR  R7
       MOVB R4,R7
       SRL  R7,8
       SLA  R7,1
       AI   R7,2
       ANDI R7,>FF             dh = dh*2 + 2
       MOV  R7,R1
       SLA  R1,6
       MOV  R7,R8
       SWPB R8
       A    R8,R1              AX = dh*64 + dh*256
       MOV  R1,R6              DI
       MOV  R0,R4
       SLA  R4,1               DX = dl*2
       MOVB @DL,@C_XPOS
       MOVB R4,@C_XPOS+1
       MOVB @WS+3,@C_YPOS
       MOVB R1,@C_YPOS+1
       MOV  *R10+,R11
       RT

* HOLSTR (holster)
HOLSTR SB   @C_GUN_DIR,@C_GUN_DIR
       RT

*---------------------------------------------------------------
* LOC47 (loc_47): the move is blocked
*---------------------------------------------------------------
LOC47  DECT R10
       MOV  R11,*R10
       MOVB @C_V4E5,@BL
       MOVB @C_V4E5,@C_V14
       BL   @DECBCD
       MOVB @DL,@C_V10
       MOVB R4,@C_V10+1
       LI   R0,>0100
       MOVB R0,@C_V4ED
       MOV  *R10+,R11
       RT

* RAND5 (rand5bits): a random 1-31 in AL and R0
RAND5  DECT R10
       MOV  R11,*R10
R5LP   BL   @FARCAL
       DATA GETRND,>6000       (bank 0)
       ANDI R0,>1F
       JEQ  R5LP
       SWPB R0
       MOVB R0,@WS+3
       SWPB R0
       MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* SAVEV (save_variables): 240 bytes from numBombs to 900h:4
*---------------------------------------------------------------
SAVEV  LI   R7,C_NUM_BOMBS
       LI   R8,S9+4
       LI   R9,>F0
SVLP   MOVB *R7+,*R8+
       DEC  R9
       JNE  SVLP
       LI   R5,>F0
       CLR  R3
       RT

* SETHLT (set_health), CLRHLT (clear_health)
SETHLT MOVB @C_V4D4,@C_V4D3
       MOVB @C_V4FF,@WS+3
       MOVB @C_V4FF,@C_HEALTH
       RT
CLRHLT CLR  R0
       MOVB R0,@C_V4D4
       MOVB R0,@C_V4FF
       MOVB R0,@C_HEALTH+1
       JMP  SETHLT

*---------------------------------------------------------------
* guards in the room: object slots 80h-F0h of the work area
*---------------------------------------------------------------
* SUB104 (sub_104): every guard forgets it was alerted
SUB104 LI   R7,>80
S104LP MOVB @C_V597(R7),@WS+3
       CLR  R0
       MOVB @WS+3,R0
       CI   R0,>1000
       JEQ  S104G
       CI   R0,>5000
       JNE  S104N
S104G  MOVB @C_V59D(R7),R0
       ANDI R0,>7F00
       ORI  R0,>0100
       MOVB R0,@C_V59D(R7)
       SB   @C_V5A3(R7),@C_V5A3(R7)
S104N  AI   R7,>10
       CI   R7,>100
       JNE  S104LP
       RT

* SUB120 (sub_120): raise the alarm; every guard is alerted
SUB120 LI   R0,>0100
       MOVB R0,@C_V4F3
       MOVB R0,@C_V59D(R5)
       SB   @C_V503,@C_V503
       LI   R0,175*256
       MOVB R0,@C_V18D1
       LI   R7,>80
S120LP MOVB @C_V597(R7),@WS+3
       CLR  R0
       MOVB @WS+3,R0
       CI   R0,>1000
       JNE  S120N
       LI   R0,>0100
       MOVB R0,@C_V59D(R7)
S120N  AI   R7,>10
       CI   R7,>100
       JNE  S120LP
       RT

* SUB130 (sub_130)
SUB130 LI   R7,>80
S130LP MOVB @C_V597(R7),@WS+3
       CLR  R0
       MOVB @WS+3,R0
       CI   R0,>1000
       JEQ  S130G
       CI   R0,>5000
       JNE  S130N
S130G  LI   R0,>8000
       MOVB R0,@C_V59D(R7)
S130N  AI   R7,>10
       CI   R7,>100
       JNE  S130LP
       RT

*---------------------------------------------------------------
* SUB123 (sub_123): can the guard move in direction DI from cell
* BL? Carry set = no
*---------------------------------------------------------------
SUB123 DECT R10
       MOV  R11,*R10
       ANDI R2,>00FF           BH = 0
       MOVB @C_V697(R6),R13
       INV  R13
       MOVB @C_V597(R2),R0
       SZCB R13,R0             R0 = v597[bx] and v697[di]
       JNE  S123Y
       MOV  R6,R1              AX = DI
       BL   @SUB24
       CLR  R0
       MOVB @DL,R0
       CI   R0,8*256
       JHE  S123Y
       CLR  R0
       MOVB R4,R0
       CI   R0,9*256
       JHE  S123Y
       MOVB @C_V6A3(R6),R13
       INV  R13
       MOVB @C_V597(R2),R0
       SZCB R13,R0             R0 = v597[bx] and v6A3[di]
       MOVB R0,@WS+3
       JEQ  S123N
S123Y  BL   @SETCF
       JMP  S123X
S123N  BL   @CLRCF
S123X  MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* SUB126 (sub_126): AL = rough distance from guard SI to the
* player (DL, DH = column and row distances)
*---------------------------------------------------------------
SUB126 DECT R10
       MOV  R11,*R10
       MOVB @C_V598(R5),@BL
       BL   @DECBCD
       MOV  R4,R7              g = the guard's column/row
       MOVB @C_V4E5,@BL
       BL   @DECBCD
       MOV  R7,R1              AX = g
       MOVB @DL,R0
       SB   @WS+15,R0          dl - g (low byte of R7)
       JGT  S126A
       JEQ  S126A
       INV  R0                 negative: ones' complement
S126A  MOVB R0,@DL
       MOVB R4,R0
       SB   R7,R0              dh - g (high byte)
       JGT  S126B
       JEQ  S126B
       INV  R0
S126B  MOVB R0,R4
       MOVB @DL,R0
       AB   R4,R0
       MOVB R0,@WS+3           AL = dl + dh
       MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* SUB141 (sub_141): queue the sound / message event in AL
*---------------------------------------------------------------
SUB141 MOVB @C_V4787+1,R7      R7 = queue index (little-endian)
       MOVB @C_V4787,@WS+15
       MOVB @WS+3,@C_V4764(R7)
       INC  R7
       ANDI R7,>1F
       MOVB R7,@C_V4787+1
       MOVB @WS+15,@C_V4787
       RT

* SUB153 (sub_153): AL = voice-delay selector for object SI
SUB153 MOV  R5,R0
       ANDI R0,>0030
       SRL  R0,4
       AI   R0,3
       ORI  R0,>80
       MOV  R5,R1
       ANDI R1,>FF00
       SOC  R0,R1
       RT

* XLATD (xlat_dir): AL = the byte at v8A6 + AL
XLATD  CLR  R7
       MOVB @WS+3,R7
       SWPB R7
       MOVB @C_V8A6(R7),@WS+3
       RT

*****************************************************************
* Batch 2: inventory, closet searches, guard slots, door bits
*****************************************************************
* CHK09 (check_0thru9): carry clear if ctrlKey is 1Eh-27h
CHK09  MOVB @C_CTRL_KEY+1,R0
       MOVB @C_CTRL_KEY,@R0LB
       CI   R0,>1E
       JL   C09Y
       CI   R0,>28
       JHE  C09Y
       B    @CLRCF
C09Y   B    @SETCF

* LOC173 (loc_173)
LOC173 SB   @C_ALARM_BOX_ARMED,@C_ALARM_BOX_ARMED
       MOVB @C_V18D2,@WS+3
       MOVB @C_V18D2,@C_V59D(R5)
       RT

* LOC193 (loc_193)
LOC193 CLR  R0
       MOVB R0,@C_V4F0
       MOVB R0,@C_V4F1
       MOVB R0,@C_V4F1+1
       RT

* LOC264 (loc_264): AL = al, stored at v59B+1+SI
LOC264 MOVB @WS+3,@C_V59B+1(R5)
       RT

* LOC289 (loc_289)
LOC289 MOVB @C_NUM_BOMBS,R0
       JEQ  L289X
       AI   R0,->0100
       MOVB R0,@C_NUM_BOMBS
L289X  RT

* LOC432 (loc_432)
LOC432 LI   R0,>4000
       MOVB R0,@C_V503
       B    @SETCF

* LOC537 (loc_537)
LOC537 MOV  R1,R6
       MOVB @C_V597(R6),@WS+3
       B    @SETCF

* LOC545 (loc_545)
LOC545 MOVB @BL,@C_V598(R5)
       ANDI R2,>00FF
       MOVB @C_V3810,R0
       JEQ  L545N
       CB   @C_V3815,@C_V505(R2)
       JHE  L545N
       MOVB @C_V505(R2),@C_V3815
       MOVB @C_V598(R5),@C_V3816
       MOVB @C_V599(R5),@C_V3817
L545N  AB   @ONE,@C_V3811
       RT

* LOC548 (loc_548)
LOC548 MOVB @C_V380F,@WS+3
       MOVB @C_V380F,@C_V598(R5)
       MOVB @C_V380F,@C_V59B(R5)
       RT

* NOAID, NODAG, NOTOOL (no_aidkits, no_daggers, no_toolkits)
NOAID  MOVB @WS+3,@C_AID_KITS
       MOVB @WS+3,@C_V504
       RT
NODAG  MOVB @WS+3,@C_V4D9
       MOVB @WS+3,@C_NUM_DAGGERS
       RT
NOTOOL MOVB @WS+3,@C_TOOLKITS
       RT

* QUEUE (queue): AL = al, then SUB141
QUEUE  B    @SUB141

* SUB114 (sub_114): turn the guard round; swap the bytes at v59B
SUB114 DECT R10
       MOV  R11,*R10
       MOVB @C_V599(R5),@WS+3
       BL   @XLATD
       MOVB @WS+3,@C_V599(R5)
       MOVB @C_V59B(R5),R1     AH = old low byte
       MOVB @C_V59B+1(R5),@WS+3   AL = old high byte
       MOVB R1,@C_V59B+1(R5)
       MOVB @WS+3,@C_V59B(R5)
       MOV  *R10+,R11
       RT

* SUB118 (sub_118): AL = what is in the way; carry set = blocked
SUB118 DECT R10
       MOV  R11,*R10
       CLR  R0
       MOVB @WS+3,R0
       CI   R0,>4000
       JNE  S118A
       MOVB @C_V59D(R5),R0
       ANDI R0,>0100
       JNE  S118B
       BL   @SUB104
       JMP  S118B
S118A  CI   R0,>3000
       JEQ  S118B
       BL   @SETCF
       JMP  S118X
S118B  MOV  R5,R1
       MOVB @WS+11,@C_V59A(R6)   low byte of SI
       BL   @CLRCF
S118X  MOV  *R10+,R11
       RT

* SUB34 / SUB35 (sub_34, sub_35): clear / set the door bits
SUB34  ANDI R2,>00FF
       LI   R0,>2000
       SZCB R0,@C_V597(R2)
       LI   R0,>4000
       SZCB R0,@C_V58F(R2)
       RT
SUB35  ANDI R2,>00FF
       LI   R0,>2000
       SOCB R0,@C_V597(R2)
       LI   R0,>4000
       SOCB R0,@C_V58F(R2)
       RT

* SUB36 (sub_36): screen position of the exit door's cell
SUB36  DECT R10
       MOV  R11,*R10
       CLR  R2
       MOVB @C_V4D5,@BL
       BL   @GETSCR
       INCT R4
       MOV  *R10+,R11
       RT

* SUB55 (sub_55)
SUB55  MOVB @C_V5A4+1(R5),R0
       AI   R0,->0A00
       MOVB R0,@WS+3
       MOVB R0,@C_CURRENT_DIGIT
       RT

* SUB71 (sub_71)
SUB71  MOVB @C_V2AD2,@WS+3
       MOVB @C_V2AD2,@C_V599(R5)
       CLR  R0
       MOVB R0,@C_V18D5
       MOVB R0,@C_V18D4
       LI   R0,>0100
       MOVB R0,@C_V59A(R5)
       RT

* SUB72 (sub_72): count free inventory slots into numBombs
SUB72  LI   R0,>0300
       MOVB @C_NUM_DAGGERS,R7
       JEQ  S72A
       AI   R0,->0100
S72A   MOVB @C_TOOLKITS,R7
       JEQ  S72B
       AI   R0,->0100
S72B   MOVB @C_AID_KITS,R7
       JEQ  S72C
       AI   R0,->0100
S72C   MOVB @C_BOMB_SET,R7
       JGT  S72D
       JEQ  S72D
       AI   R0,->0100
S72D   MOVB R0,@C_NUM_BOMBS
       RT

* SUB73 (sub_73)
SUB73  MOVB @WS+3,@C_V4F0
       MOVB @WS+11,@C_V4F1     SI little-endian
       MOVB R5,@C_V4F1+1
       RT


*****************************************************************
* Batch 3: guards (bcw-rust guards.rs), keys (core.rs), alarm
*****************************************************************
* LOC531 (loc_531): guard SI calms down (and may say something)
LOC531 DECT R10
       MOV  R11,*R10
       MOVB @C_V59D(R5),R0
       ANDI R0,>0100
       JEQ  L531X
       BL   @SUB126
       CLR  R0
       MOVB @WS+3,R0
       CI   R0,5*256
       JHE  L531X
       BL   @SUB153
       BL   @SUB141
       LI   R0,>0300
       MOVB R0,@WS+3
       BL   @QUEUE
L531X  SB   @C_V5A3(R5),@C_V5A3(R5)
       SB   @C_V59D(R5),@C_V59D(R5)
       MOV  *R10+,R11
       RT

* SUB107 (sub_107): may a guard step into cell BX? Carry set = no
SUB107 DECT R10
       MOV  R11,*R10
       MOVB @BL,R0
       SB   @C_V4E5,R0
       MOVB R0,@WS+3           AL = BL - the player's cell
       JEQ  S107Y
       CI   R0,>0800
       JL   S107A
       CI   R0,>0900
       JL   S107Y
S107A  CI   R0,>F800
       JL   S107B
       CI   R0,>F900
       JL   S107Y
S107B  MOVB @C_V54F(R2),@WS+3
       MOVB @WS+3,R0
       JEQ  S107C
       CLR  R1
       MOVB R0,R1
       SWPB R1                 AX = AL
       MOV  R1,R6              DI
       MOVB @C_V597(R6),@WS+3
       BL   @SUB118
       MOVB @FCF,R0
       JNE  S107X
S107C  MOVB @C_V557(R2),@WS+3
       MOVB @WS+3,R0
       JNE  S107D
       BL   @CLRCF
       JMP  S107X
S107D  CLR  R1
       MOVB R0,R1
       SWPB R1
       MOV  R1,R6
       MOVB @C_V597(R6),@WS+3
       BL   @SUB118
       JMP  S107X
S107Y  BL   @SETCF
S107X  MOV  *R10+,R11
       RT

* SUB119 (sub_119): a guard who hears the bomb goes to look
SUB119 DECT R10
       MOV  R11,*R10
       MOVB @C_V3804,@BL
       MOVB @BL,R0
       JEQ  S119N
       MOVB @C_V59D(R5),R0
       ANDI R0,>0100
       JNE  S119N
       MOVB @BL,@C_V59B+1(R5)
       MOVB @C_V3805,@C_V599(R5)
       BL   @SUB104
       LI   R0,>0500
       MOVB R0,@WS+3
       BL   @QUEUE
       BL   @SETCF
       JMP  S119X
S119N  BL   @CLRCF
S119X  MOV  *R10+,R11
       RT

* LOC74 (loc_74): key code BX: a command (11h and up) or a direction
LOC74  CI   R2,>11
       JL   L74D
       MOVB @BL,@C_CTRL_KEY
       MOVB R2,@C_CTRL_KEY+1
       RT
L74D   MOVB @C_DIRECTIONS(R2),@CL
       MOVB @CL,R0
       JLT  L74G
       MOVB R0,@C_MOVE_DIR
       RT
L74G   ANDI R0,>7F00
       MOVB R0,@C_GUN_DIR
       RT

* SUB144 (sub_144): alarm length by distance between the bomb's
* room and this room
SUB144 CLR  R0
       MOVB @C_V4F5,R0
       SB   @C_ROOM_INDEX,R0
       JGT  S144A
       JEQ  S144A
       NEG  R0                 (ones' complement + 1 of the high byte)
S144A  CLR  R2
       CI   R0,25*256
       JL   S144B
       INC  R2
       CI   R0,49*256
       JL   S144B
       INC  R2
S144B  MOVB @C_V4798(R2),@WS+3
       MOVB @C_V4798(R2),@C_V18D1
       RT

*---------------------------------------------------------------
* SUB115 (sub_115): can guard SI see the player? Tries each
* direction in the list at v448B; carry clear = yes. v3804 = a
* body seen on the way.
*---------------------------------------------------------------
SUB115 DECT R10
       MOV  R11,*R10
       SB   @C_V3804,@C_V3804
       SETO R0
       MOVB R0,@C_V3855
       MOVB R0,@C_V3855+1
S115L  MOVB @C_V3855+1,R2      BX = v3855 + 1 (little-endian word)
       MOVB @C_V3855,@BL
       INC  R2
       MOVB R2,@C_V3855+1
       MOVB @BL,@C_V3855
       MOVB @C_V448B(R2),@WS+3
       MOVB @WS+3,@C_V3802
       MOVB @WS+3,R0
       JNE  S115A
       MOVB @C_V3804,R0        end of the list: carry = no body seen
       JEQ  S115Y
       BL   @CLRCF
       JMP  S115X
S115Y  BL   @SETCF
       JMP  S115X
S115A  CLR  R1
       MOVB R0,R1
       SWPB R1                 AX = the direction
       MOV  R1,R6              DI
       MOVB @C_V598(R5),R0
       CI   R6,1
       JNE  S115B
       AI   R0,>0800
S115B  MOVB R0,@BL
       BL   @SUB123
       MOVB @FCF,R0
       JNE  S115L
       MOV  R2,R7
       ANDI R2,>00FF
       MOVB @C_V54F(R2),@BL
       MOVB @C_V597(R2),@WS+3
       CLR  R0
       MOVB @WS+3,R0
       CI   R0,>4000
       JNE  S115C
       MOVB @C_V598(R2),@WS+3
       MOVB @WS+3,@C_V3804
S115C  MOV  R7,R2
       CLR  R0
       MOVB @C_V3802,R0
       CI   R0,>0200
       JNE  S115D
       MOVB @BL,R0
       AI   R0,->0800
       MOVB R0,@BL
S115D  CB   @BL,@C_V4E5
       JNE  S115L
       BL   @CLRCF
S115X  MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* SUB127 (sub_127): can guard SI take its next step? Carry set =
* no (AL = 0: blocked, FFh: the player is there)
*---------------------------------------------------------------
SUB127 DECT R10
       MOV  R11,*R10
       CLR  R2
       MOVB @C_V598(R5),@BL    BX = the guard's cell
       CLR  R1
       MOVB @C_V599(R5),@WS+3  AX = its direction
       MOV  R1,R6              DI
       MOV  R1,R1
       JEQ  S127F
       MOVB @C_V766(R6),R13
       INV  R13
       MOVB @C_V597(R2),R0
       SZCB R13,R0
       JNE  S127F
       MOVB @C_V75A(R6),R13
       INV  R13
       MOVB @C_V59F(R2),R0
       SZCB R13,R0
       JNE  S127F
       BL   @SUB24
       CLR  R0
       MOVB @DL,R0
       CI   R0,>0800
       JHE  S127F
       CLR  R0
       MOVB R4,R0
       CI   R0,>0800
       JHE  S127F
       CLR  R1
       MOVB @C_V599(R5),@WS+3
       MOV  R1,R6
       ANDI R2,>00FF
       MOVB @C_V742(R6),R13
       INV  R13
       MOVB @C_V597(R2),R0
       SZCB R13,R0
       JNE  S127F
       MOVB @C_V74E(R6),R13
       INV  R13
       MOVB @C_V59F(R2),R0
       SZCB R13,R0
       JNE  S127F
       MOVB @BL,R0
       SB   @C_V4E5,R0
       JEQ  S127P
       CI   R0,>0800
       JL   S127A
       CI   R0,>0900
       JL   S127P
S127A  CI   R0,>F800
       JL   S127B
       CI   R0,>F900
       JL   S127P
S127B  ANDI R1,>00FF           AH = 0
       MOVB @C_V54F(R2),@WS+3
       MOVB @WS+3,R0
       JEQ  S127C
       C    R1,R5
       JNE  S127J
S127C  MOVB @C_V557(R2),@WS+3
       MOVB @WS+3,R0
       JEQ  S127N
       C    R1,R5
       JEQ  S127N
S127J  BL   @LOC537
       JMP  S127X
S127N  BL   @CLRCF
       JMP  S127X
S127P  LI   R0,>FF00
       MOVB R0,@WS+3
       BL   @SETCF
       JMP  S127X
S127F  SB   @WS+3,@WS+3
       BL   @SETCF
S127X  MOV  *R10+,R11
       RT

*****************************************************************
* Batch 4: line of sight, giving up a chase, keys
*****************************************************************
* SETZS: FZF/FSF from the byte in R0 (high byte)
SETZS  CLR  R13
       MOVB R0,R0
       JNE  SZS1
       LI   R13,>0100
SZS1   MOVB R13,@FZF
       CLR  R13
       MOVB R0,R0
       JGT  SZS2
       JEQ  SZS2
       LI   R13,>0100
SZS2   MOVB R13,@FSF
       RT

*---------------------------------------------------------------
* LOC501 (loc_501): look from cell BL in direction AL, cell by
* cell. AL = 0 (zero flag): blocked; AL = 40h: the player; else
* the object number in the way (v3804/v3806: a body or closet)
*---------------------------------------------------------------
LOC501 DECT R10
       MOV  R11,*R10
       MOVB @WS+3,@C_V3801
       MOVB @BL,@C_V3800
L501L  CLR  R1
       MOVB @C_V3801,@WS+3     AX = the direction
       MOVB @C_V3800,@BL
       MOV  R1,R6              DI
       BL   @SUB123
       MOVB @FCF,R0
       JEQ  L503
       CLR  R0                 blocked
       MOVB R0,@WS+3
       BL   @SETZS
       JMP  L501X
L503   MOVB @BL,@C_V3800
       MOVB @BL,R0
       SB   @C_V4E5,R0
       MOVB R0,@BL
       JEQ  L503P
       CLR  R7
       MOVB R0,R7
       CI   R7,>0800
       JNE  L505
L503P  MOVB R0,@C_V3803        the player
       MOVB @C_V3800,@BL
       CLR  R1
       MOVB @C_V3801,@WS+3
       MOV  R1,R6
       LI   R0,>4000
       MOVB R0,@WS+3
       BL   @SETZS
       JMP  L501X
L505   CLR  R2
       MOVB @C_V3800,@BL
       MOVB @C_V54F(R2),@WS+3
       MOVB @WS+3,R0
       JEQ  L501L
       MOVB R0,@BL
       MOVB @C_V3800,@CL
       MOVB @C_V3801,R3        CH
       MOVB @C_V597(R2),@WS+3
       CLR  R0
       MOVB @WS+3,R0
       CI   R0,>3000
       JNE  L506
       MOVB @CL,@C_V3806
       MOVB R3,@C_V3807
       JMP  L501L
L506   CI   R0,>4000
       JNE  L508
       MOVB @CL,@C_V3804
       MOVB R3,@C_V3805
       JMP  L501L
L508   CLR  R2
       MOVB @C_V3800,@BL
       CLR  R1
       MOVB @C_V54F(R2),@WS+3
       MOVB @WS+3,R0
       BL   @SETZS
L501X  MOV  *R10+,R11
       RT

* V450B (v450b): guard SI gives up the chase
V450B  SB   @C_V59D(R5),@C_V59D(R5)
       CLR  R0
       MOVB @C_V59B(R5),R0
       CI   R0,>0500
       JHE  V450C
       CI   R0,>0300
       JHE  V450X
       SB   @C_V59B(R5),@C_V59B(R5)
V450C  B    @LOC531
V450X  RT

* CHKKEY (check_key): key AL among the allowed keys -> LOC74
CHKKEY LI   R2,>27
CKLP   CB   @WS+3,@C_ALLOWED_KEYS(R2)
       JEQ  CKHIT
       DEC  R2
       JOC  CKLP               until BX passes 0
       SETO R2
       RT
CKHIT  B    @LOC74

*---------------------------------------------------------------
* SUB108 (sub_108): where an arriving SS man comes in; BL = the
* cell, v3837 = his direction
*---------------------------------------------------------------
SUB108 DECT R10
       MOV  R11,*R10
       MOVB @C_V384F,R0
       JEQ  S108R
       MOVB @C_V3852+1,R6      DI = v3852 (little-endian)
       MOVB @C_V3852,@WS+13
       SB   @C_V3837,@C_V3837
       CLR  R2
       MOVB @C_V598(R6),R0
       AI   R0,->0100
       MOVB R0,@BL
       JMP  S108X
S108R  BL   @FARCAL
       DATA GETRND,>6000       (bank 0)
       ANDI R0,7
       CI   R0,4
       JL   S108A
       SRL  R0,1
S108A  SWPB R0
       MOVB R0,@WS+3
       SWPB R0
       MOV  R0,R2              BX = AL
       MOVB @C_V382F(R2),@C_V3838
       MOVB @C_V3827(R2),@C_V383A
       MOVB @C_V382B(R2),@C_V3839
       MOVB @C_V3833(R2),@WS+3
       MOVB @WS+3,@C_V3837
S108L  CLR  R2
       MOVB @C_V383A,@BL
       MOVB @C_V3838,R13
       INV  R13
       MOVB @C_V597(R2),R0
       SZCB R13,R0
       MOVB R0,@WS+3
       JEQ  S108X
       MOVB @C_V3839,@WS+3
       BL   @SUB24
       CLR  R0
       MOVB @DL,R0
       CI   R0,>0800
       JHE  S108E
       CLR  R0
       MOVB R4,R0
       CI   R0,>0800
       JHE  S108E
       MOVB @BL,@C_V383A
       JMP  S108L
S108E  MOVB @C_V2ED2,@WS+3     loc_444
       MOVB @C_V2ED2,@C_V3837
       MOVB @C_V4D5,@BL
       MOVB @BL,R0
       JLT  S108U
       CB   @BL,@C_V502
       JEQ  S108H
       INC  R2
       CB   @BL,@C_V502
       JNE  S108U
S108H  MOVB @C_V4D2,R0
       JLT  S108X
S108U  MOVB @C_V502,@BL
S108X  MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* SUB129 (sub_129): path finding for guard SI. AL = 0: wander,
* FFh: hunt the player. Tries each direction in turn (lists at
* v448B and v4494), keeping the best route in v3811-v381A.
*---------------------------------------------------------------
C_V4494 EQU C_V448B+9          original 4B0A: the next direction

SUB129 DECT R10
       MOV  R11,*R10
       MOVB @WS+3,@C_V3810
       CLR  R0
       MOVB R0,@C_V3811
       MOVB R0,@C_V3812
       MOVB R0,@C_V3815
       MOVB R0,@C_V3814
       MOVB R0,@C_V3817
       MOVB R0,@C_V3819
       MOVB R0,@C_V381A
       MOVB @C_V598(R5),R0
       MOVB R0,@C_V380F
       MOVB R0,@C_V3813
       MOVB R0,@C_V3816
       MOVB R0,@C_V3818
       BL   @FARCAL
       DATA GETRND,>6000       (bank 0)
       ANDI R0,7
       MOV  R0,R1              AX = r
       MOV  R0,R2              BX
       MOVB @C_V448B(R2),R8    R8 high = al
       MOVB R8,@C_V380E
S129A  MOVB R8,@WS+3           loc_543
       MOVB R8,@C_V380D
       MOVB R8,@C_V599(R5)
       MOVB @C_V380F,@C_V598(R5)
S129B  BL   @SUB127            loc_544
       MOVB @FCF,R0
       JNE  S129C
S129N  BL   @LOC545
       JMP  S129B
S129C  CLR  R0                 loc_547
       MOVB @WS+3,R0
       CI   R0,>FF00
       JNE  S129D
       MOVB @C_V59D(R5),R0
       JLT  S129G
       MOVB @BL,@C_V59B+1(R5)
       BL   @LOC548
       JMP  S129X
S129D  CI   R0,>4000
       JNE  S129E
       MOVB @C_V59D(R5),R0
       ANDI R0,>0100
       JNE  S129N
       MOVB @BL,@C_V59B+1(R5)
       BL   @SUB104
       LI   R0,>0500
       MOVB R0,@WS+3
       BL   @QUEUE
       BL   @LOC548
       JMP  S129X
S129E  CI   R0,>3000
       JEQ  S129N
S129G  CB   @C_V3812,@C_V3811  loc_551
       JHE  S129H
       MOVB @C_V3811,@C_V3812
       SB   @C_V3811,@C_V3811
       MOVB @C_V598(R5),R0
       MOVB R0,@C_V3813
       MOVB @C_V599(R5),@CL
       MOVB @CL,@C_V3814
       MOVB @C_V381A,R7
       JNE  S129H
       MOVB R0,@C_V3818
       MOVB @CL,@C_V3819
       AB   @ONE,@C_V381A
S129H  CLR  R2                 loc_542
       MOVB @C_V380D,@BL
       MOVB @C_V4494(R2),R8
       MOVB R8,@WS+3
       CB   R8,@C_V380E
       JNE  S129A
       MOVB @C_V3810,R0        loc_553
       JEQ  S129K
       MOVB @C_V3817,R0
       JEQ  S129J
       MOVB R0,@C_V599(R5)
       MOVB @C_V3816,@C_V59B+1(R5)
       JMP  S129L
S129J  MOVB @C_V3818,@C_V59B+1(R5)
       MOVB @C_V3819,@C_V599(R5)
S129L  BL   @LOC548
       JMP  S129X
S129K  MOVB @C_V3813,@C_V59B+1(R5)   loc_556
       MOVB @C_V380F,R9        R9 high = start
       MOVB R9,@C_V598(R5)
       MOVB @C_V3814,R8        R8 high = dir
       MOVB R8,@WS+3
       BL   @XLATD
       MOVB @WS+3,@C_V599(R5)
S129M  BL   @SUB127
       MOVB @FCF,R0
       JNE  S129P
       MOVB @BL,@C_V598(R5)
       JMP  S129M
S129P  MOVB @C_V598(R5),@C_V59B(R5)
       MOVB R8,@C_V599(R5)
       MOVB R9,@WS+3
       MOVB R9,@C_V598(R5)
S129X  MOV  *R10+,R11
       RT

* COLDET (col_detect): line of sight from the row below unless AL = 2
COLDET CLR  R0
       MOVB @WS+3,R0
       CI   R0,>0200
       JEQ  CDGO
       MOVB @BL,R0
       AI   R0,>0800
       MOVB R0,@BL
CDGO   B    @LOC501

* SUB122 (sub_122): line of sight from the row below if AL = 1
SUB122 CLR  R0
       MOVB @WS+3,R0
       CI   R0,>0100
       JNE  CDGO
       MOVB @BL,R0
       AI   R0,>0800
       MOVB R0,@BL
       B    @LOC501

* LOC513 (loc_513): a guard starts hunting the player
LOC513 DECT R10
       MOV  R11,*R10
       BL   @SUB104
       SB   @C_V4C6,@C_V4C6
       LI   R0,>0500
       MOVB R0,@WS+3
       BL   @QUEUE
       LI   R0,>FF00
       MOVB R0,@WS+3
       BL   @SUB129
       AB   @ONE,@C_V5A1(R5)
       MOV  *R10+,R11
       RT

* LOC518 (loc_518): a guard notices the player
LOC518 DECT R10
       MOV  R11,*R10
       MOVB @C_V380C,R0
       JEQ  L518A
       BL   @LOC513
       JMP  L518X
L518A  AB   @ONE,@C_V380C
       CLR  R2
       MOVB @C_SKILL_LEVEL,@BL
       MOVB @C_V3861(R2),@C_V5A2(R5)
       BL   @FARCAL
       DATA GETRND,>6000       (bank 0)
       SWPB R0
       CB   R0,@C_V3867(R2)
       JL   L518B
       MOVB @C_V5A6(R5),@WS+3
       MOVB @WS+3,@C_V59A(R5)
L518B  LI   R0,>0400
       MOVB R0,@WS+3
       BL   @QUEUE
       AB   @ONE,@C_V5A1(R5)
L518X  MOV  *R10+,R11
       RT

* SUB113 (sub_113): can guard SI see the player? Zero flag = yes
SUB113 DECT R10
       MOV  R11,*R10
       MOVB @C_V598(R5),@BL
       BL   @SUB122
       CLR  R13
       CLR  R0
       MOVB @WS+3,R0
       CI   R0,>4000
       JNE  S113A
       LI   R13,>0100
S113A  MOVB R13,@FZF
       MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* SUB111 (sub_111): can guard SI see the player, looking ahead,
* then to one side (at random), then back? Zero flag = yes.
* BX gets the original offset of the side table (4B0Ah or 4B16h).
*---------------------------------------------------------------
SUB111 DECT R10
       MOV  R11,*R10
       SB   @C_V3804,@C_V3804
       MOVB @C_V599(R5),@WS+3
       BL   @SUB113
       MOVB @FZF,R0
       JNE  S111X
       LI   R7,>4B0A           v4494
       BL   @FARCAL
       DATA GETRND,>6000       (bank 0)
       MOVB @FSF,R0
       JEQ  S111A
       LI   R7,>4B16           v44A0
S111A  MOV  R7,R2
       CLR  R8
       MOVB @C_V599(R5),R8
       SWPB R8
       A    R7,R8
       AI   R8,->4B01          offset into the copy at C_V448B
       MOVB @C_V448B(R8),@WS+3
       BL   @SUB113
       MOVB @FZF,R0
       JNE  S111X
       MOVB @C_V59D(R5),R0
       ANDI R0,>0100
       JNE  S111B
       LI   R0,>0100
       MOVB R0,@WS+3
       CLR  R0
       MOVB R0,@FZF
       MOVB R0,@FSF
       JMP  S111X
S111B  MOVB @C_V599(R5),@WS+3
       BL   @XLATD
       BL   @SUB113
S111X  MOV  *R10+,R11
       RT

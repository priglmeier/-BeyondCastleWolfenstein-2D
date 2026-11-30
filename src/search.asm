*****************************************************************
* Searching bodies and closets, getting and dropping, the alarm
* box, picking locks, dragging bodies
* (bcw-rust: items.rs search_results, search_or_body_move and
* what they call)
*****************************************************************

HS04   BYTE >04
HS0A   BYTE >0A
HS0B   BYTE >0B
HS0E   BYTE >0E
HS20   BYTE >20
HS40   BYTE >40
HSF8   BYTE >F8
       EVEN
SRSI   EQU  >A23C              search_results keeps its SI here

* CF in FCF
SETCF5 LI   R7,>0100
       MOVB R7,@FCF
       RT
CLRCF5 CLR  R7
       MOVB R7,@FCF
       RT
* R7 = ctrlKey (a word)
CTRLK  MOVB @C_CTRL_KEY+1,R7
       MOVB @C_CTRL_KEY,@WS+15
       RT
* incb numItemsFound
INCNUM MOVB @C_NUM_ITEMS_FOUND,R0
       AI   R0,>100
       MOVB R0,@C_NUM_ITEMS_FOUND
       RT

*---------------------------------------------------------------
* SRCHRS (search_results): searching finished
*---------------------------------------------------------------
SRCHRS DECT R10
       MOV  R11,*R10
       MOV  R5,@SRSI
       MOVB @C_V598(R5),@BL
       MOVB @C_V597(R5),@WS+7
       CB   @WS+7,@HS40
       JEQ  SR1
       CB   @WS+7,@HS20        loc_169: a closet
       JNE  SRXT
       MOVB @C_ALARM_BOX_ARMED,R0
       JEQ  SR0
       BL   @FARCAL
       DATA ALARMB,>6002
       JMP  SRXT
SR0    MOVB @C_V59B+1(R5),R0
       JNE  SR0B
       BL   @FARCAL
       DATA LOC170,>6006
       JMP  SRXT
SR0B   BL   @LOC265
SRXT   B    @SRX
SR1    LI   R2,2               a body
       BL   @FARCAL
       DATA LOCPRT,>6004
       MOV  @SRSI,R5
       CLR  R0
       MOVB R0,@C_NUM_ITEMS_FOUND
       MOVB @C_V59E(R5),R0     bullets
       MOVB R0,@WS+3
       JEQ  L164
       CB   R0,@C_BULLETS
       JLE  L164
       MOVB @C_BULLETS,R7
       MOVB R0,@C_BULLETS
       MOVB R7,@C_V59E(R5)
       MOVB R7,@WS+3
       BL   @INCNUM
       CLR  R4
       MOVB @C_BULLETS,@WS+9
       LI   R2,>1B
       BL   @FARCAL
       DATA PRTMSG,>6004
       MOV  @SRSI,R5
L164   MOVB @C_V5A0(R5),R0     passes
       ANDI R0,>1F00
       MOVB R0,@WS+3
       JEQ  L165
       SOCB @C_PASSES,R0
       CB   R0,@C_PASSES
       JEQ  L165
       CLR  R7
       MOVB @C_PASSES,R7
       XOR  R0,R7              R7 high = ah (the new ones)
       MOVB R0,@C_PASSES
       CLR  R8
       MOVB @C_V5A0(R5),R8
       XOR  R7,R8
       MOVB R8,@C_V5A0(R5)
       MOVB R0,@WS+3
       MOVB R7,R1
       DECT R10
       MOV  R1,*R10
       BL   @FARCAL
       DATA MULTIF,>6002
       MOV  *R10+,R1
       BL   @CNTBIT
       LI   R2,>1C
       BL   @FARCAL
       DATA PRTMSG,>6004
       BL   @INCNUM
       MOV  @SRSI,R5
L165   MOVB @C_V59F(R5),@WS+9  money
       MOVB @WS+9,R0
       JEQ  L165X
       ANDI R4,>00FF
       DECT R10
       MOV  R4,*R10
       BL   @FARCAL
       DATA MULTIF,>6002
       MOV  *R10+,R4
       LI   R2,>1E
       BL   @FARCAL
       DATA PRTMSG,>6004
       BL   @INCNUM
       BL   @FARCAL
       DATA ADDMRK,>6002
       MOV  @SRSI,R5
       MOVB @WS+9,@C_V59F(R5)
L165X  MOVB @C_NUM_ITEMS_FOUND,R0
       JNE  L166
       LI   R2,>1F
       BL   @FARCAL
       DATA PRTMSG,>6004
L166   BL   @FARCAL
       DATA PRTPAS,>6002
       BL   @FARCAL
       DATA LOC193,>6002
SRX    MOV  *R10+,R11
       RT

* CNTBIT (count_bits): DX = the number of set bits in AH (5 bits)
CNTBIT CLR  R4
       LI   R7,5
       MOVB R1,R0
       ANDI R0,>FF00
CB1    MOV  R0,R8
       ANDI R8,>0100
       JEQ  CB2
       INC  R4
CB2    SRL  R0,1
       ANDI R0,>FF00
       DEC  R7
       JNE  CB1
       MOVB R0,R1
       CLR  R3
       RT

*---------------------------------------------------------------
* LOC265: the timed getting / dropping finished
*---------------------------------------------------------------
LOC265 DECT R10
       MOV  R11,*R10
       MOVB @C_V59B(R5),R0
       JEQ  L265A
       CLR  R0
       MOVB R0,@WS+3
       BL   @FARCAL
       DATA LOC264,>6002
       JMP  L265X
L265A  CB   @C_V599(R5),@HS0A
       JNE  L268
       MOVB @C_ALARM_BOX_ARMED,R0
       JEQ  L265X
       BL   @FARCAL
       DATA ALARMB,>6002
       CLR  R0
       MOVB R0,@C_V18D4
       JMP  L270
L268   CLR  R1
       MOVB @C_V599(R5),@WS+3
       SLA  R1,1
       MOVB @C_V18D4,R0
       JEQ  L268A
       DECT R10
       MOV  R1,*R10
       BL   @CLRINV
       LI   R2,>4E
       BL   @FARCAL
       DATA LOCPRT,>6004
       MOV  *R10+,R1
L268A  MOV  R1,R6
       MOV  R1,R7
       MOVB @C_V2CFC+1(R7),R0
       MOVB @C_V2CFC(R7),@WS+1
       BL   @FARCAL
       DATA CALLCD,>6006
       MOVB @C_V59A(R5),R0
       JNE  L270
       MOVB R0,@C_V599(R5)
L270   CLR  R0
       MOVB R0,@C_V4F1
       MOVB R0,@C_V4F1+1
       MOVB R0,@C_V4F0
       MOVB R0,@C_V59B+1(R5)
L265X  MOV  *R10+,R11
       RT

* CLRINV (clear_inventory): drop the item picked in get_or_drop
CLRINV DECT R10
       MOV  R11,*R10
       MOVB @C_V2AD0+1,R6
       MOVB @C_V2AD0,@WS+13
       SB   @WS+3,@WS+3
       MOV  R6,R7
       MOVB @C_V2C84+1(R7),R0
       MOVB @C_V2C84(R7),@WS+1
       BL   @FARCAL
       DATA CALLCD,>6006
       MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* SBMOVE (search_or_body_move): search, open, or drag
*---------------------------------------------------------------
SBMOVE DECT R10
       MOV  R11,*R10
       MOVB @C_V598(R5),@BL
       MOVB @C_V597(R5),@WS+7
       CB   @WS+7,@HS40
       JNE  L199
       BL   @CTRLK             a body
       CI   R7,>18
       JNE  SBMXT
       MOVB @C_V4E5,R0
       SB   @BL,R0
       MOVB R0,@WS+3
       JEQ  SBPS
       CB   R0,@HSF8
       JNE  SBDRAG
SBPS   BL   @FARCAL            standing on it: search it
       DATA PRTSRC,>6002
SBMXT   B    @SBMX
SBDRAG MOV  R2,R7              drag the body one cell
       CLR  R0
       MOVB R0,@C_V54F(R7)
       BL   @FARCAL
       DATA SUB30,>6002
       DECT R10
       MOV  R5,*R10
       LI   R5,>1C
       BL   @FARCAL
       DATA PUTGFX,>6002
       MOV  *R10+,R5
       MOVB @C_GUN_DIR,@WS+3
       BL   @FARCAL
       DATA XLATD,>6002
       MOVB @C_V598(R5),@BL
       BL   @FARCAL
       DATA SUB24,>6002
       MOVB @BL,@C_V598(R5)
       BL   @FARCAL
       DATA SUB29,>6002
       SETO R0
       MOVB R0,@C_V59A(R5)
       BL   @FARCAL
       DATA LOC196,>6006
       JMP  SBMX
L199   CB   @WS+7,@HS20        loc_199: a closet
       JNE  SBMXT
       MOVB @C_V5A4+1(R5),R0
       JNE  L199A
       MOVB @C_V599(R5),R0
       JNE  L199B
       LI   R0,>0100
L199B  MOVB R0,@WS+3
       MOVB R0,@C_V5A4+1(R5)
L199A  MOVB @C_ALARM_BOX_ARMED,R0
       JNE  SBMXT
       INC  R2
       CB   @BL,@C_V4E5
       JNE  SBMXT
       CB   @C_GUN_DIR,@HS04
       JNE  SBMXT
       MOVB @C_V18D5,R0        loc_203: below it, facing up
       JNE  SB253
       BL   @CTRLK
       CI   R7,>1C
       JEQ  SB253
       MOVB @C_V59B(R5),R0     loc_205
       JNE  L206
       CB   @C_V599(R5),@HS0A
       JNE  SBMXT
SB253  BL   @LOC253
       JMP  SBMX
L206   MOVB @C_DIGIT_COUNTER,R0    loc_206: a locked closet
       JNE  L207
       BL   @FARCAL
       DATA CHK09,>6002
       MOVB @FCF,R0
       JEQ  L207
       MOVB @C_DOOR_OPEN_ATTEMPTS,R0
       JNE  L207
       BL   @CTRLK
       CI   R7,>1A
       JEQ  L207
       CI   R7,>18
       JNE  SBMX
       CB   @C_V5A4+1(R5),@HS0A
       JL   L208
       MOVB @C_V5A3(R5),R0
       MOVB R0,@WS+3
       JEQ  L207
       JLT  L208
       CLR  R2                 "It's jammed !"
       BL   @FARCAL
       DATA LOCPRT,>6004
       JMP  SBMX
L207   BL   @UNLOCK
       MOVB @FCF,R0
       JNE  SBMX
       CLR  R0
       MOVB @C_DIGIT_COUNTER,R0
       CI   R0,>0300
       JL   SBMX
       CLR  R0
       MOVB R0,@C_DIGIT_COUNTER
L208   LI   R0,>0100           loc_208: open it
       MOVB R0,@WS+3
       BL   @FARCAL
       DATA SUB73,>6002
       CLR  R0
       MOVB R0,@C_V59B+1(R5)
       MOVB R0,@C_DOOR_OPEN_ATTEMPTS
       BL   @FARCAL
       DATA LOC124,>6002
SBMX    MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* UNLOCK (unlock_door): CF set = not (yet) open
*---------------------------------------------------------------
UNLOCK DECT R10
       MOV  R11,*R10
       CB   @C_V5A4+1(R5),@HS0A
       JHE  UN1
       BL   @SETCF5
       JMP  UNX
UN1    LI   R2,1               "Locked !"
       BL   @FARCAL
       DATA LOCPRT,>6004
       MOVB @C_DOOR_OPEN_ATTEMPTS,R0
       JNE  UN2
       BL   @CTRLK
       CI   R7,>1A
       JNE  UN3
UN2    BL   @FORCED
UN3    BL   @FARCAL            pickLock
       DATA CHK09,>6002
       MOVB @FCF,R0
       JNE  L214
       BL   @FARCAL
       DATA SUB55,>6002
       CLR  R2
       MOVB @C_DIGIT_COUNTER,R0
       AB   @C_CURRENT_DIGIT,R0
       MOVB R0,@BL
       MOVB @C_V4C7(R2),R0
       ANDI R0,>0F00
       CI   R0,>0A00
       JL   UN4
       ANDI R0,>0700
UN4    AI   R0,>1E00
       MOVB R0,@WS+3
       CB   R0,@C_CTRL_KEY
       JNE  L214
       MOVB @C_DIGIT_COUNTER,R0    the right digit
       AI   R0,>100
       MOVB R0,@C_DIGIT_COUNTER
       BL   @TICKW5
       BL   @FARCAL
       DATA PLYCLK,>6004
       BL   @CLRCF5
       JMP  UNX
L214   CLR  R0
       MOVB R0,@C_DIGIT_COUNTER
       MOVB R0,@C_DOOR_OPEN_ATTEMPTS
       BL   @SETCF5
UNX    MOV  *R10+,R11
       RT
* one PC timer tick (see TICKW)
TICKW5 DECT R10
       MOV  R0,*R10
       DECT R10
       MOV  R11,*R10
       BL   @TTICK
       MOV  *R10+,R11
       MOV  *R10+,R0
       RT

* FORCED (force_open_door): the tool kit
FORCED DECT R10
       MOV  R11,*R10
       MOVB @C_TOOLKITS,R0
       JEQ  FOX
       MOVB @C_DOOR_OPEN_ATTEMPTS,R0
       JNE  FOX
       AI   R0,>100
       MOVB R0,@C_DOOR_OPEN_ATTEMPTS
FO1    BL   @FARCAL
       DATA GETRND,>6000
       MOVB @FZF,R0
       JNE  FO1
       MOVB @FSF,R0
       JEQ  FO2
       LI   R2,4               "Still locked !"
       BL   @FARCAL
       DATA LOCPRT,>6004
       CLR  R0
       MOVB R0,@C_DIGIT_COUNTER
       JMP  FOX
FO2    LI   R0,>0A00
       MOVB R0,@WS+3
       BL   @FARCAL
       DATA SUB73,>6002
       LI   R2,3               "Opening door..."
       BL   @FARCAL
       DATA LOCPRT,>6004
FOX    BL   @CLRCF5
       MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* LOC253: using an open closet
*---------------------------------------------------------------
LOC253 DECT R10
       MOV  R11,*R10
       LI   R2,2
       BL   @FARCAL
       DATA LOCPRT,>6004
       CB   @C_V599(R5),@HS0E
       JEQ  L253X
       CB   @C_V599(R5),@HS0A
       JNE  L253A
       MOVB @C_ALARM_BOX_ARMED,R0  the alarm box
       JNE  L253X
       BL   @LOC174
       JMP  L253X
L253A  BL   @FARCAL
       DATA SUB72,>6002
       MOVB @C_V18D5,R0
       JNE  L258
       MOVB @C_V59B(R5),R0
       JNE  L253X
       MOVB @C_V599(R5),R0
       JEQ  L257
       MOVB @C_NUM_BOMBS,R0
       JEQ  L258
       BL   @LOC260
       JMP  L253X
L257   CLR  R0
       MOVB @C_NUM_BOMBS,R0
       CI   R0,>0300
       JL   L258
       LI   R2,>0A             "It's empty"
       BL   @FARCAL
       DATA LOCPRT,>6004
       JMP  L253X
L258   BL   @GETDRP
       MOVB @C_V18D5,R0
       JEQ  L258A
       MOVB @C_V18D4,R0
       JEQ  L253X
L258A  BL   @LOC260
L253X  MOV  *R10+,R11
       RT

* LOC260: start the timed getting / dropping
LOC260 DECT R10
       MOV  R11,*R10
       MOVB @C_V599(R5),R0
       JNE  L260A
       LI   R2,>2D             "Dropping..."
       BL   @FARCAL
       DATA LOCPRT,>6004
       JMP  L262
L260A  CB   R0,@HS0A
       JNE  L260B
       SETO R0
       MOVB R0,@WS+3
       BL   @FARCAL
       DATA LOC264,>6002
       JMP  L260X
L260B  LI   R2,>2E             "Getting - "
       BL   @FARCAL
       DATA LOCPRT,>6004
       BL   @FARCAL
       DATA PRTCLC,>6002
       LI   R2,>2F
       BL   @FARCAL
       DATA PRTMSG,>6004
L262   CLR  R1
       MOVB @C_V599(R5),@WS+3
       MOV  R1,R6
       MOV  R1,R7
       MOVB @C_V2CEC(R7),@WS+3
       BL   @FARCAL
       DATA SUB73,>6002
       SETO R0
       MOVB R0,@WS+3
       BL   @FARCAL
       DATA LOC264,>6002
L260X  MOV  *R10+,R11
       RT

* GETDRP (get_or_drop): a full hand: which item to swap
GETDRP DECT R10
       MOV  R11,*R10
       LI   R2,2
       BL   @FARCAL
       DATA LOCPRT,>6004
       MOVB @C_V599(R5),R0
       MOVB R0,@WS+3
       JNE  GD1
       LI   R2,>31             "Drop"
       BL   @FARCAL
       DATA PRTMSG,>6004
       JMP  L274
GD1    CB   R0,@HS0B
       JL   GD0
       CB   R0,@HS0E
       JEQ  GD0
       LI   R2,>46
       BL   @FARCAL
       DATA LOCPRT,>6004
       LI   R2,>30             "Load too heavy, swap with"
       BL   @FARCAL
       DATA PRTMSG,>6004
L274   LI   R2,>32             " item (1,2,3)"
       BL   @FARCAL
       DATA PRTMSG,>6004
       BL   @FARCAL
       DATA FULINV,>6006
       SETO R0
       MOVB R0,@C_V18D5
       BL   @CTRLK
       CI   R7,>1F
       JL   GD0
       CI   R7,>22
       JHE  GD0
       MOV  R7,R4
       MOVB @WS+9,R0
       AI   R0,->1E00
       MOVB R0,@WS+9
       SETO R8
       MOVB R8,@C_V18D4
       MOVB R0,R0
       JEQ  GD0
       CLR  R6
GDL    CB   @WS+9,@C_V1F40+1(R6)
       JEQ  GD277
       INC  R6
       CI   R6,4
       JL   GDL
GD0    CLR  R0
       MOVB R0,@C_V18D4
       JMP  GDX
GD277  MOVB @C_V2C8C(R6),R0    loc_277
       MOVB R0,@WS+3
       MOVB R0,@C_V2AD2
       MOVB @WS+13,@C_V2AD3
       MOVB R6,@C_V2AD3+1
       SLA  R6,1
       MOVB @WS+13,@C_V2AD0
       MOVB R6,@C_V2AD0+1
GDX    MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* LOC174: working on the alarm box
*---------------------------------------------------------------
LOC174 DECT R10
       MOV  R11,*R10
       MOVB @C_V59D(R5),R0
       JNE  L175
       MOVB @C_V18D2,R0
       JEQ  L174A
L175   LI   R2,6
       BL   @FARCAL
       DATA PRTMSG,>6004
       BL   @FARCAL
       DATA LOC173,>6002
       JMP  L174X
L174A  BL   @CTRLK
       CI   R7,>1F
       JEQ  L179
       CI   R7,>20
       JNE  L174B
L179   MOV  R7,R1              loc_179: circuit breaker 1 or 2
       CLR  R0
       MOVB @WS+3,R0
       CLR  R8
       MOVB @C_V4C7,R8
       XOR  R8,R0
       MOV  R0,R8
       ANDI R8,>0100
       SRL  R0,1
       MOVB R0,@WS+3
       CLR  R0
       MOV  R8,R8
       JEQ  L179A
       LI   R0,1
L179A  BL   @FARCAL
       DATA LOC180,>6002
       JMP  L174X
L174B  MOVB @C_TOOLKITS,R0
       JEQ  L174C
       CI   R7,>1A
       JNE  L174C
L185   BL   @FARCAL            loc_185: the tools
       DATA GETRND,>6000
       MOVB @WS+3,R0
       JEQ  L185
       CLR  R8
       CI   R0,>C800
       JHE  L185A
       LI   R8,1
L185A  MOV  R8,R0
       BL   @FARCAL
       DATA LOC180,>6002
       JMP  L174X
L174C  CI   R7,>1C
       JNE  L174D
       LI   R2,>46             loc_186: 'u'
       BL   @FARCAL
       DATA LOCPRT,>6004
       LI   R2,>55
       BL   @FARCAL
       DATA PRTMSG,>6004
       JMP  L174X
L174D  MOVB @C_NUM_KEYS,R0
       JEQ  L174E
       CI   R7,>1B
       JNE  L174E
       CLR  R2                 loc_183: the keys
       MOVB @C_V4EB,@BL
       MOVB @C_KEYZ(R2),R0
       MOVB @C_NUM_KEYS,R8
       INV  R8
       SZCB R8,R0
       MOVB R0,@WS+3
       CLR  R3
       MOVB R0,R0
       JNE  L183A
       INC  R3
L183A  MOVB @WS+7,@C_V18D3
       LI   R0,>0200
       MOVB R0,@WS+3
       BL   @FARCAL
       DATA LOC182,>6002
       JMP  L174X
L174E  BL   @CLRCF5
L174X  MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* The closet contents (v2cfc table)
*---------------------------------------------------------------
* V2D1C: bullets
V2D1C  DECT R10
       MOV  R11,*R10
       LI   R0,>0A00
       SB   @C_BULLETS,R0
       JEQ  V2D1Y
       CB   R0,@C_V59A(R5)
       JHE  V2D1B
       MOVB R0,R7              takes only what fits
       MOVB @C_V59A(R5),R8
       SB   R7,R8
       MOVB R8,@C_V59A(R5)
       MOVB R7,R0
       MOVB R7,R1
       JMP  V2D1D
V2D1B  MOVB @C_V59A(R5),R0
       CLR  R8
       MOVB R8,@C_V59A(R5)
V2D1D  MOVB @C_BULLETS,R8
       AB   R0,R8
       MOVB R8,@C_BULLETS
V2D1Y  MOVB R0,@WS+3
       LI   R2,>33             "You have "
       BL   @FARCAL
       DATA LOCPRT,>6004
       CLR  R4
       MOVB @C_BULLETS,@WS+9
       LI   R2,>34
       BL   @FARCAL
       DATA PRTMSG,>6004
       MOV  *R10+,R11
       RT

* PICKIT: you already have one: pick it up into the hand
PICKIT BL   @FARCAL
       DATA PICKUP,>6002
       MOV  *R10+,R11
       RT

* V2D5B: a first aid kit
V2D5B  DECT R10
       MOV  R11,*R10
       MOVB @C_AID_KITS,R0
       JNE  PICKIT
       BL   @FARCAL
       DATA GETRND,>6000
       MOVB @WS+3,R0
       ANDI R0,>0300
       JNE  V2D5A
       LI   R0,>0200
V2D5A  MOVB R0,@WS+3
       MOVB R0,@C_AID_KITS
       CLR  R0
       MOVB R0,@C_V59A(R5)
       LI   R2,>33
       BL   @FARCAL
       DATA LOCPRT,>6004
       LI   R2,>35
       JMP  VGOT

* V2D85: a tool kit
V2D85  DECT R10
       MOV  R11,*R10
       MOVB @C_TOOLKITS,R0
       JNE  PICKIT
       LI   R2,>33
       BL   @FARCAL
       DATA LOCPRT,>6004
       LI   R2,>36
       BL   @FARCAL
       DATA PRTMSG,>6004
       SETO R0
       MOVB R0,@C_TOOLKITS
       CLR  R0
       MOVB R0,@C_V59A(R5)
       JMP  VGOT2

* V2DDB: a dagger
V2DDB  DECT R10
       MOV  R11,*R10
       MOVB @C_NUM_DAGGERS,R0
       JNE  PICKIT
       SETO R0
       MOVB R0,@C_NUM_DAGGERS
       CLR  R0
       MOVB R0,@C_V59A(R5)
       LI   R2,>33
       BL   @FARCAL
       DATA LOCPRT,>6004
       LI   R2,>37
* print what you got, then loc_289
VGOT   BL   @FARCAL
       DATA PRTMSG,>6004
VGOT2  BL   @FARCAL
       DATA LOC289,>6002
       MOV  *R10+,R11
       RT

* V2DA8: passes
V2DA8  DECT R10
       MOV  R11,*R10
       MOVB @C_PASSES,R0
       SOCB @C_V59A(R5),R0
       MOVB R0,@WS+3
       CB   R0,@C_PASSES
       JNE  V2DA1
       BL   @FARCAL
       DATA LOC294,>6002
       JMP  V2DAX
V2DA1  ANDI R0,>FF00
       CLR  R7
       MOVB @C_PASSES,R7
       XOR  R0,R7
       CLR  R8
       MOVB @C_V59A(R5),R8
       XOR  R7,R8
       MOVB R8,@C_V59A(R5)
       MOVB R7,R1
       DECT R10
       MOV  R1,*R10
       DECT R10
       MOV  R0,*R10
       LI   R2,>33
       BL   @FARCAL
       DATA LOCPRT,>6004
       MOV  *R10+,R0
       MOV  *R10+,R1
       MOVB R0,@C_PASSES
       MOVB R0,R1
       BL   @CNTBIT
       LI   R2,>1C
       BL   @FARCAL
       DATA PRTMSG,>6004
       BL   @FARCAL
       DATA PRTPAS,>6002
V2DAX  MOV  *R10+,R11
       RT

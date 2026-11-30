*****************************************************************
* Items, health, weapons (bcw-rust: items.rs, guards.rs,
* main_loop.rs, draw.rs)
*****************************************************************

* bank 1 entries to the text routines in bank 2
LPRT   DECT R10                locate_and_print
       MOV  R11,*R10
       BL   @FARCAL
       DATA LOCPRT,>6004
       MOV  *R10+,R11
       RT
PMSG   DECT R10                print_msg
       MOV  R11,*R10
       BL   @FARCAL
       DATA PRTMSG,>6004
       MOV  *R10+,R11
       RT
TTYP1  DECT R10                teletype: character R0 high
       MOV  R11,*R10
       BL   @FARCAL
       DATA TTYPE,>6004
       MOV  *R10+,R11
       RT
GRND1  DECT R10                getRand (bank 0)
       MOV  R11,*R10
       BL   @FARCAL
       DATA GETRND,>6000
       MOV  *R10+,R11
       RT

* ADJHLT (adjust_health): the player is wounded; carry set = dead
ADJHLT DECT R10
       MOV  R11,*R10
       CLR  R2
       MOVB @C_HEALTH+1,@BL
       CI   R2,2
       JL   AH1
       BL   @SETCF
       JMP  AHX
AH1    AB   @ONE,@C_HEALTH+1
       MOVB @C_V4487(R2),@C_HEALTH
       MOVB @C_V4487(R2),@C_V4FF
       MOVB @C_V4489(R2),@WS+3
       MOVB @WS+3,@C_V4D3
       MOVB @WS+3,@C_V4D4
       MOV  R2,R0
       LI   R2,>52
       MOV  R0,R0
       JEQ  AH2
       INC  R2
AH2    BL   @LPRT
       BL   @CLRCF
AHX    MOV  *R10+,R11
       RT

* FIRSTA (first_aid)
FIRSTA DECT R10
       MOV  R11,*R10
       MOVB @C_AID_KITS,R0
       JEQ  FAX
FA1    BL   @GRND1
       ANDI R0,>14
       JEQ  FA1
       SWPB R0
       MOVB R0,@WS+3
       MOVB R0,@C_V504
       LI   R2,>51
       BL   @LPRT
FAX    MOV  *R10+,R11
       RT

* GETMRK (get_marks): money from the closet into the wallet
GETMRK DECT R10
       MOV  R11,*R10
       MOVB @C_V59A(R5),@DL
       BL   @ADDMRK
       MOVB @DL,@C_V59A(R5)
       MOVB @FCF,R0
       JEQ  GM2
       LI   R2,>33
       BL   @LPRT
       LI   R2,>44
       BL   @PMSG              "the dough !"
       JMP  GMX
GM2    LI   R2,>45
       BL   @LPRT              "Your wallet is full !"
GMX    MOV  *R10+,R11
       RT

* LOC182 (loc_182): AL = al; resetting the alarm
LOC182 DECT R10
       MOV  R11,*R10
       BL   @SUB73
       SETO R0
       MOVB R0,@C_ALARM_BOX_ARMED
       LI   R2,>54
       BL   @LPRT              "Resetting alarm..."
       BL   @SETCF
       MOV  *R10+,R11
       RT

* LOC294 (loc_294)
LOC294 LI   R2,>3A
       B    @LPRT              "You already have that !"

* LOC296 (loc_296): message BX (or BX+1 at random); bx in R0
LOC296 DECT R10
       MOV  R11,*R10
       MOV  R0,R2
       BL   @GRND1
       MOVB @FSF,R0
       JNE  L296A
       INC  R2
L296A  BL   @LPRT
       MOV  *R10+,R11
       RT

* MULTIF (multiple_items_found)
MULTIF MOVB @C_NUM_ITEMS_FOUND,R0
       JEQ  MULTX
       LI   R2,>1D
       B    @PMSG
MULTX  RT

* PRTCLC (print_closet_contents)
PRTCLC MOVB @C_V599(R5),R0
       ANDI R0,>0F00
       MOVB R0,@C_V599(R5)
       AI   R0,>0A00
       MOVB R0,@BL
       B    @PMSG

* PRTSRC (print_search)
PRTSRC DECT R10
       MOV  R11,*R10
       LI   R0,>0600
       MOVB R0,@WS+3
       BL   @SUB73
       LI   R2,>1A
       BL   @LPRT              "Searching..."
       MOV  *R10+,R11
       RT

* SUB135 (sub_135): erase a guard's sprite
SUB135 DECT R10                TI: the guard is erased (GVIS, BLDSPR)
       MOV  R2,*R10
       MOV  R5,R2
       AI   R2,->80
       CI   R2,>80
       JHE  S135G
       SRL  R2,3
       CLR  @GVIS(R2)
       SETO @SIG               (the sprites are built again)
S135G  MOV  *R10+,R2
       MOVB @C_V5A4+1(R5),R6
       MOVB @C_V5A4(R5),@WS+13
       MOV  R6,R4
       ANDI R4,>7F
       SRL  R6,1
       ANDI R6,>FFC0
       LI   R3,>0303
       B    @PUTSP

* SUB19 (sub_19): the stairs sign at the exit door
SUB19  DECT R10
       MOV  R11,*R10
       BL   @SUB36
       MOVB @C_V5E4,@BL
       LI   R0,>6A00
       CB   @BL,@C_ROOM_INDEX
       JL   S19A
       LI   R0,>7B00
S19A   MOVB R0,@WS+3
       CLR  @DSIGN             TI: the sign's stamp (stamps.asm STLIST)
       MOVB R0,@DSIGN+1
       BL   @DRAW2S
       MOV  *R10+,R11
       RT

* SUB20 (sub_20): the exit door
SUB20  DECT R10
       MOV  R11,*R10
       CLR  @DSIGN             TI: the door's stamp again
       BL   @SUB36
       LI   R0,>5500
       MOVB R0,@WS+3
       BL   @DRAW2S
       LI   R0,>0100
       MOVB R0,@C_V962
       LI   R0,>0F00
       MOVB R0,@C_V4D6
       MOV  *R10+,R11
       RT

* SUB5 (sub_5): weapon switch countdown
SUB5   MOVB @C_V4D8,R0
       AI   R0,->0100
       MOVB R0,@C_V4D8
       JNE  SUB5X
       MOVB @C_V4D9,R0
       INV  R0
       MOVB R0,@C_V4D9
       LI   R2,>4E
       B    @LPRT              "Done !"
SUB5X  RT

* SUB68 (sub_68): count up v1F40 and print it; R0 = the count
SUB68  DECT R10
       MOV  R11,*R10
       MOVB @C_V1F40,R0
       AB   @ONE,R0
       MOVB R0,@C_V1F40
       DECT R10
       MOV  R0,*R10
       ORI  R0,>3000
       LI   R1,>0E00
       MOVB R0,@WS+3
       LI   R2,3
       BL   @TTYP1
       MOV  *R10+,R0
       MOVB R0,@WS+3
       SRL  R0,8
       MOV  *R10+,R11
       RT

* SWITCH (switch_weapons)
SWITCH MOVB @C_NUM_DAGGERS,R0
       JEQ  SWX
       LI   R0,>0500
       MOVB R0,@C_V4D8
       LI   R2,>4F
       B    @LPRT
SWX    RT

* V4730 (v4730): "Circuit breaker n"
V4730  LI   R4,2
       MOVB @C_V4C7,R0
       ANDI R0,>0100
       JEQ  V473A
       LI   R4,1
V473A  LI   R2,>57
       B    @PMSG

* V4741 (v4741): message 55h + DI/2
V4741  MOV  R6,R2
       SRL  R2,1
       AI   R2,>55
       B    @PMSG

* BADPNT, CANTGT, CANTRD, PRTOWN: messages 40h, 3Bh, 42h, 3Eh
* (or the next one, at random)
BADPNT LI   R0,>40
       B    @LOC296
CANTGT LI   R0,>3B
       B    @LOC296
CANTRD LI   R0,>42
       B    @LOC296
PRTOWN LI   R0,>3E
       B    @LOC296

* ALARMB (alarmboxstuff): switch the alarm off (or it is jammed)
ALARMB DECT R10
       MOV  R11,*R10
       MOVB @C_V18D3,@WS+3
       MOVB @WS+3,@C_V4F3
       MOVB @WS+3,R0
       JNE  ALB2
       SB   @C_V18D1,@C_V18D1
       LI   R2,5
       BL   @LPRT              "Alarm is off !"
       JMP  ALB3
ALB2   LI   R2,6
       BL   @LPRT              "Alarm box is jammed !"
       LI   R0,175*256
       MOVB R0,@C_V18D1
ALB3   BL   @LOC173
       MOV  *R10+,R11
       RT

* LOC180 (loc_180): R0 = carry (0 or 1)
LOC180 DECT R10
       MOV  R11,*R10
       ANDI R3,>FF00           CL = 0
       MOV  R0,R0
       JEQ  L180A
       INC  R3
L180A  MOVB @CL,@C_V18D3
       MOVB @CL,@C_V18D2
       LI   R0,>0600
       MOVB R0,@WS+3
       BL   @LOC182
       MOV  *R10+,R11
       RT

* PICKUP (pickup_item)
PICKUP DECT R10
       MOV  R11,*R10
       MOVB @C_V18D4,R0
       JEQ  PU1
       CLR  R0
       MOVB @C_NUM_BOMBS,R0
       CI   R0,>0300
       JHE  PU1
       AB   @ONE,@C_NUM_BOMBS
PU1    LI   R0,>0100
       MOVB R0,@C_V59A(R5)
       MOVB @C_V599(R5),@WS+3
       MOVB @WS+3,@C_V2AD2
       MOVB @C_V18D4,R0
       JEQ  PU3
       MOVB @C_V2AD3+1,R6      DI = v2AD3 (little-endian)
       MOVB @C_V2AD3,@WS+13
       LI   R0,>0100
       CI   R6,3
       JNE  PU2
       LI   R0,>8000
PU2    MOVB R0,@WS+3
       MOVB R0,@C_NUM_DAGGERS(R6)
PU3    BL   @LOC294
       MOV  *R10+,R11
       RT

* V2CA2 (v2ca2): the bomb is set
V2CA2  DECT R10
       MOV  R11,*R10
       MOVB @WS+3,@C_BOMB_SET
       LI   R0,>2000
       MOVB R0,@C_V10B7
       MOVB R0,@C_V10B9
       CLR  R4
       BL   @LOCATE
       LI   R2,>50
       BL   @PMSG
       MOV  *R10+,R11
       RT

* V2DFE (v2dfe): keys found
V2DFE  DECT R10
       MOV  R11,*R10
       BL   @RAND5
       SWPB R0
       SOCB R0,@C_NUM_KEYS
       LI   R2,>33
       BL   @LPRT
       LI   R2,>38
       BL   @PMSG
       SB   @C_V59A(R5),@C_V59A(R5)
       MOV  *R10+,R11
       RT

* V2E1F (v2e1f): the bomb found
V2E1F  DECT R10
       MOV  R11,*R10
       SB   @C_V59A(R5),@C_V59A(R5)
       LI   R2,>33
       BL   @LPRT
       LI   R2,>39
       BL   @PMSG
       LI   R0,>8000
       MOVB R0,@C_BOMB_SET
       MOVB @C_BOMB_TIMER,R0
       JNE  V2E1A
       MOVB @C_BOMB_TIMER+1,R0
       JNE  V2E1A
       LI   R0,>E700           999 = 03E7h, little-endian
       MOVB R0,@C_BOMB_TIMER
       LI   R0,>0300
       MOVB R0,@C_BOMB_TIMER+1
V2E1A  BL   @LOC289
       MOV  *R10+,R11
       RT

* RESETT (reset_timer)
RESETT DECT R10
       MOV  R11,*R10
       MOVB @C_BOMB_SET,R0
       JLT  RTX
       CB   @C_V4F5,@C_ROOM_INDEX
       JNE  RTX
       CB   @C_V4F6,@C_V4E5
       JNE  RTX
       BL   @GRND1
       ANDI R0,>0F
       JNE  RT1
       LI   R0,>14
RT1    SWPB R0
       MOVB R0,@WS+3
       MOVB R0,@C_V4F8
       LI   R2,>4D
       BL   @LPRT
RTX    MOV  *R10+,R11
       RT

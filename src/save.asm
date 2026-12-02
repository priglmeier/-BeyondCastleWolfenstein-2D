*****************************************************************
* Saving the game in memory (bcw-rust: core.rs quit_n_reboot,
* save_game_file, load_saved_game)
*
* The PC writes the bunker (the 900h segment, 16 KB) to a file. The
* TI packs it (tools/pack.py is the same packer in Python) into the
* memory left over: >A454->AF5F and >B450->BFFF in RAM, and >2800->37D7
* in video memory (free since the three screen thirds share one color
* table; each has its own patterns since Dec 2026, redraw.asm PAT3A). The save lasts until the TI is
* turned off; a magic word and a checksum tell whether one is there.
*****************************************************************

VDPRD  EQU  >8800              VDP read data
ULIM   EQU  >B43A              LOADSV/LOADHD: unpack up to here
SVMAG  EQU  >A240              >B5C2 when a game is saved
SVLEN  EQU  >A242              packed length
SVSUM  EQU  >A244              sum of the packed bytes
HASHT  EQU  >A246              256 words: where each 3-byte hash was seen
STP    EQU  >A446              stream: the next entry of SEGS
STA    EQU  >A448              stream: address in the part in use
STN    EQU  >A44A              stream: bytes left in the part
STTYP  EQU  >A44C              stream: 0 RAM, 1 VDP, 2 full (dropped)
STWR   EQU  >A44E              1 writing, 0 reading
STFULL EQU  >A450              1 when the packed game did not fit
CKS    EQU  >A452              running sum
MAGIC  DATA >B5C2
PKLEN  EQU  >346F              13423 (256 + 63 * 209): the bunker without the rooms' bytes >51->7F
SVMAX  EQU  >0B0C+>0BB0+>0FD8   the bytes SEGS holds

* the memory the packed game goes in: type, address, length
SEGS   DATA 0,>A454,>0B0C
       DATA 0,>B450,>0BB0
       DATA 1,>2800,>0FD8        (>37D8->3FFF: the disk controller's, disk.asm)
       DATA -1

*---------------------------------------------------------------
* The byte stream over SEGS
*---------------------------------------------------------------
* STINIT: start at the first part; R0 = 1 to write, 0 to read
STINIT MOV  R0,@STWR
       LI   R0,SEGS
       MOV  R0,@STP
       CLR  @STFULL
       CLR  @CKS
       CLR  @STN
       CLR  @STTYP
       RT
* STNEXT: the next part (sets the VDP address for a VDP part)
STNEXT MOV  @STP,R8
       MOV  *R8+,R7
       JLT  STEND
       MOV  R7,@STTYP
       MOV  *R8+,@STA
       MOV  *R8+,@STN
       MOV  R8,@STP
       MOV  R7,R7
       JEQ  STNX
       MOV  @STA,R0
       MOV  @STWR,R7
       JEQ  STN1
       ORI  R0,>4000
STN1   SWPB R0
       MOVB R0,@VDPWA
       SWPB R0
       MOVB R0,@VDPWA
STNX   RT
STEND  LI   R7,1               out of memory
       MOV  R7,@STFULL
       LI   R7,2
       MOV  R7,@STTYP
       LI   R7,>7FFF
       MOV  R7,@STN
       RT
* PUTB: write R0 high
PUTB   MOV  @STN,R7
       JNE  PUT1
       DECT R10
       MOV  R11,*R10
       DECT R10
       MOV  R0,*R10
       BL   @STNEXT
       MOV  *R10+,R0
       MOV  *R10+,R11
PUT1   DEC  @STN
       MOV  R0,R7
       SRL  R7,8
       A    R7,@CKS
       MOV  @STTYP,R7
       JNE  PUT2
       MOV  @STA,R7            RAM
       MOVB R0,*R7+
       MOV  R7,@STA
       RT
PUT2   CI   R7,1
       JNE  PUT3
       MOVB R0,@VDPWD          VDP
PUT3   RT
* GETB: read into R0 high
GETB   MOV  @STN,R7
       JNE  GET1
       DECT R10
       MOV  R11,*R10
       BL   @STNEXT
       MOV  *R10+,R11
GET1   DEC  @STN
       MOV  @STTYP,R7
       JNE  GET2
       MOV  @STA,R7
       MOVB *R7+,R0
       MOV  R7,@STA
       JMP  GET3
GET2   CLR  R0
       CI   R7,1
       JNE  GET3
       MOVB @VDPRD,R0
GET3   MOV  R0,R7
       SRL  R7,8
       A    R7,@CKS
       RT

*---------------------------------------------------------------
* PACK: pack the bunker (S9, 16 KB) into the stream.  STFULL is set
* when it did not fit.  R3 = position, R4/R5 = literals waiting.
*---------------------------------------------------------------
PACK   DECT R10
       MOV  R11,*R10
       BL   @FARCAL            TI: the rooms' unused bytes left out
       DATA SQZ,>6008          (mainloop.asm; Dec 2026)
       CLR  @SVMAG             no save while packing
       CLR  @SVDISK            (nor on the disk yet)
       LI   R0,1
       BL   @STINIT
       LI   R1,HASHT
       LI   R2,256
PK0    SETO *R1+
       DEC  R2
       JNE  PK0
       CLR  R3
       CLR  R4
PKL    CI   R3,PKLEN
       JHE  PKEND
       MOV  R3,R0
       AI   R0,2
       CI   R0,PKLEN
       JHE  PKLIT
       CLR  R0                 the hash of 3 bytes
       MOVB @S9(R3),@WS+1
       CLR  R1
       MOVB @S9+1(R3),@WS+3
       CLR  R2
       MOVB @S9+2(R3),@WS+5
       MOV  R0,R7
       SLA  R7,2
       SLA  R1,1
       XOR  R1,R7
       XOR  R2,R7
       SRL  R0,6
       XOR  R0,R7
       ANDI R7,>FF
       SLA  R7,1
       MOV  @HASHT(R7),R8      where it was seen
       MOV  R3,@HASHT(R7)
       CI   R8,>FFFF
       JEQ  PKLIT
       MOV  R3,R9
       S    R8,R9              the distance
       CI   R9,4095
       JH   PKLIT
       CB   @S9(R8),@S9(R3)
       JNE  PKLIT
       CB   @S9+1(R8),@S9+1(R3)
       JNE  PKLIT
       CB   @S9+2(R8),@S9+2(R3)
       JNE  PKLIT
       LI   R2,3               how long the match is
PKM    CI   R2,10
       JEQ  PKM2
       MOV  R3,R6
       A    R2,R6
       CI   R6,PKLEN
       JHE  PKM2
       MOV  R8,R1
       A    R2,R1
       CB   @S9(R1),@S9(R6)
       JNE  PKM2
       INC  R2
       JMP  PKM
PKM2   BL   @PKFLSH
       MOV  R2,R0              80h | (length - 3) << 4 | distance >> 8
       AI   R0,-3
       SLA  R0,4
       ORI  R0,>80
       MOV  R9,R1
       SRL  R1,8
       SOC  R1,R0
       SWPB R0
       BL   @PUTB
       MOV  R9,R0
       SWPB R0
       BL   @PUTB
       A    R2,R3
       JMP  PKL
PKLIT  MOV  R4,R4              a literal byte
       JNE  PKL1
       MOV  R3,R5
PKL1   INC  R4
       INC  R3
       CI   R4,128
       JNE  PKL
       BL   @PKFLSH
       JMP  PKL
PKEND  BL   @PKFLSH
       MOV  @STFULL,R0
       JNE  PKX
       MOV  @CKS,@SVSUM        the length: SEGS used up to here
       BL   @STUSED
       MOV  R0,@SVLEN
       MOV  @MAGIC,@SVMAG
PKX    BL   @FARCAL            the bunker as it was
       DATA UNSQ,>6008
       MOV  *R10+,R11
       RT
* PKFLSH: write the literals waiting (R4 bytes from R5); keeps R2,R8,R9
PKFLSH MOV  R4,R4
       JEQ  PKFX
       DECT R10
       MOV  R11,*R10
       MOV  R4,R0
       DEC  R0
       SWPB R0
       BL   @PUTB
       MOV  R5,R1
       MOV  R4,R6
PKF1   MOVB @S9(R1),R0
       BL   @PUTB
       INC  R1
       DEC  R6
       JNE  PKF1
       CLR  R4
       MOV  *R10+,R11
PKFX   RT
* STUSED: R0 = bytes written (the full parts, plus what is used of
* the part in use)
STUSED CLR  R0
       LI   R8,SEGS
STU1   C    R8,@STP
       JEQ  STU2
       A    @4(R8),R0
       AI   R8,6
       JMP  STU1
STU2   S    @STN,R0
       RT

*---------------------------------------------------------------
* LOADSV (load_saved_game): unpack the saved game into S9, if there
* is one
*---------------------------------------------------------------
LOADHD DECT R10              (LOADHD: only the first >F4 bytes, the
       MOV  R11,*R10           variables, from the stream's start; no
       LI   R0,>F4             checksum: the menu, start.asm)
       MOV  R0,@ULIM
       JMP  LSU
LOADSV DECT R10
       MOV  R11,*R10
       CLR  R3
       LI   R0,PKLEN
       MOV  R0,@ULIM
       C    @SVMAG,@MAGIC
       JNE  LSX
       MOV  @SVLEN,R3          the checksum first
       JEQ  LSX
       CI   R3,SVMAX
       JH   LSX
       CLR  R0
       BL   @STINIT
LS1    BL   @GETB
       DEC  R3
       JNE  LS1
       C    @CKS,@SVSUM
       JNE  LSX
LSU    CLR  R0                 then unpack
       BL   @STINIT
       CLR  R3
UPL    C    R3,@ULIM
       JHE  LSX
       BL   @GETB
       CLR  R1
       MOVB R0,@WS+3
       CI   R1,>80
       JHE  UPM
       INC  R1                 R1 literal bytes
UPL1   BL   @GETB
       MOVB R0,@S9(R3)
       INC  R3
       C    R3,@ULIM
       JHE  LSX
       DEC  R1
       JNE  UPL1
       JMP  UPL
UPM    MOV  R1,R2              a match
       SRL  R2,4
       ANDI R2,7
       AI   R2,3
       ANDI R1,>0F
       SWPB R1
       BL   @GETB
       MOVB R0,@WS+3
       MOV  R3,R4
       S    R1,R4
UPM1   MOVB @S9(R4),@S9(R3)
       INC  R4
       INC  R3
       C    R3,@ULIM
       JHE  LSX
       DEC  R2
       JNE  UPM1
       JMP  UPL
LSX    BL   @FARCAL            a whole game unpacked: the rooms'
       DATA UNSQX,>6008        unused bytes back (zeros)
       MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* SAVEGM (quit_n_reboot, Esc in a game): save, then wait for the
* space bar and go back to the title.  If the packed game does not
* fit: "Not saved" on the bottom line, and the game goes on.
*---------------------------------------------------------------
HSPC   BYTE ' '
       EVEN
SAVTX1 TEXT 'Game saved ...'
       BYTE 0
SAVTX2 TEXT 'Press spacebar to restart.'
       BYTE 0
SAVTX3 TEXT 'Not saved'
       BYTE 0
SAVTX4 TEXT 'Game saved to disk ...'
       BYTE 0
SAVTX5 TEXT 'Disk error, saved in memory only'
       BYTE 0
       EVEN
SAVEGM DECT R10
       MOV  R11,*R10
       MOVB @C_RESUME_GAME,R0
       DECT R10
       MOV  R0,*R10
       SETO R0
       MOVB R0,@C_RESUME_GAME
       MOVB @C_ROOM_INDEX,@WS+3
       BL   @FARCAL
       DATA SAVERM,>6002
       BL   @FARCAL
       DATA SAVEV,>6002
       BL   @PACK
       MOV  @STFULL,R0
       JNE  SVFAIL
       INCT R10
       BL   @DSAVE             and to disk, if there is a drive
SVDSK  LI   R0,>81C2           the screen on (DSAVE blanks it)
       BL   @VWTR
       BL   @FARCAL
       DATA CLS,>6002
       LI   R0,11*32+3
       LI   R8,SAVTX1          no disk controller
       MOV  @DSKST,R1
       JEQ  SVD1
       DEC  R1
       JEQ  SVD2
       LI   R0,11*32
       LI   R8,SAVTX5          disk error
       JMP  SVD2
SVD1   LI   R8,SAVTX4          saved to disk too
SVD2   BL   @TIPRT
       LI   R0,13*32+3
       LI   R8,SAVTX2
       BL   @TIPRT
SVW    LI   R0,>0100
       MOVB R0,R1
       BL   @FARCAL
       DATA INT16P,>6004
       MOVB @FZF,R0
       JNE  SVW
       CLR  R0
       MOVB R0,R1
       BL   @FARCAL
       DATA INT16G,>6004
       CB   @WS+3,@HSPC
       JNE  SVW
       B    @START
SVFAIL MOV  *R10+,R0
       MOVB R0,@C_RESUME_GAME
       BL   @FARCAL            the room again: packing used HASHT, where
       DATA REFRSH,>6006       stamps.asm keeps its patterns' counts
       LI   R0,>AF60+120+4     the bottom status row's shadow, column 4
       LI   R8,SAVTX3          (text.asm SHADOW), so it stays when the
SVF1   MOVB *R8+,*R0+          other status rows are redrawn
       JNE  SVF1
       DEC  R0
       MOVB @SPACES,*R0
       LI   R0,>18
       BL   @FARCAL
       DATA STREND,>6004
       MOV  *R10+,R11
       RT
SPACES BYTE ' '
       EVEN

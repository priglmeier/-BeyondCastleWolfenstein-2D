*****************************************************************
* Saving the game to disk (TI only)
*
* At start-up DLOAD looks for a disk controller (a card with a DSR
* named DSK1). If there is one and no game is saved in memory, it
* reads DSK1.BCW2DSAVE into the save memory (save.asm SEGS); a disk
* without the file, or no disk in the drive, just leaves no saved
* game. It also notes whether DSK1.OPTIONZ, a custom bunker, is there
* (menu E; ZLOAD reads it). When Esc saves the game in memory, DSAVE
* also writes the file.
*
* The file: INTERNAL, FIXED 128, sequential. Its bytes: the packed
* length (word), the checksum (word), then the packed game (save.asm),
* the last record padded with zeros.
*
* The game uses all of the scratchpad and the video memory the disk
* controller keeps for itself (>37D8->3FFF), so each disk use: blanks
* the screen, keeps the scratchpad in HASHT, runs the controller's
* power-up routine again (it sets up its video memory), uses the
* file, then puts the scratchpad back. The PAB and the record buffer
* are in the name table (the screen is blank).
*****************************************************************

SPBAK  EQU  HASHT              the scratchpad while the disk is in use
DWS    EQU  HASHT+256          workspace while the disk is in use
RECBUF EQU  HASHT+288          one record (128 bytes)
PAB    EQU  >1A00              VDP: the peripheral access block
VBUF   EQU  >1A80              VDP: the record buffer
GPLWS  EQU  >83E0              the console's workspace (DSRs use it)
DSKCRU EQU  >B412              CRU base of the disk controller (0: none)
DSKENT EQU  >B414              its DSK1 routine
DSKLNK EQU  >B416              its DSR list entry for DSK1
DSKST  EQU  >B418              the last disk save: 0 saved, 1 no disk
*                              controller, 2 disk error
DSKPP  EQU  >B41A              power-up list pointer (while calling)
DHDR   EQU  >B41C              the file's header: length, checksum
DOPN   EQU  >B420              1 while the file is open
ZDISK  EQU  >B424              set: DSK1.OPTIONZ is there (menu E)
ZERR   EQU  >B426              ZLOAD: 0 read, else not
DLEFT  EQU  >B422              packed bytes still to move
DRCNT  EQU  >B436              records still to read (DLOAD 3, DREAD all)

* the PAB: opcode, flags, buffer, record length, character count,
* record number, screen offset, name length, name
PABDAT BYTE 0,0
       DATA VBUF
       BYTE 128,128
       DATA 0
       BYTE 0
PABEND
* the file names (length, name)
NMSAVE BYTE 14
       TEXT 'DSK1.BCW2DSAVE'
NMZ    BYTE 12
       TEXT 'DSK1.OPTIONZ'
DSKNM  TEXT 'DSK1'
HAA    BYTE >AA
H04    BYTE 4
       EVEN

*---------------------------------------------------------------
* DFIND: look for a disk controller: a card (CRU >1000->1F00) with
* a DSR named DSK1. Sets DSKCRU (0: none), DSKENT, DSKLNK.
*---------------------------------------------------------------
DFIND  CLR  @DSKCRU
       LI   R12,>1000
DF1    SBO  0
       CB   @>4000,@HAA
       JNE  DF4
       MOV  @>4008,R1          the DSR list
DF2    MOV  R1,R1
       JEQ  DF4
       CB   @4(R1),@H04        the name: 4 letters, DSK1
       JNE  DF3
       MOV  R1,R3
       AI   R3,5
       LI   R2,DSKNM
       LI   R4,4
DF2A   CB   *R2+,*R3+
       JNE  DF3
       DEC  R4
       JNE  DF2A
       MOV  R12,@DSKCRU        found
       MOV  R1,@DSKLNK
       MOV  @2(R1),@DSKENT
       SBZ  0
       RT
DF3    MOV  *R1,R1
       JMP  DF2
DF4    SBZ  0
       AI   R12,>0100
       CI   R12,>2000
       JNE  DF1
       RT

*---------------------------------------------------------------
* DBEGIN / DEND (the caller's workspace): blank the screen, keep the
* scratchpad, switch to DWS (R10, the stack, comes along); and back.
*---------------------------------------------------------------
DBEGIN MOV  R11,R3
       LI   R0,>8182           the screen off
       BL   @VWTR
       LI   R0,>8300
       LI   R1,SPBAK
       LI   R2,128
DB1    MOV  *R0+,*R1+
       DEC  R2
       JNE  DB1
       MOV  R10,@DWS+20
       MOV  R3,@DWS+22
       LWPI DWS
       CLR  @DOPN
       RT
* DEND (from DWS): the scratchpad back, then the caller's workspace;
* returns to the caller of DLOAD/DSAVE's R11 saved on the stack
DEND   LI   R0,>5800           the name table held the PAB and the
       BL   @DVADR             records: clear it (Greg saw them on the
       LI   R2,768             menu, Nov 2026)
       CLR  R0
DE0    MOVB R0,@VDPWD
       DEC  R2
       JNE  DE0
       LI   R0,SPBAK
       LI   R1,>8300
       LI   R2,128
DE1    MOV  *R0+,*R1+
       DEC  R2
       JNE  DE1
       LWPI WS
       BL   @FARCAL            the sprite patterns the controller wrote
       DATA SPRINI,>6000       over (>37D8->3FFF)
       MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* DPOWER (DWS): run the controller's power-up routines (they set up
* its video memory under >3FFF and >8370)
*---------------------------------------------------------------
DPOWER LI   R0,>3FFF
       MOV  R0,@>8370
       MOV  @DSKCRU,R12
       SBO  0
       MOV  @>4004,@DSKPP
       SBZ  0
DP1    MOV  @DSKPP,R1
       JEQ  DPX
       DECT R10
       MOV  R11,*R10
       LWPI GPLWS
       MOV  @DSKCRU,R12
       LI   R13,>9800
       LI   R15,>8C02
       SBO  0
       MOV  @DSKPP,R1
       MOV  *R1,@DSKPP         the next one
       MOV  @2(R1),R9
       BL   *R9
       MOV  @DSKCRU,R12
       SBZ  0
       LWPI DWS
       MOV  *R10+,R11
       JMP  DP1
DPX    RT

*---------------------------------------------------------------
* DOPEN (DWS): a new PAB for file R4 (length, name) with flags R1 low
* (>0A output, >0C input: INTERNAL, FIXED, sequential), then OPEN. DOP: opcode R1 high,
* flags R1 low, then the DSR. R0 = the error (0: none), status set.
*---------------------------------------------------------------
DOPEN  LI   R0,PAB+>4000
       SWPB R0
       MOVB R0,@VDPWA
       SWPB R0
       MOVB R0,@VDPWA
       LI   R2,PABDAT
       LI   R3,PABEND-PABDAT
DO1    MOVB *R2+,@VDPWD
       DEC  R3
       JNE  DO1
       MOVB *R4,R3             the name: its length, then the letters
       SRL  R3,8
       INC  R3
DO2    MOVB *R4+,@VDPWD
       DEC  R3
       JNE  DO2
DOP    LI   R0,PAB+>4000       the opcode and the flags
       SWPB R0
       MOVB R0,@VDPWA
       SWPB R0
       MOVB R0,@VDPWA
       MOVB R1,@VDPWD
       SWPB R1
       MOVB R1,@VDPWD
       SWPB R1
*      the DSR: as the console's DSRLNK leaves things for it
       MOV  @DSKCRU,@>83D0
       MOV  @DSKLNK,@>83D2
       LI   R0,4
       MOV  R0,@>8354          the device name's length
       LI   R0,PAB+14
       MOV  R0,@>8356          the '.' after DSK1
       SB   @>837C,@>837C
       DECT R10
       MOV  R11,*R10
       LWPI GPLWS
       MOV  @DSKCRU,R12
       LI   R13,>9800
       LI   R15,>8C02
       MOV  @DSKENT,R9
       SBO  0
       BL   *R9
       JMP  DONO               (not done)
       MOV  @DSKCRU,R12
       SBZ  0
       LWPI DWS
       MOV  *R10+,R11
       LI   R0,PAB+1           the error code: the status's top 3 bits
       SWPB R0
       MOVB R0,@VDPWA
       SWPB R0
       MOVB R0,@VDPWA
       NOP
       MOVB @VDPRD,R0
       SRL  R0,13
       RT
DONO   MOV  @DSKCRU,R12
       SBZ  0
       LWPI DWS
       MOV  *R10+,R11
       SETO R0
       RT

* DVADR (DWS): VDP address R0 (with >4000 to write)
DVADR  SWPB R0
       MOVB R0,@VDPWA
       SWPB R0
       MOVB R0,@VDPWA
       RT

* STSYNC: the VDP address again for the stream's part in use (other
* VDP use comes between records)
STSYNC MOV  @STTYP,R7
       CI   R7,1
       JNE  SSX
       MOV  @STN,R7
       JEQ  SSX                (used up: STNEXT sets it)
       MOV  @STP,R8
       AI   R8,-6
       MOV  @2(R8),R0
       A    @4(R8),R0
       S    R7,R0
       MOV  @STWR,R7
       JEQ  SS1
       ORI  R0,>4000
SS1    SWPB R0
       MOVB R0,@VDPWA
       SWPB R0
       MOVB R0,@VDPWA
SSX    RT

*---------------------------------------------------------------
* DLOAD (start-up, before the sprite patterns go in): look for a disk
* controller; if there is one, note which files DSK1 has (quick: the
* save is read at the menu, DREAD): BCW2DSAVE (SVDISK, unless a game
* is saved in memory), OPTIONZ (ZDISK).
*---------------------------------------------------------------
DLOAD  DECT R10
       MOV  R11,*R10
       CLR  @ZDISK
       C    @SVMAG,@MAGIC      no game in memory: SVDISK is set again
       JEQ  DLB                when the saved game's start is read
       CLR  @SVDISK
DLB
       BL   @DFIND
       MOV  @DSKCRU,R0
       JNE  DLA
       B    @DLX
DLA
       BL   @DBEGIN
       BL   @DPOWER
       C    @SVMAG,@MAGIC      a game in memory: keep it
       JEQ  DLZ
       LI   R0,3               DSK1.BCW2DSAVE's first 3 records only:
       MOV  R0,@DRCNT          the start of the packed game, enough for
       JMP  DRHD               the menu (save.asm LOADHD); D reads the rest
*---------------------------------------------------------------
* DREAD (the menu, when no game is in memory and SVDISK says the disk
* has one): read the saved game from DSK1.BCW2DSAVE. The screen is
* left blank.
*---------------------------------------------------------------
DREAD  DECT R10
       MOV  R11,*R10
       CLR  @SVDISK            (set again when it is read)
       MOV  @DSKCRU,R0
       JEQ  DLX
       BL   @DBEGIN
       BL   @DPOWER
       SETO @DRCNT             all the records
DRHD   LI   R1,>000C           OPEN, INPUT
       LI   R4,NMSAVE
       BL   @DOPEN
       MOV  R0,R0
       JNE  DLEND              no disk, no file: no saved game
       LI   R0,1
       MOV  R0,@DOPN
       LI   R1,>020C           the first record
       BL   @DOP
       MOV  R0,R0
       JNE  DLEND
       BL   @DREC              into RECBUF
       MOV  @RECBUF,R0
       MOV  R0,@DHDR           the length
       JEQ  DLEND
       CI   R0,SVMAX
       JH   DLEND
       MOV  R0,@DLEFT
       MOV  @RECBUF+2,@DHDR+2  the checksum
       LI   R0,1               the stream, writing
       BL   @STINIT
       LI   R5,RECBUF+4
       LI   R6,124
DL1    BL   @STSYNC
DL2    MOVB *R5+,R0
       BL   @PUTB
       DEC  @DLEFT
       JEQ  DL3
       DEC  R6
       JNE  DL2
       DEC  @DRCNT             (DLOAD: 3 records are enough)
       JEQ  DLHEAD
       LI   R1,>020C           the next record
       BL   @DOP
       MOV  R0,R0
       JNE  DLEND
       BL   @DREC
       LI   R5,RECBUF
       LI   R6,128
       JMP  DL1
DL3    MOV  @STFULL,R0
       JNE  DLEND
       C    @CKS,@DHDR+2
       JNE  DLEND
       MOV  @DHDR,@SVLEN       a saved game
       MOV  @DHDR+2,@SVSUM
       MOV  @MAGIC,@SVMAG
       MOV  @MAGIC,@SVDISK     (it is on the disk: the title may use its
*                              memory, main.asm PICON)
       JMP  DLEND
DLHEAD INC  @DRCNT             DLOAD: the start of the saved game is in
       MOV  @MAGIC,@SVDISK     memory, the rest on the disk
DLEND  MOV  @DOPN,R0
       JEQ  DLE0
       LI   R1,>010C           CLOSE
       BL   @DOP
       CLR  @DOPN
DLE0   MOV  @DRCNT,R0          DLOAD (still above 0): the custom bunker
       JGT  DLZ                next
       JMP  DLE1
DLZ    LI   R1,>000C           DSK1.OPTIONZ, a custom bunker (menu E)?
       LI   R4,NMZ
       BL   @DOPEN
       MOV  R0,R0
       JNE  DLE1
       SETO @ZDISK
       LI   R1,>010C           CLOSE
       BL   @DOP
DLE1   B    @DEND
DLX    MOV  *R10+,R11
       RT

* DREC (DWS): the record buffer into RECBUF
DREC   LI   R0,VBUF
       SWPB R0
       MOVB R0,@VDPWA
       SWPB R0
       MOVB R0,@VDPWA
       LI   R2,RECBUF
       LI   R3,128
DR1    MOVB @VDPRD,*R2+
       DEC  R3
       JNE  DR1
       RT

*---------------------------------------------------------------
* DSAVE (after PACK saved the game in memory): write it to
* DSK1.BCW2DSAVE too. DSKST: 0 saved, 1 no disk controller, 2 error.
* The screen stays blank (the caller clears and redraws it).
*---------------------------------------------------------------
DSAVE  DECT R10
       MOV  R11,*R10
       LI   R0,1
       MOV  R0,@DSKST
       MOV  @DSKCRU,R0
       JEQ  DLX
       LI   R0,2
       MOV  R0,@DSKST
       BL   @DBEGIN
       BL   @DPOWER
       LI   R1,>000A           OPEN, OUTPUT
       LI   R4,NMSAVE
       BL   @DOPEN
       MOV  R0,R0
       JNE  DSVEND
       LI   R0,1
       MOV  R0,@DOPN
       CLR  R0                 the stream, reading
       BL   @STINIT
       MOV  @SVLEN,@RECBUF     the header
       MOV  @SVSUM,@RECBUF+2
       MOV  @SVLEN,@DLEFT
       LI   R5,RECBUF+4
       LI   R6,124
DSV1    BL   @STSYNC
DSV2    MOV  @DLEFT,R0
       JEQ  DSV3
       BL   @GETB
       DEC  @DLEFT
       JMP  DSV4
DSV3    CLR  R0                 the rest of the last record
DSV4    MOVB R0,*R5+
       DEC  R6
       JNE  DSV2
       LI   R0,VBUF+>4000      the record
       SWPB R0
       MOVB R0,@VDPWA
       SWPB R0
       MOVB R0,@VDPWA
       LI   R2,RECBUF
       LI   R3,128
DSV5    MOVB *R2+,@VDPWD
       DEC  R3
       JNE  DSV5
       LI   R1,>030A           WRITE
       BL   @DOP
       MOV  R0,R0
       JNE  DSVEND
       LI   R5,RECBUF
       LI   R6,128
       MOV  @DLEFT,R0
       JNE  DSV1
       CLR  @DOPN
       LI   R1,>010A           CLOSE
       BL   @DOP
       MOV  R0,R0
       JNE  DSVE1
       CLR  @DSKST             saved
       MOV  @MAGIC,@SVDISK
       B    @DEND
DSVEND  MOV  @DOPN,R0
       JEQ  DSVE1
       LI   R1,>010A           CLOSE
       BL   @DOP
DSVE1   B    @DEND

*---------------------------------------------------------------
* ZLOAD (menu E): read DSK1.OPTIONZ, the custom bunker, into the
* bunker memory as menu C copies optionc (S9+4, >3FFC bytes).
* ZERR = 0 when it was read. The screen is left blank.
*---------------------------------------------------------------
ZLOAD  DECT R10
       MOV  R11,*R10
       SETO @ZERR
       MOV  @DSKCRU,R0
       JNE  ZL0
       B    @DLX
ZL0
       BL   @DBEGIN
       BL   @DPOWER
       LI   R1,>000C           OPEN, INPUT
       LI   R4,NMZ
       BL   @DOPEN
       MOV  R0,R0
       JNE  ZLE1
       LI   R5,S9+4
       LI   R6,>3FFC
ZL1    LI   R1,>020C           READ
       BL   @DOP
       MOV  R0,R0
       JNE  ZLEND
       LI   R0,VBUF
       BL   @DVADR
       LI   R3,128
ZL2    MOVB @VDPRD,*R5+
       DEC  R6
       JEQ  ZL3
       DEC  R3
       JNE  ZL2
       JMP  ZL1
ZL3    CLR  @ZERR
ZLEND  LI   R1,>010C           CLOSE
       BL   @DOP
ZLE1   B    @DEND

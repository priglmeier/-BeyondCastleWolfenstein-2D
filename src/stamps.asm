*---------------------------------------------------------------
* Objects: the PC's pictures of closets, the alarm box, bodies,
* desks with their officers, the bulletproof door, the placed bomb and
* the exit door with its bars, drawn where the PC draws them (4 pixels
* off the tile grid) as stamps: each tile under one shows a pattern of
* its own (patterns 160-231), the old pattern with the stamp's
* pixels; rows with stamp pixels take the stamp's color. Tiles that
* look alike (the same stamp tile over the same name) share one
* pattern, so a long desk with its officers takes about 16, not 56
* (Nov 2026). The names under the stamps are kept in video memory
* (>1C00->1EFF, the name address + >400) to put back. Only the stamps
* that change are taken off and put on again (and any stamp whose
* tiles may meet theirs). The stamps are in their own bank
* (gen/stamps.asm, STMBK), read a tile at a time with FARCR.
*---------------------------------------------------------------
STRCLR EQU  >A22C              set: a new name table (no stamp patterns in use)
STSPR  EQU  >A286             72 bytes: how many tiles show each stamp pattern
*                              (HASHT+64: HASHT is the packer's: free while playing
*                              but its first 32 bytes, SCRGRB's; a save
*                              that does not fit draws the room again)
STKEY  EQU  >A2CE             72 words: what each pattern shows: the
*                              stamp tile's picture * 256 + the name under
*                              it (>FFFF: shared by none)
STBXC  EQU  >A35E             11 x 4 bytes: the tiles each shown stamp
*                              may cover: column from, to, row from, to
STMRKS EQU  >A3D6              96 bytes: a bit per name: a new tile written
*                              there in this STUPD
STBXN  EQU  >A38A             the same for the stamps wanted
STCUR  EQU  >B360              the stamps shown: 11 x (stamp, place)
STNEW  EQU  >B390              the stamps wanted
STREC  EQU  >B3C0              20 bytes: one stamp tile
STCHG  EQU  >B3D4              11 bytes: >FF = stamp entry changes
STHDR  EQU  >B3F4              6 bytes: a stamp's tile count, columns, rows
STBUF  EQU  >A1E4              16 bytes: a tile's pattern and colors
STFST  EQU  160                the first stamp pattern
STLST  EQU  231                the last
BASEO  EQU  >0400              the names under the stamps: name address + BASEO
STCACH EQU  >1F00              video memory: per stamp tile picture, its last pattern
CTAB   EQU  >2000              color table
       COPY "gen/stamps.asm"

* STUPD: the stamps the room wants; the ones that change off, then
* on again (TIUPD0, GALERT)
STUPD  DECT R10
       MOV  R11,*R10
       MOV  @STRCLR,R0         a new name table: no stamp patterns in use
       JEQ  SU1
       CLR  @STRCLR
       LI   R1,STSPR
       LI   R2,36
SU0    CLR  *R1+
       DEC  R2
       JNE  SU0
       LI   R1,STKEY
       LI   R2,72
SU0A   SETO *R1+
       DEC  R2
       JNE  SU0A
SU1    BL   @STLIST
       MOV  R0,R0
       JEQ  SUX
       LI   R1,STNEW           which entries change
       LI   R2,STCUR
       LI   R3,STCHG
SU2    CLR  R0
       C    *R1+,*R2+
       JEQ  SU3
       SETO R0
SU3    C    *R1+,*R2+
       JEQ  SU4
       SETO R0
SU4    MOVB R0,*R3+
       CI   R3,STCHG+11
       JNE  SU2
       BL   @FARCAL            the tiles each wanted stamp may cover
       DATA STBOX,>6006        (bank 3)
SU5    CLR  R8                 an entry that stays, whose tiles may meet a
       CLR  R3                 changing one's (shown or wanted), changes
SU6    MOVB @STCHG(R3),R0      too
       JNE  SU9
       MOV  R3,R1
       SLA  R1,2
       AI   R1,STBXN
       CLR  R4
SU7    MOVB @STCHG(R4),R0
       JEQ  SU8
       MOV  R4,R2
       SLA  R2,2
       AI   R2,STBXN
       BL   @STMEET
       JEQ  SU7Y
       AI   R2,STBXC-STBXN
       BL   @STMEET
       JNE  SU8
SU7Y   SETO R0
       MOVB R0,@STCHG(R3)
       SETO R8
       JMP  SU9
SU8    INC  R4
       CI   R4,11
       JNE  SU7
SU9    INC  R3
       CI   R3,11
       JNE  SU6
       MOV  R8,R8
       JNE  SU5
       LI   R1,STMRKS          none of the tiles written yet
SU9A   CLR  *R1+
       CI   R1,STMRKS+96
       JNE  SU9A
       BL   @STAPPL            the changing ones on, each tile over the
*                              old one in place (no blink, Nov 2026)
       LI   R9,STCUR           then off where no new tile came
SU10   MOV  R9,R0
       AI   R0,-STCUR
       SRL  R0,2
       MOV  R0,R1
       MOVB @STCHG(R1),R0
       JEQ  SU11
       MOV  *R9,R4
       JEQ  SU11
       CI   R4,>FFFF           (not shown: a new name table)
       JEQ  SU11
       BL   @STOFF
SU11   AI   R9,4
       CI   R9,STCUR+44
       JNE  SU10
       LI   R1,STNEW
       LI   R2,STCUR
SU12   MOV  *R1+,*R2+
       CI   R1,STNEW+44
       JNE  SU12
       LI   R1,STBXN           (their tiles)
       LI   R2,STBXC
SU13   MOV  *R1+,*R2+
       CI   R1,STBXN+44
       JNE  SU13
SUX    MOV  *R10+,R11
       RT

* STMEET: EQ when boxes R1 and R2 (column from, to, row from, to)
* meet. Changes R0.
STMEET CB   *R1,@1(R2)         from1 > to2
       JGT  SMN
       CB   *R2,@1(R1)         from2 > to1
       JGT  SMN
       CB   @2(R1),@3(R2)
       JGT  SMN
       CB   @2(R2),@3(R1)
       JGT  SMN
       CLR  R0
       MOV  R0,R0              (EQ)
       RT
SMN    SETO R0
       MOV  R0,R0              (NE)
       RT

* STTILES: R9 = an entry (stamp, place): R8 = its tile count, R4 = its
* first tile (after the header)
STTILS DECT R10
       MOV  R11,*R10
       LI   R1,STMBK
       MOV  *R9,R5
       LI   R2,STHDR
       LI   R6,6
       BL   @FARCR
       MOV  *R9,R4
       AI   R4,6
       MOV  @STHDR,R8
       MOV  *R10+,R11
       RT

* STNXT: read tile R4 into STREC, R7 = its name address (0: off the
* room: not drawn); R4 to the next tile
STNXT DECT R10
       MOV  R11,*R10
       LI   R1,STMBK
       MOV  R4,R5
       LI   R2,STREC
       LI   R6,4               (its pixels only when a new pattern needs
       BL   @FARCR             them, STTNEW)
       AI   R4,20
       CLR  R7
       MOV  @2(R9),R0          the place: row * 32 + column
       MOV  R0,R1
       ANDI R1,31
       MOVB @STREC,R3          the column (-1 for a desk's left edge)
       SRA  R3,8
       A    R3,R1
       JLT  SNX
       CI   R1,31
       JGT  SNX
       SRL  R0,5
       CLR  R3
       MOVB @STREC+1,R3        the row
       SWPB R3
       A    R3,R0
       CI   R0,19              rows 20-23: the text
       JGT  SNX
       SLA  R0,5
       A    R1,R0
       AI   R0,NTAB
       MOV  R0,R7
SNX    MOV  *R10+,R11
       RT

* STOFF: take stamp entry R9 (in STCUR) off: each of its tiles that
* still shows a stamp pattern gets the name under it back
STOFF  DECT R10
       MOV  R11,*R10
       BL   @STTILS
SO1    BL   @STNXT
       MOV  R7,R7
       JEQ  SO2
       BL   @STMBIT            a new tile there: it stays
       MOVB *R2,R2
       CZC  R0,R2
       JNE  SO2
       MOV  R7,R0              the name there
       BL   @VWRD2
       CLR  R1
       MOVB @VDPRD0,R1
       BL   @STUNP             a stamp pattern: one tile fewer shows it
       JNE  SO2                (not one: the name under it is there)
       MOV  R7,R0              the name under it
       AI   R0,BASEO
       BL   @VWRD2
       MOVB @VDPRD0,R1
       MOV  R7,R0
       BL   @VWADR
       MOVB R1,@VDPWD
SO2    MOV  R8,R0              TI: every 4th tile, a video frame due?
       ANDI R0,3               (keys, sprites, the sound's frames, Nov
       JNE  SO3                2026)
       BL   @FRMCHK
SO3    DEC  R8
       JNE  SO1
       MOV  *R10+,R11
       RT

* STUNP: R1 (high byte) = a name: if a stamp pattern, one tile fewer
* shows it (none: free, and the patterns made over it share no more)
* and EQ; else NE. Keeps R1.
STUNP  CI   R1,STFST*256
       JL   SUNN
       CI   R1,STLST*256
       JH   SUNN
       MOV  R1,R2
       SWPB R2
       AI   R2,-STFST
       CLR  R0
       MOVB @STSPR(R2),R0
       AI   R0,->100
       MOVB R0,@STSPR(R2)
       JNE  SUNY
       SLA  R2,1               free: what it shows no longer counts
       SETO @STKEY(R2)
       LI   R2,STKEY+1         nor do the patterns made over it
SUN1   CB   *R2,R1
       JNE  SUN2
       SETO @-1(R2)
SUN2   INCT R2
       CI   R2,STKEY+145
       JNE  SUN1
SUNY   CLR  R0
       MOV  R0,R0              (EQ)
       RT
SUNN   SETO R0
       MOV  R0,R0              (NE)
       RT

* STAPPL: stamp the entries that change (STCHG) as STNEW wants them
STAPPL DECT R10
       MOV  R11,*R10
       LI   R9,STNEW
STP1   MOV  *R9,R4
       JEQ  STP3
       MOV  R9,R1              its entry number
       AI   R1,-STNEW
       SRL  R1,2
       MOVB @STCHG(R1),R1
       JEQ  STP3
       BL   @STTILS
STP2   BL   @STNXT
       MOV  R7,R7
       JEQ  STP2A
       BL   @STTILE
STP2A  MOV  R8,R0              TI: every 4th tile, a video frame due?
       ANDI R0,3
       JNE  STP2B
       BL   @FRMCHK            (keys,
*                              sprites, the sound's frames: a footstep's
*                              noise ends on time while a big desk is
*                              stamped, Nov 2026)
STP2B  DEC  R8
       JNE  STP2
STP3   AI   R9,4
       CI   R9,STNEW+44
       JNE  STP1
       MOV  *R10+,R11
       RT

* STTILE: stamp tile STREC at name address R7. Keeps R4, R8, R9.
STTILE DECT R10
       MOV  R11,*R10
       MOV  R7,R0
       BL   @VWRD2
       CLR  R1
       MOVB @VDPRD0,R1         the name there
       DECT R10                (it shows on one tile fewer at the end)
       MOV  R1,*R10
       CI   R1,STFST*256       not a stamp pattern: the name under the
       JL   STT0               stamps, kept
       CI   R1,STLST*256
       JH   STT0
       BL   @STMBIT            a stamp pattern written in this pass (the
       MOVB *R2,R2             stamp below): over it; else the pattern
       CZC  R0,R2              of a stamp being replaced: over the name
       JNE  STT0B              under the stamps
       MOV  R7,R0
       AI   R0,BASEO
       BL   @VWRD2
       CLR  R1
       MOVB @VDPRD0,R1
       JMP  STT0B
STT0   MOV  R7,R0
       AI   R0,BASEO
       BL   @VWADR
       MOVB R1,@VDPWD
STT0B  MOVB @STREC+2,R3        the key: the tile's picture, the name
       MOVB R1,@WS+7           (R3 = picture * 256 + name)
       MOVB @STREC+2,R0        the pattern last made for this picture
       SRL  R0,8               (video memory >1F00 + picture): just
       AI   R0,STCACH          that? (Nov 2026: most tiles find their
       BL   @VWRD2             pattern here, without the search)
       CLR  R2
       MOVB @VDPRD0,R2
       SWPB R2
       CI   R2,72
       JHE  STT1S
       MOV  R2,R6
       SLA  R6,1
       C    @STKEY(R6),R3
       JEQ  STTSHC
STT1S  LI   R2,STKEY           a pattern that shows just that?
STT1   C    *R2+,R3
       JEQ  STTSH
       CI   R2,STKEY+144
       JNE  STT1
       LI   R2,STSPR           no: a free pattern
STT2   MOVB *R2+,R0
       JEQ  STTNEW
       CI   R2,STSPR+72
       JNE  STT2
       B    @STTZ              (none left: the tile stays as it is)
STTSH  AI   R2,-STKEY-2        shared: one more tile shows it
       SRL  R2,1
STTSHC AB   @ONE,@STSPR(R2)
       JMP  STTNM
STTNEW DEC  R2                 R2 = the pattern's number - STFST
       AI   R2,-STSPR
       MOVB @STREC+2,R0        (the last one made for this picture)
       SRL  R0,8
       AI   R0,STCACH
       BL   @VWADR
       SWPB R2
       MOVB R2,@VDPWD
       SWPB R2
       AB   @ONE,@STSPR(R2)
       MOV  R2,R6
       SLA  R6,1
       MOV  R3,@STKEY(R6)
       DECT R10
       MOV  R1,*R10
       DECT R10                the tile's pixels and colors (R4: after it)
       MOV  R2,*R10
       LI   R1,STMBK
       MOV  R4,R5
       AI   R5,-16
       LI   R2,STREC+4
       LI   R6,16
       BL   @FARCR
       MOV  *R10+,R2
       MOV  *R10,R1
       SRL  R1,5               the old pattern: name * 8
       MOV  R1,R0
       BL   @VWRD2
       LI   R3,STBUF
       LI   R0,8
STT3   MOVB @VDPRD0,*R3+
       DEC  R0
       JNE  STT3
       MOV  R1,R0              its colors
       AI   R0,CTAB
       BL   @VWRD2
       LI   R0,8
STT4   MOVB @VDPRD0,*R3+
       DEC  R0
       JNE  STT4
       MOV  R2,R0              the new pattern: old OR stamp
       AI   R0,STFST
       SLA  R0,3
       BL   @VWADR
       LI   R3,STBUF
       LI   R1,STREC+4
       LI   R0,8
STT5   MOVB *R3+,R6
       SOCB *R1,R6
       MOVB R6,*R1+            (kept for the other thirds)
       MOVB R6,@VDPWD
       DEC  R0
       JNE  STT5
       MOV  R2,R0              the new colors
       AI   R0,STFST
       SLA  R0,3
       AI   R0,CTAB
       BL   @VWADR
       LI   R0,8
STT6   MOVB *R3+,R6            old color, or the stamp's color over the
       MOVB *R1+,R13           old background
       JEQ  STT7
       ANDI R6,>0F00
       SOCB R13,R6
STT7   MOVB R6,@VDPWD
       DEC  R0
       JNE  STT6
       MOV  R2,R0              TI: the pattern in the 2nd and 3rd thirds
       AI   R0,STFST           too (redraw.asm P3W; the real 9918A
       SLA  R0,3               shows sprites 8-31 again lower down with
       LI   R1,STREC+4         one pattern table, Greg's TI, Dec 2026)
       BL   @FARCAL
       DATA P3W,>6006
       MOV  *R10+,R1
STTNM  MOV  *R10+,R1           the name: the pattern; a stamp pattern
       DECT R10                it covers shows on one tile fewer
       MOV  R2,*R10
       BL   @STUNP
       BL   @STMBIT            (written in this pass)
       SOCB R0,*R2
       MOV  *R10+,R2
       MOV  R7,R0
       BL   @VWADR
       AI   R2,STFST
       SWPB R2
       MOVB R2,@VDPWD
STTY   MOV  *R10+,R11
       RT
STTZ   INCT R10
       JMP  STTY

* STMBIT: name address R7's mark (a new tile written there in this
* pass): R2 = its byte in STMRKS, R0 high = its bit. Changes R3.
STMBIT MOV  R7,R2
       AI   R2,-NTAB
       MOV  R2,R3
       ANDI R3,7
       SRL  R2,3
       AI   R2,STMRKS
       MOVB @STBITS(R3),R0
       ANDI R0,>FF00
       RT
STBITS BYTE >80,>40,>20,>10,>08,>04,>02,>01


* STLIST: the stamps the room wants (STNEW: 11 x stamp, place = the
* cell's tile row 2r * 32 + tile column 4c (+2); 0 = none): the 8
* object slots, then the exit door, its bars, the placed bomb. R0 <> 0
* when they differ from the ones shown (STCUR).
STLIST DECT R10
       MOV  R11,*R10
       LI   R1,STNEW
       LI   R2,22
STL0   CLR  *R1+
       DEC  R2
       JNE  STL0
       CLR  R0
       MOVB @C_ROOM_INDEX,R0
       SWPB R0
       C    R0,@ROOMNO
       JEQ  STL1
       B    @STCMP
STL1   MOV  @CURBAS,R5
       AI   R5,>80
       LI   R1,STNEW
STA1   CLR  R0
       MOVB *R5,R0
       ANDI R0,>F000
       CLR  R6                 R6 = tile column offset
       CLR  R2
       MOVB @1(R5),R2          R2 = the cell
       CI   R0,>4000
       JNE  STA1A
       LI   R4,STBODY          a body (loc_121)
       JMP  STA4
STA1A  CI   R0,>6000
       JNE  STA1B
       LI   R4,STBPD           the bulletproof door (vd0b, picture 8)
       JMP  STA4
STA1B  CB   @C_ROOM_INDEX,@C_V4DC   the others not in room V4DC
       JEQ  STANX              (loc_124, some_proc3, vc82)
       CI   R0,>2000
       JNE  STA2
       LI   R4,STCL0           a closet: open, or shut (v59b set)
       MOVB @4(R5),R0
       JEQ  STA4
       LI   R4,STCL1
       JMP  STA4
STA2   CI   R0,>5000
       JNE  STA2A
       CLR  R3                 a desk: picture v59b (sub_28)
       MOVB @4(R5),R3
       SWPB R3
       CI   R3,6
       JH   STANX
       SLA  R3,1
       MOV  @STDSKT(R3),R4
       JMP  STA4
STA2A  CI   R0,>3000
       JNE  STANX
       LI   R4,STAL0           the alarm box: 7Eh, 7Fh while it rings,
       MOVB @C_V4F3,R0         every other pass none
       JEQ  STA3
       LI   R4,STAL1
       MOVB @2(R5),R0
       ANDI R0,>0100
       JNE  STANX
STA3   MOV  R2,R0              16 pixels on in columns 4-7
       ANDI R0,>0400
       JEQ  STA4
       LI   R6,2
STA4   BL   @STPUT
STANX  AI   R1,4
       AI   R5,16
       CI   R1,STNEW+32
       JNE  STA1
       CLR  R2                 the exit door (draw_screen) and its
       MOVB @C_V4D5,R2         bars (sub_33)
       CI   R2,72*256
       JHE  STB1
       LI   R4,STDOOR           (or the sign over it: up or down)
       MOV  @DSIGN,R0
       JEQ  STB0
       LI   R4,STSGUP
       CI   R0,>6A
       JEQ  STB0
       LI   R4,STSGDN
STB0   CLR  R6
       BL   @STPUT
       AI   R1,4
       CLR  R0
       MOVB @C_V961,R0
       JEQ  STB2
       CI   R0,>0700
       JH   STB2
       SRL  R0,7
       MOV  R0,R3
       MOV  @STBART-2(R3),R4
       BL   @STPUT
STB2   AI   R1,-4
STB1   LI   R1,STNEW+40
       MOVB @C_BOMB_SET,R0     the placed bomb in this room
       ANDI R0,>0100
       JEQ  STCMP
       CB   @C_V4F5,@C_ROOM_INDEX
       JNE  STCMP
       CLR  R2
       MOVB @C_V4F6,R2
       CI   R2,72*256
       JHE  STCMP
       LI   R4,STBOMB
       CLR  R6
       MOVB @C_V4DF,R0
       JNE  STB3
       LI   R6,2
STB3   BL   @STPUT
STCMP  LI   R1,STNEW
       LI   R2,STCUR
       CLR  R0
STC1   C    *R1+,*R2+
       JEQ  STC2
       SETO R0
STC2   CI   R1,STNEW+44
       JNE  STC1
       MOV  *R10+,R11
       RT
* STPUT: entry R1 = stamp R4 at cell R2 (high byte or word), column
* offset R6
STPUT  MOV  R2,R0
       CI   R0,>FF
       JLE  STP0
       SWPB R0
       ANDI R0,>00FF
STP0   CI   R0,72
       JHE  STPX
       MOV  R4,*R1
       MOV  R0,R7
       ANDI R7,>78             r * 8 (rows 0-8)
       SLA  R7,3               (2r) * 32
       ANDI R0,7
       SLA  R0,2
       A    R0,R7
       A    R6,R7
       MOV  R7,@2(R1)
STPX   RT

* VWRD2: set the VDP read address to R0
VWRD2  SWPB R0
       MOVB R0,@VDPWA
       SWPB R0
       MOVB R0,@VDPWA
       RT

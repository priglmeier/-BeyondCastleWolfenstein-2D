*****************************************************************
* Screen calls (bcw-rust: draw.rs, core.rs)
*
* The original draws into CGA memory. These routines keep every
* effect on the game state and registers exactly as the original
* (positions, pointers, the cursor); the TI pictures are drawn by
* the TI screen layer (tiles and sprites), not here.
*****************************************************************

CLSSP  BYTE ' '
       EVEN
* CLS (cls): clear the screen.  On the TI: the tile screen is
* cleared and the sprites are hidden.
CLS    SETO @STRCLR            no stamps to take off (stamps.asm)
       LI   R0,STCUR           none shown: all 11 entries, so each one
       LI   R7,22              the room wants is put on again (a room
CLS0   SETO *R0+               drawn again after the wall flash, Greg)
       DEC  R7
       JNE  CLS0
       CLR  @NSPRT             no sprites: PUTSPR, which runs every
       CLR  @CHN               video frame, shows none until the next
       CLR  @BADGT             room is drawn
       CLR  @LIVE              (FRMUPD stops rebuilding them)
       LI   R0,>5800           name table >1800, write
       SWPB R0
       MOVB R0,@VDPWA
       SWPB R0
       MOVB R0,@VDPWA
       LI   R7,768
       CLR  R0
CLS1   MOVB R0,@VDPWD
       DEC  R7
       JNE  CLS1
       MOV  @SATSH,R0          the sprite table shown: end of list
       ORI  R0,>4000
       SWPB R0
       MOVB R0,@VDPWA
       SWPB R0
       MOVB R0,@VDPWA
       LI   R0,>D000
       MOVB R0,@VDPWD
       CLR  @NSPRT
       LI   R0,>AF60           the status rows' shadow (text.asm SHADOW)
       LI   R7,160
CLS2   MOVB @CLSSP,*R0+
       DEC  R7
       JNE  CLS2
       LI   R6,>4000
       CLR  R1
       CLR  R3
       RT

* LOCATE (locate): cursor to row DH, column DL
LOCATE MOV  R4,@TICUR
       LI   R0,>0200
       MOVB R0,R1              AH = 2
       RT

*---------------------------------------------------------------
* PUTSP (put_sprite): erase a block: CH = text rows, CL = words
* per scan line, from DI + DX
*---------------------------------------------------------------
PUTSP  CLR  R1
       CLR  R7
       MOVB R3,R7
       SLA  R7,3               R7 high = CH x 8 (scan lines)
       MOV  R3,R8
       ANDI R8,>00FF           words
       A    R4,R6              DI + DX
PSPL   AI   R6,>2000
       CI   R6,>4000
       JL   PSPN
       AI   R6,->3FB0
PSPN   AI   R7,->0100
       MOV  R7,R7
       JNE  PSPL
       MOV  R8,R3
       ANDI R2,>FF00           BL = 0
       RT

*---------------------------------------------------------------
* DRAW2S (draw2screen): glyph AL at DI + DX, then DX += 2 (to the
* next cell row at the right edge, or for glyph 0Dh)
*---------------------------------------------------------------
DRAW2S CLR  R0
       MOVB @WS+3,R0
       CI   R0,>0D00
       JEQ  D2NL
       SWPB R0
       SLA  R0,4
       AI   R0,>1387->E0       glyph address in the original (v11A4)
       MOV  R0,R1
       INCT R4
       CI   R4,>50
       JEQ  D2NL
       B    @CLRCF
D2NL   MOVB @C_XPOS+1,R4       DX = xpos
       MOVB @C_XPOS,@DL
       AI   R6,320             next cell row
       B    @CLRCF

*---------------------------------------------------------------
* PUTGFX (put_gfx): draw picture SI (index into gfxTable)
*---------------------------------------------------------------
PUTGFX DECT R10
       MOV  R11,*R10
       MOVB @C_GFX_TABLE+1(R5),R7   SI = the picture's glyph list
       MOVB @C_GFX_TABLE(R5),@WS+15
       MOV  R7,R5
       JMP  PGFX1
PGFXL  BL   @DRAW2S
PGFX1  MOVB @>2000(R5),@WS+3   AL = the next glyph
       INC  R5
       MOVB @WS+3,R0
       JNE  PGFXL
       MOV  *R10+,R11
       RT

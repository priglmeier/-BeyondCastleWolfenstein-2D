*****************************************************************
* Sound calls (bcw-rust: sound.rs)
*
* The TI has no Sound Blaster, so the game takes the original's
* PC-speaker paths (flags: NOSB, set at start-up). The game state
* (the noise generator, click timing) follows the original
* exactly; the sound itself goes to the TI sound chip (SPKTGL).
*****************************************************************

* SPKTGL (speaker_toggle): flip the speaker (no game state). The TI
* sound chip cannot follow single speaker pulses, so the TI sounds
* come from the routines above it: SPKHL (tones), SPKSHT (footsteps),
* GUNSND (shots, crashes) and CHKALM (the alarm siren).
SPKTGL MOVB @C_SOUND_ENABLED,R0
       RT

* SBPRES: zero flag set (EQ) when there is no Sound Blaster
SBPRES C    @C_SBBASE,@MINUS1
       RT
MINUS1 DATA >FFFF

*---------------------------------------------------------------
* LOC641 (loc_641): nine speaker pulses from the shift-register
* noise generator. R7 = pitch mask, R8 = bits always set.
*---------------------------------------------------------------
LOC641 DECT R10
       MOV  R11,*R10
       MOVB R7,@C_V4791+1
       MOVB @WS+15,@C_V4791
       MOVB R8,@C_V4793+1
       MOVB @WS+17,@C_V4793
       LI   R9,9
L641L  BL   @SPKTGL
       MOVB @C_V478D+1,R1      AX = v478D
       MOVB @C_V478D,@WS+3
       MOV  R1,R13
       SRC  R13,1
       MOVB R13,@C_V478D+1     v478D = v478D ror 1
       MOVB @WS+27,@C_V478D
       MOVB @C_V478F+1,R14
       MOVB @C_V478F,@WS+29
       SRC  R14,1
       MOVB R14,@C_V478F+1     v478F = v478F ror 1
       MOVB @WS+29,@C_V478F
       SRC  R1,1
       MOV  R1,R1
       JGT  L641A
       JEQ  L641A
       MOV  R14,R14
       JGT  L641A
       JEQ  L641A
       ORI  R1,>0010
L641A  XOR  R13,R1
       MOVB R1,@C_V478D+1
       MOVB @WS+3,@C_V478D
       DEC  R9
       JNE  L641L
       CLR  R3
       MOV  *R10+,R11
       RT

* SPKHI / SPKLO (speaker_high / speaker_low): AL = pitch mask
SPKHI  CLR  R8
       JMP  SPKHL
SPKLO  CLR  R8
       MOVB @WS+3,@WS+17
       INC  R8
SPKHL  DECT R10
       MOV  R11,*R10
       DECT R10
       MOV  R1,*R10
       DECT R10
       MOV  R2,*R10
       CLR  R7
       MOVB @WS+3,@WS+15       R7 = AL
       MOV  R7,R13             TI: a short tone for the pitch mask
       SLA  R13,2
       AI   R13,>40
       MOV  R8,R8
       JEQ  SPKH1
       SLA  R13,1              speaker_low: an octave lower
SPKH1  LI   R14,3
       BL   @SNDTON
       BL   @LOC641
       MOV  *R10+,R2
       MOV  *R10+,R1
       MOV  *R10+,R11
       RT

* DOSPK (do_speaker)
DOSPK  DECT R10
       MOV  R11,*R10
       LI   R0,>FF00           TI: the lock's click comes first: the noise
       MOVB R0,@SOUND          off, and the guards' footsteps quiet for
       LI   R0,20              20 frames (Greg, Nov 2026)
       MOV  R0,@PRIOFR
       LI   R0,25*256
       MOVB R0,@WS+3
       BL   @SPKLO
       LI   R0,64*256
       MOVB R0,@WS+3
       BL   @SPKLO
       MOV  *R10+,R11
       RT

* SPKSHT (speaker_short): a footstep click
SPKSHT DECT R10
       MOV  R11,*R10
       MOV  @TONEON,R0         TI: a footstep (short white noise), unless
       JNE  SPKS1              a tone sounds (the lock's click, the siren:
       MOV  @PRIOFR,R0         they come first) or the player's sound
       JNE  SPKS1              keeps them quiet (PRIOFR)
       LI   R13,>E500
       LI   R14,1
       BL   @SNDNOI
SPKS1
       BL   @SPKTGL
       BL   @SPKTGL
       CLR  R0
       MOVB @C_SPEAKER_DELAY,R0
       SLA  R0,1
       MOVB R0,@C_SPEAKER_DELAY
       BL   @SPKTGL
       MOV  *R10+,R11
       RT

* FOOTST (footstep), PLYCLK (play_click), CRASHS (crash_sound),
* GUNSND (fire_gun_sound): the speaker versions
FOOTST DECT R10
       MOV  R11,*R10
       BL   @SBPRES
       JNE  FSTX               (a Sound Blaster: sample only)
       BL   @SPKSHT
FSTX   MOV  *R10+,R11
       RT

PLYCLK DECT R10
       MOV  R11,*R10
       BL   @SBPRES
       JNE  PCKX
       BL   @DOSPK
PCKX   MOV  *R10+,R11
       RT

CRASHS JMP  GUNSND             the same burst of noise
GUNSND DECT R10
       MOV  R11,*R10
       BL   @SBPRES
       JNE  GSX
       LI   R13,>E400          TI: a gunshot / crash (white noise)
       LI   R14,6
       BL   @SNDNOI
       LI   R0,8               (footsteps must not cut it short)
       MOV  R0,@PRIOFR
       BL   @SPKNOI
GSX    MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* SPKNOI (speaker_noise): the crash / gunshot burst
*---------------------------------------------------------------
SPKNOI DECT R10
       MOV  R11,*R10
       DECT R10
       MOV  R1,*R10
       DECT R10
       MOV  R2,*R10
       LI   R9,NOISEQ
SNLP   MOVB *R9+,R0            pitch mask (0 = done)
       JEQ  SNEND
       MOVB R0,@WS+3
       MOVB *R9+,R0            1 = low, 0 = high
       DECT R10
       MOV  R9,*R10
       MOVB R0,R0
       JEQ  SNHI
       BL   @SPKLO
       JMP  SNNX
SNHI   BL   @SPKHI
SNNX   MOV  *R10+,R9
       JMP  SNLP
SNEND  MOVB @C_CPU_TYPE,R0
       JNE  SN2
       LI   R0,>FF00
       MOVB R0,@WS+3
       BL   @SPKLO
       LI   R0,>FF00
       MOVB R0,@WS+3
       BL   @SPKHI
SN2    LI   R0,>E000
       MOVB R0,@BL
       LI   R0,>0200
       MOVB R0,@WS+3
       BL   @SUB140
       MOV  *R10+,R2
       MOV  *R10+,R1
       MOV  *R10+,R11
       RT
NOISEQ BYTE >1F,1,>1F,0,>3F,1,>3F,0,>7F,1,>7F,0,>7F,0,0
       EVEN

*---------------------------------------------------------------
* SUB140 (sub_140): AL = rounds of a toggling loop
*---------------------------------------------------------------
SUB140 DECT R10
       MOV  R11,*R10
       MOVB @WS+3,@C_V4795
       MOVB @BL,R7             R7 high = bl
       MOVB R7,@C_V4796
       LI   R8,>FF00           R8 high = cl
S140L  AI   R7,->0100
       MOVB R7,R0
       JNE  S140A
       BL   @SPKTGL
S140A  AI   R8,->0100
       MOVB R8,R0
       JNE  S140L
       MOVB @C_V4795,R0
       AI   R0,->0100
       MOVB R0,@C_V4795
       JNE  S140L
       MOVB R7,@BL
       MOVB R8,@CL
       MOV  *R10+,R11
       RT

* CHPTCH (change_pitch): randomise the death scream
CHPTCH DECT R10
       MOV  R11,*R10
       DECT R10
       MOV  R1,*R10
       BL   @FARCAL
       DATA GETRND,>6000       (bank 0)
       MOV  R0,R7
       ANDI R7,>0F             n
       SWPB R7
       MOVB @C_PITCH,R8
       AB   R7,R8              pitch + n
       ANDI R0,>10
       JEQ  CHP1
       SB   R7,R8              down: pitch - n (twice in all)
       SB   R7,R8
CHP1   MOVB R8,@C_PITCH
       MOV  *R10+,R1
       MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* GALERT (guard_alert): play the next queued voice or message
*---------------------------------------------------------------
GALERT DECT R10
       MOV  R11,*R10
GALL   MOVB @C_V4789+1,R2      BX = the queue's read index
       MOVB @C_V4789,@BL
       C    @C_V4787,@C_V4789  (both little-endian words)
       JEQ  GALX
       MOVB @C_V4764(R2),@WS+3
       INC  R2
       ANDI R2,>1F
       MOVB R2,@C_V4789+1
       MOVB @BL,@C_V4789
       CLR  R0
       MOVB @WS+3,R0
       JLT  GALDLY
       SWPB R0
       MOV  R0,R1              AX = DI = the voice
       MOV  R0,R6
       JMP  GALV
GALDLY ANDI R0,>7F00           a delay selector: speakerDelay2
       SWPB R0
       MOV  R0,R1
       MOV  R0,R6
       MOVB @C_V4750(R6),@C_SPEAKER_DELAY2
       JMP  GALL
GALV   CLR  R2
       MOVB @C_V479B(R6),@BL   the voice's message
       MOVB @BL,R0
       JEQ  GALSPK
       DECT R10
       MOV  R2,*R10
       DECT R10
       MOV  R6,*R10
       CLR  R4
       LI   R6,>1CC0
       LI   R3,>0128
       BL   @FARCAL            (bank 1)
       DATA PUTSP,>6002
       LI   R4,>1708
       BL   @FARCAL            (bank 1)
       DATA LOCATE,>6002
       LI   R0,>1700
       BL   @FARCAL
       DATA TTCLR,>6004        (bank 2)
       MOV  *R10+,R6
       MOV  *R10+,R2
       DECT R10
       MOV  R6,*R10
       BL   @FARCAL
       DATA PRTMSG,>6004       "Stop !", "Heil !", ...
       MOV  *R10+,R6
GALSPK MOV  @LIVE,R0          TI: the room's objects drawn first, so the
       JEQ  GALS1              generals salute as they say Heil (the PC
       DECT R10                draws them in the pass, before its
       MOV  R6,*R10            voice; the TI's stamps waited for the
       BL   @STUPD             pass's end, Greg, Nov 2026)
       MOV  *R10+,R6
GALS1
       BL   @SNDOFF            (a footstep's noise must not hiss on under
       MOV  R6,R13             the voice, Nov 2026)
*                              TI: the voice from data/voices, if there
       BL   @VOICE
       BL   @FARCAL            (bank 3)
       DATA VOXTIM,>6006
       MOVB @C_SPEAKER_DELAY2+1,R5   speakerOnly: SI = speakerDelay2
       MOVB @C_SPEAKER_DELAY2,@WS+11
       MOV  R6,R7
       SLA  R7,1
       MOV  @VEND(R7),R6       DI = where the voice ends
       LI   R0,>FF00
       MOVB R0,@DL             DL = FFh
       CLR  R3
GAL631 LI   R0,>0100           loc_631: swallow extra fire keys
       MOVB R0,R1
       BL   @FARCAL
       DATA INT16P,>6004
       MOVB @FZF,R0
       JNE  GALX
       CLR  R0
       MOVB @WS+3,R0
       CI   R0,>6C00           'l'
       JNE  GALX
       SB   R1,R1
       BL   @FARCAL
       DATA INT16G,>6004
       JMP  GAL631
GALX   MOV  *R10+,R11
       RT


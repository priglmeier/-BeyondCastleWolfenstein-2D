# Translation status

The Rust port has about 285 routines (about 5,900 lines). Each translated
routine is checked against calls recorded in the Rust port
(`test/record_traces.py`): during the attract-mode demo, during three
random games, and in direct calls from 9 saved game states with varied
registers (directions in AL are real ones from the game's list; guard
routines are called for slots that hold guards). "Checked" means every recorded call matched.

## Translated

| Rust routine | TI routine | File | Status |
|---|---|---|---|
| `get_rand` | `GETRND` | main.asm | Checked (bunker builds) |
| `get_rand_bits` | `RBITS` | main.asm | Checked (bunker builds) |
| `loc_347` (new bunker) | `LOC347` | main.asm | Checked: 3 bunkers, all 16 KB |
| `sub_89`, `sub_90`, `sub_91`, `sub_92`, `sub_93` | `SUB89` - `SUB93` | main.asm | Checked (bunker builds) |
| `restore_variables`, `reset_vars` | `RESTV`, `RESETV` | main.asm | Checked (bunker builds) |
| `set_defaults`, `assign_keys_n_passes` | `SETDEF`, `ASSIGN` | main.asm | Checked (bunker builds) |
| `decode_bcd` | `DECBCD` | rooms.asm | Checked |
| `sub_24` | `SUB24` | rooms.asm | Checked |
| `load_room_data` | `LOADRM` | rooms.asm | Checked |
| `save_room_data` | `SAVERM` | rooms.asm | Checked |
| `sub_76` | `SUB76` | rooms.asm | Checked |
| `sub_77` | `SUB77` | rooms.asm | Checked |
| `sub_78` | `SUB78` | rooms.asm | Checked |
| `sub_79` | `SUB79` | rooms.asm | Checked |
| `sub_80` | `SUB80` | rooms.asm | Checked |
| `sub_81` | `SUB81` | rooms.asm | Checked |
| `sub_75` | `SUB75` | rooms.asm | Checked |
| `get_screen_pos` | `GETSCR` | logic.asm | Checked |
| `holster` | `HOLSTR` | logic.asm | Checked |
| `loc_47` | `LOC47` | logic.asm | Checked |
| `set_health` | `SETHLT` | logic.asm | Checked |
| `sub_104` | `SUB104` | logic.asm | Checked |
| `sub_120` | `SUB120` | logic.asm | Checked |
| `sub_123` | `SUB123` | logic.asm | Checked |
| `sub_126` | `SUB126` | logic.asm | Checked |
| `sub_130` | `SUB130` | logic.asm | Checked |
| `sub_141` | `SUB141` | logic.asm | Checked |
| `sub_153` | `SUB153` | logic.asm | Checked |
| `xlat_dir` | `XLATD` | logic.asm | Checked |
| `add_marks` | `ADDMRK` | logic.asm | Checked |
| `rand5bits` | `RAND5` | logic.asm | Checked |
| `save_variables` | `SAVEV` | logic.asm | Checked |
| `clear_health` | `CLRHLT` | logic.asm | Checked |

| `check_0thru9` | `CHK09` | logic.asm | Checked |
| `loc_173`, `loc_193`, `loc_264`, `loc_289` | `LOC173`, `LOC193`, `LOC264`, `LOC289` | logic.asm | Checked |
| `loc_432`, `loc_537`, `loc_545`, `loc_548` | `LOC432`, `LOC537`, `LOC545`, `LOC548` | logic.asm | Checked |
| `no_aidkits`, `no_daggers`, `no_toolkits` | `NOAID`, `NODAG`, `NOTOOL` | logic.asm | Checked |
| `queue` | `QUEUE` | logic.asm | Checked |
| `sub_114`, `sub_118` | `SUB114`, `SUB118` | logic.asm | Checked |
| `sub_34`, `sub_35`, `sub_36` | `SUB34`, `SUB35`, `SUB36` | logic.asm | Checked |
| `sub_55`, `sub_71`, `sub_72`, `sub_73` | `SUB55`, `SUB71`, `SUB72`, `SUB73` | logic.asm | Checked |
| `loc_531`, `sub_107`, `sub_119` | `LOC531`, `SUB107`, `SUB119` | logic.asm | Checked |
| `loc_74`, `sub_144` | `LOC74`, `SUB144` | logic.asm | Checked |
| `sub_115` (can a guard see the player) | `SUB115` | logic.asm | Checked |
| `sub_127` (can a guard take its next step) | `SUB127` | logic.asm | Checked |
| `loc_501` (line of sight, cell by cell) | `LOC501` | logic.asm | Checked |
| `v450b` (a guard gives up the chase) | `V450B` | logic.asm | Checked |
| `check_key` | `CHKKEY` | logic.asm | Checked |
| `sub_108` (where an SS man comes in) | `SUB108` | logic.asm | Checked |
| `sub_129` (guard path finding) | `SUB129` | logic.asm | Checked |
| `col_detect`, `sub_122` (line of sight from a guard's row) | `COLDET`, `SUB122` | logic.asm | Checked |
| `loc_513` (a guard starts hunting) | `LOC513` | logic.asm | Checked |
| `loc_518` (a guard notices the player) | `LOC518` | logic.asm | Checked |
| `sub_113` (can a guard see the player) | `SUB113` | logic.asm | Checked |
| `sub_111` (can a guard see the player: ahead, aside, back) | `SUB111` | logic.asm | Checked |

| bribe_guard | BRIBE | actions.asm | Checked |
| full_inventory | FULINV | actions.asm | Checked |
| set_bomb | SETBMB | actions.asm | Checked |
| shoot | SHOOT | actions.asm | Checked |
| fire_gun | FIREGN | actions.asm | Checked |
| dead_guy (and asdfg) | DEADGY, ASDFG | actions.asm | Checked |
| loc_571 (guard becomes a body, loc_121) | LOC571 | actions.asm | Checked |
| loc_575, loc_595 | LOC575, LOC595 | actions.asm | Checked |
| loc_156 (a closet was shot) | LOC156 | actions.asm | Checked |
| loc_170, open_closet | LOC170, OPENCL | actions.asm | Checked (demo and walks; not in direct calls) |
| blast | BLAST | actions.asm | Checked |
| loc_634 | LOC634 | actions.asm | Works: 50 ticks, then back to the title |
| some_proc (the guard's turn) | SOMEPR | guardturn.asm | Checked |
| sub_124 | SUB124 | guardturn.asm | Checked |
| loc_462, loc_465, loc_466, loc_467 | LOC462, LOC465, LOC466, LOC467 | guardturn.asm | Checked |
| loc_471, loc_451, loc_452 | LOC471, LOC451, LOC452 | guardturn.asm | Checked |
| loc_472, loc_477 | LOC472, LOC477 | guardturn.asm | Checked |
| shooting_guard | SHOTG | guardturn.asm | Checked |
| captured, caught | CAPTRD, CAUGHT | guardturn.asm | Translated (end in loc_634) |

| call_code (the original's code-address tables) | CALLCD | redraw.asm | Checked (through the routines below) |
| refresh_screen | REFRSH | redraw.asm | Checked |
| draw_screen | DRWSCR | redraw.asm | Checked |
| sub_22 | SUB22 | redraw.asm | Checked |
| sub_26 / loc_110 | SUB26 | redraw.asm | Checked |
| sub_50 / loc_196 | SUB50, LOC196 | redraw.asm | Checked (direct calls) |
| v3a84, vd1e, vc82, some_proc3, loc_121 | V3A84, VD1E, VC82, SPROC3, LOC121 | redraw.asm, actions.asm | Checked |
| v1ed2 | V1ED2 | redraw.asm | Checked |
| actionbranch | ACTBR | redraw.asm | Checked |
| loc_299, loc_305-loc_312 | LOC299, LOC305-LOC312 | exits.asm | Checked |
| end_of_game | ENDGM, TIWRAP | exits.asm, text.asm | Works: skill level, the telegram reflowed for 32 columns, Return to the title (the PC's end picture first after a win, unless a game is saved) |

| v455a (an officer's turn), loc_590, loc_593, loc_573 | V455A, LOC590, LOC593 | officers.asm | Checked |
| sub_105, sub_106 (a new guard comes in) | SUB105, SUB106 | officers.asm | Translated (the Rust port loops forever on made-up states, so not in direct calls) |
| print_secret_message, v46ea, loc_598 | PSECM, V46EA, LOC598 | officers.asm | Checked |
| v1e88 (a body each turn), loc_228, some_proc2 | V1E88, LOC228, SPROC2 | officers.asm | Checked |
| main_loop_iter | MAINLP (MLOOP runs it) | mainloop.asm | Checked in the demo; in the walks through its parts (the test cannot hand over the key read inside) |
| sub_18 (the exit door) | SUB18 | mainloop.asm | Checked (direct calls) |
| print_bombtime, loc_999, loc_8999 | PRTBMB | mainloop.asm | Checked |
| detonate_bomb | DETBMB | mainloop.asm | Checked |
| check_alarm, no_alarm, test_fire_button | CHKALM, NOALM, TSTFIR | mainloop.asm | Checked (TI: NOALM's waits end early on input, steps stay 10 ticks apart) |
| kybd_joystick, joystick_init | KYBDJS, JOYINI | mainloop.asm | Checked in the demo (recorded keys); JOYINI reads TI joystick 1 (test/test_joystick.py) |
| check_bribe_key | CHKBRB | mainloop.asm | Checked |
| sub_25, loc_49 | SUB25, LOC49 | mainloop.asm | Checked |
| sub_58, v4370, v1d83, loc_298, sub_134 | SUB58, V4370, V1D83, LOC298, SUB134 | mainloop.asm, actions.asm | Checked (sub_58, v4370) |
| q_inventory, reset_timer, first_aid, switch_weapons | QINV, RSTTMR, FSTAID, SWWEAP | mainloop.asm | Checked |
| do_search | DOSRCH | mainloop.asm | Checked |
| quit_n_reboot, save_game_file | QUITNR, SAVEGM, PACK | mainloop.asm, save.asm | Works: test/test_save.py (the packed save matches tools/pack.py) |

| search_results, count_bits | SRCHRS, CNTBIT | search.asm | Checked |
| loc_265, clear_inventory | LOC265, CLRINV | search.asm | Checked |
| search_or_body_move (search, open, drag a body) | SBMOVE | search.asm | Checked |
| unlock_door, force_open_door | UNLOCK, FORCED | search.asm | Checked |
| loc_253, loc_260, get_or_drop | LOC253, LOC260, GETDRP | search.asm | Checked |
| loc_174 (the alarm box) | LOC174 | search.asm | Checked |
| v2d1c, v2d5b, v2d85, v2ddb, v2da8 (closet contents) | V2D1C, V2D5B, V2D85, V2DDB, V2DA8 | search.asm | Checked |

| loc_411 (the title) | TITLE, TTICK | start.asm | Works (text title, about 5.5 s, then the demo) |
| loc_8 (start a game or the demo) | LOC8 | start.asm | Works: the demo and menu option C run the main loop |
| new_game_prep (the demo, the menu A-D) | NGPREP | start.asm | Works for A, B, C, D and the demo |
| load_saved_game | LOADSV | save.asm | Works: menu D resumes the saved bunker byte for byte |
| draw_selection_border | DRWSEL, TIBOX | start.asm | Works: the CGA box calls are kept; the TI box is drawn by TIBOX |

## Screen calls (state kept exactly, TI drawing separate)

| Rust routine | TI routine | File | Status |
|---|---|---|---|
| `cls` | `CLS` | screen.asm | Checked |
| `locate` | `LOCATE` | screen.asm | Checked |
| `put_sprite` | `PUTSP` | screen.asm | Checked |
| `draw2screen` | `DRAW2S` | screen.asm | Checked |
| `put_gfx` | `PUTGFX` | screen.asm | Checked (demo calls) |

## Sound calls (speaker paths, state kept exactly)

| Rust routine | TI routine | File | Status |
|---|---|---|---|
| `speaker_high`, `speaker_low` (`loc_641` noise generator) | `SPKHI`, `SPKLO`, `LOC641` | sound.asm | Checked |
| `speaker_short`, `footstep`, `play_click`, `do_speaker` | `SPKSHT`, `FOOTST`, `PLYCLK`, `DOSPK` | sound.asm | Checked |
| `crash_sound`, `fire_gun_sound`, `speaker_noise` | `CRASHS`, `GUNSND`, `SPKNOI` | sound.asm | Checked |
| `sub_140`, `change_pitch` | `SUB140`, `CHPTCH` | sound.asm | Checked |

| `guard_alert` (voices, phrases) | `GALERT` | sound.asm | Checked |

## Items, health, weapons (items.asm)

| Rust routine | TI routine | Status |
|---|---|---|
| `adjust_health`, `first_aid`, `get_marks` | `ADJHLT`, `FIRSTA`, `GETMRK` | Checked |
| `loc_182`, `loc_294`, `multiple_items_found`, `print_search` | `LOC182`, `LOC294`, `MULTIF`, `PRTSRC` | Checked |
| `sub_135`, `sub_19`, `sub_20`, `sub_5`, `sub_68` | `SUB135`, `SUB19`, `SUB20`, `SUB5`, `SUB68` | Checked |
| `switch_weapons`, `v4730` | `SWITCH`, `V4730` | Checked |
| `loc_296`, `bad_paintings`, `cant_get`, `cant_read`, `print_owner` | `LOC296`, `BADPNT`, `CANTGT`, `CANTRD`, `PRTOWN` | Checked |
| `alarmboxstuff`, `loc_180`, `pickup_item` | `ALARMB`, `LOC180`, `PICKUP` | Checked |
| `v2ca2`, `v2dfe`, `v2e1f`, `reset_timer` | `V2CA2`, `V2DFE`, `V2E1F`, `RESETT` | Checked |
| `print_closet_contents`, `v4741` | `PRTCLC`, `V4741` | Checked (direct calls; v4741 with DI 0-15, its messages) |

## Keyboard and text

| Rust routine | TI routine | File | Status |
|---|---|---|---|
| `int16_peek`, `int16_get`, `getakey` | `INT16P`, `INT16G`, `GETAKY` (TI scan: `KSCAN`) | keys.asm | Checked |
| `print_msg`, `print_decimal`, `locate_and_print` | `PRTMSG`, `PRTDEC`, `LOCPRT` | text.asm | Checked |
| `teletype` | `TTYPE` | text.asm | TI version |

## TI versions (not translated line by line)

Drawing, keyboard, sound, and disk routines are replaced by TI versions:
room drawing (`DRAWRM`), sprites (`BLDSPR`, `PUTSPR`), bank access
(`FARB`, `FARCPY`). `modify_sprite` (`MODSPR`) copies the CGA screen
under a gunshot into glyph 1Bh; on the TI the bang is drawn by the tile
layer, so `MODSPR` does nothing and the oracle skips those 16 bytes
(V1274-V1283, cs 1457h-1466h). On the TI, `CLS` also clears the tile
screen and hides the sprites, and `refresh_screen` ends by showing the
current room's walls and characters (`TISHOW`, which keeps R1-R9). The PC timer tick (`tick_wait`) is
`TICKW`, which waits for the TMS9901 timer (`TTICK`, see design.md, Game
speed). Game-state bytes that the original derives from CGA
screen positions (such as `xpos`, `ypos`) are still computed the same way,
so the state stays identical to the Rust port's.

## Next

- The voices: the build plays the Rust port's samples on the sound chip
  (VOICE); Greg can replace any with data/voices/voiceN.wav. Tune
  VOICE_DELAY by ear.
- Greg's art: the object tiles, the gunshot flash, the officer sprite,
  the pass icons (placeholders now), the menu box, colors, the title art.

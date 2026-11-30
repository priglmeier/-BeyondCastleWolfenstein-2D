#!/usr/bin/env python3
"""Check translated TI routines against calls recorded in the Rust port.

For each recorded call (tools/oracle.py), the TI harness loads the state
before the call into RAM (the code segment's RAM parts, the 900h segment,
registers and arguments), runs the matching TI routine, and compares the
state after it with the Rust port's: every RAM-resident variable, all 64
rooms, and the registers the routine is meant to return.

usage: test_oracle.py TRACE.bin [NAME...]
"""
import json, os, sys
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tools'))
import ti99harness as h
import oracle

# Rust name: (TI label, Rust parameters -> AL/AH, registers returned)
SPEC = {
    'decode_bcd': ('DECBCD', [], ['dx']),
    'sub_24': ('SUB24', [], ['ax', 'bx', 'dx']),
    'load_room_data': ('LOADRM', ['al'], ['ax', 'cx', 'si', 'di']),
    'save_room_data': ('SAVERM', ['al'], ['ax', 'cx', 'si', 'di']),
    'sub_75': ('SUB75', [], ['bx']),
    'sub_76': ('SUB76', [], ['si', 'al']),
    'sub_77': ('SUB77', ['ah'], ['bx', 'cx', 'dx', 'al']),
    'sub_78': ('SUB78', ['ah'], ['bx', 'cx']),
    'sub_79': ('SUB79', [], ['bx']),
    'sub_80': ('SUB80', ['ah'], ['bx']),
    'sub_81': ('SUB81', ['ah'], ['bx', 'cx']),
    'add_marks': ('ADDMRK', [], ['dl', 'cf']),
    'get_screen_pos': ('GETSCR', [], ['ax', 'dx', 'di']),
    'holster': ('HOLSTR', [], []),
    'loc_47': ('LOC47', [], ['bx', 'dx']),
    'rand5bits': ('RAND5', [], ['ax', 'ret', 'zf', 'sf']),
    'save_variables': ('SAVEV', [], ['cx', 'si']),
    'set_health': ('SETHLT', [], ['al']),
    'clear_health': ('CLRHLT', [], ['al']),
    'sub_104': ('SUB104', [], ['al']),
    'sub_120': ('SUB120', [], ['al']),
    'sub_123': ('SUB123', [], ['ax', 'bx', 'dx', 'cf']),
    'sub_126': ('SUB126', [], ['ax', 'bx', 'dx']),
    'sub_130': ('SUB130', [], ['al']),
    'sub_141': ('SUB141', [], []),
    'sub_153': ('SUB153', [], ['ax']),
    'xlat_dir': ('XLATD', [], ['al']),
    'check_0thru9': ('CHK09', [], ['cf']),
    'loc_173': ('LOC173', [], ['al']),
    'loc_193': ('LOC193', [], []),
    'loc_264': ('LOC264', ['al'], ['al']),
    'loc_289': ('LOC289', [], []),
    'loc_432': ('LOC432', [], ['cf']),
    'loc_537': ('LOC537', [], ['al', 'di', 'cf']),
    'loc_545': ('LOC545', [], ['bx']),
    'loc_548': ('LOC548', [], ['al']),
    'no_aidkits': ('NOAID', [], []),
    'no_daggers': ('NODAG', [], []),
    'no_toolkits': ('NOTOOL', [], []),
    'queue': ('QUEUE', ['al'], ['al']),
    'sub_114': ('SUB114', [], ['ax']),
    'sub_118': ('SUB118', [], ['ax', 'cf']),
    'sub_34': ('SUB34', [], ['bx']),
    'sub_35': ('SUB35', [], ['bx']),
    'sub_36': ('SUB36', [], ['ax', 'bx', 'dx', 'di']),
    'sub_55': ('SUB55', [], ['al']),
    'sub_71': ('SUB71', [], ['al']),
    'sub_72': ('SUB72', [], []),
    'sub_73': ('SUB73', [], []),
    'loc_531': ('LOC531', [], ['ax', 'bx', 'dx']),
    'sub_107': ('SUB107', [], ['ax', 'di', 'cf']),
    'sub_119': ('SUB119', [], ['bx', 'cf']),
    'loc_74': ('LOC74', [], ['cl']),
    'sub_144': ('SUB144', [], ['bx', 'al']),
    'sub_115': ('SUB115', [], ['ax', 'bx', 'di', 'cf']),
    'sub_127': ('SUB127', [], ['ax', 'bx', 'dx', 'di', 'cf']),
    'loc_501': ('LOC501', [], ['ax', 'bx', 'cx', 'di', 'zf', 'sf']),
    'v450b': ('V450B', [], ['ax', 'bx', 'dx']),
    'check_key': ('CHKKEY', [], ['bx', 'cl']),
    'sub_108': ('SUB108', [], ['ax', 'bx', 'dx', 'di']),
    'sub_129': ('SUB129', [], ['ax', 'bx', 'cx', 'dx', 'di']),
    'col_detect': ('COLDET', [], ['ax', 'bx', 'cx', 'di', 'zf', 'sf']),
    'sub_122': ('SUB122', [], ['ax', 'bx', 'cx', 'di', 'zf', 'sf']),
    'loc_513': ('LOC513', [], ['ax', 'bx', 'cx', 'dx', 'di']),
    'loc_518': ('LOC518', [], ['ax', 'bx', 'cx', 'dx', 'di']),
    'sub_113': ('SUB113', [], ['ax', 'bx', 'cx', 'di', 'zf']),
    'sub_111': ('SUB111', [], ['ax', 'bx', 'cx', 'di', 'zf']),
    'cls': ('CLS', [], ['ax', 'cx', 'di']),
    'locate': ('LOCATE', [], ['ax']),
    'put_sprite': ('PUTSP', [], ['ax', 'bx', 'cx', 'di']),
    'draw2screen': ('DRAW2S', [], ['ax', 'dx', 'di', 'cf']),
    'put_gfx': ('PUTGFX', [], ['ax', 'dx', 'di', 'si', 'cf']),
    'speaker_high': ('SPKHI', [], ['ax', 'bx', 'cx']),
    'speaker_low': ('SPKLO', [], ['ax', 'bx', 'cx']),
    'speaker_short': ('SPKSHT', [], []),
    'footstep': ('FOOTST', [], []),
    'play_click': ('PLYCLK', [], ['ax', 'bx', 'cx']),
    'crash_sound': ('CRASHS', [], ['ax', 'bx', 'cx']),
    'fire_gun_sound': ('GUNSND', [], ['ax', 'bx', 'cx']),
    'sub_140': ('SUB140', ['al'], ['bx', 'cx']),
    'change_pitch': ('CHPTCH', [], ['ax']),
    'int16_peek': ('INT16P', [], ['ax', 'zf']),
    'getakey': ('GETAKY', [], ['ax']),
    'print_msg': ('PRTMSG', [], ['ax', 'bx', 'cx', 'dx', 'si', 'di']),
    'print_decimal': ('PRTDEC', [], ['ax', 'bx', 'cx', 'dx']),
    'locate_and_print': ('LOCPRT', [], ['ax', 'bx', 'cx', 'dx', 'si', 'di']),
    'guard_alert': ('GALERT', [], ['ax', 'bx', 'cx', 'dx', 'si', 'di']),
    'adjust_health': ('ADJHLT', [], ['ax', 'bx', 'cx', 'dx', 'cf']),
    'first_aid': ('FIRSTA', [], ['ax', 'bx', 'cx', 'dx']),
    'get_marks': ('GETMRK', [], ['ax', 'bx', 'cx', 'dx']),
    'loc_182': ('LOC182', ['al'], ['ax', 'bx', 'cx', 'dx', 'cf']),
    'loc_294': ('LOC294', [], ['ax', 'bx', 'cx', 'dx']),
    'multiple_items_found': ('MULTIF', [], ['ax', 'bx', 'cx', 'dx']),
    'print_closet_contents': ('PRTCLC', [], ['ax', 'bx', 'cx', 'dx']),
    'print_search': ('PRTSRC', [], ['ax', 'bx', 'cx', 'dx']),
    'sub_135': ('SUB135', [], ['ax', 'bx', 'cx', 'dx', 'di']),
    'sub_19': ('SUB19', [], ['ax', 'bx', 'dx', 'di', 'cf']),
    'sub_20': ('SUB20', [], ['ax', 'bx', 'dx', 'di', 'cf']),
    'sub_5': ('SUB5', [], ['ax', 'bx', 'cx', 'dx']),
    'sub_68': ('SUB68', [], ['ax', 'bx', 'ret']),
    'switch_weapons': ('SWITCH', [], ['ax', 'bx', 'cx', 'dx']),
    'v4730': ('V4730', [], ['ax', 'bx', 'cx', 'dx']),
    'v4741': ('V4741', [], ['ax', 'bx', 'cx', 'dx']),
    'bad_paintings': ('BADPNT', [], ['ax', 'bx', 'cx', 'dx']),
    'cant_get': ('CANTGT', [], ['ax', 'bx', 'cx', 'dx']),
    'cant_read': ('CANTRD', [], ['ax', 'bx', 'cx', 'dx']),
    'print_owner': ('PRTOWN', [], ['ax', 'bx', 'cx', 'dx']),
    'alarmboxstuff': ('ALARMB', [], ['ax', 'bx', 'cx', 'dx']),
    'loc_180': ('LOC180', ['r0'], ['ax', 'bx', 'cx', 'dx', 'cf']),
    'pickup_item': ('PICKUP', [], ['ax', 'bx', 'cx', 'dx', 'di']),
    'v2ca2': ('V2CA2', [], ['ax', 'bx', 'cx', 'dx']),
    'v2dfe': ('V2DFE', [], ['ax', 'bx', 'cx', 'dx']),
    'v2e1f': ('V2E1F', [], ['ax', 'bx', 'cx', 'dx']),
    'reset_timer': ('RESETT', [], ['ax', 'bx', 'cx', 'dx']),
    'sub_23': ('SUB23', [], ['ax', 'bx', 'cx', 'dx', 'di']),
    'sub_27': ('SUB27', [], ['al', 'bx']),
    'sub_28': ('SUB28', [], ['ax', 'bx', 'cx', 'dx', 'si', 'di', 'cf']),
    'sub_29': ('SUB29', [], ['ax', 'di']),
    'sub_30': ('SUB30', [], ['ax', 'dx', 'di']),
    'sub_33': ('SUB33', [], ['ax', 'bx', 'dx', 'di']),
    'vd0b': ('VD0B', [], ['ax', 'dx', 'si', 'di', 'cf']),
    'loc_124': ('LOC124', [], ['ax', 'bx', 'dx', 'si', 'di', 'cf']),
    'sub_whatever': ('SUBWHT', [], ['ax', 'bx', 'dx', 'di']),
    'print_passes': ('PRTPAS', [], ['ax', 'bx', 'dx', 'di', 'cf']),
    'screen_garbage': ('SCRGRB', [], ['ax', 'bx', 'cx', 'di']),
    'bribe_guard': ('BRIBE', [], ['ax', 'bx', 'dx', 'si', 'di', 'cf']),
    'full_inventory': ('FULINV', [], ['ax', 'bx', 'cx', 'dx']),
    'set_bomb': ('SETBMB', [], ['ax', 'bx', 'cx']),
    'shoot': ('SHOOT', [], ['bx', 'si']),
    'fire_gun': ('FIREGN', [], ['bx', 'si']),
    'dead_guy': ('DEADGY', [], ['bx', 'si']),
    'loc_571': ('LOC571', [], ['bx', 'si']),
    'loc_575': ('LOC575', [], ['bx', 'si']),
    'loc_595': ('LOC595', [], ['si']),
    'loc_156': ('LOC156', [], ['si']),
    'loc_170': ('LOC170', [], ['si']),
    'open_closet': ('OPENCL', [], ['si']),
    'blast': ('BLAST', [], ['bx']),
    'some_proc': ('SOMEPR', [], ['si']),
    'sub_124': ('SUB124', [], ['si']),
    'loc_462': ('LOC462', [], ['si']),
    'loc_465': ('LOC465', [], ['si']),
    'loc_466': ('LOC466', [], ['si']),
    'loc_467': ('LOC467', [], ['si']),
    'loc_471': ('LOC471', [], ['si']),
    'loc_451': ('LOC451', [], ['si']),
    'loc_452': ('LOC452', [], ['si']),
    'loc_472': ('LOC472', [], ['si']),
    'loc_477': ('LOC477', [], ['si']),
    'shooting_guard': ('SHOTG', [], ['si']),
    'refresh_screen': ('REFRSH', [], ['bx', 'si']),
    'draw_screen': ('DRWSCR', [], ['bx', 'cx']),
    'sub_22': ('SUB22', [], ['si']),
    'sub_26': ('SUB26', [], ['si']),
    'sub_50': ('SUB50', [], []),
    'v3a84': ('V3A84', [], ['si']),
    'vd1e': ('VD1E', [], ['si']),
    'vc82': ('VC82', [], ['si']),
    'some_proc3': ('SPROC3', [], ['si']),
    'v1ed2': ('V1ED2', [], ['si']),
    'actionbranch': ('ACTBR', [], ['si']),
    'loc_299': ('LOC299', [], ['bx', 'si']),
    'loc_305': ('LOC305', [], ['bx', 'si']),
    'loc_306': ('LOC306', ['r0'], ['bx', 'si']),
    'loc_308': ('LOC308', [], ['bx', 'si']),
    'loc_309': ('LOC309', [], ['bx', 'si']),
    'loc_310': ('LOC310', [], ['bx', 'si']),
    'loc_311': ('LOC311', [], ['bx', 'si']),
    'loc_312': ('LOC312', ['r0'], ['bx', 'si']),
    'v455a': ('V455A', [], ['si']),
    'loc_590': ('LOC590', [], ['si']),
    'loc_593': ('LOC593', [], ['si']),
    'sub_105': ('SUB105', [], ['si', 'cf']),
    'sub_106': ('SUB106', [], ['si', 'cf']),
    'print_secret_message': ('PSECM', [], []),
    'v46ea': ('V46EA', [], ['al', 'bx', 'dx']),
    'loc_598': ('LOC598', [], ['ax', 'bx', 'cx']),
    'v1e88': ('V1E88', [], ['si']),
    'some_proc2': ('SPROC2', [], ['bx', 'si']),
    'main_loop_iter': ('MAINLP', [], ['bx', 'si']),
    'sub_18': ('SUB18', [], ['bx', 'cf']),
    'print_bombtime': ('PRTBMB', [], ['bx', 'si']),
    'detonate_bomb': ('DETBMB', [], ['cf']),
    'check_alarm': ('CHKALM', [], ['bx', 'cx', 'dx', 'si']),
    'kybd_joystick': ('KYBDJS', [], ['bx', 'si']),
    'check_bribe_key': ('CHKBRB', [], ['bx']),
    'sub_25': ('SUB25', [], ['si']),
    'loc_49': ('LOC49', [], []),
    'sub_58': ('SUB58', [], ['si']),
    'v4370': ('V4370', [], ['cf']),
    'q_inventory': ('QINV', [], []),
    'reset_timer': ('RSTTMR', [], []),
    'first_aid': ('FSTAID', [], []),
    'switch_weapons': ('SWWEAP', [], []),
    'do_search': ('DOSRCH', [], ['si']),
    'search_results': ('SRCHRS', [], ['si']),
    'count_bits': ('CNTBIT', [], ['ax', 'cx', 'dx']),
    'loc_265': ('LOC265', [], ['si']),
    'clear_inventory': ('CLRINV', [], ['si']),
    'search_or_body_move': ('SBMOVE', [], ['si']),
    'unlock_door': ('UNLOCK', [], ['cf']),
    'force_open_door': ('FORCED', [], ['cf']),
    'loc_253': ('LOC253', [], ['si']),
    'loc_260': ('LOC260', [], ['si']),
    'get_or_drop': ('GETDRP', [], ['di']),
    'loc_174': ('LOC174', [], ['cf']),
    'v2d1c': ('V2D1C', [], ['ax']),
    'v2d5b': ('V2D5B', [], []),
    'v2d85': ('V2D85', [], []),
    'v2ddb': ('V2DDB', [], []),
    'v2da8': ('V2DA8', [], ['ax']),
}

# modify_sprite copies the PC screen into glyph 1Bh (V1274-V1283); the TI draws the bang
# with its own tiles, so those 16 bytes are not compared
IGNORE = set(range(0x1457, 0x1467))       # V1274-V1283
# keyboard routines: the key the Rust port read is pressed on the TI
KEY_ROUTINES = ('int16_peek', 'getakey')
# routines that read a key somewhere inside: the test cannot tell which
# key the Rust port read, so outside the demo they are checked through
# their parts (check_key, int16_peek, ...); in the demo (START_KEY set)
# the keys come from the recorded table and are checked whole
KEY_CALLERS = ('kybd_joystick', 'main_loop_iter')
ASCII_KEY = {0x0D: 'ENTER', 0x20: ' '}
ASCII_KEY.update({ord(c): c.upper() for c in 'abcdefghijklmnopqrstuvwxyz0123456789.,;/='})
FLAGS = {'cf': 0xB0F0, 'zf': 0xB0F1, 'sf': 0xB0F2}
REGS = ('ax', 'bx', 'cx', 'dx', 'si', 'di')


def reg_value(regs, name):
    if name in REGS:
        return regs[name]
    full = regs[name[0] + 'x']   # al, ah, bl, ... cl, dl
    return full & 0xFF if name[1] == 'l' else full >> 8


def main():
    trace = sys.argv[1]
    only = set(sys.argv[2:])
    lst = os.path.join(ROOT, 'build', 'bcw2d.lst')
    mm = json.load(open(os.path.join(ROOT, 'build', 'memmap.json')))
    ti = h.TI99(h.load_banks(os.path.join(ROOT, 'build', 'BCW2DC.bin')))
    ti.start()
    ti.run_until(h.label(lst, 'BOOTED'))
    halt = h.label(lst, 'HALT')
    results = {}
    for name, args, pre, post, ret in oracle.read_trace(trace):
        if only and name not in only:
            continue
        label, params, outs = SPEC[name]
        regs, flags, cs, ds = pre
        for off, n, addr in mm:
            ti.ram[addr:addr + n] = cs[off:off + n]
        ti.ram[0xC000:0x10000] = ds[0x3000:0x7000]
        for f, addr in FLAGS.items():
            ti.ram[addr] = flags[f]
        for i, r in enumerate(REGS):
            ti.setreg(1 + i, regs[r])
        for p, v in zip(params, args):
            if p == 'r0':
                ti.setreg(0, v)
                continue
            ax = ti.reg(1)
            ti.setreg(1, (ax & 0xFF00) | (v & 0xFF) if p == 'al' else (ax & 0xFF) | ((v & 0xFF) << 8))
        ti.keys = set()
        ti.ram[0xA20E:0xA226] = bytes(0x18)      # empty key queue, no keys down
        if name in KEY_CALLERS and cs[0x05DB] == 0:
            continue
        if name in KEY_ROUTINES:
            pregs_, pflags_ = post[0], post[1]
            if name == 'int16_peek' and not pflags_['zf']:
                k = ASCII_KEY.get(pregs_['ax'] & 0xFF)
                if k is None:
                    continue
                ti.keys = {k}
            elif name == 'getakey' and pregs_['ax'] != regs['ax']:
                continue          # keys were thrown away: the sequence is not recorded
        ti.setreg(10, 0xA100)
        ti.setreg(11, halt)
        ti.pc, bank = h.label_bank(lst, label)
        ti.bank = bank
        ti.ram[0xA20A], ti.ram[0xA20B] = 0x60, 2 * bank     # CURBNK
        ti.bank = bank
        ti.run_until(halt, limit=2000000)
        pregs, pflags, pcs, pds = post
        diffs = []
        for off, n, addr in mm:
            if ti.ram[addr:addr + n] != pcs[off:off + n]:
                for i in range(n):
                    if off + i in IGNORE:
                        continue
                    if ti.ram[addr + i] != pcs[off + i]:
                        diffs.append('cs %04X: TI %02X, Rust %02X' % (off + i, ti.ram[addr + i], pcs[off + i]))
        if ti.ram[0xC000:0x10000] != pds[0x3000:0x7000]:
            for i in range(0x4000):
                if ti.ram[0xC000 + i] != pds[0x3000 + i]:
                    diffs.append('900:%04X: TI %02X, Rust %02X' % (i, ti.ram[0xC000 + i], pds[0x3000 + i]))
        tregs = dict(zip(REGS, (ti.reg(1 + i) for i in range(6))))
        for o in outs:
            if o in FLAGS:
                t, r = ti.ram[FLAGS[o]], pflags[o]
            elif o == 'ret':
                t, r = ti.reg(0) & 0xFF, ret & 0xFF
            else:
                t, r = reg_value(tregs, o), reg_value(pregs, o)
            if t != r:
                diffs.append('%s: TI %04X, Rust %04X' % (o, t, r))
        ok, bad = results.get(name, (0, 0))
        if diffs:
            if not bad:
                print('%s: call %d differs:' % (name, ok + bad + 1))
                for d in diffs[:8]:
                    print('   ' + d)
            results[name] = (ok, bad + 1)
        else:
            results[name] = (ok + 1, bad)
    failed = 0
    for name in sorted(results):
        ok, bad = results[name]
        print('%-16s %3d of %3d calls match' % (name, ok, ok + bad))
        failed += bad
    sys.exit(1 if failed else 0)


if __name__ == '__main__':
    main()

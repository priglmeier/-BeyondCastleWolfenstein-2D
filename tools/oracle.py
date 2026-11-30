#!/usr/bin/env python3
"""Record the Rust port's routine calls, to check TI routines against.

Copies the Rust port's source into a private folder (~/bcw-oracle; the Rust
project is never changed), wraps the named functions so that every call
records the game state before and after it, builds it, and runs a key
script. Each record holds: the routine name, its arguments, the registers
and flags, the code segment (0000-5B07) and data segment (0000-7003)
before the call, the same after the call, and the return value.

usage: oracle.py --keys KEYS.txt --polls N --out TRACE.bin [--max M] NAME...
"""
import argparse, os, re, shutil, subprocess, struct

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
RUST = os.path.join(ROOT, 'ref', 'bcw-rust')   # a copy of the Rust port (src, assets, bin, Cargo files)
WORK = os.path.expanduser('~/bcw-oracle')
# a Rust compiler on the PATH, or unpacked into ~/rust (see README.md)
RUSTENV = dict(os.environ,
               PATH=os.environ['PATH'] + ':' + os.path.expanduser('~/rust/usr/bin'),
               LD_LIBRARY_PATH=os.path.expanduser('~/rust/usr/lib/x86_64-linux-gnu') + ':'
               + os.path.expanduser('~/rust/usr/lib'))

TRACER = r'''
// ---- added by BCW 2D tools/oracle.py: call recorder
use std::cell::RefCell;
thread_local! {
    static TRACE: RefCell<(Vec<String>, usize, std::collections::HashMap<String, usize>, Vec<Option<Vec<u8>>>)> =
        RefCell::new((std::env::var("BCW_TRACE").unwrap_or_default().split(',').map(|s| s.to_string()).collect(),
                      std::env::var("BCW_TRACE_MAX").ok().and_then(|v| v.parse().ok()).unwrap_or(50),
                      std::collections::HashMap::new(), Vec::new()));
}
impl State {
    fn trace_snap(&self, out: &mut Vec<u8>) {
        for v in [self.r.ax, self.r.bx, self.r.cx, self.r.dx, self.r.si, self.r.di] {
            out.extend_from_slice(&v.to_le_bytes());
        }
        out.push(self.cf as u8); out.push(self.zf as u8); out.push(self.sf as u8);
        out.extend_from_slice(&self.cs[..0x5B08]);
        out.extend_from_slice(&self.ds[..0x7004]);
    }
}
impl<H: Host> Game<H> {
    pub fn trace_pre(&mut self, name: &str, args: &[u16]) {
        let rec = TRACE.with(|t| {
            let mut t = t.borrow_mut();
            if !t.0.iter().any(|n| n == name) { return None; }
            let max = t.1;
            let c = t.2.entry(name.to_string()).or_insert(0);
            if *c >= max { return None; }
            *c += 1;
            Some(())
        });
        let entry = rec.map(|_| {
            let mut v = Vec::new();
            v.extend_from_slice(b"BCWT");
            v.push(name.len() as u8); v.extend_from_slice(name.as_bytes());
            v.push(args.len() as u8);
            for a in args { v.extend_from_slice(&a.to_le_bytes()); }
            self.st.trace_snap(&mut v);
            v
        });
        TRACE.with(|t| t.borrow_mut().3.push(entry));
    }
    pub fn trace_post(&mut self, ret: u16) {
        let e = TRACE.with(|t| t.borrow_mut().3.pop()).flatten();
        if let Some(mut v) = e {
            self.st.trace_snap(&mut v);
            v.extend_from_slice(&ret.to_le_bytes());
            use std::io::Write;
            let path = std::env::var("BCW_TRACE_OUT").unwrap_or("trace.bin".into());
            let mut f = std::fs::OpenOptions::new().create(true).append(true).open(path).unwrap();
            f.write_all(&v).unwrap();
        }
    }
}
'''


SIGS = {}

FUZZ = r'''
// ---- added by BCW 2D tools/oracle.py: direct calls with varied registers
pub fn fuzz_main<H: Host>(g: &mut Game<H>) {
    let names: Vec<String> = std::env::var("BCW_FUZZ").unwrap_or_default().split(',').map(|s| s.to_string()).collect();
    // routines that follow a guard's direction: only called in rooms with guards
    let need_guard: Vec<String> = std::env::var("BCW_FUZZ_GUARD").unwrap_or_default().split(',').map(|s| s.to_string()).collect();
    let count: usize = std::env::var("BCW_FUZZ_COUNT").ok().and_then(|v| v.parse().ok()).unwrap_or(20);
    let mut x: u32 = std::env::var("BCW_FUZZ_SEED").ok().and_then(|v| v.parse().ok()).unwrap_or(1985);
    let mut rnd = move || { x ^= x << 13; x ^= x >> 17; x ^= x << 5; x };
    std::panic::set_hook(Box::new(|_| {}));
    for path in std::env::var("BCW_FUZZ_DUMPS").unwrap_or_default().split(',') {
        let d = match std::fs::read(path) { Ok(d) => d, Err(_) => continue };
        let (cs, ds) = (d[..0x5B08].to_vec(), d[0x5B08..0x5B08 + 0x7004].to_vec());
        for _ in 0..count {
            for name in &names {
                let has_guard = (0..8usize).any(|i| matches!(cs[0x697 + 0x80 + 16 * i] & 0xF0, 0x10 | 0x50));
                if !has_guard && need_guard.contains(name) { continue; }
                g.st.cs[..0x5B08].copy_from_slice(&cs);
                g.st.ds[..0x7004].copy_from_slice(&ds);
                // AL: a real direction (the game's list); AH small, so indexes stay inside the variables
                g.st.r.ax = [1u16, 2, 4, 5, 6, 8, 9, 10][(rnd() % 8) as usize] | ((rnd() as u16 & 0x0F) << 8);
                g.st.r.bx = if rnd() % 4 == 0 { rnd() as u16 & 0xFF } else { (rnd() % 0x48) as u16 };
                if *name == "bribe_guard" { g.st.r.bx = (rnd() % 6) as u16; }   // pass 0-4 or 5 = money
                g.st.r.cx = rnd() as u16 & 0xFF;
                g.st.r.dx = rnd() as u16;
                // SI: a slot holding a guard when there is one (guard routines follow its direction)
                let guards: Vec<u16> = (0..8u16).map(|i| 0x80 + 16 * i)
                    .filter(|&s| matches!(g.st.cs[0x697 + s as usize] & 0xF0, 0x10 | 0x50)).collect();
                g.st.r.si = if guards.is_empty() { 0x80 + 16 * (rnd() % 8) as u16 }
                            else { guards[(rnd() as usize) % guards.len()] };
                g.st.r.di = if rnd() % 2 == 0 { (rnd() % 16) as u16 } else { 0x80 + 16 * (rnd() % 8) as u16 };
                if *name == "open_closet" || *name == "loc_170" {   // SI: a closet (20h)
                    let cl: Vec<u16> = (0..8u16).map(|i| 0x80 + 16 * i)
                        .filter(|&s| g.st.cs[0x697 + s as usize] == 0x20).collect();
                    if cl.is_empty() { continue; }
                    g.st.r.si = cl[(rnd() as usize) % cl.len()];
                }
                if *name == "v4741" { g.st.r.di = g.st.r.di & 0x0F; }   // DI/2 picks one of its messages
                // BCW_FUZZ_POKE ("off=val;..." in hex): set these code-segment bytes
                // (tool kit, keys, ctrlKey: test/record_traces.py toolkeys)
                if let Ok(pk) = std::env::var("BCW_FUZZ_POKE") {
                    for part in pk.split(';').filter(|p| !p.is_empty()) {
                        let mut it = part.split('=');
                        let off = usize::from_str_radix(it.next().unwrap(), 16).unwrap();
                        let val = u8::from_str_radix(it.next().unwrap(), 16).unwrap();
                        g.st.cs[off] = val;
                    }
                }
                // BCW_FUZZ_LOCKED: unlock_door and force_open_door get a locked closet
                if std::env::var("BCW_FUZZ_LOCKED").is_ok() && (*name == "unlock_door" || *name == "force_open_door") {
                    let cl: Vec<u16> = (0..8u16).map(|i| 0x80 + 16 * i)
                        .filter(|&s| g.st.cs[0x697 + s as usize] == 0x20).collect();
                    if cl.is_empty() { continue; }
                    g.st.r.si = cl[(rnd() as usize) % cl.len()];
                    let o = 0x5A4 + 1 + g.st.r.si as usize;
                    if g.st.cs[o] < 0x0A { g.st.cs[o] = 0x0A + (rnd() % 0x20) as u8; }
                }
                // BCW_FUZZ_AL: check_key gets this key code in AL
                if *name == "check_key" {
                    if let Ok(v) = std::env::var("BCW_FUZZ_AL") {
                        g.st.r.ax = (g.st.r.ax & 0xFF00) | u16::from_str_radix(&v, 16).unwrap();
                    }
                }
                let a = rnd() as u16 & 0x3F;          // room numbers 0-63, wall bits, small values
                let _ = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| g.fuzz_call(name, a)));
                // (BCW_VRAM_OUT: the state after the call, screen included, for picture checks)
                if let Ok(p) = std::env::var("BCW_VRAM_OUT") {
                    use std::io::Write;
                    if let Ok(mut f) = std::fs::OpenOptions::new().create(true).append(true).open(p) {
                        let _ = f.write_all(&g.st.snapshot());
                    }
                }
            }
        }
    }
}
'''


def wrap(src, name):
    """Wrap fn NAME so that it records its calls."""
    m = re.search(r'(\n(\s*)((?:pub(?:\(super\))?\s+)?)fn %s\(&mut self((?:,[^)]*)?)\)\s*(->\s*([\w!<>]+))?\s*\{)' % name, src)
    if not m:
        raise SystemExit('function %s not found' % name)
    ret = m.group(6)
    if ret == '!':
        raise SystemExit('function %s never returns' % name)
    # the body: match braces from the opening one
    start = m.end() - 1
    depth, i = 0, start
    while True:
        c = src[i]
        if c == '"':
            i = src.index('"', i + 1)
        elif c == "'" and src[i + 2] == "'":
            i += 2
        elif c == '{':
            depth += 1
        elif c == '}':
            depth -= 1
            if depth == 0:
                break
        i += 1
    body = src[start:i + 1]
    params = m.group(4) or ''
    names = [p.split(':')[0].strip() for p in params.split(',') if p.strip()]
    types = [p.split(':')[1].strip() for p in params.split(',') if p.strip()]
    SIGS[name] = types
    indent, vis = m.group(2), m.group(3)
    args = ', '.join(names)
    argv = ', '.join('%s as u16' % n for n in names)
    rtype = (' -> ' + ret) if ret else ''
    retv = ('r.map(|v| v as u16).unwrap_or(0xFFFF)' if ret and ret.startswith('Option')
            else 'r as u16' if ret else '0')
    vis = 'pub(crate) '
    wrapper = ('\n%s%sfn %s(&mut self%s)%s {\n%s    self.trace_pre("%s", &[%s]);\n'
               '%s    let r = self.%s__t(%s);\n%s    self.trace_post(%s);\n%s    r\n%s}\n'
               '%sfn %s__t(&mut self%s)%s ' % (indent, vis, name, params, rtype, indent, name, argv,
                                              indent, name, args, indent, retv, indent, indent,
                                              indent, name, params, rtype))
    return src[:m.start()] + wrapper + body + src[i + 1:]


def build(names):
    if os.path.exists(WORK):
        shutil.rmtree(os.path.join(WORK, 'src'))
    os.makedirs(WORK, exist_ok=True)
    shutil.copytree(os.path.join(RUST, 'src'), os.path.join(WORK, 'src'))
    for f in ('Cargo.toml',):
        shutil.copy(os.path.join(RUST, f), WORK)
    if os.path.exists(os.path.join(WORK, 'assets')):
        shutil.rmtree(os.path.join(WORK, 'assets'))
    shutil.copytree(os.path.join(RUST, 'assets'), os.path.join(WORK, 'assets'))
    game = os.path.join(WORK, 'src', 'game')
    with open(os.path.join(game, 'mod.rs'), 'a') as f:
        f.write(TRACER)
        f.write(FUZZ)
    for name in names:
        for fn in sorted(os.listdir(game)):
            p = os.path.join(game, fn)
            s = open(p).read()
            if re.search(r'fn %s\(&mut self' % name, s):
                open(p, 'w').write(wrap(s, name))
                break
        else:
            raise SystemExit('function %s not found' % name)
    arms = []
    for name in names:
        casts = {'u8': 'a as u8', 'u16': 'a', 'bool': 'a != 0'}
        args = ', '.join(casts[t] for t in SIGS.get(name, []))
        arms.append('            "%s" => { self.%s(%s); }' % (name, name, args))
    with open(os.path.join(game, 'mod.rs'), 'a') as f:
        f.write('impl<H: Host> Game<H> {\n    pub fn fuzz_call(&mut self, name: &str, a: u16) {\n'
                '        let _ = a;\n        match name {\n%s\n            _ => {}\n        }\n    }\n}\n'
                % '\n'.join(arms))
    # lockstep QA (tools/qa.py): at every keyboard poll, also log a hash of
    # the code-segment ranges in BCW_LOCK_RANGES ("off,len;...") and the
    # bunker (data segment 3000h-6FFFh) to BCW_LOCK_OUT; with BCW_LOCK_RAW
    # set, the range bytes themselves in hex, without the bunker
    th = os.path.join(WORK, 'src', 'testhost.rs')
    t = open(th).read()
    t = t.replace('        writeln!(self.log, "{} {} {:016x}", self.polls, kind, fnv(&snap)).unwrap();\n',
                  '        writeln!(self.log, "{} {} {:016x}", self.polls, kind, fnv(&snap)).unwrap();\n'
                  '        if let (Ok(out), Ok(rg)) = (std::env::var("BCW_LOCK_OUT"), std::env::var("BCW_LOCK_RANGES")) {\n'
                  '            let mut v = Vec::new();\n'
                  '            for part in rg.split(\';\').filter(|p| !p.is_empty()) {\n'
                  '                let mut it = part.split(\',\');\n'
                  '                let off: usize = it.next().unwrap().parse().unwrap();\n'
                  '                let n: usize = it.next().unwrap().parse().unwrap();\n'
                  '                v.extend_from_slice(&snap[off..off + n]);\n'
                  '            }\n'
                  '            let raw = std::env::var("BCW_LOCK_RAW").is_ok();\n'
                  '            if !raw { v.extend_from_slice(&st.ds[0x3000..0x7000]); }\n'
                  '            if let Ok(mut f) = std::fs::OpenOptions::new().create(true).append(true).open(out) {\n'
                  '                if raw {\n'
                  '                    let h: String = v.iter().map(|b| format!("{:02x}", b)).collect();\n'
                  '                    let _ = writeln!(f, "{} {} {}", self.polls, kind, h);\n'
                  '                } else {\n'
                  '                    let _ = writeln!(f, "{} {} {:016x}", self.polls, kind, fnv(&v));\n'
                  '                }\n'
                  '            }\n'
                  '        }\n')
    open(th, 'w').write(t)
    mainrs = os.path.join(WORK, 'src', 'main.rs')
    m = open(mainrs).read()
    m = m.replace('        let mut g = Game::new(host, &opts);\n',
                  '        let mut g = Game::new(host, &opts);\n'
                  '        if std::env::var("BCW_FUZZ").is_ok() { bcw::game::fuzz_main(&mut g); return; }\n')
    open(mainrs, 'w').write(m)
    r = subprocess.run(['cargo', 'build', '--release', '--offline'], cwd=WORK, env=RUSTENV,
                       capture_output=True, text=True)
    if r.returncode:
        raise SystemExit(r.stderr[-3000:])
    return os.path.join(WORK, 'target', 'release', 'bcw')


GUARD_ROUTINES = ['col_detect', 'loc_501', 'loc_513', 'loc_518', 'sub_111', 'sub_113', 'sub_115',
                  'sub_122', 'sub_127', 'sub_129', 'dead_guy', 'loc_571', 'loc_575', 'loc_595',
                  'some_proc', 'sub_124', 'loc_462', 'loc_465', 'loc_466', 'loc_467', 'loc_471',
                  'loc_451', 'loc_452', 'loc_472', 'loc_477', 'shooting_guard', 'v3a84', 'v455a', 'loc_590', 'loc_593']


def record_direct(exe, names, dumps, out, count, seed=1985, extra=None):
    """Call the routines directly from saved game states (see FUZZ).
    extra: more environment (BCW_FUZZ_POKE, BCW_FUZZ_LOCKED, BCW_FUZZ_AL)."""
    run = os.path.join(WORK, 'run')
    os.makedirs(run, exist_ok=True)
    open(os.path.join(run, 'nokeys.txt'), 'w').close()
    env = dict(os.environ, **(extra or {}))
    env.update(BCW_TRACE=','.join(names), BCW_TRACE_MAX=str(count * len(dumps)),
               BCW_TRACE_OUT=os.path.abspath(out), BCW_FUZZ=','.join(names),
               BCW_FUZZ_COUNT=str(count), BCW_FUZZ_SEED=str(seed),
               BCW_FUZZ_DUMPS=','.join(os.path.abspath(d) for d in dumps),
               BCW_FUZZ_GUARD=','.join(GUARD_ROUTINES))
    if os.path.exists(out):
        os.remove(out)
    subprocess.run([exe, '--test-script', 'nokeys.txt', '--log', 'log.txt', '--dir', '.', '--nosb'],
                   cwd=run, env=env, capture_output=True)


def dump_states(exe, keys, polls, prefix):
    """Save the game state at each of the given keyboard polls."""
    run = os.path.join(WORK, 'run')
    os.makedirs(run, exist_ok=True)
    for f in ('optiona.dat', 'optionc.dat'):
        shutil.copy(os.path.join(ROOT, 'data', f), run)
    shutil.copy(keys, os.path.join(run, 'keys.txt'))
    out = []
    for n in polls:
        path = '%s_%d.bin' % (prefix, n)
        subprocess.run([exe, '--test-script', 'keys.txt', '--log', 'log.txt', '--dir', '.',
                        '--max-polls', str(n), '--dump-at', str(n), '--dump', os.path.abspath(path),
                        '--quiet', '--nosb'], cwd=run, capture_output=True)
        if os.path.exists(path):
            out.append(path)
    return out


def record(exe, names, keys, polls, out, most):
    run = os.path.join(WORK, 'run')
    os.makedirs(run, exist_ok=True)
    for f in ('optiona.dat', 'optionc.dat'):
        shutil.copy(os.path.join(ROOT, 'data', f), run)
    shutil.copy(keys, os.path.join(run, 'keys.txt'))
    if os.path.exists(out):
        os.remove(out)
    env = dict(os.environ, BCW_TRACE=','.join(names), BCW_TRACE_MAX=str(most),
               BCW_TRACE_OUT=os.path.abspath(out))
    subprocess.run([exe, '--test-script', 'keys.txt', '--log', 'log.txt', '--dir', '.',
                    '--max-polls', str(polls), '--quiet', '--nosb'], cwd=run, env=env, capture_output=True)


SNAP = 12 + 3 + 0x5B08 + 0x7004


def read_trace(path):
    """Yield (name, args, pre, post, ret); pre/post = (regs dict, flags, cs, ds)."""
    if not os.path.exists(path):
        return
    data = open(path, 'rb').read()
    i = 0
    def snap(j):
        regs = dict(zip(('ax', 'bx', 'cx', 'dx', 'si', 'di'), struct.unpack_from('<6H', data, j)))
        flags = dict(zip(('cf', 'zf', 'sf'), data[j + 12:j + 15]))
        cs = data[j + 15:j + 15 + 0x5B08]
        ds = data[j + 15 + 0x5B08:j + SNAP]
        return (regs, flags, cs, ds)
    while i < len(data):
        assert data[i:i + 4] == b'BCWT'
        n = data[i + 4]
        name = data[i + 5:i + 5 + n].decode()
        i += 5 + n
        na = data[i]
        args = list(struct.unpack_from('<%dH' % na, data, i + 1))
        i += 1 + 2 * na
        pre = snap(i)
        post = snap(i + SNAP)
        ret = struct.unpack_from('<H', data, i + 2 * SNAP)[0]
        i += 2 * SNAP + 2
        yield name, args, pre, post, ret


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('names', nargs='+')
    ap.add_argument('--keys', required=True)
    ap.add_argument('--polls', type=int, default=300)
    ap.add_argument('--out', required=True)
    ap.add_argument('--max', type=int, default=50)
    a = ap.parse_args()
    exe = build(a.names)
    record(exe, a.names, a.keys, a.polls, a.out, a.max)
    counts = {}
    for name, *_ in read_trace(a.out):
        counts[name] = counts.get(name, 0) + 1
    print('recorded: ' + ', '.join('%s %d' % kv for kv in sorted(counts.items())))


if __name__ == '__main__':
    main()

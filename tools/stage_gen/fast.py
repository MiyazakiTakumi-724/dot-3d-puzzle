"""fastsolve.cpp（速く解く道具）を呼ぶ。
python3 fast.py --verify          全部の面の best・かけらの最短が、JSON（GDScript で解いたもの）と合うか
python3 fast.py --review [id …]   面ごとに、仕掛けや敵を1つずつ外したときの手数・鉄球なし・解き方の本数を出す（効いていない物を探す）
ほかの道具からは solve(dicts) を使う。"""
import json, os, subprocess, sys, glob, copy
from concurrent.futures import ThreadPoolExecutor
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.environ.get('PUZZLE_ROOT') or os.path.normpath(os.path.join(HERE, '..', '..'))
BIN = os.environ.get('FASTSOLVE', '/tmp/fastsolve_bin')
KIND = {'slime': 0, 'archer': 1, 'boar': 2, 'wolf': 3, 'turtle': 4, 'shadow': 5}
ITEM = {'ladder': 0, 'rope': 1, 'spare': 2, 'shard': 3}

def build():
    src = os.path.join(HERE, 'fastsolve.cpp')
    if not os.path.exists(BIN) or os.path.getmtime(BIN) < os.path.getmtime(src):
        subprocess.run(['g++', '-O2', '-std=c++17', '-w', '-o', BIN, src], check=True)

def _dir(v, d=2):
    return 'NESW'.index(v) if isinstance(v, str) else (d if v is None else v)

# 挑戦（challenge）の種類 → 条件（fastsolve.cpp の Cond：drops・forbid・cause・multi・kills・shard）
NO = {'no_push': 1, 'no_tool': 2, 'no_spring': 4, 'no_teleport': 8, 'no_kill': 16}
BY = {'by_crate': 2, 'by_gate': 4, 'by_shot': 8, 'by_fall': 16}

def cond(ch):
    k = ch['kind']
    return [ch['n'] if k == 'drops' else -1, NO.get(k, 0), BY.get(k, 0), int(k == 'multi'), int(k == 'all_kill'), int(k == 'shard')]

def encode(d, full=True, ch=None):
    chan = {}
    def c(e, default='a'):
        return chan.setdefault(e.get('channel', default), len(chan))
    o = (['cond'] + cond(ch) if ch else ['full' if full else 'quick']) + [len(d['heights'])] + d['heights'] + d['objects']
    o += [int('goal' in d['objectives']), int('defeat' in d['objectives']), int(d.get('hero_ball', True)),
          d.get('start_ladders', 0), d.get('start_ropes', 0), d.get('start_layer', 0)]
    xy = lambda p: [p[0], p[1]]
    for e in d['entities']:
        t = e['type']
        if t in ('plate', 'crystal'): o += [t] + e['cell'] + [c(e)]
        elif t == 'gate': o += [t] + e['cell'] + [c(e), int(e.get('invert', False))]
        elif t == 'lift':
            for p in e['cells']: o += [t] + xy(p) + [c(e), e.get('low', 0), e.get('high', 1)]
        elif t == 'teleport':
            if len(e['cells']) == 2: o += [t] + xy(e['cells'][0]) + xy(e['cells'][1])
        elif t == 'spring': o += [t] + e['cell']
        elif t in ('crumble', 'ice', 'crate'):
            for p in e['cells']: o += [t] + xy(p)
        elif t == 'platform':
            for p in e['cells']: o += [t] + xy(p) + [e.get('h', 2)]
        elif t == 'mirror': o += [t] + e['cell'] + [1 if e.get('kind', '/') == '/' else 2]
        elif t == 'slope':
            for p in e['cells']: o += [t] + xy(p) + [_dir(e.get('dir'))]
        elif t == 'magnet': o += [t] + e['cell'] + [c(e) if e.get('channel') else 99]
        elif t == 'item': o += [t] + e['cell'] + [ITEM[e.get('kind', 'ladder')]]
        elif t == 'ball': o += [t] + e['cell']
        elif t in KIND:
            i = e.get('start', 0)
            cell = e['path'][i] if 'path' in e else e['cell']
            paths = e.get('paths') or ([e['path']] if 'path' in e else [])
            o += ['enemy', KIND[t]] + xy(cell) + [i, int(e.get('mode') == 'loop'), _dir(e.get('dir'), 1 if t == 'boar' else 2),
                  e.get('period', 2), e.get('phase', 0), e.get('rotate', 0), int(e.get('mirror', False)), int(e.get('boss', False)), e.get('hp', 3)]
            o += [len(paths)]
            for p in paths:
                o += [len(p)]
                for q in p: o += xy(q)
            for k in ('dens', 'towers'):
                o += [len(e.get(k, []))]
                for q in e.get(k, []): o += xy(q)
        else: raise ValueError(t)
    return ' '.join(str(v) for v in o)

def _run(lines, maxs):
    r = subprocess.run([BIN, str(maxs)], input='\n'.join(lines) + '\n', capture_output=True, text=True)
    out = []
    for l in r.stdout.splitlines():
        a, m, s, v = l.split('|'); a = a.split()
        out.append({'turns': int(a[0]), 'states': int(a[1]), 'ways': float(a[2]), 'shard': int(a[3]), 'moves': m.split(), 'shard_moves': s.split(),
                    'trail': [tuple(int(q) for q in c.split(',')) for c in v.split()]})
    return out

def solve(ds, max_states=2000000, full=True, jobs=int(os.environ.get('JOBS', 4)), chs=None):
    """dict の並びを解く。chs は挑戦の並び（その条件を守る最短を出す）。turns は最短（-1 解けない・-2 局面が多すぎる）。"""
    build()
    lines = [encode(d, full, chs[i] if chs else None) for i, d in enumerate(ds)]
    chunks = [lines[i::jobs] for i in range(jobs)]
    with ThreadPoolExecutor(jobs) as ex:
        rs = list(ex.map(lambda c: _run(c, max_states) if c else [], chunks))
    return [rs[i % jobs][i // jobs] for i in range(len(ds))]

def all_ids():
    return [f[:-5] for f in sorted(os.listdir(ROOT + '/stages')) if f.endswith('.json')] + \
           ['hidden/' + f[:-5] for f in sorted(os.listdir(ROOT + '/stages/hidden')) if f.endswith('.json')]

def load(i):
    return json.load(open(f'{ROOT}/stages/{i}.json'))

def label(e):
    p = e.get('cell') or (e.get('cells') or e.get('path'))[0]
    return e['type'] + (':' + e['kind'] if 'kind' in e else '') + (':' + e['channel'] if 'channel' in e else '') + str(tuple(p))

def review(ids, maxs=1500000):
    ds, tags = [], []
    for i in ids:
        d = load(i); ds.append(d); tags.append((i, None))
        if d.get('hero_ball', True):
            v = copy.deepcopy(d); v['hero_ball'] = False; ds.append(v); tags.append((i, '鉄球なし'))
        for k, e in enumerate(d['entities']):
            if e.get('boss') or e.get('kind') == 'shard': continue
            v = copy.deepcopy(d); del v['entities'][k]; ds.append(v); tags.append((i, label(e)))
    rs = solve(ds, maxs, full=False)
    for (i, t), r, d in zip(tags, rs, ds):
        if t is None: print(f"\n{i} {d['name']} best={r['turns']} states={r['states']} 解き方={r['ways']:.0f}本", end=' ')
        else: print(f"[-{t}→{r['turns'] if r['turns'] > 0 else {-1: '×', -2: '?'}[r['turns']]}]", end=' ')
    print()

if __name__ == '__main__':
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    ids = args or all_ids()
    if '--verify' in sys.argv:
        ds = [load(i) for i in ids]; bad = 0
        for i, d, r in zip(ids, ds, solve(ds, 6000000)):
            ok = r['turns'] == d['best'] and (r['shard'] == len(d.get('shard_solution', [])) or r['shard'] == 0)
            bad += not ok
            print(i, 'OK' if ok else '★ちがう', r['turns'], d['best'], r['shard'], len(d.get('shard_solution', [])), r['states'])
        print('ちがう面:', bad)
    if '--review' in sys.argv:
        review(ids)

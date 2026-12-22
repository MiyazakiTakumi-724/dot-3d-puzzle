"""面を育てる道具（2026-12-22）。仕掛けの一覧（spec）から地形と置き場所をたくさん作り、少しずつ変えて、よい面だけを残す。
python3 evolve.py specs名 [--sec 60] [--seed 1] [--out /tmp/evo]   specs は evolve_specs.py の SPECS

よい面の決まり（docs/stage-design-principles.md から）：
- 置いた物はどれも効いている（1つ外して解くと、手数が変わるか解けなくなる）。鉄球が要る。
- 3×3 の平らな空き地・長いまっすぐ歩き・行ったり来たりで待つだけ・だれも通らないマスが少ない。高さが3種類以上。
- かけらは最短 +2〜+5 の寄り道。"""
import sys, json, random, copy, math, argparse, os, time
import fast
D4 = [(0, -1), (1, 0), (0, 1), (-1, 0)]
ENEMY = ('slime', 'archer', 'boar', 'wolf', 'turtle', 'shadow')

def hget(d, x, y):
    n = len(d['heights'])
    if not (0 <= x < n and 0 <= y < n) or d['heights'][y][x] == '.': return -1
    return int(d['heights'][y][x])
def oget(d, x, y): return d['objects'][y][x]
def setc(rows, x, y, c): rows[y] = rows[y][:x] + str(c) + rows[y][x + 1:]

def ecells(e):
    if 'path' in e: return [tuple(p) for p in e['path']]
    if 'cells' in e: return [tuple(p) for p in e['cells']]
    return [tuple(e['cell'])]

def land(d):
    n = len(d['heights'])
    return [(x, y) for y in range(n) for x in range(n) if d['heights'][y][x] != '.']

def valid(d):
    if sum(r.count('@') for r in d['objects']) != 1: return False
    if 'goal' in d['objectives'] and sum(r.count('G') for r in d['objects']) != 1: return False
    if any(d['objects'][y][x] != '.' and d['heights'][y][x] == '.' for y in range(len(d['heights'])) for x in range(len(d['heights']))): return False
    used = {}
    for e in d['entities']:
        t = e['type']
        cs = ecells(e)
        if len(set(cs)) != len(cs): return False
        for c in cs:
            h = hget(d, *c)
            if t == 'platform':
                if not (0 <= c[0] < len(d['heights']) and 0 <= c[1] < len(d['heights'])): return False
                if h >= e['h'] - 1: return False
                continue
            if h < 0: return False
            if oget(d, *c) != '.': return False
        if t in ('slime', 'turtle'):
            for a, b in zip(cs, cs[1:] + (cs[:1] if e.get('mode') == 'loop' else [])):
                if abs(a[0] - b[0]) + abs(a[1] - b[1]) != 1 or abs(hget(d, *a) - hget(d, *b)) > 1: return False
            cs = [cs[e.get('start', 0)]]
        layer = 'p' if t == 'platform' else ('e' if t in ENEMY else 'g')
        for c in cs:
            if layer == 'e' and (c, 'solid') in used: return False
            if (c, layer) in used: return False
            used[(c, layer)] = 1
            if t in ('crystal', 'mirror', 'magnet', 'gate', 'crate', 'slope', 'archer', 'spring', 'teleport', 'item', 'ball', 'crumble', 'plate', 'lift') and layer == 'g':
                used[(c, 'solid')] = t in ('crystal', 'mirror', 'magnet', 'gate', 'crate', 'slope')
                if not used[(c, 'solid')]: del used[(c, 'solid')]
        for c in e.get('dens', []):
            if hget(d, *c) < 0 or oget(d, *c) != '.': return False
    # 陸がひとつながりでなくてもよいが、1マスだけの離れ小島は作らない（ワープ・ジャンプ台の先は別）
    for (x, y) in land(d):
        if all(hget(d, x + a, y + b) < 0 for a, b in D4) and oget(d, x, y) == '.': return False
    return True

def blob_terrain(n, rng, hs, cover):
    """四角と、欠けた角を重ねて、段々の島を作る。"""
    g = [[-1] * n for _ in range(n)]
    tries = 0
    while sum(v >= 0 for r in g for v in r) < cover and tries < 60:
        tries += 1
        w, h = rng.randint(2, max(3, n // 2)), rng.randint(1, max(2, n // 2))
        if rng.random() < .5: w, h = h, w
        x, y = rng.randint(0, n - w), rng.randint(0, n - h)
        if any(v >= 0 for r in g for v in r) and not any(g[j][i] >= 0 for j in range(max(0, y - 1), min(n, y + h + 1)) for i in range(max(0, x - 1), min(n, x + w + 1))): continue
        z = rng.choice(hs)
        for j in range(y, y + h):
            for i in range(x, x + w):
                if (i in (x, x + w - 1)) and (j in (y, y + h - 1)) and rng.random() < .35: continue
                g[j][i] = z
    return [''.join('.' if v < 0 else str(v) for v in r) for r in g]

def rand_path(d, rng, ln, start=None):
    L = land(d); c = start or rng.choice(L); p = [c]
    dr = rng.choice(D4)
    for _ in range(ln * 4):
        if len(p) >= ln: break
        if rng.random() < .3: dr = rng.choice(D4)
        q = (p[-1][0] + dr[0], p[-1][1] + dr[1])
        if q in p or hget(d, *q) < 0 or oget(d, *q) != '.' or abs(hget(d, *q) - hget(d, *p[-1])) > 1: dr = rng.choice(D4); continue
        p.append(q)
    return [list(c) for c in p] if len(p) >= 2 else None

def place(d, e, rng, near=None):
    """e の置き場所を（近くか、どこかに）決め直す。"""
    e = copy.deepcopy(e); t = e['type']; n = len(d['heights']); L = land(d)
    def pick(old):
        if near and old and rng.random() < .7:
            r = rng.choice([1, 1, 2])
            return (old[0] + rng.randint(-r, r), old[1] + rng.randint(-r, r))
        return rng.choice(L)
    if t in ('slime', 'turtle'):
        ln = e.get('_len', len(e.get('path', [])) or 4)
        if near and rng.random() < .4: e['start'] = rng.randrange(len(e['path'])); return e
        s = pick(tuple(e['path'][0]) if 'path' in e else None)
        if hget(d, *s) < 0: return None
        p = rand_path(d, rng, max(2, ln + rng.randint(-1, 1)), s)
        if not p: return None
        e['path'] = p; e['start'] = rng.randrange(len(p)) if rng.random() < .5 else 0; e['mode'] = 'pingpong'
        a, b = p[0], p[-1]
        if len(p) >= 4 and abs(a[0] - b[0]) + abs(a[1] - b[1]) == 1 and rng.random() < .7: e['mode'] = 'loop'
    elif t in ('platform', 'ice', 'crumble', 'slope', 'lift'):
        k = e.get('_n', len(e.get('cells', [])) or 2)
        dr = rng.choice(D4)
        s = pick(tuple(e['cells'][0]) if 'cells' in e else None)
        if t == 'ice' and k > 5:
            w = rng.randint(2, 5); cs = [(s[0] + i % w, s[1] + i // w) for i in range(k)]
            cs = [c for c in cs if hget(d, *c) == hget(d, *s) >= 0 and oget(d, *c) == '.']
            if len(cs) < 4: return None
        else: cs = [(s[0] + dr[0] * i, s[1] + dr[1] * i) for i in range(k)]
        e['cells'] = [list(c) for c in cs]
        if t == 'slope': e['dir'] = D4.index(dr) if k > 1 else rng.randrange(4)
        if t == 'platform': e['h'] = rng.choice([2, 2, 3, 4])
        if t == 'lift':
            lo = rng.choice([0, 0, 1, 2]); e['low'], e['high'] = lo, lo + rng.choice([1, 2, 2, 3])
    elif t == 'teleport':
        cs = [list(pick(tuple(c))) for c in e['cells']] if 'cells' in e and near else [list(rng.choice(L)), list(rng.choice(L))]
        if near and 'cells' in e and rng.random() < .6: k = rng.randrange(2); cs[k] = e['cells'][k]
        e['cells'] = cs
    elif t == 'crate':
        e['cells'] = [list(pick(tuple(e['cells'][0]) if 'cells' in e else None))]
    else:
        if e.get('boss') and 'cell' in e and rng.random() < .6:
            k = rng.randrange(len(e['dens'])); e['dens'][k] = list(pick(tuple(e['dens'][k])))
            return e if hget(d, *e['dens'][k]) >= 0 and oget(d, *e['dens'][k]) == '.' else None
        if e.get('boss') and 'cell' not in e: e['dens'] = [list(rng.choice([c for c in L if oget(d, *c) == '.'])) for _ in range(2)]
        if not (near and t in ('archer', 'mirror', 'boar') and rng.random() < .35): e['cell'] = list(pick(tuple(e['cell']) if 'cell' in e else None))
        if t == 'archer':
            if 'dir' not in e or rng.random() < .4: e['dir'] = rng.choice('NESW')
            e['period'] = e.get('_period') or rng.choice([2, 3, 4]); e['phase'] = rng.randrange(e['period'])
        if t == 'boar' and ('dir' not in e or rng.random() < .5): e['dir'] = rng.choice('NESW')
        if t == 'mirror' and ('kind' not in e or rng.random() < .5): e['kind'] = rng.choice('/\\')
    return e

def init(spec, rng):
    n = spec['n']
    d = {k: v for k, v in spec.items() if k in ('objectives', 'hero_ball', 'start_ladders', 'start_ropes', 'theme')}
    d['heights'] = blob_terrain(n, rng, spec.get('hs', [0, 0, 1, 2, 2, 3]), spec.get('cover', min(int(n * n * .5), 60)))
    d['objects'] = ['.' * n] * n; d['entities'] = []
    L = land(d); rng.shuffle(L)
    if len(L) < 14: return None
    setc(d['objects'], *L[0], '@')
    if 'goal' in d['objectives']: setc(d['objects'], *L[1], 'G')
    for k in range(spec.get('trees', 3)): setc(d['objects'], *L[2 + k], rng.choice(spec.get('trees_kind', 'TTR')))
    for k in range(spec.get('water', 0)): setc(d['objects'], *L[8 + k], '~')
    for e in spec['ents'] + [{'type': 'item', 'kind': 'shard'}]:
        for _ in range(30):
            q = place(d, e, rng)
            if q is None: continue
            d['entities'].append(q)
            if valid(d): break
            d['entities'].pop()
        else: return None
    return d if valid(d) else None

def mutate(d, rng, spec):
    d = copy.deepcopy(d); n = len(d['heights'])
    for _ in range(rng.choice([1, 1, 2, 3])):
        r = rng.random()
        x, y = rng.randrange(n), rng.randrange(n)
        if r < .28:   # 高さ：となりに合わせるか、1段変える
            nb = [d['heights'][y + b][x + a] for a, b in D4 if 0 <= x + a < n and 0 <= y + b < n]
            c = rng.choice(nb) if rng.random() < .7 else str(rng.choice(spec.get('hs', [0, 1, 2, 3])))
            w, h = rng.choice([(1, 1), (1, 1), (2, 1), (1, 2), (2, 2)])
            for j in range(y, min(n, y + h)):
                for i in range(x, min(n, x + w)):
                    if c == '.' and d['objects'][j][i] in 'TR~F': setc(d['objects'], i, j, '.')
                    setc(d['heights'], i, j, c)
        elif r < .40:  # 木・岩・水
            o = d['objects'][y][x]
            if o in 'TR~': setc(d['objects'], x, y, '.')
            elif o == '.' and d['heights'][y][x] != '.': setc(d['objects'], x, y, rng.choice(spec.get('trees_kind', 'TTR') + ('~' if spec.get('water') else '')))
        elif r < .52:  # 主人公・旗
            ch = '@' if 'goal' not in d['objectives'] or rng.random() < .5 else 'G'
            if d['objects'][y][x] == '.' and d['heights'][y][x] != '.':
                d['objects'] = [q.replace(ch, '.') for q in d['objects']]; setc(d['objects'], x, y, ch)
        else:
            k = rng.randrange(len(d['entities'])); q = place(d, d['entities'][k], rng, near=True)
            if q: d['entities'][k] = q
    return d if valid(d) else None

OPP = {'N': 'S', 'S': 'N', 'E': 'W', 'W': 'E'}
def shape_cost(d, r, spec):
    n = len(d['heights']); L = land(d); s = 0.0
    lo, hi = spec['turns']; b = r['turns']
    if b < lo: s -= 3 * (lo - b)
    if b > hi: s -= 2 * (b - hi)
    s -= 1.6 * max(0, math.log10(max(1, r['ways'])) - .6)
    m = r['moves']
    s -= 2.0 * sum(1 for a, c in zip(m, m[1:]) if OPP.get(a) == c)
    run = 1; 
    for a, c in zip(m, m[1:]):
        run = run + 1 if a == c else 1
        if run > 4: s -= .7
    if spec.get('must_fill'):   # 箱で埋めた水の上を歩くこと（主人公が水のマスを通る）
        wet = {(x, y) for y in range(n) for x in range(n) if d['objects'][y][x] == '~'}
        s += 8 if any((x, y) in wet and k == 0 for x, y, k in r['trail']) else -8
        s -= .5 * max(0, 3 - len(wet))
    act = sum(1 for a in m if ':' in a or a == 'descend'); s += min(act, spec.get('acts', 4)) * 1.2; s -= 3 * max(0, act - spec.get('max_acts', 99))
    flat = 0
    ice = {tuple(c) for e in d['entities'] if e['type'] == 'ice' for c in e['cells']}
    for y in range(n - 2):
        for x in range(n - 2):
            c9 = [(x + i, y + j) for j in range(3) for i in range(3)]
            if len({d['heights'][j][i] for i, j in c9}) == 1 and d['heights'][y][x] != '.' and all(d['objects'][j][i] in '.@G' for i, j in c9) and not (set(c9) & ice): flat += 1
    s -= 1.3 * flat
    hs = {d['heights'][y][x] for x, y in L}; s += min(len(hs), 4) * 1.5
    lone = 0; steps = 0
    for x, y in L:
        nb = [hget(d, x + a, y + b2) for a, b2 in D4]
        if hget(d, x, y) not in nb: lone += 1
    s -= .45 * max(0, lone - 3)
    seen = {(x, y) for x, y, k in r['trail']}
    ent = {c for e in d['entities'] for c in ecells(e)}
    idle = [c for c in L if c not in seen and c not in ent and oget(d, *c) == '.']
    s -= .5 * max(0, len(idle) - len(L) * .2)
    trees = sum(r2.count(c) for r2 in d['objects'] for c in 'TR')
    s -= .5 * max(0, trees - spec.get('max_trees', n * .8))
    s -= .4 * max(0, len(L) - spec.get('max_land', min(n * n * .6, 58)))
    s -= .6 * max(0, spec.get('min_land', min(n * n * .32, 42)) - len(L))
    # 上下左右の広がり（番号の順に広くなるので、広さを使い切る）
    xs = [x for x, y in L]; ys = [y for x, y in L]
    s -= 1.5 * (max(0, n - 1 - max(xs) + min(xs) - 1) + max(0, n - 1 - max(ys) + min(ys) - 1))
    s += min(3.0, math.log10(max(10, r['states'])) - 1.5)
    return s

def variants(d):
    out = []
    if d.get('hero_ball', True) and not d.get('_noballcheck'):
        v = dict(d); v['hero_ball'] = False; out.append(('ball', v))
    for k, e in enumerate(d['entities']):
        if e.get('kind') == 'shard' or e.get('boss'): continue
        v = dict(d); v['entities'] = d['entities'][:k] + d['entities'][k + 1:]; out.append((e['type'], v))
    return out

def score_all(ds, spec, best_known):
    maxs = spec.get('max', 60000)
    rs = fast.solve(ds, maxs, full=False)
    out = [None] * len(ds); todo = []; own = []
    for i, (d, r) in enumerate(zip(ds, rs)):
        if r['turns'] <= 0: continue
        s = shape_cost(d, r, spec)
        nk = len(d['entities']) - 1 + int(d.get('hero_ball', True))
        if s + 6 * nk + 4 < best_known: continue
        for name, v in variants(d): todo.append(v); own.append((i, name))
        out[i] = [s, r, [], None]
    if todo:
        vr = fast.solve(todo, maxs, full=False)
        for (i, name), q in zip(own, vr):
            b = out[i][1]['turns']; w = q['turns']
            enemy = name in ENEMY
            if w == -2: g = .5
            elif w == -1: g = 1.0
            elif enemy and 'defeat' in ds[i]['objectives']: g = 1.0 if b - w >= 2 or w > b else (.5 if b != w else 0)
            else: g = 1.0 if abs(w - b) >= 2 else (.6 if w != b else 0)
            if name == 'ball' and w > 0: g = min(1, max(0, w - b) / 3)
            if name in spec.get('decoy', []): g = 1.0
            out[i][0] += 6 * g; out[i][2].append((name, w, g))
    idx = [i for i in range(len(ds)) if out[i] and out[i][0] + 4 > best_known]
    if idx:
        fr = fast.solve([ds[i] for i in idx], maxs * 2, full=True)
        for i, q in zip(idx, fr):
            k = q['shard'] - q['turns'] if q['shard'] > 0 else -9
            out[i][3] = k
            out[i][0] += 4 if 2 <= k <= 5 else (1 if 6 <= k <= 9 else (-2 if k < 0 else 0))
    for i in range(len(ds)):
        if out[i] and out[i][3] is None: out[i][0] -= 2
    return out

def prune(d, maxs):
    """なくても解き方が変わらない木・岩・水と、だれも行けないマスを消す。"""
    def sig(q): return (q['turns'], q['ways'], q['shard'], q['states'])
    d = clean(d); base = fast.solve([d], maxs)[0]
    n = len(d['heights'])
    cand = [(x, y) for y in range(n) for x in range(n) if d['objects'][y][x] in 'TR~']
    for x, y in cand:
        v = copy.deepcopy(d); setc(v['objects'], x, y, '.')
        q = fast.solve([v], maxs)[0]
        if sig(q) == sig(base): d = v
    # 物が何もない離れ小島は、丸ごと消す
    left = set(land(d))
    keepc = {c for e in d['entities'] for c in ecells(e)} | {(x, y) for x, y in left if d['objects'][y][x] in '@G'}
    while left:
        comp = {left.pop()}; st = list(comp)
        while st:
            x, y = st.pop()
            for a, b in D4:
                q = (x + a, y + b)
                if q in left: left.discard(q); comp.add(q); st.append(q)
        if not comp & keepc:
            v = copy.deepcopy(d)
            for x, y in comp: setc(v['heights'], x, y, '.'); setc(v['objects'], x, y, '.')
            if sig(fast.solve([v], maxs)[0]) == sig(base): d = v
    # うしろ（北・東）の物を隠す岩は、細い木にする（ルールは同じ）
    keepc = {c for e in d['entities'] for c in ecells(e)} | {(x, y) for x, y in land(d) if d['objects'][y][x] in '@G'}
    for x, y in land(d):
        if d['objects'][y][x] == 'R' and keepc & {(x, y - 1), (x + 1, y - 1), (x, y - 2), (x + 1, y)}: setc(d['objects'], x, y, 'T')
    # 木を消してもだれも通れないマスは、島の外にする（まわりの形は残す）
    ch = True
    ent = {c for e in d['entities'] for c in ecells(e)}
    for x, y in land(d):
        if (x, y) in ent or d['objects'][y][x] != '.': continue
        nb = sum(hget(d, x + a, y + b) >= 0 for a, b in D4)
        if nb > 2: continue
        v = copy.deepcopy(d); setc(v['heights'], x, y, '.')
        if valid(v) and sig(fast.solve([v], maxs)[0]) == sig(base) and sum(1 for _ in land(v)) >= 26 and len({c for r in v['heights'] for c in r if c != '.'}) >= 3: d = v
    return d

def show(d):
    n = len(d['heights']); m = [[' ' if c == '.' else c for c in r] for r in d['heights']]
    k = [[c if c != '.' else ' ' for c in r] for r in d['objects']]
    ab = dict(slime='s', archer='A', boar='B', wolf='W', turtle='t', shadow='S', plate='p', gate='g', crystal='c', lift='l', teleport='w', spring='j', crumble='x', platform='=', crate='#', ice='i', mirror='m', slope='v', magnet='U', item='?', ball='o')
    for e in d['entities']:
        for j, c in enumerate(ecells(e)):
            ch = ab[e['type']]
            if e['type'] == 'item': ch = {'shard': '*', 'ladder': 'H', 'rope': 'r', 'spare': 'o'}[e['kind']]
            if e['type'] in ('slime', 'turtle') and j != e.get('start', 0): ch = '-' if k[c[1]][c[0]] == ' ' else k[c[1]][c[0]]
            k[c[1]][c[0]] = ch
    return '\n'.join(''.join(m[y]) + '  |' + ''.join(k[y]) + '|' for y in range(n))

def clean(d):
    d = copy.deepcopy(d)
    for e in d['entities']:
        for q in [q for q in e if q.startswith('_')]: del e[q]
        if e['type'] == 'slope' and isinstance(e.get('dir'), int): pass
    return d

def run(name, spec, sec, seed, verbose=False):
    rng = random.Random(seed); t0 = time.time(); pop = []
    if spec.get('base'): pop = [(-99, spec['base'], None)]
    def add(ds):
        nonlocal pop
        ds = [d for d in ds if d]
        if not ds: return
        bk = pop[-1][0] if len(pop) >= 12 else -999
        for d, o in zip(ds, score_all(ds, spec, bk)):
            if o: pop.append((o[0], d, o))
        pop.sort(key=lambda p: -p[0]); keep = []; sig = set()
        for p in pop:
            g = json.dumps(p[1]['heights']) + str(round(p[0], 1))
            if g in sig: continue
            sig.add(g); keep.append(p)
        pop = keep[:12]
    if not spec.get('base'):
        while time.time() - t0 < sec * .3: add([init(spec, rng) for _ in range(300)])
    while time.time() - t0 < sec:
        if not pop: add([init(spec, rng) for _ in range(300)]); continue
        ds = []
        for _ in range(120):
            p = pop[min(len(pop) - 1, int(rng.expovariate(.4)))]; ds.append(mutate(p[1], rng, spec))
        add(ds)
    return pop

if __name__ == '__main__':
    ap = argparse.ArgumentParser(); ap.add_argument('name'); ap.add_argument('--sec', type=float, default=60); ap.add_argument('--seed', type=int, default=1)
    ap.add_argument('--out', default='/tmp/evo'); ap.add_argument('--top', type=int, default=1); a = ap.parse_args()
    from evolve_specs import SPECS
    pop = run(a.name, SPECS[a.name], a.sec, a.seed)
    os.makedirs(a.out, exist_ok=True)
    for i, (s, d, o) in enumerate(pop[:a.top]):
        print(f"== {a.name} seed{a.seed} #{i} score={s:.1f} best={o[1]['turns'] if o else 0} ways={o[1]['ways'] if o else 0:.0f} states={o[1]['states'] if o else 0} detour={o[3] if o else 0}")
        print(show(d)); print(' '.join(o[1]['moves'])); print(' '.join(f'{n}:{w}' for n, w, g in o[2]))
        d = prune(d, 200000); print('-- 役割のない木を消した後'); print(show(d)); print(json.dumps([e for e in d['entities']], ensure_ascii=False).replace('"', "'"))
        json.dump(d, open(f'{a.out}/{a.name}_{a.seed}_{i}.json', 'w'), ensure_ascii=False)

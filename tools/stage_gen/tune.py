"""敵などの置き場所をランダムに試して、効いているもの（除いたときより手数が増えるもの）を探す。
python3 tune.py r3 24 --vary 1 --n 60 [--shard] [--max 100000] [--seed 1]
--vary は entities の番号（cell を持つもの）。--shard はかけら（kind shard の item）の場所も試す。"""
import sys, json, random, copy, argparse, importlib
sys.path.insert(0, '.')
from search import solve_all

ap = argparse.ArgumentParser()
ap.add_argument('mod'); ap.add_argument('sid')
ap.add_argument('--vary', type=int, nargs='*', default=[])
ap.add_argument('--n', type=int, default=60)
ap.add_argument('--shard', action='store_true')
ap.add_argument('--max', type=int, default=100000)
ap.add_argument('--seed', type=int, default=1)
ap.add_argument('--top', type=int, default=12)
a = ap.parse_args()
base = importlib.import_module(a.mod).STAGES[a.sid]
H, O = base['heights'], base['objects']
n = len(H)
used = set()
for e in base['entities']:
    if 'cell' in e: used.add(tuple(e['cell']))
    for c in e.get('cells', []): used.add(tuple(c))
free = [(x, y) for y in range(n) for x in range(n) if H[y][x] != '.' and O[y][x] == '.']
si = [k for k, e in enumerate(base['entities']) if e.get('type') == 'item' and e.get('kind', 'shard') == 'shard']
random.seed(a.seed)
cands = []
for _ in range(a.n):
    d = copy.deepcopy(base)
    taken = set(used)
    pos = {}
    for k in a.vary + (si if a.shard else []):
        taken.discard(tuple(d['entities'][k]['cell']))
    for k in a.vary + (si if a.shard else []):
        c = random.choice([f for f in free if f not in taken])
        taken.add(c)
        d['entities'][k]['cell'] = list(c)
        pos[k] = c
    d['check_without'] = a.vary
    d['check_shard'] = True
    d['_pos'] = pos
    cands.append(d)
res = solve_all(cands, a.max)
out = []
for d, r in zip(cands, res):
    if r['turns'] > 0:
        sh = r.get('shard', -1)
        out.append((r['turns'] - r.get('without', 0), r['turns'], sh - r['turns'] if sh > 0 else -99, d['_pos'], ' '.join(r['moves'])))
out.sort(key=lambda o: (o[0], o[1]), reverse=True)
seen = set()
for o in out:
    if str(o[3]) in seen: continue
    seen.add(str(o[3]))
    print(o)
    if len(seen) >= a.top: break

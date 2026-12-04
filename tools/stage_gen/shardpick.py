"""かけらの置き場所の候補を並べて解き、寄り道が +2〜+4 になるマスを探す。
python3 shardpick.py r5 41 [--max 150000] [--cells 1,1 3,7 ...]（--cells がなければ、主人公の通り道のとなりを候補にする）"""
import sys, copy, argparse, importlib, json, os
sys.path.insert(0, '.')
from search import solve_all
ap = argparse.ArgumentParser()
ap.add_argument('mod'); ap.add_argument('sid')
ap.add_argument('--max', type=int, default=150000)
ap.add_argument('--cells', nargs='*', default=[])
ap.add_argument('--n', type=int, default=16)
a = ap.parse_args()
base = importlib.import_module(a.mod).STAGES[a.sid]
H, O = base['heights'], base['objects']
n = len(H)
si = [k for k, e in enumerate(base['entities']) if e.get('type') == 'item' and e.get('kind', 'shard') == 'shard'][0]
used = set()
for k, e in enumerate(base['entities']):
    if k == si: continue
    if 'cell' in e: used.add(tuple(e['cell']))
    for c in e.get('cells', []): used.add(tuple(c))
if a.cells:
    cells = [tuple(int(v) for v in c.split(',')) for c in a.cells]
else:
    import random
    random.seed(1)
    free = [(x, y) for y in range(n) for x in range(n) if H[y][x] != '.' and O[y][x] == '.' and (x, y) not in used]
    cells = random.sample(free, min(a.n, len(free)))
cands = []
for c in cells:
    d = copy.deepcopy(base)
    d['entities'][si]['cell'] = list(c)
    d['check_shard'] = True
    cands.append(d)
res = solve_all(cands, a.max)
for c, r in sorted(zip(cells, res), key=lambda t: (t[1].get('shard', -1) - t[1]['turns'])):
    sh = r.get('shard', -1)
    print(c, 'best', r['turns'], 'shard', sh, 'detour', sh - r['turns'] if sh > 0 else None)

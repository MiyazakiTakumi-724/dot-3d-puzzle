"""解の手順から主人公の通るマスを出し、寄り道 +2 になりそうな（通り道のとなりで、通らない）マスを挙げる。
python3 route.py 41   （歩く手だけを数える。ワープ・ジャンプ台は正しくない）"""
import json, sys, os
ROOT = os.path.normpath(os.path.join(os.path.dirname(__file__), '..', '..'))
sid = sys.argv[1]
d = json.load(open(os.path.join(ROOT, 'stages', sid + '.json')))
H, O = d['heights'], d['objects']
n = len(H)
pos = [(x, y) for y in range(n) for x in range(n) if O[y][x] == '@'][0]
D = {'N': (0, -1), 'E': (1, 0), 'S': (0, 1), 'W': (-1, 0)}
path = [pos]
for m in d['solution']:
    if m in D:
        pos = (pos[0] + D[m][0], pos[1] + D[m][1]); path.append(pos)
ps = set(path)
cands = set()
for (x, y) in path:
    for dx, dy in D.values():
        c = (x + dx, y + dy)
        if c in ps or not (0 <= c[0] < n and 0 <= c[1] < n): continue
        if H[c[1]][c[0]] == '.' or O[c[1]][c[0]] != '.': continue
        if abs(int(H[c[1]][c[0]]) - int(H[y][x])) <= 1:
            cands.add(c)
for y in range(n):
    print(''.join('o' if (x, y) in ps else ('c' if (x, y) in cands else (H[y][x] if O[y][x] == '.' else O[y][x])) for x in range(n)))
print(sorted(cands))

"""ステージの JSON を書く小さな道具（2026-12-05 全マップの作り直しで使った）。

各地方のファイル（r1.py など）が STAGES = {id: dict} を持ち、
  python3 tools/stage_gen/r1.py        で stages/<id>.json を書く（par・best・solution は空にする）
そのあと godot --headless -s tools/solve.gd -- <id> --write で最短と目標ターン数を入れる。
地図は heights（数字。'.' は島の外）と objects（@ 主人公 G 旗 T 木 R 岩 F 花 ~ 水）を同じ大きさの行で書く。
"""
import json, os, sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(__file__), '..', '..'))
KEYS = ['name', 'points', 'hint', 'objectives', 'par', 'best', 'solution', 'shard_solution',
        'start_dir', 'start_layer', 'hero_ball', 'start_ladders', 'start_ropes', 'theme', 'heights', 'objects', 'entities']


def check(sid, d):
    h, o = d['heights'], d['objects']
    n = len(h)
    assert len(o) == n, f'{sid}: objects の行数'
    for r in h + o:
        assert len(r) == n, f'{sid}: 正方形でない行 {r!r}'
    assert all(c in '.0123456789' for r in h for c in r), f'{sid}: 高さに数字でないもの（水のマスも高さを書く。書かないと島の外と同じになり、箱が沈まずに消える）'
    starts = sum(r.count('@') for r in o)
    assert starts == 1, f'{sid}: @ が {starts}'
    for y in range(n):
        for x in range(n):
            if o[y][x] in '@GTRF~' and h[y][x] == '.':
                raise AssertionError(f'{sid}: 島の外に物 {o[y][x]} ({x},{y})')


def write(sid, d):
    d = dict(d)
    d.setdefault('hint', '')
    d.setdefault('start_dir', 'S')
    d['par'] = 0
    d['best'] = 0
    d['solution'] = []
    d['shard_solution'] = []
    check(sid, d)
    lines = ['{']
    keys = [k for k in KEYS if k in d] + [k for k in d if k not in KEYS]
    for i, k in enumerate(keys):
        v = d[k]
        comma = ',' if i < len(keys) - 1 else ''
        if k in ('heights', 'objects'):
            lines.append(f'  "{k}": [')
            for j, r in enumerate(v):
                lines.append('    ' + json.dumps(r, ensure_ascii=False) + (',' if j < len(v) - 1 else ''))
            lines.append('  ]' + comma)
        elif k == 'entities':
            lines.append('  "entities": [')
            for j, e in enumerate(v):
                lines.append('    ' + json.dumps(e, ensure_ascii=False) + (',' if j < len(v) - 1 else ''))
            lines.append('  ]' + comma)
        else:
            lines.append(f'  "{k}": ' + json.dumps(v, ensure_ascii=False) + comma)
    lines.append('}')
    path = os.path.join(ROOT, 'stages', sid + '.json')
    with open(path, 'w') as f:
        f.write('\n'.join(lines) + '\n')
    return path


def main(stages):
    only = sys.argv[1:]
    for sid, d in stages.items():
        if only and sid not in only:
            continue
        write(sid, d)
        print('wrote', sid)


# 書きやすくする小さな関数
def item(x, y, kind='shard'):
    return {'type': 'item', 'cell': [x, y], 'kind': kind}

def slime(path, mode='pingpong', start=0, **kw):
    return dict({'type': 'slime', 'path': [list(c) for c in path], 'mode': mode, 'start': start}, **kw)

def turtle(path, mode='pingpong', start=0, **kw):
    return dict({'type': 'turtle', 'path': [list(c) for c in path], 'mode': mode, 'start': start}, **kw)

def one(kind, x, y, **kw):
    return dict({'type': kind, 'cell': [x, y]}, **kw)

def cells(kind, cs, **kw):
    return dict({'type': kind, 'cells': [list(c) for c in cs]}, **kw)

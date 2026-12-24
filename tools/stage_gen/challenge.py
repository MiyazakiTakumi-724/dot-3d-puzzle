"""挑戦（1面に1つの追加の条件。design.md 15章）を stages/challenges.json に書く。
python3 challenge.py            条件を守る最短と手順を解いて書く
python3 challenge.py --options 12   その面で、目標ターン数の中でできる条件の一覧（= は最短と同じ手数）"""
import json, sys
import fast

# id → (条件, 数)。数は drops（落とせる回数）・shard と turns（ターン数。0 なら自動）だけ
PICK = {
    '01': ('shard', 0), '02': ('drops', 2), '03': ('all_kill', 0), '04': ('shard', 0), '05': ('drops', 1),
    '06': ('shard', 0), '07': ('shard', 0), '08': ('shard', 0), '09': ('drops', 2), '10': ('shard', 0),
    '11': ('shard', 0), '12': ('drops', 1), '13': ('shard', 0), '14': ('no_kill', 0), '15': ('all_kill', 0),
    '16': ('shard', 0), '17': ('all_kill', 0), '18': ('drops', 1), '19': ('shard', 0), '20': ('shard', 0),
    '21': ('drops', 1), '22': ('all_kill', 0), '23': ('no_kill', 0), '24': ('drops', 1), '25': ('drops', 3),
    '26': ('all_kill', 0), '27': ('drops', 1), '28': ('drops', 3), '29': ('drops', 3), '30': ('shard', 0),
    '31': ('drops', 0), '32': ('drops', 1), '33': ('shard', 0), '34': ('drops', 0), '35': ('no_kill', 0),
    '36': ('drops', 3), '37': ('shard', 0), '38': ('drops', 0), '39': ('shard', 0), '40': ('shard', 0),
    '41': ('shard', 0), '42': ('shard', 0), '43': ('shard', 0), '44': ('shard', 0), '45': ('shard', 0),
    '46': ('drops', 2), '47': ('by_shot', 0), '48': ('all_kill', 0), '49': ('shard', 0), '50': ('shard', 0),
    'hidden/1a': ('drops', 1), 'hidden/1b': ('turns', 0), 'hidden/2a': ('all_kill', 0), 'hidden/2b': ('turns', 0),
    'hidden/3a': ('turns', 0), 'hidden/3b': ('drops', 1), 'hidden/4a': ('drops', 2), 'hidden/4b': ('drops', 1),
    'hidden/5a': ('turns', 0), 'hidden/5b': ('turns', 0),
}

def options(d):
    t = [e['type'] for e in d['entities']]; k = [e.get('kind') for e in d['entities']]
    o = [{'kind': 'drops', 'n': n} for n in range(sum(m.startswith('drop') for m in d['solution']))]
    if 'crate' in t: o += [{'kind': 'no_push'}, {'kind': 'by_crate'}]
    if 'ladder' in k or 'rope' in k or d.get('start_ladders') or d.get('start_ropes'): o.append({'kind': 'no_tool'})
    for a, b in (('spring', 'no_spring'), ('teleport', 'no_teleport'), ('gate', 'by_gate'), ('archer', 'by_shot'), ('boar', 'by_fall')):
        if a in t: o.append({'kind': b})
    o += [{'kind': 'multi'}] + ([] if 'defeat' in d['objectives'] else [{'kind': 'no_kill'}, {'kind': 'all_kill'}])
    return o + ([{'kind': 'shard'}] if 'shard' in k else [])

def main():
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    if '--options' in sys.argv:
        for i in args or fast.all_ids():
            d = fast.load(i); o = options(d)
            rs = fast.solve([d] * len(o), 4000000, chs=o)
            print(i, d['name'], f"best {d['best']} 目標 {d['par']} |", ' '.join(f"{c['kind']}{c.get('n', '')}:{r['turns']}" + ('=' if r['turns'] == d['best'] else '')
                  for c, r in zip(o, rs) if 0 < r['turns'] <= d['par']))
        return
    out = {}
    ids = [i for i in fast.all_ids() if i in PICK]
    ds = [fast.load(i) for i in ids]
    chs = [{'kind': PICK[i][0], 'n': PICK[i][1]} for i in ids]
    for i, d, c, r in zip(ids, ds, chs, fast.solve(ds, 6000000, chs=chs)):
        assert 0 < r['turns'] <= d['par'], (i, c, r['turns'], d['par'])
        n = c['n'] or {'shard': r['turns'] + max(0, (d['par'] - r['turns'] - 1) // 2), 'turns': r['turns']}.get(c['kind'], 0)
        assert c['kind'] != 'shard' or n < d['par'], i
        out[i] = {'kind': c['kind'], 'n': n, 'best': r['turns'], 'solution': r['moves']}
        same = sum(m.startswith('drop') for m in d['solution'])
        print(i, c['kind'], n, 'best', r['turns'], '/', d['par'], '★最短でもう守れている' if c['kind'] == 'drops' and same <= n else '')
    with open(fast.ROOT + '/stages/meta/challenges.json', 'w') as f:
        f.write('{\n' + ',\n'.join(f'"{i}": ' + json.dumps(v, ensure_ascii=False) for i, v in out.items()) + '\n}\n')

if __name__ == '__main__':
    main()

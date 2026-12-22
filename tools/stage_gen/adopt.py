"""evolve.py で育てた面を、地方のファイル（r1.py など）の STAGES に入れる。
python3 adopt.py 23 /tmp/evo/23_1_0.json   名前・ポイント・ヒントは今のものを残す（あとで手で直す）"""
import importlib, json, re, sys
sys.path.insert(0, '.')

def module_of(sid):
    return 'hidden' if sid.startswith('hidden/') else 'r%d' % ((int(sid) - 1) // 10 + 1)

def block(sid, d):
    q = lambda v: json.dumps(v, ensure_ascii=False)
    def rows(k): return f"    {k}=[\n" + ',\n'.join(f"        '{r}'" for r in d[k]) + "],\n"
    o = f"STAGES['{sid}'] = dict(\n    name={d['name']!r}, theme={d['theme']!r}, objectives={d['objectives']!r}"
    for k in ('hero_ball', 'start_ladders', 'start_ropes'):
        if d.get(k) is not None: o += f", {k}={d[k]!r}"
    o += f",\n    points={d['points']!r},\n"
    if d.get('hint'): o += f"    hint={d['hint']!r},\n"
    o += rows('heights') + rows('objects') + "    entities=[\n" + ',\n'.join('        ' + repr(e) for e in d['entities']) + "])\n"
    return o

def adopt(sid, new, **text):
    mod = module_of(sid); old = importlib.import_module(mod).STAGES[sid]
    d = {k: new[k] for k in ('objectives', 'heights', 'objects', 'entities')}
    for k in ('hero_ball', 'start_ladders', 'start_ropes'):
        if k in new: d[k] = new[k]
    for k in ('name', 'theme', 'points', 'hint'): d[k] = text.get(k, old.get(k, ''))
    for e in d['entities']:   # 動く床の地面は下の高さにそろえる
        if e['type'] == 'lift':
            for x, y in e['cells']: r = d['heights'][y]; d['heights'][y] = r[:x] + str(e['low']) + r[x + 1:]
    src = open(mod + '.py').read()
    pat = re.compile(r"STAGES\['" + re.escape(sid) + r"'\] = dict\(.*?\n(?=\n*(?:STAGES\[|ICE\d+|$(?![\s\S])))", re.S)
    assert len(pat.findall(src)) == 1, sid
    open(mod + '.py', 'w').write(pat.sub(lambda m: block(sid, d), src))

if __name__ == '__main__':
    adopt(sys.argv[1], json.load(open(sys.argv[2])))

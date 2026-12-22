"""evolve.py で育てる面の材料（広さ・目標・置く物・ねらう手数）。2026-12-22 の作り直しで使ったもの。"""
def e(t, **k): return dict({'type': t}, **k)
G, D = ['goal'], ['defeat']
pl, gt, lf = (lambda c: e('plate', channel=c)), (lambda c: e('gate', channel=c)), (lambda c, n=1: e('lift', channel=c, _n=n))
wolf, shadow, mshadow, crate = e('wolf'), e('shadow'), e('shadow', mirror=True), e('crate')
def it(k): return e('item', kind=k)
def S(n, obj, theme, turns, *ents, **k): return dict(dict(n=n, objectives=obj, theme=theme, turns=turns, ents=list(ents)), **k)
SPECS = {
 '03': S(7, G, 'grass', (9, 12), e('slime', _len=5), trees=2, acts=1, max_acts=1, hs=[0, 1, 1, 2]),
 '06': S(8, G, 'grass', (13, 18), crate, e('slime', _len=4), trees=2, water=5, hs=[0, 0, 1, 1, 2, 3], must_fill=True),
 '09': S(9, D, 'grass', (14, 18), e('crumble', _n=2), e('slime', _len=3), e('slime', _len=4)),
 '11': S(7, G, 'hill', (10, 14), e('teleport'), e('teleport'), e('slime', _len=6), trees=2),
 '12': S(7, G, 'mountain', (11, 15), e('spring'), e('spring'), e('slime', _len=4), trees=2, hs=[0, 0, 1, 2, 3, 4, 5]),
 '21': S(8, D, 'mist', (8, 11), wolf),
 '22': S(9, G, 'mist', (12, 16), wolf, trees=4),
 '23': S(9, G, 'mist', (13, 18), pl('a'), lf('a'), wolf),
 '24': S(10, G, 'mist', (16, 22), e('crumble', _n=3), wolf, it('ladder'), hs=[0, 0, 1, 2, 3, 4]),
 '26': S(11, G, 'mist', (17, 23), pl('a'), gt('a'), wolf, e('spring'), trees=5),
 '28': S(12, D, 'mist', (16, 22), e('teleport'), e('teleport'), wolf, wolf, crate, trees=5),
 '29': S(12, D, 'mist', (17, 23), e('archer'), e('mirror'), wolf, wolf, trees=5),
 '36': S(12, D, 'lava', (16, 22), e('turtle', _len=8), wolf, e('slope', _n=2), trees=4, water=3),
 '37': S(12, D, 'lava', (16, 22), e('turtle', _len=7), e('turtle', _len=7), e('magnet'), trees=4, water=3),
 '39': S(13, G, 'lava', (18, 24), e('turtle', _len=7), it('rope'), e('crumble', _n=2), trees=4, water=3),
 '41': S(10, D, 'tower', (11, 16), shadow, trees=4),
 '43': S(11, G, 'tower', (15, 20), shadow, pl('a'), lf('a'), trees=5),
 '45': S(12, D, 'tower', (17, 23), shadow, mshadow, it('spare'), trees=5),
 '46': S(13, D, 'tower', (18, 24), shadow, wolf, e('crumble', _n=2), trees=6),
 '47': S(13, D, 'tower', (18, 25), e('archer'), shadow, e('mirror'), trees=6),
 '48': S(14, G, 'tower', (20, 27), e('platform', _n=3), shadow, pl('a'), gt('a'), e('spring'), crate, trees=6),
 '49': S(15, G, 'tower', (22, 30), shadow, pl('a'), gt('a'), pl('b'), lf('b'), crate, trees=7),
 'h1a': S(10, G, 'grass', (18, 24), crate, e('slime', _len=5), pl('a'), gt('a'), pl('b'), gt('b')),
 'h3a': S(12, D, 'mist', (18, 24), wolf, wolf, wolf, e('crumble', _n=2), crate, trees=5),
 'h4a': S(12, D, 'lava', (18, 24), e('turtle', _len=7), e('turtle', _len=6), e('slope', _n=2), it('spare'), trees=4, water=3),
 'h4b': S(12, G, 'lava', (18, 24), e('turtle', _len=7), wolf, it('ladder'), trees=4, water=3, hs=[0, 0, 1, 2, 3, 5]),
 'h5b': S(13, G, 'tower', (19, 26), shadow, mshadow, pl('a'), gt('a'), pl('b'), gt('b'), trees=6),
 '25': S(10, D, 'mist', (13, 18), wolf, wolf, e('spring'), trees=4),
 '27': S(11, G, 'mist', (16, 22), e('ice', _n=12), wolf, wolf, trees=5),
 '31': S(9, G, 'lava', (9, 12), e('turtle', _len=6), trees=3, water=2),
 '32': S(10, D, 'lava', (11, 16), e('turtle', _len=6), e('teleport'), trees=3, water=2),
 '34': S(11, G, 'lava', (13, 19), e('archer'), e('crystal', channel='a'), gt('a'), e('turtle', _len=6), trees=4, water=2),
 '35': S(11, G, 'lava', (15, 20), e('turtle', _len=7), crate, trees=4, water=3),
 '38': S(13, G, 'lava', (17, 23), e('turtle', _len=7), it('ladder'), e('spring'), trees=4, water=3, hs=[0, 0, 1, 2, 3, 4, 5]),
 '42': S(11, D, 'tower', (12, 17), mshadow, trees=5),
 '44': S(12, D, 'tower', (15, 21), shadow, e('teleport'), trees=5),
 'h3b': S(12, D, 'mist', (17, 23), e('archer'), e('crystal', channel='a'), gt('a'), wolf, wolf, trees=5),
 'h5a': S(12, D, 'tower', (18, 24), shadow, mshadow, crate, trees=5),
 '50': S(15, D, 'tower', (26, 36), e('shadow', boss=True, hp=3), trees=6, max=90000, acts=3),
}

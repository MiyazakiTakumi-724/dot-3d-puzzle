"""ランダムに候補を作り、batch_solve.gd でまとめて解いて、よいものを選ぶ。"""
import json, os, subprocess, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, '..', '..'))

def solve_all(cands, max_states=200000):
    with tempfile.TemporaryDirectory() as t:
        a, b = os.path.join(t, 'in.json'), os.path.join(t, 'out.json')
        json.dump(cands, open(a, 'w'))
        subprocess.run(['godot', '--headless', '--path', ROOT, '-s', 'tools/stage_gen/batch_solve.gd', '--', a, b, str(max_states)],
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=3000)
        return json.load(open(b))

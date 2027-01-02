#!/usr/bin/env python3
"""주인공이 든 무기를 그대로 오려 장비 그림으로 만든다. 도트로 옮기는 일은 Picxel(GPL-3.0, 도구로만 씀)이 한다.
실행: python3 tools/kit/weapons.py 받은폴더 작업폴더"""
import re, subprocess, sys
from multiprocessing import Pool
from pathlib import Path
import numpy as np
from PIL import Image
ROOT = Path(__file__).resolve().parents[2]; sys.path.insert(0, str(ROOT / 'tools'))
RAMP = {m[0]: [tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) for h in re.findall(r'#\w{6}', m[1])] for m in re.findall(r'"([wa]\d)": \[("#[^\]]+)\]', (ROOT / 'scripts/gear.gd').read_text())}
def dye(im, mask, rp): # 게임의 물들이기(shaders/gear.gdshaderinc)와 같은 계산
    b = np.clip((im[..., 0] * .3 + im[..., 1] * .59 + im[..., 2] * .11) * 1.3 / 255, 0, 1); t = np.clip((b - .25) / .75, 0, 1) * 3; r = np.array(rp, float); k = lambda x: np.clip(x, 0, 1)[..., None]; s = np.clip(t - 1, 0, 1); s = (s * s * (3 - 2 * s))[..., None]
    c = (r[0] + (r[1] - r[0]) * k(t)) * (1 - s) + (r[2] + (r[3] - r[2]) * k(t - 2)) * s; e = np.clip((b - .02) / .25, 0, 1); c *= (.12 + .88 * e * e * (3 - 2 * e))[..., None]; o = im.copy(); o[..., :3] = im[..., :3] * (1 - mask[..., None]) + c * mask[..., None]; return o
def cut(name): # 무기 한 자루를 비스듬히 세운다
    import paint_rig as R; H = R.HEROES[name](); W = H['weapon'].get('l' if name == 'danbi' else 'r') or H['weapon']['l']; a, b = W['part'].bones[0]; q = W['part'].img; al = q[..., 3:4] / 255; im = np.concatenate([np.where(al > .01, q[..., :3] / np.maximum(al, .01), 0), q[..., 3:4]], -1); m = np.where(al[..., 0] > .01, q[..., 5] / np.maximum(al[..., 0], .01) / 255, 0)
    if name == 'danbi': m = (im[..., 0] > im[..., 2] * 1.25) * 1. * (im[..., 1] < im[..., 0] * .86)
    d = np.degrees(np.arctan2(b[1] - a[1], b[0] - a[0])); turn = 0 if name == 'danbi' else d + 50
    return np.clip(im, 0, 255).astype(np.uint8), m.clip(0, 1), turn
def one(a):
    src, tmp, i, name = a; im, m, turn = cut(name); tool = src / 'See-Sol-Lab_Picxel/scripts/picxel.py'; r = []
    for t in range(7):
        q = Image.fromarray(dye(im.astype(float), m, RAMP[f'w{t}']).astype(np.uint8) if t else im, 'RGBA').rotate(turn, Image.BICUBIC, expand=True); q = q.crop(q.getchannel('A').getbbox())
        if name in ('haeon', 'mir', 'hanui'): q = q.crop((int(q.width * .42), 0, q.width, int(q.height * .58))) # 긴 자루는 머리 쪽만 크게
        if name == 'geuru': w = Image.new('RGBA', (int(q.width * 1.5), q.height)); w.alpha_composite(q, (0, 0)); w.alpha_composite(q, (int(q.width * .5), 0)); q = w
        n = Path(tmp) / f'w{i}_{t}'; q.save(f'{n}.png'); subprocess.run([sys.executable, str(tool), 'import', f'{n}.png', '--size', '64', '--palette', 'custom', '--colors', '16', '-o', f'{n}.pxg'], check=True, capture_output=True); subprocess.run([sys.executable, str(tool), 'render', f'{n}.pxg', '-o', str(Path(tmp) / 'pxg')], check=True, capture_output=True); r.append(f'{n.name}')
    return r
if __name__ == '__main__':
    import paint_rig as R
    src, tmp = Path(sys.argv[1]), Path(sys.argv[2]); tmp.mkdir(parents=True, exist_ok=True)
    with Pool(3) as p: print(p.map(one, [(src, tmp, i, n) for i, n in enumerate(R.ORDER)]))

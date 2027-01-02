#!/usr/bin/env python3
"""가방과 장비 그림을 모은다: 무기(Picxel) + 요리(Texel Studio) + 금화와 물약(pixel-asset-gen) + 옛 그림(Scale2x) → codixel 마무리 →
층이 나뉜 icons/*.ora → Pixelorama가 읽어 art/*.png로 내보낸다. 몸짓 단추 그림은 pixel-cat이 만든다.
실행: python3 tools/kit/icons.py 받은폴더 작업폴더 고도실행파일 pixel-cat실행파일"""
import io, json, os, subprocess, sys, zipfile
from pathlib import Path
import numpy as np
from PIL import Image
ROOT = Path(__file__).resolve().parents[2]; sys.path.insert(0, str(ROOT / 'tools/kit')); from kit import grow
SRC, TMP, GODOT, CAT = Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3], sys.argv[4]; OLD = ROOT / 'tools/kit/old'; I = TMP / 'i'; I.mkdir(exist_ok=True, parents=True)
def png(im): b = io.BytesIO(); im.save(b, 'PNG'); return b.getvalue()
def ora(path, size, layers): # 첫 층이 맨 위
    w, h = size; x = '<?xml version="1.0" encoding="UTF-8"?><image version="0.0.3" w="%d" h="%d"><stack>%s</stack></image>' % (w, h, ''.join(f'<layer name="{n}" src="data/l{i}.png" x="0" y="0" opacity="1.0" visibility="visible" composite-op="svg:src-over"/>' for i, (n, _) in enumerate(layers))); full = Image.new('RGBA', size)
    for _, im in reversed(layers): full.alpha_composite(im)
    with zipfile.ZipFile(path, 'w') as z: z.writestr(zipfile.ZipInfo('mimetype'), 'image/openraster'); z.writestr('stack.xml', x); [z.writestr(f'data/l{i}.png', png(im)) for i, (_, im) in enumerate(layers)]; z.writestr('mergedimage.png', png(full)); z.writestr('Thumbnails/thumbnail.png', png(full.resize((min(256, w), max(1, h * min(256, w) // w)))))
    return full
def export(path, out): # Pixelorama 명령줄
    import signal, time; p = subprocess.Popen(['xvfb-run', '-a', GODOT, '--path', str(SRC / 'Orama-Interactive_Pixelorama'), '--rendering-method', 'gl_compatibility', '--audio-driver', 'Dummy', '--', str(path), '--export', '--output', str(out)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
    for _ in range(90): # 내보낸 뒤에도 창이 남아 있어 파일이 다 써지면 닫는다
        time.sleep(1)
        if p.poll() is not None or (out.exists() and time.time() - out.stat().st_mtime > 2): break
    if p.poll() is None: os.killpg(p.pid, signal.SIGTERM); p.wait()
jobs = []; GC, IC = 68, 52
def old(sheet, cell, x, y): return Image.fromarray(grow(np.array(Image.open(OLD / f'{sheet}.png').convert('RGBA').crop((x * cell, y * cell, x * cell + cell, y * cell + cell))), 1))
def add(im, key, w, rim): im = im if max(im.size) <= w - 4 else im.resize((w - 4,) * 2); im.save(I / f'{key}_s.png'); jobs.append([str(I / f'{key}_s.png'), str(I / f'{key}.png'), w, rim]); return key
G = {(r, t): add(Image.open(TMP / f'w/pxg/w{r}_{t}.png').convert('RGBA') if r < 8 else old('gear', 32, t, r), f'g{r}_{t}', GC, r >= 8) for r in range(10) for t in range(7)}
DISH = ['grill', 'stew', 'stir', 'soup', 'spicy', 'feast', 'burnt']; PAG = SRC / 'MozeeB_pixel-asset-gen'
if not (TMP / 'pag').exists(): subprocess.run([sys.executable, 'generate_assets.py', '--look', 'vivid', '--only', 'items', '--output', str(TMP / 'pag')], cwd=PAG, check=True, capture_output=True)
T = {i: add(old('items', 24, i, 0) if i < 8 else Image.open(TMP / f'dish/{DISH[i - 8]}.png').convert('RGBA'), f't{i}', IC, i < 8) for i in range(15)}
def drop(n): # 어두운 얼룩은 금빛으로 밝히고 두꺼운 테두리는 깎는다
    from scipy import ndimage as nd
    a = np.array(Image.open(TMP / f'pag/items/{n}.png').convert('RGBA')); m = a[..., 3] > 127; inn = nd.binary_erosion(m, iterations=2) | (nd.binary_erosion(m) & (a[..., :3].max(-1) > 90)); l = a[..., :3].max(-1)
    if 'coin' in n: a[inn & (l <= 110), :3] = (214, 142, 30); a[inn & (l <= 64) & (np.indices(l.shape).sum(0) > 17), :3] = (176, 104, 20)
    b = grow(a, 2); k = nd.binary_erosion(b[..., 3] > 127, iterations=4); b[~k] = 0; return Image.fromarray(b)
coin = Image.new('RGBA', (192, 64)); [coin.paste(drop(n), (i * 64, 0)) for i, n in enumerate(('misc/coin', 'gems/ruby', 'gems/emerald'))]
json.dump(jobs, open(TMP / 'jobs.json', 'w')); subprocess.run(['node', str(ROOT / 'tools/kit/finish.js'), str(SRC), str(TMP / 'jobs.json')], check=True)
def put(size, cells): im = Image.new('RGBA', size); [im.paste(Image.open(I / f'{k}.png'), (x, y)) for k, x, y in cells]; return im
sz = (GC * 7, GC * 10); ora(ROOT / 'tools/kit/icons/gear.ora', sz, [(n, put(sz, [(G[r, t], t * GC, r * GC) for r in R for t in range(7)])) for n, R in (('무기', range(8)), ('옷', [8]), ('장신구', [9]))])
sz = (IC * 16, IC); ora(ROOT / 'tools/kit/icons/items.ora', sz, [(n, put(sz, [(T[i], i * IC, 0) for i in R])) for n, R in (('물고기', range(4)), ('재료', range(4, 8)), ('요리', range(8, 15)))])
coin.save(ROOT / 'art/drop_coin.png')
for n in ('gear', 'items'):
    out = TMP / f'{n}_out.png'; out.unlink(missing_ok=True); export(ROOT / f'tools/kit/icons/{n}.ora', out); im = Image.open(out); assert im.size == ((GC * 7, GC * 10) if n == 'gear' else (IC * 16, IC)), im.size; im.save(ROOT / f'art/{n}.png'); print(n, im.size, 'Pixelorama가 내보냄')
# 몸짓 단추: 주인공마다 여섯 장 (춤, 만세, 끄덕, 팔짱, 앉기, 낮잠)
o = Image.new('RGBA', (64 * 9, 64 * 8)); E = [(0, 3), (1, 4), (2, 4), (3, 4), (4, 2), (5, 2)]
for h in range(8):
    s = Image.open(ROOT / f"art/hero{f'_{h}' if h else ''}_e.webp").convert('RGBA')
    for k, (r, c) in enumerate(E):
        a = I / f'e{h}_{k}.png'; b = I / f'e{h}_{k}_p.png'; q = s.crop((c * 528, r * 528, c * 528 + 528, r * 528 + 528)); q = q.crop(q.getbbox()); m = max(q.size); w = Image.new('RGBA', (m, m)); w.paste(q, ((m - q.width) // 2, m - q.height)); w.save(a)
        subprocess.run([CAT, 'convert', str(a), '--mode', 'grid', '--grid', '60', '--sampling', 'ink', '--colors', '24', '--scale', '1', '-o', str(b)], check=True, capture_output=True); p = Image.open(b).convert('RGBA'); p = p if max(p.size) <= 64 else p.resize((60, 60), 0); o.paste(p, (k * 64 + (64 - p.width) // 2, h * 64 + 62 - p.height))
for i in range(3): q = Image.open(ROOT / f'art/pet_{i}.webp').convert('RGBA').crop((0, 0, 256, 256)); q = q.crop(q.getbbox()); q.thumbnail((58, 58), Image.LANCZOS); [o.paste(q, ((6 + i) * 64 + (64 - q.width) // 2, h * 64 + 60 - q.height)) for h in range(8)]
o.save(ROOT / 'art/emo_icons.png'); print('몸짓 단추', o.size)

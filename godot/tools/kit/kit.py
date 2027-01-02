#!/usr/bin/env python3
"""깃허브에서 받은 도트 도구 열 개로 게임 그림을 만든다. 실행: python3 tools/kit/kit.py 받은폴더 작업폴더 할일…
할일: pets(nb3+codixel), px(SpriteCast에 든 PVFX). 나머지는 README.md"""
import json, subprocess, sys
from pathlib import Path
import numpy as np
from PIL import Image
ROOT = Path(__file__).resolve().parents[2]; ART = ROOT / 'art'

def grow(a, n=2):
    """Scale2x: 계단진 도트를 색을 새로 만들지 않고 매끈하게 두 배로 키운다"""
    for _ in range(n):
        a = a.copy(); a[a[..., 3] < 128] = 0; a[a[..., 3] >= 128, 3] = 255; k = a.view(np.uint32)[..., 0] if a.flags['C_CONTIGUOUS'] else np.ascontiguousarray(a).view(np.uint32)[..., 0]; p = np.pad(k, 1, mode='edge'); B, D, F, H, E = p[:-2, 1:-1], p[1:-1, :-2], p[1:-1, 2:], p[2:, 1:-1], k; ok = (B != H) & (D != F); o = np.zeros((k.shape[0] * 2, k.shape[1] * 2), np.uint32)
        o[::2, ::2] = np.where(ok & (D == B), D, E); o[::2, 1::2] = np.where(ok & (B == F), F, E); o[1::2, ::2] = np.where(ok & (D == H), D, E); o[1::2, 1::2] = np.where(ok & (H == F), F, E); a = o.view(np.uint8).reshape(*o.shape, 4)
    return a

def paint(c):
    """네 배로 키운 도트를 붓으로 칠한 듯 풀고 먹선을 두른다"""
    from scipy import ndimage as nd
    k = (c[..., 3] > 127).astype(np.float32); k = (nd.gaussian_filter(nd.binary_closing(np.pad(k > 0, 8), iterations=4)[8:-8, 8:-8].astype(np.float32), 2.2)); m = np.clip((k - .42) * 7, 0, 1); a = (c[..., 3:4] > 127).astype(np.float32); g = lambda s: np.stack([nd.gaussian_filter(c[..., i] * a[..., 0], s) for i in range(3)], -1) / np.maximum(nd.gaussian_filter(a[..., 0], s), .02)[..., None]
    f = g(1.9); f = np.clip(f + (f - g(5)) * .45, 0, 255); l = f @ np.array([.3, .59, .11], np.float32); f = np.clip(l[..., None] + (f - l[..., None]) * 1.3, 0, 255) * (1 - .2 * np.clip((l[..., None] - 150) / 105, 0, 1)); d = nd.distance_transform_edt(m > .5); w = np.clip((4.6 - d) / 2.2, 0, 1)[..., None]; f = f * (1 - w) + np.array([52, 24, 26]) * w; return np.concatenate([f, m[..., None] * 255], -1).astype(np.uint8)

def pets(src, tmp):
    d = src / 'cayden970207_nb3-pixel-character-craft/starters/quad_pet_64'
    names = ['calico_cat', 'shiba_inu', 'teacup_piggy']
    for n in names: Image.fromarray(grow(np.array(Image.open(d / f'{n}_1x.png').convert('RGBA')))).save(tmp / f'{n}_4x.png')
    subprocess.run(['node', str(ROOT / 'tools/kit/pets_rig.js'), str(src), str(tmp)], check=True)
    for i, n in enumerate(names):
        a = np.array(Image.open(tmp / f'{n}_rig.png')); cells = [paint(a[:, k * 256:k * 256 + 256]) for k in range(18)]; o = np.zeros((8 * 256, 18 * 256, 4), np.uint8)
        for r in range(8):
            for k, c in enumerate(cells): o[r * 256:r * 256 + 256, k * 256:k * 256 + 256] = c if r < 5 else c[:, ::-1]
        Image.fromarray(o).save(ART / f'pet_{i}.webp', quality=92, alpha_quality=100, exact=True)

# 이름: (PVFX 그림, 초당 장수)
PX = {'sleep': 'status/sleep', 'hearts': 'status/charm-hearts', 'level': 'ui/level-up', 'coin': 'ui/coin-pickup', 'heal': 'ui/heal-plus', 'chest': 'ui/chest-open', 'glint': 'ui/treasure-glint', 'splash': 'water/water-splash', 'sprout': 'nature/sprout-burst', 'dust': 'smoke/dash-dust', 'crit': 'impacts/crit-hit', 'poof': 'impacts/death-poof', 'stun': 'status/stun-stars'}
def note(src, tmp): # tools/kit/notes.py로 Aseprite가 그린 음표
    for n in ('note', 'bubble'): a = np.array(Image.open(tmp / f'ase/{n}.png').convert('RGBA')); Image.fromarray(grow(a, 2)).save(ART / f'px_{n}.webp', lossless=True)
def px(src, tmp):
    r = src / 'Sunghwan0112_spritecast/skills/spritecast/effects/pvfx'; E = {e['id']: e for e in json.load(open(r / 'index.json'))['effects']}; out = {}
    for n, i in PX.items():
        e = E[i]; s = np.array(Image.open(r / i / 'sheet.png').convert('RGBA')); W, H = e['size']; c = s.shape[1] // W; F = e['frames']; o = np.zeros((-(-F // 8) * H * 4, 8 * W * 4, 4), np.uint8)
        for k in range(F): f = grow(s[k // c * H:(k // c + 1) * H, k % c * W:(k % c + 1) * W].copy()); o[k // 8 * H * 4:(k // 8 + 1) * H * 4, k % 8 * W * 4:(k % 8 + 1) * W * 4] = f
        Image.fromarray(o).save(ART / f'px_{n}.webp', lossless=True); out[n] = [W, H, *e['pivot'], F, e['frame_ms'], e['loop']]
    print(json.dumps(out))
if __name__ == '__main__':
    a, b = Path(sys.argv[1]), Path(sys.argv[2]); b.mkdir(exist_ok=True, parents=True)
    for j in sys.argv[3:]: {'pets': pets, 'px': px, 'note': note}[j](a, b)

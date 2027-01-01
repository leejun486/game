"""내려받은 CC0 원본을 게임용 소리로 다듬는다(자르기, 음량 맞추기, 반복 이음매). 사용: python3 bake_audio.py 원본폴더
원본 주소와 만든 사람은 sound/CREDITS.md에 있다."""
import glob, pathlib, subprocess, sys
import concurrent.futures as cf
import numpy as np
RAW = pathlib.Path(sys.argv[1]); ROOT = pathlib.Path(__file__).resolve().parent.parent; SR = 44100
def load(f, ss=0, t=None, ch=1, af=None):
    p = [q for q in glob.glob(str(RAW / '**' / f), recursive=True) if 'MACOSX' not in q][0]
    c = ['ffmpeg', '-v', 'error', '-ss', str(ss), '-i', p] + (['-t', str(t)] if t else []) + (['-af', af] if af else []) + ['-ac', str(ch), '-ar', str(SR), '-f', 'f32le', '-']
    return np.frombuffer(subprocess.run(c, capture_output=True, check=True).stdout, np.float32).reshape(-1, ch).astype(float)
def save(x, out, q=4):
    out.parent.mkdir(exist_ok=True); subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(SR), '-ac', str(x.shape[1]), '-i', '-', '-c:a', 'libvorbis', '-q:a', str(q), str(out)], input=np.clip(x, -1, 1).astype(np.float32).tobytes(), check=True)
def short(x, peak): # 앞의 빈 부분을 자르고 끝을 부드럽게
    e = np.abs(x).max(1); i = max(0, int(np.argmax(e > e.max() * .06)) - 200); x = x[i:].copy(); n = min(len(x), 1500); x[-n:] *= np.linspace(1, 0, n)[:, None]; return x / np.abs(x).max() * peak
def loop(x, fade, rms): # 끝을 처음과 겹쳐 이음매를 없앤다
    n = int(fade * SR); k = np.linspace(0, 1, n)[:, None]; y = x[:-n].copy(); y[:n] = x[:n] * np.sqrt(k) + x[-n:] * np.sqrt(1 - k); y *= rms / np.sqrt((y ** 2).mean()); return np.tanh(y / .9) * .9
ONE = { # 이름: (최고 음량, 원본들)
    'shoot': (.6, ['Bow.wav']), 'hit': (.6, ['bfh1_hit_01.ogg', 'bfh1_hit_04.ogg', 'bfh1_hit_08.ogg', 'bfh1_wood_hit_01.ogg']), 'hurt': (.7, ['bfh1_hit_10.ogg', 'bfh1_hit_12.ogg']),
    'boom': (.85, ['bfh1_rock_breaking_01.ogg', 'bfh1_rock_breaking_02.ogg', 'bfh1_rock_breaking_03.ogg']), 'roll': (.5, ['cloth1.ogg', 'cloth3.ogg', 'cloth4.ogg']), 'cast': (.45, ['swish-1.wav', 'swish-2.wav']),
    'quest': (.5, ['jingles_PIZZA07.ogg']), 'level': (.55, ['jingles_PIZZA03.ogg']), 'read': (.5, ['bookOpen.ogg', 'bookFlip2.ogg']), 'talk': (.22, ['bookFlip1.ogg', 'bookFlip3.ogg']), 'pick': (.5, ['handleSmallLeather.ogg', 'handleSmallLeather2.ogg']),
    'coin': (.4, ['handleCoins.ogg', 'handleCoins2.ogg']), 'splash': (.55, ['splash_02.ogg', 'splash_04.ogg', 'splash_11.ogg']), 'bite': (.6, ['splash_10.ogg', 'splash_06.ogg', 'splash_15.ogg']), 'eat': (.5, ['crunch.2.ogg', 'crunch.4.ogg', 'crunch.5.ogg']),
    'pot': (.45, ['metalPot1.ogg', 'metalPot2.ogg', 'metalPot3.ogg']), 'sheep': (.4, ['sheep_baa.ogg', 'sheep.ogg']), 'dog': (.4, ['dog.wav']), 'roar': (.85, ['creature_roar_02.ogg', 'creature_roar_03.ogg']),
    'step_grass': (.16, ['leaves01.ogg', 'leaves02.ogg', 'mud02.ogg']), 'step_stone': (.2, ['footstep00.ogg', 'footstep03.ogg', 'footstep05.ogg', 'footstep07.ogg']), 'step_wood': (.24, ['sfx100v2_footstep_wood_01.ogg', 'sfx100v2_footstep_wood_03.ogg', 'sfx100v2_footstep_wood_04.ogg']),
    'step_snow': (.2, ['sfx100v2_footstep_01.ogg', 'sfx100v2_footstep_02.ogg']), 'step_wet': (.2, ['sfx100v2_footstep_wet_01.ogg', 'sfx100v2_footstep_wet_02.ogg', 'sfx100v2_footstep_wet_03.ogg']),
}
LOOP = {'rain': ('x_rain/**/1.ogg', 0, 26, 1.5, .11, None), 'wind': ('park_wind.wav', 2, 38, 3, .09, 'highpass=f=90'), 'birds': ('park_birds.wav', 20, 60, 3, .07, 'highpass=f=300'), 'crickets': ('crickets.mp3', 0, None, .4, .05, None), 'fire': ('fire.wav', 0, None, 1, .07, 'highpass=f=70'), 'boil': ('boil.ogg', 0, None, .6, .08, None), 'water': ('loop_water_01.ogg', 0, None, .6, .06, None)}
MUSIC = {'spring': ('explore.mp3', None), 'summer': ('forest.ogg', None), 'autumn': ('autumn.mp3', None), 'winter': ('athome.mp3', None), 'night': ('smallfire.mp3', None), 'village': ('inn.mp3', None), 'boss': ('qazi.mp3', 120), 'deep': ('song18_0.mp3', None), 'grove': ('song21_0.mp3', None)}
def one(a):
    k, (pk, fs) = a; i = 0
    for f in fs:
        try: x = load(f)
        except IndexError: continue
        save(short(x, pk), ROOT / 'sound' / f'{k}_{i}.ogg'); i += 1
    assert i, k
def lp(a): k, (f, ss, t, fd, r, af) = a; save(loop(load(f, ss, t, 2, af), fd, r), ROOT / 'sound' / f'loop_{k}.ogg', 3)
def mus(a):
    k, (f, t) = a; x = load(f, 0, t, 2); n = SR // 2; x = x.copy(); m = int(2.5 * SR) if t else n // 8; x[-m:] *= np.linspace(1, 0, m)[:, None]; x *= .11 / np.sqrt((x ** 2).mean()); save(np.tanh(x / .95) * .95, ROOT / 'music' / f'{k}.ogg', 3)
def thunder():
    x = load('sfx100v2_thunder_01.ogg'); save(short(x, .9), ROOT / 'sound/thunder_0.ogg'); x = load('thunder.ogg', 20, 12); x[:2000] *= np.linspace(0, 1, 2000)[:, None]; n = 4 * SR; x[-n:] *= np.linspace(1, 0, n)[:, None]; save(x / np.abs(x).max() * .9, ROOT / 'sound/thunder_1.ogg')
with cf.ThreadPoolExecutor(4) as e: list(e.map(lambda f: f[0](f[1]) if f[1] else f[0](), [(one, a) for a in ONE.items()] + [(lp, a) for a in LOOP.items()] + [(mus, a) for a in MUSIC.items()] + [(thunder, None)]))

"""KayKit Adventurers(CC0) 뼈대 동작을 관절 위치로 풀어 motion.npz 로 담는다. 실행: python3 -I extract.py Knight.glb 나갈파일"""
import json, struct, sys, numpy as np
b = open(sys.argv[1], 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; J = json.loads(b[20:20 + n]); BIN = b[20 + n + 8:]; N = J['nodes']
def acc(i):
    a = J['accessors'][i]; v = J['bufferViews'][a['bufferView']]; c = {'SCALAR': 1, 'VEC3': 3, 'VEC4': 4}[a['type']]; o = v.get('byteOffset', 0) + a.get('byteOffset', 0)
    assert a['componentType'] == 5126; return np.frombuffer(BIN, np.float32, a['count'] * c, o).reshape(-1, c)
par = {c: i for i, x in enumerate(N) for c in x.get('children', [])}; name = {x['name']: i for i, x in enumerate(N)}
BONES = ['hips', 'spine', 'chest', 'head'] + [f'{p}.{s}' for s in 'rl' for p in ('upperarm', 'lowerarm', 'wrist', 'hand', 'handslot', 'upperleg', 'lowerleg', 'foot', 'toes')]
def mat(q): x, y, z, w = q; return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
out = {}
for a in J['animations']:
    ch = {}
    for c in a['channels']: s = a['samplers'][c['sampler']]; ch[c['target']['node'], c['target']['path']] = (acc(s['input'])[:, 0], acc(s['output']))
    end = max(t[-1] for t, _ in ch.values()); T = np.arange(0, end + 1e-4, 1 / 30) if end > 0 else np.zeros(1); res = np.zeros((len(T), len(BONES), 4, 3), np.float32)
    def get(i, p, t, d):
        if (i, p) not in ch: return np.array(N[i].get(p, d), float)
        ts, o = ch[i, p]; k = min(max(np.searchsorted(ts, t) - 1, 0), len(ts) - 1); k2 = min(k + 1, len(ts) - 1); f = 0 if k2 == k else np.clip((t - ts[k]) / (ts[k2] - ts[k]), 0, 1); A, B = o[k].astype(float), o[k2].astype(float)
        if p == 'rotation': B = B if A @ B >= 0 else -B; r = A * (1 - f) + B * f; return r / np.linalg.norm(r)
        return A * (1 - f) + B * f
    for fi, t in enumerate(T):
        memo = {}
        def world(i):
            if i not in memo:
                R, o = mat(get(i, 'rotation', t, [0, 0, 0, 1])) * get(i, 'scale', t, [1, 1, 1]), get(i, 'translation', t, [0, 0, 0])
                if i in par: P, po = world(par[i]); R, o = P @ R, P @ o + po
                memo[i] = R, o
            return memo[i]
        for bi, bn in enumerate(BONES): R, o = world(name[bn] if bn in name else name[bn.replace('.', '')]); res[fi, bi, 0] = o; res[fi, bi, 1:] = (R / np.maximum(np.linalg.norm(R, axis=0), 1e-6)).T
    out[a['name']] = res
np.savez_compressed(sys.argv[2], bones=np.array(BONES), **out); r = out['Idle'][0]; print({b: np.round(r[i, 0], 2).tolist() for i, b in enumerate(BONES)}); print('slot axes', np.round(r[BONES.index('handslot.r'), 1:], 2).tolist(), 'T', np.round(out['T-Pose'][0][[4, 5, 6, 8], 0], 2).tolist())

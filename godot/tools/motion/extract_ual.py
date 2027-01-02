"""Universal Animation Library(Quaternius, CC0. SpriteCast에 들어 있다) 동작을 KayKit 뼈대 눈금으로 옮겨 motion_ual.npz 로 담는다.
실행: python3 -I extract_ual.py motion.npz 나갈파일 UAL1_Standard.glb:동작,동작 UAL2_Standard.glb:동작"""
import json, struct, sys, numpy as np
KAY = np.load(sys.argv[1]); BONES = [str(b) for b in KAY['bones']]; REST = KAY['T-Pose'][0]
BASE = {'hips': 'pelvis', 'spine': 'spine_01', 'chest': 'spine_03', 'head': 'Head'}
PART = {'upperarm': 'upperarm', 'lowerarm': 'lowerarm', 'wrist': 'hand', 'hand': 'hand', 'handslot': 'middle_01', 'upperleg': 'thigh', 'lowerleg': 'calf', 'foot': 'foot', 'toes': 'ball'}
SRC = [BASE[b] if b in BASE else f"{PART[b[:-2]]}_{b[-1]}" for b in BONES]; TURN = [s.replace('middle_01', 'hand') for s in SRC] # 손에 쥔 것은 손목을 따라 돈다
def mat(q): x, y, z, w = q; return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
def load(path, want):
    b = open(path, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; J = json.loads(b[20:20 + n]); BIN = b[20 + n + 8:]; N = J['nodes']
    def acc(i):
        a = J['accessors'][i]; v = J['bufferViews'][a['bufferView']]; c = {'SCALAR': 1, 'VEC3': 3, 'VEC4': 4}[a['type']]; o = v.get('byteOffset', 0) + a.get('byteOffset', 0); assert a['componentType'] == 5126; return np.frombuffer(BIN, np.float32, a['count'] * c, o).reshape(-1, c)
    par = {c: i for i, x in enumerate(N) for c in x.get('children', [])}; name = {x.get('name'): i for i, x in enumerate(N)}; anim = {a['name']: a for a in J['animations']}
    def poses(clip):
        ch = {}
        for c in anim[clip]['channels']: s = anim[clip]['samplers'][c['sampler']]; ch[c['target']['node'], c['target']['path']] = (acc(s['input'])[:, 0], acc(s['output']))
        end = max(t[-1] for t, _ in ch.values())
        for t in np.arange(0, end + 1e-4, 1 / 30):
            memo = {}
            def get(i, p, d):
                if (i, p) not in ch: return np.array(N[i].get(p, d), float)
                ts, o = ch[i, p]; k = min(max(np.searchsorted(ts, t) - 1, 0), len(ts) - 1); q = min(k + 1, len(ts) - 1); f = 0 if q == k else np.clip((t - ts[k]) / (ts[q] - ts[k]), 0, 1); A, B = o[k].astype(float), o[q].astype(float)
                if p == 'rotation': B = B if A @ B >= 0 else -B; r = A * (1 - f) + B * f; return r / np.linalg.norm(r)
                return A * (1 - f) + B * f
            def world(i):
                if i not in memo:
                    R, o = mat(get(i, 'rotation', [0, 0, 0, 1])) * get(i, 'scale', [1, 1, 1]), get(i, 'translation', [0, 0, 0])
                    if i in par: P, po = world(par[i]); R, o = P @ R, P @ o + po
                    memo[i] = R, o
                return memo[i]
            yield [world(name[s])[1] for s in SRC], [(lambda M: M / np.linalg.norm(M, axis=0))(world(name[s])[0]) for s in TURN]
    p0, r0 = next(poses('A_TPose')); k = .39 / p0[0][1]; out = {}
    for clip in want:
        F = []
        for p, r in poses(clip):
            f = np.zeros((len(BONES), 4, 3), np.float32)
            for i in range(len(BONES)): f[i, 0] = p[i] * k; f[i, 1:] = (r[i] @ r0[i].T @ REST[i, 1:].T).T # 쉬는 자세에서 돌아간 만큼만 옮긴다
            F.append(f)
        out[clip] = np.stack(F)
    print(path, 'rest hand', np.round(p0[SRC.index('hand_l')], 2), 'pelvis', np.round(p0[0], 2), {c: len(v) for c, v in out.items()}); return out
if __name__ == '__main__':
    out = {}
    for a in sys.argv[3:]: f, c = a.rsplit(':', 1); out.update(load(f, c.split(',')))
    np.savez_compressed(sys.argv[2], **out)

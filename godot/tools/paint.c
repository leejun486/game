// 캐릭터 그림을 위한 빠른 입체 계산. bake_hero.py가 처음 쓸 때 gcc로 묶어 쓴다.
#include <math.h>
#include <string.h>
#define ST 26 // 한 도형의 칸 수: 종류, 묶음, 섞임, 윗몸, 가운데 3, 반지름, 값 18
typedef float F;
static inline F mx(F a, F b) { return a > b ? a : b; } static inline F mn(F a, F b) { return a < b ? a : b; } static inline F cl(F a) { return a < 0 ? 0 : a > 1 ? 1 : a; }
static inline F seg(const F *v, const F *p, F *q) { F d[3], s = 0, l = 1e-9f; for (int i = 0; i < 3; i++) { d[i] = v[3 + i] - v[i]; q[i] = p[i] - v[i]; s += q[i] * d[i]; l += d[i] * d[i]; } s = cl(s / l); for (int i = 0; i < 3; i++) q[i] -= s * d[i]; return s; }
static F cone(const F *v, const F *p) {
    F t = cl((v[0] - p[1]) / (v[0] - v[1])), x = p[0] / v[4], z = (p[2] + v[10] * t * t) / v[5], a = atan2f(x, z), r = sqrtf(x * x + z * z), c = cosf(a * v[6] + v[11] + 0.9f * sinf(a * 3)), c2 = cosf(a * 5 + 1.3f);
    F R = v[2] + (v[3] - v[2]) * powf(t, v[9]) + v[7] * t * (c + 0.5f * c2), dy = mx(p[1] - v[0], v[1] + 0.012f * c - p[1]), dr = fabsf(r - R + v[8]) - v[8];
    return (hypotf(mx(dr, 0), mx(dy, 0)) + mn(mx(dr, dy), 0)) * 0.6f;
}
static F prim(const F *P, const F *p) {
    const F *v = P + 8; F q[3];
    switch ((int)P[0]) {
    case 0: { F t = seg(v, p, q); return sqrtf(q[0] * q[0] + q[1] * q[1] + q[2] * q[2]) - (v[6] + (v[7] - v[6]) * t); }
    case 1: { F l = 0, g = 0; for (int i = 0; i < 3; i++) { F a = (p[i] - v[i]) / v[3 + i]; l += a * a; g += a * a / (v[3 + i] * v[3 + i]); } l = sqrtf(l); return l * (l - 1) / (sqrtf(g) + 1e-6f); }
    case 2: return cone(v, p);
    case 3: { F t = cl((v[0] - p[1]) / (v[0] - v[1])), w = 0.19f + 0.17f * t, z = -0.135f - 0.20f * powf(mn(1, t * 1.7f), 0.8f) - v[2] * 3.2f * t * t + 0.020f * t * (cosf(p[0] * 30) + 0.6f * cosf(p[0] * 13 + 1)) + 0.55f * p[0] * p[0];
        F a = fabsf(p[0]) - w, b = mx(p[1] - v[0], v[1] - p[1]), c = fabsf(p[2] - z) - 0.014f, A = mx(a, 0), B = mx(b, 0), C = mx(c, 0); return (sqrtf(A * A + B * B + C * C) + mn(mx(a, mx(b, c)), 0)) * 0.6f; }
    case 4: { F x = p[0] / v[3], z = p[2] / v[4], r = sqrtf(x * x + z * z) - v[1], y = p[1] - v[0] - v[5] * p[0], d = sqrtf(r * r + y * y) * 0.9f - v[2];
        if (v[6] > 0) { F a = atan2f(x, z) * v[6] + atan2f(y, r); d = (d + v[2] * 0.42f * (1 - fabsf(sinf(a * 0.5f)))) * 0.6f; } return d; }
    case 5: { F w[3], l = 0, m = -9; for (int i = 0; i < 3; i++) { w[i] = 0; for (int j = 0; j < 3; j++) w[i] += (p[j] - v[j]) * v[7 + j * 3 + i]; w[i] = fabsf(w[i]) - v[3 + i] + v[6]; m = mx(m, w[i]); F e = mx(w[i], 0); l += e * e; } return sqrtf(l) + mn(m, 0) - v[6]; }
    case 6: return mx(cone(v, p), mx(fabsf(p[0]) - 0.17f, -p[2]));
    case 7: { F t = seg(v, p, q), n = q[0] * v[8] + q[1] * v[9] + q[2] * v[10], f = v[11], l = 0, g = 0; for (int i = 0; i < 3; i++) { F a = q[i] + v[8 + i] * n * (f - 1), b = q[i] + v[8 + i] * n * (f * f - 1); l += a * a; g += b * b; } l = sqrtf(l); return (l - (v[6] + (v[7] - v[6]) * t)) * mn(1, l / (sqrtf(g) + 1e-6f)) * 0.9f; }
    }
    return 9;
}
typedef struct { const F *P; int n; const int *L; int m; F S, WX, WZ, b, sh, roll, cr, sr, ct, st, ch, zh; } Sc; // ct, st: 허리 비틀기, ch, zh: 고개 돌리기
// o[0] 다리, o[1] 몸통, o[2] 머리, o[3] 팔과 무기
static void loc(const Sc *s, const F *w, F o[4][3]) {
    F *p = o[0], *q = o[3];
    p[0] = w[0] / (s->S * s->WX); p[1] = w[1] / s->S; p[2] = w[2] / (s->S * s->WZ);
    if (s->roll) { F y = p[1] - 0.52f, z = p[2]; p[0] /= 0.8f; p[1] = (y * s->cr + z * s->sr) / 0.8f + 0.95f; p[2] = (-y * s->sr + z * s->cr) / 0.8f; }
    q[0] = p[0]; q[1] = p[1] - s->b; q[2] = p[2] - mx(0, q[1] - 0.85f) * s->sh;
    o[1][0] = q[0] * s->ct - q[2] * s->st; o[1][1] = q[1]; o[1][2] = q[0] * s->st + q[2] * s->ct; o[2][0] = q[0] * s->ch - q[2] * s->zh; o[2][1] = q[1]; o[2][2] = q[0] * s->zh + q[2] * s->ch;
}
static F map(const Sc *s, const F *w, int *id) {
    F pq[4][3], best = 9, cur = 9, dm = 9; int bi = -1, ci = -1, g = -1; loc(s, w, pq);
    for (int j = 0; j < s->m; j++) {
        int i = s->L ? s->L[j] : j; const F *P = s->P + i * ST, *p = pq[(int)P[3]]; F x = p[0] - P[4], y = p[1] - P[5], z = p[2] - P[6], lim = best + 0.07f + P[7];
        if ((int)P[1] != g) { if (cur < best) { best = cur; bi = ci; } g = P[1]; cur = dm = 9; ci = -1; }
        if (lim > 0 && x * x + y * y + z * z > lim * lim) continue;
        F d = prim(P, p), k = P[2]; if (d < dm) { dm = d; ci = i; }
        if (k > 0 && cur < 8) { F h = mx(k - fabsf(cur - d), 0) / k; cur = mn(cur, d) - h * h * k * 0.25f; } else cur = mn(cur, d);
    }
    if (cur < best) { best = cur; bi = ci; }
    if (id) *id = bi; return best * s->S * (s->roll ? 0.8f : 1);
}
// 화면 한 장. Ry, T는 시점 회전(3x3), L은 빛 방향
void render(const F *P, int n, int W, int H, F px, F foot, const F *R, const F *L, const F *X, int *ID, F *Z, F *Q, F *N, F *A, F *SH) {
    Sc s = {P, n, 0, n, X[0], X[1], X[2], X[3], X[4], X[5], cosf(X[6]), sinf(X[6]), cosf(X[7]), sinf(X[7]), cosf(X[8]), sinf(X[8])}; F d[3]; for (int i = 0; i < 3; i++) d[i] = -R[i * 3 + 2];
    int T = 24, list[1024];
    for (int ty = 0; ty < H; ty += T) for (int tx = 0; tx < W; tx += T) {
        int m = n; s.L = 0;
        F cx = (tx + T * .5f - W * .5f) * px, cy = (H - foot - ty - T * .5f) * px, rad = T * 0.72f * px;
        if (!s.roll) { m = 0; // 이 칸을 지나는 시선에 닿는 도형만 고른다
            for (int i = 0; i < n; i++) { const F *p = P + i * ST; int fl = p[3]; F co = fl == 1 ? s.ct : fl == 2 ? s.ch : 1, si = fl == 1 ? s.st : fl == 2 ? s.zh : 0, x0 = p[4] * co + p[6] * si, z0 = -p[4] * si + p[6] * co; F c[3] = {x0 * s.S * s.WX, (p[5] + (p[3] > .5f ? s.b : 0)) * s.S, (z0 + (p[3] > .5f ? mx(0, p[5] - .85f) * s.sh : 0)) * s.S * s.WZ}, u = 0, v = 0; for (int k = 0; k < 3; k++) { u += c[k] * R[k * 3]; v += c[k] * R[k * 3 + 1]; } F r = p[7] * s.S * mx(1, s.WX) + rad + 0.06f; if ((u - cx) * (u - cx) + (v - cy) * (v - cy) < r * r) list[m++] = i; }
            s.L = list; }
        s.m = m;
        for (int y = ty; y < ty + T && y < H; y++) for (int x = tx; x < tx + T && x < W; x++) {
            int k = y * W + x, id = -1; ID[k] = -1; Z[k] = 9; if (!m) continue;
            F u = (x + .5f - W * .5f) * px, v = (H - foot - y - .5f) * px, o[3], p[3], t = 0.2f; for (int i = 0; i < 3; i++) o[i] = R[i * 3] * u + R[i * 3 + 1] * v + R[i * 3 + 2] * 3.4f;
            F ds = 1; for (int j = 0; j < 160 && t < 6.8f; j++) { for (int i = 0; i < 3; i++) p[i] = o[i] + d[i] * t; ds = map(&s, p, &id); if (ds < 0.0008f) break; t += ds * 0.92f; }
            if (ds > 0.004f || id < 0) continue;
            ID[k] = id; Z[k] = t; F a[3], nn[3], e = 0.0022f, l = 0; for (int i = 0; i < 3; i++) { memcpy(a, p, 12); a[i] += e; F h = map(&s, a, 0); a[i] -= 2 * e; nn[i] = h - map(&s, a, 0); l += nn[i] * nn[i]; } l = sqrtf(l) + 1e-9f; for (int i = 0; i < 3; i++) nn[i] /= l;
            F pq[4][3]; loc(&s, p, pq); memcpy(Q + k * 3, pq[(int)P[id * ST + 3]], 12);
            for (int i = 0; i < 3; i++) N[k * 3 + i] = nn[0] * R[i] + nn[1] * R[3 + i] + nn[2] * R[6 + i];
            Sc f = s; f.L = 0; f.m = n; F ao = 0, hs[4] = {0.015f, 0.04f, 0.09f, 0.18f}, ws[4] = {.22f, .28f, .28f, .22f}; for (int j = 0; j < 4; j++) { for (int i = 0; i < 3; i++) a[i] = p[i] + nn[i] * hs[j]; ao += ws[j] * cl(map(j < 2 ? &s : &f, a, 0) / hs[j]); } A[k] = ao;
            F sh = 1, tt = 0.02f; if (nn[0] * L[0] + nn[1] * L[1] + nn[2] * L[2] > -0.1f) for (int j = 0; j < 18 && tt < 0.7f; j++) { for (int i = 0; i < 3; i++) a[i] = p[i] + nn[i] * 0.008f + L[i] * tt; F h = map(&f, a, 0); sh = mn(sh, 0.5f + 7 * h / tt); if (sh <= 0) break; tt += mx(0.012f, h); } SH[k] = cl(sh);
        }
    }
}

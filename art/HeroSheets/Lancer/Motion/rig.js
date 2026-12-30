/* Lancer's rig. A clip is a short list of key poses; the braid is a chain of four links, and the cape, curls and sun banner swing on top.
   Units are pixels of the 1440 artboard, angles are degrees clockwise. Hands and feet go where they are put; elbows and knees find their own place. */
(function (root) {
'use strict';
const D = Math.PI / 180, S = Math.sin, C = Math.cos, TAU = Math.PI * 2, clamp = (x, a, b) => x < a ? a : x > b ? b : x, lerp = (a, b, u) => a + (b - a) * u;
const ease = { lin: u => u, io: u => u * u * (3 - 2 * u), in2: u => u * u, in3: u => u * u * u, out2: u => 1 - (1 - u) ** 2, out3: u => 1 - (1 - u) ** 3, back: u => 1 + 2.4 * (u - 1) ** 3 + 1.4 * (u - 1) ** 2 };
// g*: whole body. r*: hips, hr skirt, tr chest, hd head. mx my: spear hand, moved from its place by the chest. st: the spear's own angle, 0 straight up, 90 levelled at the enemy.
// lx ly: free hand. gp: how much it holds the spear instead, gd: how far down the haft from the other hand. wp: how much the spear stands on the ground instead, with the hand at wx wy. n* near boot, f* far boot (offset, tilt). ca: cape lifted, bl: braid lifted.
const REST = { gx: 0, gy: 0, gr: 0, sp: 1, al: 1, rx: 0, ry: 0, hr: 0, tr: 0, hd: 0, hx: 0, hy: 0, mx: 0, my: 0, st: 24.26, lx: 0, ly: 0, gp: 0, gd: 250, wp: 0, wx: 1122, wy: 805, nx: 0, ny: 0, nr: 0, fx: 0, fy: 0, fr: 0, ca: 0, bl: 0, wind: 0 };
const KEYS = Object.keys(REST), GX = 740, GY = 1338, MID = 765, ART = {};
const J = { hips: [775, 890], waist: [785, 835], neck: [765, 640], nape: [752, 660], jaw: [762, 584], shL: [632, 692], elL: [592, 828], palm: [742, 905], shR: [882, 712], elR: [904, 814], fist: [1122, 761], haft: [726, 825], tip: [726, 195], butt: [726, 1355], hipL: [705, 905], knL: [682, 1035], anL: [574, 1226], hipR: [835, 905], knR: [888, 1050], anR: [924, 1238],
  cape: [745, 690], brA: [650, 300], brB: [512, 398], brC: [470, 482], brD: [402, 622], tailL: [752, 600], tailR: [948, 606], banner: [819, 850] };
const ORDER = ['CapeB', 'CapeA', 'BraidA', 'BraidB', 'BraidC', 'BraidD', 'ThighR', 'BootR', 'ShinR', 'ThighL', 'BootL', 'ShinL', 'UpperR', 'PadR', 'Skirt', 'Banner', 'Torso', 'Neck', 'Collar', 'UpperL', 'PadL', 'Head', 'FaceShut', 'FaceShout', 'FaceSmirk', 'FaceHurt', 'FaceCalm', 'TailL', 'TailR', 'Staff', 'ForeR', 'ForeL'];
const PIC = {};
const AT = {}; ORDER.forEach((n, i) => AT[n] = i * 5);
const JOINTS = ['hips', 'waist', 'neck', 'crown', 'shL', 'elL', 'palm', 'shR', 'elR', 'fist', 'tip', 'butt', 'knL', 'near', 'knR', 'away'], N = ORDER.length * 5 + JOINTS.length * 2;
const rot = (v, a) => { const c = C(a * D), s = S(a * D); return [c * v[0] - s * v[1], s * v[0] + c * v[1]]; }, plus = (a, b) => [a[0] + b[0], a[1] + b[1]], sub = (a, b) => [a[0] - b[0], a[1] - b[1]], ang = v => Math.atan2(v[1], v[0]) / D, len = v => Math.hypot(v[0], v[1]);
// name, stiffness, damping, how much movement throws it, which way it hangs, limit, which joint moves it
const CLOTH = [['capeB', 42, 6, .013, -.45, .9, 24, 'waist'], ['capeA', 34, 5, .016, -.8, .6, 30, 'waist'], ['brA', 95, 8, .009, -.8, .6, 12, 'neck'], ['brB', 62, 6.5, .013, -.5, .87, 17, 'neck'], ['brC', 48, 5.5, .016, -.5, .87, 21, 'neck'], ['brD', 42, 4.8, .02, -.3, .95, 28, 'neck'], ['tailL', 80, 6, .015, -.1, 1, 15, 'neck'], ['tailR', 74, 6, .015, 0, 1, 15, 'neck'], ['banner', 70, 6.5, .012, 0, 1, 13, 'waist'], ['skirt', 110, 9, .006, 0, 1, 6, 'waist']];
function place(p, cl, out) {
  const root = q => { const v = rot([(MID + (q[0] - MID) * p.sp) - GX, q[1] - GY], p.gr); return [v[0] + GX + p.gx, v[1] + GY + p.gy]; };
  const put = (n, x, y, w, h, a) => { const i = AT[n], q = root([x, y]), c = Math.abs(C(a * D)), s = Math.abs(S(a * D)), z = p.sp; out[i] = q[0]; out[i + 1] = q[1]; out[i + 2] = w * Math.hypot(c * z, s); out[i + 3] = h * Math.hypot(c, s * z); out[i + 4] = a + p.gr; };
  const pic = (n, joint, at, a, on) => { const r = ART[PIC[n] || n], o = rot([r[0] - joint[0], r[1] - joint[1]], a); put(n, at[0] + o[0], at[1] + o[1], on === 0 ? 0 : r[2], r[3], a); };
  const hips = plus(J.hips, [p.rx, p.ry]), waist = plus(hips, rot(sub(J.waist, J.hips), p.hr)), H = j => plus(hips, rot(sub(j, J.hips), p.hr)), T = j => plus(waist, rot(sub(j, J.waist), p.tr));
  const cp = T(J.cape), sway = p.tr * .5 + p.ca; pic('CapeB', J.cape, cp, sway * .8 + cl[0]); pic('CapeA', J.cape, cp, sway + cl[1]);
  const sk = p.hr * .8 + cl[9]; pic('Skirt', J.waist, waist, sk); pic('Banner', J.banner, plus(waist, rot(sub(J.banner, J.waist), p.tr * .5)), sk * .5 + cl[8]); pic('Torso', J.waist, waist, p.tr);
  pic('Collar', J.waist, waist, p.tr); const neck = plus(T(J.neck), [p.hx - 6, p.hy * .7 + 27]), N_ = q => plus(neck, rot(sub(q, J.neck), p.hd)); pic('Head', J.neck, neck, p.hd); // the neck is tied to the chest at one end and the head at the other
  { const a = T(J.nape), b = N_(J.jaw), d = sub(b, a), e = sub(J.jaw, J.nape), t = ang(d) - ang(e), z = len(d) / len(e), r = ART.Neck, o = rot([r[0] - J.nape[0], (r[1] - J.nape[1]) * z], t); put('Neck', a[0] + o[0], a[1] + o[1], r[2], r[3] * z, t); } ['FaceShut', 'FaceShout', 'FaceSmirk', 'FaceHurt', 'FaceCalm'].forEach((f, i) => pic(f, J.neck, neck, p.hd, p.face === i + 1 ? 1 : 0));
  pic('TailL', J.tailL, N_(J.tailL), p.hd * .5 + cl[6]); pic('TailR', J.tailR, N_(J.tailR), p.hd * .5 + cl[7]);
  // the braid: each link hangs from the one above it
  const b1 = p.hd * .7 + p.bl * .5 + cl[2], b2 = p.hd * .4 + p.bl * .8 + cl[2] * .7 + cl[3], b3 = p.hd * .2 + p.bl + cl[2] * .4 + cl[3] * .7 + cl[4], b4 = p.bl + cl[3] * .4 + cl[4] * .7 + cl[5];
  const a1 = N_(J.brA), a2 = plus(a1, rot(sub(J.brB, J.brA), b1)), a3 = plus(a2, rot(sub(J.brC, J.brB), b2)), a4 = plus(a3, rot(sub(J.brD, J.brC), b3)); pic('BraidA', J.brA, a1, b1); pic('BraidB', J.brB, a2, b2); pic('BraidC', J.brC, a3, b3); pic('BraidD', J.brD, a4, b4);
  // legs: the boot goes where it is put, never below the ground
  const foot = (n, j, cs, x, y, r) => { const at = [j[0] + x, j[1] + y + Math.max(...cs.map(c => c[1])) - Math.max(...cs.map(c => rot(c, r)[1]))]; pic(n, j, at, r); return at; };
  const near = foot('BootL', J.anL, [[-80, 108], [40, 108]], p.nx, p.ny, p.nr), away = foot('BootR', J.anR, [[-62, 94], [124, 98]], p.fx, p.fy, p.fr);
  // two bones between two points; way: which side the bend goes. Legs may stretch a little, arms never do.
  const bones = (h, to, l0, l1, way) => { const d = sub(to, h), L = len(d), z = Math.max(1, L / (l0 + l1 - .01)), a = l0 * z, b = l1 * z, x = (a * a - b * b + L * L) / (2 * L), y = Math.sqrt(Math.max(0, a * a - x * x)) * way, u = [d[0] / L, d[1] / L]; return [[h[0] + u[0] * x - u[1] * y, h[1] + u[1] * x + u[0] * y], z]; };
  const leg = (th, sn, hj, kj, aj, foot) => { const h = H(hj), [k, z] = bones(h, foot, len(sub(kj, hj)), len(sub(aj, kj)), -1);
    for (const [n, j0, j1, p0, p1] of [[th, hj, kj, h, k], [sn, kj, aj, k, foot]]) { const r = ART[n], t = ang(sub(p1, p0)) - ang(sub(j1, j0)), o = rot([(r[0] - j0[0]), (r[1] - j0[1]) * z], t); put(n, p0[0] + o[0], p0[1] + o[1], r[2], r[3] * z, t); } return k; };
  const kl = leg('ThighL', 'ShinL', J.hipL, J.knL, J.anL, near), kr = leg('ThighR', 'ShinR', J.hipR, J.knR, J.anR, away);
  // arms: a hand that is asked to go too far stops where the arm ends, and the spear stays in it
  const wrap = a => ((a + 180) % 360 + 360) % 360 - 180, AL = len(sub(J.elL, J.shL)), BL = len(sub(J.palm, J.elL)), AR = len(sub(J.elR, J.shR)), BR = len(sub(J.fist, J.elR));
  const reach = (s, q, a, b) => { const d = sub(q, s), L = len(d), m = (a + b) * .985, n = Math.abs(a - b) + 26; return L > m ? plus(s, [d[0] * m / L, d[1] * m / L]) : L < n ? plus(s, [d[0] * n / L, d[1] * n / L]) : q; };
  const sr = T(J.shR), fq = plus(T(J.fist), [p.mx, p.my]), fist = reach(sr, [lerp(fq[0], p.wx, p.wp), lerp(fq[1], p.wy, p.wp)], AR, BR), er = bones(sr, fist, AR, BR, 1)[0], ur = wrap(ang(sub(er, sr)) - ang(sub(J.elR, J.shR))), fr = ang(sub(fist, er)) - ang(sub(J.fist, J.elR));
  pic('UpperR', J.shR, sr, ur); pic('ForeR', J.elR, er, fr); pic('PadR', J.shR, sr, p.tr + clamp(wrap(ur - p.tr) * .3, -34, 34));
  const R_ = q => plus(fist, rot(sub(q, J.haft), p.st)); { const r = ART.Staff, o = rot([r[0] - J.haft[0], r[1] - J.haft[1]], p.st); put('Staff', fist[0] + o[0], fist[1] + o[1], r[2], r[3], p.st); }
  const sl = T(J.shL), free = plus(T(J.palm), [p.lx, p.ly]), hold = R_([J.haft[0], J.haft[1] + p.gd]), palm = reach(sl, [lerp(free[0], hold[0], p.gp), lerp(free[1], hold[1], p.gp)], AL, BL), el = bones(sl, palm, AL, BL, 1)[0], ul = wrap(ang(sub(el, sl)) - ang(sub(J.elL, J.shL))), fl = ang(sub(palm, el)) - ang(sub(J.palm, J.elL));
  pic('UpperL', J.shL, sl, ul); pic('ForeL', J.elL, el, fl); pic('PadL', J.shL, sl, p.tr + clamp(wrap(ul - p.tr) * .35, -36, 36));
  const jl = [hips, waist, neck, N_([740, 180]), sl, el, palm, sr, er, fist, R_(J.tip), R_(J.butt), kl, near, kr, away]; let k = ORDER.length * 5; for (const q of jl) { const r = root(q); out[k++] = r[0]; out[k++] = r[1]; }
  return { neck: root(N_([740, 330])), waist: root(H([775, 960])) };
}
function tracks(keys) { const out = {}; for (const k of KEYS) { const l = []; for (const f of keys) if (k in f) l.push([f.t, f[k], (f.$ && f.$[k]) || f.e || 'io']); if (l.length) { if (l[0][0] > 0) l.unshift([0, REST[k], 'io']); out[k] = l; } } return out; }
const last = (list, t, d) => { let v = d; if (list) for (const [s, n] of list) if (t >= s - 1e-6) v = n; return v; };
function pose(c, t) {
  const p = Object.assign({}, REST, c.base); if (c.fn) Object.assign(p, c.fn(t / c.dur, t));
  if (c.tracks) for (const k in c.tracks) { const l = c.tracks[k]; let i = 0; while (i < l.length - 1 && l[i + 1][0] <= t) i++; const a = l[i], b = l[i + 1]; p[k] = !b || t <= a[0] ? a[1] : lerp(a[1], b[1], ease[b[2]]((t - a[0]) / (b[0] - a[0]))); }
  p.face = last(c.face, t, 0); if (c.add) c.add(p, t, t / c.dur); return p;
}
function bake(c) {
  if (c.keys && !c.tracks) c.tracks = tracks(c.keys);
  const H = 240, dt = 1 / H, n = Math.round(c.dur * H), cyc = c.loop ? 5 : 1, m = CLOTH.length, th = new Float64Array(m), ve = new Float64Array(m), L = {}, out = new Float64Array(N), frames = [], pre = c.loop ? 0 : 200, waves = Math.max(1, Math.round(c.dur / 1.4));
  for (let i = -pre; i <= n * cyc; i++) {
    const t = i < 0 ? 0 : c.loop ? (i % n) / H : i / H, p = pose(c, Math.min(t, c.dur)), a = place(p, th, out), wt = (c.loop ? t / c.dur * waves : t / 1.4) * TAU, F = {};
    for (const k of ['neck', 'waist']) { const q = L[k] || (L[k] = { q: a[k], v: [0, 0], a: [0, 0] }), v = [(a[k][0] - q.q[0]) / dt, (a[k][1] - q.q[1]) / dt], ac = [(v[0] - q.v[0]) / dt, (v[1] - q.v[1]) / dt]; q.a = [lerp(q.a[0], ac[0], .1), lerp(q.a[1], ac[1], .1)]; q.q = a[k]; q.v = v; F[k] = [-clamp(q.a[0], -14000, 14000) - v[0] * 6 - p.wind * 9, -clamp(q.a[1], -14000, 14000) - v[1] * 6]; }
    for (let j = 0; j < m; j++) { const q = CLOTH[j], f = F[q[7]], d = rot([q[4], q[5]], th[j]), aim = [2.2, 3.2, .8, 1.3, 1.8, 2.6, 2, 2, 1.6, .5][j] * S(wt - [0, .5, .2, .8, 1.4, 2, 1, 1.3, .9, .6][j]); ve[j] += (q[1] * (aim - th[j]) - q[2] * ve[j] + (d[0] * f[1] - d[1] * f[0]) * q[3]) * dt; th[j] += ve[j] * dt; if (Math.abs(th[j] - aim) > q[6]) { th[j] = clamp(th[j], aim - q[6], aim + q[6]); ve[j] *= .4; } }
    if (i >= n * (cyc - 1) && i % 4 === 0) { place(p, th, out); const f = new Float32Array(N + 1); f.set(out); f[N] = p.al; frames.push(f); }
  }
  for (let k = 1; k < frames.length; k++) for (let i = 4; i < ORDER.length * 5; i += 5) { const d = frames[k][i] - frames[k - 1][i]; if (d > 180 || d < -180) frames[k][i] -= 360 * Math.round(d / 360); }
  if (c.loop) { const a = frames[0], b = frames[frames.length - 1]; for (let k = 0; k < frames.length; k++) { const u = k / (frames.length - 1); if (u > .8) { const w = (u - .8) / .2; for (let i = 0; i <= N; i++) { if (steps(i) && (a[i] === 0 || b[i] === 0)) continue; frames[k][i] += (a[i] - b[i]) * ease.io(w); } } } }
  c.frames = frames; return c;
}
const steps = i => i < ORDER.length * 5 && i % 5 === 2; // a picture that appears or vanishes does it at once, it never grows
root.GR = { D, ease, clamp, lerp, REST, ORDER, AT, JOINTS, N, GX, GY, clips: {}, bake, pose,
  HERO: { name: 'Lancer', out: 'LancerMotion', k: .27, fit: { scale: 1440 / 1608, ground: 1303 }, faces: true },
  SKELETON: [['near', 'knL', 'hips', 'waist', 'neck', 'crown'], ['away', 'knR', 'hips'], ['waist', 'shL', 'elL', 'palm'], ['waist', 'shR', 'elR', 'fist'], ['butt', 'fist', 'tip']],
  use(art) { for (const k in art) ART[k] = art[k]; }, rects(reg) { const o = {}; for (const n of ORDER) o[n] = [...reg[PIC[n] || n], 0, 1]; return o; },
  feet(f) { const i = ORDER.length * 5 + JOINTS.indexOf('near') * 2, j = ORDER.length * 5 + JOINTS.indexOf('away') * 2; return { x: (f[i] + f[j]) / 2 - 740, up: Math.max(0, 1232 - Math.max(f[i + 1], f[j + 1])) }; },
  sample(c, t, o) { if (!c.frames) bake(c); const f = clamp(t * 60, 0, c.frames.length - 1), i = Math.min(Math.floor(f), Math.max(0, c.frames.length - 2)), u = f - i, a = c.frames[i], b = c.frames[i + 1] || a; o = o || new Float64Array(N + 1); for (let k = 0; k <= N; k++) o[k] = steps(k) && (a[k] === 0) !== (b[k] === 0) ? a[k] : a[k] + (b[k] - a[k]) * u; return o; },
  blend(a, b, u) { for (let k = 0; k <= N; k++) { if (steps(k) && (a[k] === 0) !== (b[k] === 0)) continue; let d = b[k] - a[k]; if (k < ORDER.length * 5 && k % 5 === 4) d -= 360 * Math.round(d / 360); b[k] = a[k] + d * u; } return b; } };
})(typeof window !== 'undefined' ? window : globalThis);

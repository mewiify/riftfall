/* The Bubble Tea brewer's rig. A clip is a short list of key poses; the lid, boiler, ribbon and robe swing on top.
   Units are pixels of the 1440 artboard, angles are degrees clockwise. Everything ends up as one flat list of placed pictures. */
(function (root) {
'use strict';
const D = Math.PI / 180, S = Math.sin, C = Math.cos, TAU = Math.PI * 2, clamp = (x, a, b) => x < a ? a : x > b ? b : x, lerp = (a, b, u) => a + (b - a) * u;
const ease = { lin: u => u, io: u => u * u * (3 - 2 * u), in2: u => u * u, in3: u => u * u * u, out2: u => 1 - (1 - u) ** 2, out3: u => 1 - (1 - u) ** 3, back: u => 1 + 2.4 * (u - 1) ** 3 + 1.4 * (u - 1) ** 2 };
// g*: whole body, sp squashes it sideways for a spin. r*: hips, hr robe, tr chest, hd glass globe with the head in it. l*: lid offset, la its tilt.
// ua: near sleeve, ha the hand in it. fa: far arm (0 = hand at the chin, 100 = thrown out in front), o* its offset. ba: boiler tilt. n* near boot, f* far boot.
const REST = { gx: 0, gy: 0, gr: 0, sp: 1, al: 1, rx: 0, ry: 0, hr: 0, tr: 0, hd: 0, hx: 0, hy: 0, lx: 0, ly: 0, la: 0, ua: 0, ha: 0, fa: 0, ox: 0, oy: 0, ba: 0, nx: 0, ny: 0, nr: 0, fx: 0, fy: 0, fr: 0, wind: 0 };
const KEYS = Object.keys(REST), GX = 720, GY = 1338, MID = 760, ART = {};
const J = { hips: [770, 985], waist: [815, 795], neck: [740, 606], lid: [735, 312], shoulder: [706, 692], cuff: [606, 965], far: [918, 745], boiler: [660, 770], ribbon: [560, 1036], near: [625, 1200], away: [855, 1200], legN: [648, 990], legF: [848, 990] };
const ORDER = ['Boiler', 'LegF', 'BootF', 'LegN', 'BootN', 'Skirt', 'Ribbon', 'Neck', 'Globe', 'FaceSleep', 'FaceYawn', 'FaceAwake', 'FaceSmile', 'FaceHurt', 'Lid', 'Torso', 'Hand', 'Sleeve', 'FarArm'];
const PIC = { LegF: 'Leg', LegN: 'Leg' };
const AT = {}; ORDER.forEach((n, i) => AT[n] = i * 5);
const JOINTS = ['hips', 'waist', 'neck', 'crown', 'lid', 'mouth', 'shoulder', 'cuff', 'far', 'hand', 'boiler', 'jet', 'near', 'away'], N = ORDER.length * 5 + JOINTS.length * 2;
const rot = (v, a) => { const c = C(a * D), s = S(a * D); return [c * v[0] - s * v[1], s * v[0] + c * v[1]]; }, plus = (a, b) => [a[0] + b[0], a[1] + b[1]], sub = (a, b) => [a[0] - b[0], a[1] - b[1]], ang = v => Math.atan2(v[1], v[0]) / D;
// name, stiffness, damping, how much movement throws it, which way it hangs, limit, which joint moves it
const CLOTH = [['lid', 120, 7, .006, 0, -1, 6, 'neck'], ['boiler', 85, 7, .008, -.6, .8, 8, 'waist'], ['ribbon', 52, 6, .026, 0, 1, 34, 'waist'], ['robe', 70, 7.5, .011, 0, 1, 9, 'waist'], ['sleeve', 75, 7, .010, -.2, 1, 10, 'waist']];
function place(p, cl, out) {
  const root = q => { const v = rot([(MID + (q[0] - MID) * p.sp) - GX, q[1] - GY], p.gr); return [v[0] + GX + p.gx, v[1] + GY + p.gy]; };
  const put = (n, x, y, w, h, a) => { const i = AT[n], q = root([x, y]), c = Math.abs(C(a * D)), s = Math.abs(S(a * D)), z = p.sp; out[i] = q[0]; out[i + 1] = q[1]; out[i + 2] = w * Math.hypot(c * z, s); out[i + 3] = h * Math.hypot(c, s * z); out[i + 4] = a + p.gr; };
  const pic = (n, joint, at, a, on) => { const r = ART[n], o = rot([r[0] - joint[0], r[1] - joint[1]], a); put(n, at[0] + o[0], at[1] + o[1], on === 0 ? 0 : r[2], r[3], a); };
  const limb = (n, a, b, w, pad) => { const d = sub(b, a); put(n, (a[0] + b[0]) / 2, (a[1] + b[1]) / 2, w, Math.hypot(d[0], d[1]) + pad, ang(d) - 90); };
  const hips = plus(J.hips, [p.rx, p.ry]), waist = plus(hips, rot(sub(J.waist, J.hips), p.hr)), T = j => plus(waist, rot(sub(j, J.waist), p.tr)), robe = p.hr + p.tr * .25 + cl[3], K = j => plus(waist, rot(sub(j, J.waist), robe));
  pic('Skirt', J.waist, waist, robe); pic('Ribbon', J.ribbon, K(J.ribbon), robe * .5 + cl[2]); pic('Torso', J.waist, waist, p.tr);
  const back = T(J.boiler), bt = p.tr * .8 + p.ba + cl[1]; pic('Boiler', J.boiler, back, bt);
  const neck = plus(T(J.neck), [p.hx, p.hy]), N_ = q => plus(neck, rot(sub(q, J.neck), p.hd)); { const c = T([770, 626]); put('Neck', c[0] + p.hx * .4, c[1] + p.hy * .3, 160, 82, p.tr); }
  pic('Globe', J.neck, neck, p.hd); ['FaceSleep', 'FaceYawn', 'FaceAwake', 'FaceSmile', 'FaceHurt'].forEach((f, i) => pic(f, J.neck, neck, p.hd, p.face === i + 1 ? 1 : 0));
  const lid = plus(N_(J.lid), rot([p.lx, p.ly], p.hd)), lt = p.hd + p.la + cl[0]; pic('Lid', J.lid, lid, lt);
  // boots never sink: the lowest corner of the sole rests on the ground
  const foot = (n, j, corners, x, y, r) => { const at = [j[0] + x, j[1] + y + Math.max(...corners.map(c => c[1])) - Math.max(...corners.map(c => rot(c, r)[1]))]; pic(n, j, at, r); return at; };
  const near = foot('BootN', J.near, [[-66, 134], [62, 134]], p.nx, p.ny, p.nr), away = foot('BootF', J.away, [[-66, 122], [106, 128]], p.fx, p.fy, p.fr);
  limb('LegN', K(J.legN), plus(near, rot([4, -60], p.nr)), 90, 30); limb('LegF', K(J.legF), plus(away, rot([0, -60], p.fr)), 90, 30);
  const sh = T(J.shoulder), sa = p.ua + cl[4]; pic('Sleeve', J.shoulder, sh, sa); const cuff = plus(sh, rot(sub(J.cuff, J.shoulder), sa)); pic('Hand', J.cuff, cuff, sa + p.ha);
  const far = plus(T(J.far), [p.ox, p.oy]), fa = p.tr * .5 + p.fa; pic('FarArm', J.far, far, fa);
  const jl = [hips, waist, neck, N_([730, 110]), plus(lid, rot([0, -60], lt)), N_([838, 550]), sh, plus(cuff, rot([-14, 50], sa + p.ha)), far, plus(far, rot([-36, -160], fa)), plus(back, rot([-110, 20], bt)), plus(back, rot([-95, 225], bt)), near, away]; let k = ORDER.length * 5; for (const q of jl) { const r = root(q); out[k++] = r[0]; out[k++] = r[1]; }
  return { neck: root(N_([730, 440])), waist: root(waist) };
}
function tracks(keys) { const out = {}; for (const k of KEYS) { const l = []; for (const f of keys) if (k in f) l.push([f.t, f[k], (f.$ && f.$[k]) || f.e || 'io']); if (l.length) { if (l[0][0] > 0) l.unshift([0, REST[k], 'io']); out[k] = l; } } return out; }
const last = (list, t, d) => { let v = d; if (list) for (const [s, n] of list) if (t >= s - 1e-6) v = n; return v; };
function pose(c, t) {
  const p = Object.assign({}, REST, c.base); if (c.fn) Object.assign(p, c.fn(t / c.dur, t));
  if (c.tracks) for (const k in c.tracks) { const l = c.tracks[k]; let i = 0; while (i < l.length - 1 && l[i + 1][0] <= t) i++; const a = l[i], b = l[i + 1]; p[k] = !b || t <= a[0] ? a[1] : lerp(a[1], b[1], ease[b[2]]((t - a[0]) / (b[0] - a[0]))); }
  if (c.add) c.add(p, t, t / c.dur); p.face = last(c.face, t, 0); return p;
}
function bake(c) {
  if (c.keys && !c.tracks) c.tracks = tracks(c.keys);
  const H = 240, dt = 1 / H, n = Math.round(c.dur * H), cyc = c.loop ? 5 : 1, m = CLOTH.length, th = new Float64Array(m), ve = new Float64Array(m), L = {}, out = new Float64Array(N), frames = [], pre = c.loop ? 0 : 200, waves = Math.max(1, Math.round(c.dur / 1.2));
  for (let i = -pre; i <= n * cyc; i++) {
    const t = i < 0 ? 0 : c.loop ? (i % n) / H : i / H, p = pose(c, Math.min(t, c.dur)), a = place(p, th, out), wt = (c.loop ? t / c.dur * waves : t / 1.2) * TAU, F = {};
    for (const k of ['neck', 'waist']) { const q = L[k] || (L[k] = { q: a[k], v: [0, 0], a: [0, 0] }), v = [(a[k][0] - q.q[0]) / dt, (a[k][1] - q.q[1]) / dt], ac = [(v[0] - q.v[0]) / dt, (v[1] - q.v[1]) / dt]; q.a = [lerp(q.a[0], ac[0], .1), lerp(q.a[1], ac[1], .1)]; q.q = a[k]; q.v = v; F[k] = [-clamp(q.a[0], -14000, 14000) - v[0] * 6 - p.wind * 9, -clamp(q.a[1], -14000, 14000) - v[1] * 6]; }
    for (let j = 0; j < m; j++) { const q = CLOTH[j], f = F[q[7]], d = rot([q[4], q[5]], th[j]), aim = (j === 0 ? .8 : j === 1 ? .7 : 1.6) * S(wt - j * .7); ve[j] += (q[1] * (aim - th[j]) - q[2] * ve[j] + (d[0] * f[1] - d[1] * f[0]) * q[3]) * dt; th[j] += ve[j] * dt; if (Math.abs(th[j] - aim) > q[6]) { th[j] = clamp(th[j], aim - q[6], aim + q[6]); ve[j] *= .4; } }
    if (i >= n * (cyc - 1) && i % 4 === 0) { place(p, th, out); const f = new Float32Array(N + 1); f.set(out); f[N] = p.al; frames.push(f); }
  }
  for (let k = 1; k < frames.length; k++) for (let i = 4; i < ORDER.length * 5; i += 5) { const d = frames[k][i] - frames[k - 1][i]; if (d > 180 || d < -180) frames[k][i] -= 360 * Math.round(d / 360); }
  if (c.loop) { const a = frames[0], b = frames[frames.length - 1]; for (let k = 0; k < frames.length; k++) { const u = k / (frames.length - 1); if (u > .8) { const w = (u - .8) / .2; for (let i = 0; i <= N; i++) { if (steps(i) && (a[i] === 0 || b[i] === 0)) continue; frames[k][i] += (a[i] - b[i]) * ease.io(w); } } } }
  c.frames = frames; return c;
}
const steps = i => i < ORDER.length * 5 && i % 5 === 2; // a picture that appears or vanishes does it at once, it never grows
root.GR = { D, ease, clamp, lerp, REST, ORDER, AT, JOINTS, N, GX, GY, clips: {}, bake, pose,
  HERO: { name: 'Brewer', out: 'BrewerMotion', k: .27, fit: { scale: 1440 / 1608, ground: 1301 }, faces: true },
  SKELETON: [['near', 'hips', 'waist', 'neck', 'crown', 'lid'], ['hips', 'away'], ['waist', 'shoulder', 'cuff'], ['waist', 'far', 'hand'], ['waist', 'boiler', 'jet']],
  use(art) { for (const k in art) ART[k] = art[k]; }, rects(reg) { const o = {}; for (const n of ORDER) o[n] = [...reg[PIC[n] || n], 0, 1]; return o; },
  feet(f) { const i = ORDER.length * 5 + JOINTS.indexOf('near') * 2; return { x: (f[i] + f[i + 2]) / 2 - 710, up: Math.max(0, 1200 - Math.max(f[i + 1], f[i + 3])) }; },
  sample(c, t, o) { if (!c.frames) bake(c); const f = clamp(t * 60, 0, c.frames.length - 1), i = Math.min(Math.floor(f), Math.max(0, c.frames.length - 2)), u = f - i, a = c.frames[i], b = c.frames[i + 1] || a; o = o || new Float64Array(N + 1); for (let k = 0; k <= N; k++) o[k] = steps(k) && (a[k] === 0) !== (b[k] === 0) ? a[k] : a[k] + (b[k] - a[k]) * u; return o; },
  blend(a, b, u) { for (let k = 0; k <= N; k++) { if (steps(k) && (a[k] === 0) !== (b[k] === 0)) continue; let d = b[k] - a[k]; if (k < ORDER.length * 5 && k % 5 === 4) d -= 360 * Math.round(d / 360); b[k] = a[k] + d * u; } return b; } };
})(typeof window !== 'undefined' ? window : globalThis);

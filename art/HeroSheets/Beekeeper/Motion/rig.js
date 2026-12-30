/* Beekeeper's rig. A clip is a short list of key poses; antennae, curls, bow, skirt, sashes, tassels and the loose drip of honey swing on top.
   Units are pixels of the 1440 artboard, angles are degrees clockwise. Knees bend by themselves to keep the feet where they are put. */
(function (root) {
'use strict';
const D = Math.PI / 180, S = Math.sin, C = Math.cos, TAU = Math.PI * 2, clamp = (x, a, b) => x < a ? a : x > b ? b : x, lerp = (a, b, u) => a + (b - a) * u;
const ease = { lin: u => u, io: u => u * u * (3 - 2 * u), in2: u => u * u, in3: u => u * u * u, out2: u => 1 - (1 - u) ** 2, out3: u => 1 - (1 - u) ** 3, back: u => 1 + 2.4 * (u - 1) ** 3 + 1.4 * (u - 1) ** 2 };
// g*: whole body, sp squashes it sideways for a turn. r*: hips, hr skirt, tr chest, hd head. ua fa: open hand, upper and lower arm.
// ub fb: dipper arm, upper and lower, ra: the dipper turning in the fist. n* near boot, f* far boot (offset, tilt). an: antennae, wo: wings opened back, fl: wings buzzing.
const REST = { gx: 0, gy: 0, gr: 0, sp: 1, al: 1, rx: 0, ry: 0, hr: 0, tr: 0, hd: 0, hx: 0, hy: 0, ua: 0, fa: 0, ub: 0, fb: 0, ra: 0, nx: 0, ny: 0, nr: 0, fx: 0, fy: 0, fr: 0, an: 0, wo: 0, fl: 0, wind: 0 };
const KEYS = Object.keys(REST), GX = 740, GY = 1338, MID = 765, ART = {};
const J = { hips: [775, 860], waist: [800, 790], neck: [775, 585], shL: [668, 650], elL: [592, 744], palm: [455, 745], shR: [866, 655], elR: [903, 748], fist: [1011, 673], tip: [1105, 415], drip: [1172, 502], hipL: [685, 925], knL: [640, 1058], anL: [582, 1186], hipR: [832, 925], knR: [845, 1068], anR: [882, 1186],
  wing: [650, 640], wingR: [835, 625], tailL: [520, 935], tasL: [358, 1112], tailR: [965, 940], tasR: [1062, 1108], lockL: [592, 464], lockR: [912, 500], antL: [692, 320], antR: [803, 288], bow: [800, 690] };
const ORDER = ['WingR', 'TailR', 'TasselR', 'TailL', 'TasselL', 'WingD', 'WingU', 'SkirtB', 'ThighR', 'ShinR', 'BootR', 'ThighL', 'ShinL', 'BootL', 'UpperR', 'Skirt', 'Torso', 'ForeR', 'LockR', 'Head', 'FaceShut', 'FaceHappy', 'FaceBrave', 'FaceTired', 'FaceHurt', 'AntL', 'AntR', 'Bow', 'LockL', 'Flower', 'ForeL', 'UpperL', 'Drip', 'Staff', 'Fingers'];
const PIC = { Flower: 'fxDaisy' };
const AT = {}; ORDER.forEach((n, i) => AT[n] = i * 5);
const JOINTS = ['hips', 'waist', 'neck', 'crown', 'shL', 'elL', 'palm', 'shR', 'elR', 'fist', 'tip', 'knL', 'near', 'knR', 'away'], N = ORDER.length * 5 + JOINTS.length * 2;
const rot = (v, a) => { const c = C(a * D), s = S(a * D); return [c * v[0] - s * v[1], s * v[0] + c * v[1]]; }, plus = (a, b) => [a[0] + b[0], a[1] + b[1]], sub = (a, b) => [a[0] - b[0], a[1] - b[1]], ang = v => Math.atan2(v[1], v[0]) / D, len = v => Math.hypot(v[0], v[1]);
// name, stiffness, damping, how much movement throws it, which way it hangs, limit, which joint moves it
const CLOTH = [['antL', 130, 7, .012, .1, -1, 16, 'neck'], ['antR', 115, 7, .012, .6, -.8, 16, 'neck'], ['lockL', 60, 6, .017, -.4, .9, 20, 'neck'], ['lockR', 70, 6, .015, .2, 1, 18, 'neck'], ['bow', 90, 7, .012, 0, 1, 12, 'waist'], ['skirt', 85, 8, .008, 0, 1, 8, 'waist'], ['tailL', 48, 5.5, .018, -.45, .9, 26, 'waist'], ['tasL', 44, 4.5, .026, 0, 1, 40, 'waist'], ['tailR', 52, 5.5, .018, .45, .9, 26, 'waist'], ['tasR', 47, 4.5, .026, 0, 1, 40, 'waist'], ['drip', 80, 5, .022, 0, 1, 42, 'tip'], ['wing', 90, 8, .008, -.9, -.2, 9, 'waist']];
function place(p, cl, out) {
  const root = q => { const v = rot([(MID + (q[0] - MID) * p.sp) - GX, q[1] - GY], p.gr); return [v[0] + GX + p.gx, v[1] + GY + p.gy]; };
  const put = (n, x, y, w, h, a) => { const i = AT[n], q = root([x, y]), c = Math.abs(C(a * D)), s = Math.abs(S(a * D)), z = p.sp; out[i] = q[0]; out[i + 1] = q[1]; out[i + 2] = w * Math.hypot(c * z, s); out[i + 3] = h * Math.hypot(c, s * z); out[i + 4] = a + p.gr; };
  const pic = (n, joint, at, a, on) => { const r = ART[PIC[n] || n], o = rot([r[0] - joint[0], r[1] - joint[1]], a); put(n, at[0] + o[0], at[1] + o[1], on === 0 ? 0 : r[2], r[3], a); };
  const hips = plus(J.hips, [p.rx, p.ry]), waist = plus(hips, rot(sub(J.waist, J.hips), p.hr)), H = j => plus(hips, rot(sub(j, J.hips), p.hr)), T = j => plus(waist, rot(sub(j, J.waist), p.tr));
  const buzz = p.fl * 13 * S(TAU * p.beat), wo = p.wo + cl[11];
  pic('WingU', J.wing, T(J.wing), p.tr * .7 + wo - buzz); pic('WingD', J.wing, T(J.wing), p.tr * .7 + wo * .5 + buzz * .8); pic('WingR', J.wingR, T(J.wingR), p.tr * .7 - wo * .6 + buzz * .7);
  const sk = p.hr * .8 + cl[5]; pic('Skirt', J.hips, hips, sk); pic('SkirtB', J.hips, hips, sk * .8);
  for (const [t, s, a, b, k] of [['TailL', 'TasselL', 'tailL', 'tasL', 6], ['TailR', 'TasselR', 'tailR', 'tasR', 8]]) { const at = plus(hips, rot(sub(J[a], J.hips), sk)), r = sk + cl[k]; pic(t, J[a], at, r); pic(s, J[b], plus(at, rot(sub(J[b], J[a]), r)), r * .4 + cl[k + 1]); }
  pic('Torso', J.waist, waist, p.tr); pic('Bow', J.bow, T(J.bow), p.tr + cl[4]);
  const neck = plus(T(J.neck), [p.hx, p.hy]), N_ = q => plus(neck, rot(sub(q, J.neck), p.hd)); pic('Head', J.neck, neck, p.hd); ['FaceShut', 'FaceHappy', 'FaceBrave', 'FaceTired', 'FaceHurt'].forEach((f, i) => pic(f, J.neck, neck, p.hd, p.face === i + 1 ? 1 : 0)); pic('Flower', J.neck, neck, p.hd);
  pic('AntL', J.antL, N_(J.antL), p.hd + p.an + cl[0]); pic('AntR', J.antR, N_(J.antR), p.hd - p.an + cl[1]); pic('LockL', J.lockL, N_(J.lockL), p.hd * .5 + cl[2]); pic('LockR', J.lockR, N_(J.lockR), p.hd * .5 + cl[3]);
  // legs: the boot goes where it is put, never below the ground, and the knee finds its own place
  const foot = (n, j, cs, x, y, r) => { const at = [j[0] + x, j[1] + y + Math.max(...cs.map(c => c[1])) - Math.max(...cs.map(c => rot(c, r)[1]))]; pic(n, j, at, r); return at; };
  const near = foot('BootL', J.anL, [[-80, 152], [24, 152]], p.nx, p.ny, p.nr), away = foot('BootR', J.anR, [[-46, 140], [76, 152]], p.fx, p.fy, p.fr);
  const leg = (th, sn, hj, kj, aj, foot) => { const h = H(hj), d = sub(foot, h), L = len(d), a0 = len(sub(kj, hj)), b0 = len(sub(aj, kj)), z = Math.max(1, L / (a0 + b0 - .01)), a = a0 * z, b = b0 * z, x = (a * a - b * b + L * L) / (2 * L), y = Math.sqrt(Math.max(0, a * a - x * x)), u = [d[0] / L, d[1] / L], k = [h[0] + u[0] * x + u[1] * y, h[1] + u[1] * x - u[0] * y];
    for (const [n, j0, j1, p0, p1] of [[th, hj, kj, h, k], [sn, kj, aj, k, foot]]) { const r = ART[n], t = ang(sub(p1, p0)) - ang(sub(j1, j0)), o = rot([(r[0] - j0[0]), (r[1] - j0[1]) * z], t); put(n, p0[0] + o[0], p0[1] + o[1], r[2], r[3] * z, t); } return k; };
  const kl = leg('ThighL', 'ShinL', J.hipL, J.knL, J.anL, near), kr = leg('ThighR', 'ShinR', J.hipR, J.knR, J.anR, away);
  const sl = T(J.shL), el = plus(sl, rot(sub(J.elL, J.shL), p.tr * .5 + p.ua)); pic('UpperL', J.shL, sl, p.tr * .5 + p.ua); pic('ForeL', J.elL, el, p.fa); const palm = plus(el, rot(sub(J.palm, J.elL), p.fa));
  const sr = T(J.shR), er = plus(sr, rot(sub(J.elR, J.shR), p.tr * .5 + p.ub)); pic('UpperR', J.shR, sr, p.tr * .5 + p.ub); pic('ForeR', J.elR, er, p.fb); const fist = plus(er, rot(sub(J.fist, J.elR), p.fb)), sa = p.fb + p.ra, R_ = q => plus(fist, rot(sub(q, J.fist), sa));
  pic('Staff', J.fist, fist, sa); pic('Fingers', J.fist, fist, p.fb + p.ra * .35); pic('Drip', J.drip, R_(J.drip), clamp(cl[10] - p.gr + sa * .25, -60, 60));
  const tip = R_(J.tip), jl = [hips, waist, neck, N_([760, 220]), sl, el, palm, sr, er, fist, tip, kl, near, kr, away]; let k = ORDER.length * 5; for (const q of jl) { const r = root(q); out[k++] = r[0]; out[k++] = r[1]; }
  return { neck: root(N_([760, 330])), waist: root(H([775, 960])), tip: root(tip) };
}
function tracks(keys) { const out = {}; for (const k of KEYS) { const l = []; for (const f of keys) if (k in f) l.push([f.t, f[k], (f.$ && f.$[k]) || f.e || 'io']); if (l.length) { if (l[0][0] > 0) l.unshift([0, REST[k], 'io']); out[k] = l; } } return out; }
const last = (list, t, d) => { let v = d; if (list) for (const [s, n] of list) if (t >= s - 1e-6) v = n; return v; };
function pose(c, t) {
  const p = Object.assign({}, REST, c.base); if (c.fn) Object.assign(p, c.fn(t / c.dur, t));
  if (c.tracks) for (const k in c.tracks) { const l = c.tracks[k]; let i = 0; while (i < l.length - 1 && l[i + 1][0] <= t) i++; const a = l[i], b = l[i + 1]; p[k] = !b || t <= a[0] ? a[1] : lerp(a[1], b[1], ease[b[2]]((t - a[0]) / (b[0] - a[0]))); }
  p.face = last(c.face, t, 0); p.beat = t * (c.loop ? Math.round(c.dur * 7.5) / c.dur : 7.5); if (c.add) c.add(p, t, t / c.dur); return p;
}
function bake(c) {
  if (c.keys && !c.tracks) c.tracks = tracks(c.keys);
  const H = 240, dt = 1 / H, n = Math.round(c.dur * H), cyc = c.loop ? 5 : 1, m = CLOTH.length, th = new Float64Array(m), ve = new Float64Array(m), L = {}, out = new Float64Array(N), frames = [], pre = c.loop ? 0 : 200, waves = Math.max(1, Math.round(c.dur / 1.4));
  for (let i = -pre; i <= n * cyc; i++) {
    const t = i < 0 ? 0 : c.loop ? (i % n) / H : i / H, p = pose(c, Math.min(t, c.dur)), a = place(p, th, out), wt = (c.loop ? t / c.dur * waves : t / 1.4) * TAU, F = {};
    for (const k of ['neck', 'waist', 'tip']) { const q = L[k] || (L[k] = { q: a[k], v: [0, 0], a: [0, 0] }), v = [(a[k][0] - q.q[0]) / dt, (a[k][1] - q.q[1]) / dt], ac = [(v[0] - q.v[0]) / dt, (v[1] - q.v[1]) / dt]; q.a = [lerp(q.a[0], ac[0], .1), lerp(q.a[1], ac[1], .1)]; q.q = a[k]; q.v = v; F[k] = [-clamp(q.a[0], -14000, 14000) - v[0] * 6 - p.wind * 9, -clamp(q.a[1], -14000, 14000) - v[1] * 6]; }
    for (let j = 0; j < m; j++) { const q = CLOTH[j], f = F[q[7]], d = rot([q[4], q[5]], th[j]), aim = (j < 2 ? 2.2 : j < 4 ? 2 : j === 5 ? .7 : j === 7 || j === 9 ? 4 : 1.6) * S(wt - j * .7); ve[j] += (q[1] * (aim - th[j]) - q[2] * ve[j] + (d[0] * f[1] - d[1] * f[0]) * q[3]) * dt; th[j] += ve[j] * dt; if (Math.abs(th[j] - aim) > q[6]) { th[j] = clamp(th[j], aim - q[6], aim + q[6]); ve[j] *= .4; } }
    if (i >= n * (cyc - 1) && i % 4 === 0) { place(p, th, out); const f = new Float32Array(N + 1); f.set(out); f[N] = p.al; frames.push(f); }
  }
  for (let k = 1; k < frames.length; k++) for (let i = 4; i < ORDER.length * 5; i += 5) { const d = frames[k][i] - frames[k - 1][i]; if (d > 180 || d < -180) frames[k][i] -= 360 * Math.round(d / 360); }
  if (c.loop) { const a = frames[0], b = frames[frames.length - 1]; for (let k = 0; k < frames.length; k++) { const u = k / (frames.length - 1); if (u > .8) { const w = (u - .8) / .2; for (let i = 0; i <= N; i++) { if (steps(i) && (a[i] === 0 || b[i] === 0)) continue; frames[k][i] += (a[i] - b[i]) * ease.io(w); } } } }
  c.frames = frames; return c;
}
const steps = i => i < ORDER.length * 5 && i % 5 === 2; // a picture that appears or vanishes does it at once, it never grows
root.GR = { D, ease, clamp, lerp, REST, ORDER, AT, JOINTS, N, GX, GY, clips: {}, bake, pose,
  HERO: { name: 'Beekeeper', out: 'BeekeeperMotion', k: .249, fit: { scale: .826, ground: 1306 }, faces: true },
  SKELETON: [['near', 'knL', 'hips', 'waist', 'neck', 'crown'], ['away', 'knR', 'hips'], ['waist', 'shL', 'elL', 'palm'], ['waist', 'shR', 'elR', 'fist', 'tip']],
  use(art) { for (const k in art) ART[k] = art[k]; }, rects(reg) { const o = {}; for (const n of ORDER) o[n] = [...reg[PIC[n] || n], 0, 1]; return o; },
  feet(f) { const i = ORDER.length * 5 + JOINTS.indexOf('near') * 2, j = ORDER.length * 5 + JOINTS.indexOf('away') * 2; return { x: (f[i] + f[j]) / 2 - 740, up: Math.max(0, 1186 - Math.max(f[i + 1], f[j + 1])) }; },
  sample(c, t, o) { if (!c.frames) bake(c); const f = clamp(t * 60, 0, c.frames.length - 1), i = Math.min(Math.floor(f), Math.max(0, c.frames.length - 2)), u = f - i, a = c.frames[i], b = c.frames[i + 1] || a; o = o || new Float64Array(N + 1); for (let k = 0; k <= N; k++) o[k] = steps(k) && (a[k] === 0) !== (b[k] === 0) ? a[k] : a[k] + (b[k] - a[k]) * u; return o; },
  blend(a, b, u) { for (let k = 0; k <= N; k++) { if (steps(k) && (a[k] === 0) !== (b[k] === 0)) continue; let d = b[k] - a[k]; if (k < ORDER.length * 5 && k % 5 === 4) d -= 360 * Math.round(d / 360); b[k] = a[k] + d * u; } return b; } };
})(typeof window !== 'undefined' ? window : globalThis);

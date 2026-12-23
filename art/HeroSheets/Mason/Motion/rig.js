/* The Column Carver's rig. A clip is a short list of key poses; the bag, coat and blueprint swing on top.
   Units are pixels of the 1440 artboard, angles are degrees clockwise. Everything ends up as one flat list of placed pictures. */
(function (root) {
'use strict';
const D = Math.PI / 180, S = Math.sin, C = Math.cos, TAU = Math.PI * 2, clamp = (x, a, b) => x < a ? a : x > b ? b : x, lerp = (a, b, u) => a + (b - a) * u;
const ease = { lin: u => u, io: u => u * u * (3 - 2 * u), in2: u => u * u, in3: u => u * u * u, out2: u => 1 - (1 - u) ** 2, out3: u => 1 - (1 - u) ** 3, back: u => 1 + 2.4 * (u - 1) ** 3 + 1.4 * (u - 1) ** 2 };
// g*: whole body, sp squashes it sideways for a spin. r*: hips, hr coat, tr chest, hd head. k*: grip offset, ma column angle (198 stands it on the ground).
// o*: free hand offset from behind the head, eb which way that elbow bends, hold: 1 = that hand is on the handle too, gd how far down the handle.
// n* near boot, f* far boot. Tracks that switch: face, up (1 = the painted arm behind the head), front (free hand drawn in front).
const REST = { gx: 0, gy: 0, gr: 0, sp: 1, al: 1, rx: 0, ry: 0, hr: 0, tr: 0, hd: 0, hx: 0, hy: 0, kx: 0, ky: 0, ma: 0, ox: 0, oy: 0, oa: 0, eb: -1, hold: 0, gd: 112, nx: 0, ny: 0, nr: 0, fx: 0, fy: 0, fr: 0, wind: 0 };
const KEYS = Object.keys(REST), GX = 720, GY = 1307, MID = 780, ART = {};
const J = { hips: [850, 935], waist: [872, 772], neck: [835, 520], near: [645, 1160], away: [895, 1165], grip: [694, 687], shoulder: [716, 598], far: [955, 580], hand: [975, 455], bag: [650, 850], tail: [690, 780], legN: [745, 985], legF: [902, 985] };
const AXIS = [.271, .963], HEAD_LOW = [[-382, -372], [-372, -430], [-84, -574], [28, -475], [58, 204], [104, 170]];
const ORDER = ['Tail', 'ThighF', 'BootF', 'CuffF', 'ThighN', 'BootN', 'CuffN', 'Hips', 'Neck', 'Torso', 'ArmUp', 'FarUpper', 'FarFore', 'HandB', 'Bag', 'Head', 'FaceOpen', 'FaceShout', 'FaceHurt', 'NearUpper', 'NearFore', 'Mallet', 'HandF', 'HandN'];
const PIC = { ThighF: 'Thigh', ThighN: 'Thigh', FarUpper: 'Sleeve', NearUpper: 'Sleeve', FarFore: 'Fore', NearFore: 'Fore', HandB: 'Fist', HandF: 'Fist', HandN: 'Fist' };
const AT = {}; ORDER.forEach((n, i) => AT[n] = i * 5);
const JOINTS = ['hips', 'waist', 'neck', 'crown', 'shoulder', 'elbow', 'grip', 'head', 'butt', 'far', 'bend', 'hand', 'near', 'away'], N = ORDER.length * 5 + JOINTS.length * 2;
const rot = (v, a) => { const c = C(a * D), s = S(a * D); return [c * v[0] - s * v[1], s * v[0] + c * v[1]]; }, plus = (a, b) => [a[0] + b[0], a[1] + b[1]], sub = (a, b) => [a[0] - b[0], a[1] - b[1]], ang = v => Math.atan2(v[1], v[0]) / D, mix = (a, b, u) => [lerp(a[0], b[0], u), lerp(a[1], b[1], u)];
// name, stiffness, damping, how much movement throws it, which way it hangs, limit
const CLOTH = [['bag', 72, 6, .013, -.2, .98, 14], ['tail', 58, 6.5, .024, -.5, .86, 26], ['coat', 80, 8, .009, 0, 1, 9]];
function place(p, cl, out) {
  const root = q => { const v = rot([(MID + (q[0] - MID) * p.sp) - GX, q[1] - GY], p.gr); return [v[0] + GX + p.gx, v[1] + GY + p.gy]; };
  const put = (n, x, y, w, h, a) => { const i = AT[n], q = root([x, y]), c = Math.abs(C(a * D)), s = Math.abs(S(a * D)), z = p.sp; out[i] = q[0]; out[i + 1] = q[1]; out[i + 2] = w * Math.hypot(c * z, s); out[i + 3] = h * Math.hypot(c, s * z); out[i + 4] = a + p.gr; };
  const pic = (n, joint, at, a, on) => { const r = ART[n], o = rot([r[0] - joint[0], r[1] - joint[1]], a); put(n, at[0] + o[0], at[1] + o[1], on === 0 ? 0 : r[2], r[3], a); };
  const limb = (n, a, b, w, pad, on) => { const d = sub(b, a); put(n, (a[0] + b[0]) / 2, (a[1] + b[1]) / 2, on === 0 ? 0 : w, Math.hypot(d[0], d[1]) + pad, ang(d) - 90); };
  const hips = plus(J.hips, [p.rx, p.ry]), waist = plus(hips, rot(sub(J.waist, J.hips), p.hr)), T = j => plus(waist, rot(sub(j, J.waist), p.tr)), H = j => plus(hips, rot(sub(j, J.hips), p.hr));
  pic('Hips', J.hips, hips, p.hr + cl[2]); pic('Torso', J.waist, waist, p.tr); pic('Bag', J.bag, H(J.bag), p.hr + cl[0]); pic('Tail', J.tail, H(J.tail), p.hr + cl[1]);
  const neck = plus(T(J.neck), [p.hx, p.hy]), N_ = q => plus(neck, rot(sub(q, J.neck), p.hd)); { const c = T([832, 524]); put('Neck', c[0] + p.hx * .5, c[1] + p.hy * .5, 96, 100, p.tr); }
  pic('Head', J.neck, neck, p.hd); ['FaceOpen', 'FaceShout', 'FaceHurt'].forEach((f, i) => pic(f, J.neck, neck, p.hd, p.face === i + 1 ? 1 : 0));
  // boots never sink: the lowest corner of the sole rests on the ground
  const foot = (n, j, corners, x, y, r) => { const at = [j[0] + x, j[1] + y + Math.max(...corners.map(c => c[1])) - Math.max(...corners.map(c => rot(c, r)[1]))]; pic(n, j, at, r); return at; };
  const near = foot('BootN', J.near, [[-108, 140], [46, 144]], p.nx, p.ny, p.nr), away = foot('BootF', J.away, [[-74, 122], [154, 130]], p.fx, p.fy, p.fr);
  const leg = (th, cu, hip, foot, j, r) => { const h = H(hip), e = plus(foot, rot([4, -24], r)), a = ang(sub(e, h)) - ang(sub(j, hip)); limb(th, h, e, 138, 74); pic(cu, plus(j, [4, -24]), e, clamp(a * .8, -40, 40)); };
  leg('ThighN', 'CuffN', J.legN, near, J.near, p.nr); leg('ThighF', 'CuffF', J.legF, away, J.away, p.fr);
  // the column. It never goes through the floor: it lands on it, and the hands come with it
  const grip = plus(T(J.grip), [p.kx, p.ky]); { const low = Math.max(...HEAD_LOW.map(q => rot(q, p.ma)[1])) + grip[1], floor = GY + 4 - Math.min(0, p.gy); if (low > floor) grip[1] -= low - floor; }
  pic('Mallet', J.grip, grip, p.ma); const along = d => plus(grip, rot([AXIS[0] * d, AXIS[1] * d], p.ma));
  // two-bone arms
  const arm = (a, b, bend) => { const d = sub(b, a), l = Math.hypot(d[0], d[1]), L = Math.max(138, l / 1.96), h = Math.sqrt(Math.max(0, L * L - l * l / 4)); return plus(mix(a, b, .5), rot([0, h * bend], ang(d))); };
  const sh = T(J.shoulder), el = arm(sh, grip, 1); limb('NearUpper', sh, el, 94, 52); limb('NearFore', el, grip, 82, 54); { const r = ART.Fist, a = p.ma; put('HandN', grip[0], grip[1], r[2], r[3], a); }
  const far = T(J.far), hand = mix(plus(T(J.hand), [p.ox, p.oy]), along(p.gd), p.hold), be = arm(far, hand, -p.eb), on = p.up ? 0 : 1; pic('ArmUp', J.far, far, p.tr, p.up ? 1 : 0);
  limb('FarUpper', far, be, 92, 52, on); limb('FarFore', be, hand, 80, 54, on); { const a = lerp(p.oa, p.ma, p.hold), r = ART.Fist; put('HandB', hand[0], hand[1], on && !p.front ? r[2] : 0, r[3], a); put('HandF', hand[0], hand[1], on && p.front ? r[2] : 0, r[3], a); }
  const jl = [hips, waist, neck, N_([810, 150]), sh, el, grip, plus(grip, rot([-178, -400], p.ma)), along(190), far, be, hand, near, away]; let k = ORDER.length * 5; for (const q of jl) { const r = root(q); out[k++] = r[0]; out[k++] = r[1]; }
  return { waist: root(waist) };
}
function tracks(keys) { const out = {}; for (const k of KEYS) { const l = []; for (const f of keys) if (k in f) l.push([f.t, f[k], (f.$ && f.$[k]) || f.e || 'io']); if (l.length) { if (l[0][0] > 0) l.unshift([0, REST[k], 'io']); out[k] = l; } } return out; }
const last = (list, t, d) => { let v = d; if (list) for (const [s, n] of list) if (t >= s - 1e-6) v = n; return v; };
function pose(c, t) {
  const p = Object.assign({}, REST, c.base); if (c.fn) Object.assign(p, c.fn(t / c.dur, t));
  if (c.tracks) for (const k in c.tracks) { const l = c.tracks[k]; let i = 0; while (i < l.length - 1 && l[i + 1][0] <= t) i++; const a = l[i], b = l[i + 1]; p[k] = !b || t <= a[0] ? a[1] : lerp(a[1], b[1], ease[b[2]]((t - a[0]) / (b[0] - a[0]))); }
  if (c.add) c.add(p, t, t / c.dur); p.face = last(c.face, t, 0); p.up = last(c.up, t, 1); p.front = last(c.front, t, 0); return p;
}
function bake(c) {
  if (c.keys && !c.tracks) c.tracks = tracks(c.keys);
  const H = 240, dt = 1 / H, n = Math.round(c.dur * H), cyc = c.loop ? 5 : 1, m = CLOTH.length, th = new Float64Array(m), ve = new Float64Array(m), L = {}, out = new Float64Array(N), frames = [], pre = c.loop ? 0 : 200, waves = Math.max(1, Math.round(c.dur / 1.2));
  for (let i = -pre; i <= n * cyc; i++) {
    const t = i < 0 ? 0 : c.loop ? (i % n) / H : i / H, p = pose(c, Math.min(t, c.dur)), q0 = place(p, th, out).waist, wt = (c.loop ? t / c.dur * waves : t / 1.2) * TAU;
    if (!L.q) Object.assign(L, { q: q0, v: [0, 0], a: [0, 0] }); const v = [(q0[0] - L.q[0]) / dt, (q0[1] - L.q[1]) / dt], ac = [(v[0] - L.v[0]) / dt, (v[1] - L.v[1]) / dt]; L.a = [lerp(L.a[0], ac[0], .1), lerp(L.a[1], ac[1], .1)]; L.q = q0; L.v = v; const f = [-clamp(L.a[0], -14000, 14000) - v[0] * 6 - p.wind * 9, -clamp(L.a[1], -14000, 14000) - v[1] * 6];
    for (let j = 0; j < m; j++) { const q = CLOTH[j], d = rot([q[4], q[5]], th[j]), aim = 1.4 * S(wt - j * .8); ve[j] += (q[1] * (aim - th[j]) - q[2] * ve[j] + (d[0] * f[1] - d[1] * f[0]) * q[3]) * dt; th[j] += ve[j] * dt; if (Math.abs(th[j] - aim) > q[6]) { th[j] = clamp(th[j], aim - q[6], aim + q[6]); ve[j] *= .4; } }
    if (i >= n * (cyc - 1) && i % 4 === 0) { place(p, th, out); const f = new Float32Array(N + 1); f.set(out); f[N] = p.al; frames.push(f); }
  }
  for (let k = 1; k < frames.length; k++) for (let i = 4; i < ORDER.length * 5; i += 5) { const d = frames[k][i] - frames[k - 1][i]; if (d > 180 || d < -180) frames[k][i] -= 360 * Math.round(d / 360); }
  if (c.loop) { const a = frames[0], b = frames[frames.length - 1]; for (let k = 0; k < frames.length; k++) { const u = k / (frames.length - 1); if (u > .8) { const w = (u - .8) / .2; for (let i = 0; i <= N; i++) { if (steps(i) && (a[i] === 0 || b[i] === 0)) continue; frames[k][i] += (a[i] - b[i]) * ease.io(w); } } } }
  c.frames = frames; return c;
}
const steps = i => i < ORDER.length * 5 && i % 5 === 2; // a picture that appears or vanishes does it at once, it never grows
root.GR = { D, ease, clamp, lerp, REST, ORDER, AT, JOINTS, N, GX, GY, clips: {}, bake, pose,
  HERO: { name: 'Mason', out: 'MasonMotion', k: .28, fit: { scale: 1440 / 1608, ground: 1273 }, faces: true },
  SKELETON: [['near', 'hips', 'waist', 'neck', 'crown'], ['hips', 'away'], ['waist', 'shoulder', 'elbow', 'grip'], ['head', 'grip', 'butt'], ['waist', 'far', 'bend', 'hand']],
  use(art) { for (const k in art) ART[k] = art[k]; }, rects(reg) { const o = {}; for (const n of ORDER) o[n] = [...reg[PIC[n] || n], 0, 1]; return o; },
  feet(f) { const i = ORDER.length * 5 + JOINTS.indexOf('near') * 2; return { x: (f[i] + f[i + 2]) / 2 - 705, up: Math.max(0, 1160 - Math.max(f[i + 1], f[i + 3])) }; },
  sample(c, t, o) { if (!c.frames) bake(c); const f = clamp(t * 60, 0, c.frames.length - 1), i = Math.min(Math.floor(f), Math.max(0, c.frames.length - 2)), u = f - i, a = c.frames[i], b = c.frames[i + 1] || a; o = o || new Float64Array(N + 1); for (let k = 0; k <= N; k++) o[k] = steps(k) && (a[k] === 0) !== (b[k] === 0) ? a[k] : a[k] + (b[k] - a[k]) * u; return o; },
  blend(a, b, u) { for (let k = 0; k <= N; k++) { if (steps(k) && (a[k] === 0) !== (b[k] === 0)) continue; let d = b[k] - a[k]; if (k < ORDER.length * 5 && k % 5 === 4) d -= 360 * Math.round(d / 360); b[k] = a[k] + d * u; } return b; } };
})(typeof window !== 'undefined' ? window : globalThis);

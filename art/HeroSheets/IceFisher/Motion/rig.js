/* Moon Hook's rig. The Ice Fisher floats, so there are no legs: the cloak, tail and hood trail behind, and the hook hangs on a real line.
   A clip is a short list of key poses. Units are pixels of the 1440 artboard, angles are degrees clockwise. */
(function (root) {
'use strict';
const D = Math.PI / 180, S = Math.sin, C = Math.cos, TAU = Math.PI * 2, clamp = (x, a, b) => x < a ? a : x > b ? b : x, lerp = (a, b, u) => a + (b - a) * u;
const ease = { lin: u => u, io: u => u * u * (3 - 2 * u), in2: u => u * u, in3: u => u * u * u, out2: u => 1 - (1 - u) ** 2, out3: u => 1 - (1 - u) ** 3, back: u => 1 + 2.4 * (u - 1) ** 3 + 1.4 * (u - 1) ** 2 };
// g*: whole body, sp squashes it sideways for a spin, st stretches it up. r*: cloak, hr hem, tr chest, hd head. k*: arm offset, wa arm, ra rod.
// la: line pushed off straight down, taut stops it swinging. aim turns the line towards a point (ax, ay), such as a hole in the ice, and ln draws thin line all the way there.
// dz: how far the catch has run out along that line, hz: its size out there. fw: 0 the fish hangs on the hook, 1 it swims at f* (offset, turn, size).
// Tracks that switch: face, out (1 hook gone), fish (2 gone, 3 hanging straight from the line).
const REST = { gx: 0, gy: 0, gr: 0, sp: 1, st: 1, al: 1, rx: 0, ry: 0, hr: 0, tr: 0, hd: 0, hx: 0, hy: 0, kx: 0, ky: 0, wa: 0, ra: 0, la: 0, taut: 0, aim: 0, ax: 1083, ay: 1336, ln: 0, dz: 0, hz: 1, fw: 0, fx: 0, fy: 0, fa: 0, fs: 1, ta: 0, wind: 0 };
const KEYS = Object.keys(REST), GX = 720, GY = 1340, MID = 650, HIGH = 860, ART = {};
const J = { hips: [610, 860], waist: [650, 760], neck: [715, 505], shoulder: [718, 610], fist: [846, 626], ring: [1024, 470], loop: [1014, 484], cap: [1013, 672], fish: [985, 850], bell: [832, 668], brooch: [664, 556], tassel: [656, 598], panel: [660, 720], tail: [592, 990], tip: [598, 1186], plumeA: [640, 270], plumeB: [540, 420] };
const DROPS = [['DropA', [417, 1110]], ['DropB', [347, 552]], ['DropC', [508, 1200]], ['DropD', [749, 1138]], ['DropE', [394, 510]]];
const ORDER = ['DropA', 'DropB', 'DropC', 'DropD', 'DropE', 'PlumeA', 'PlumeB', 'Tip', 'Tail', 'Torso', 'Lower', 'Panel', 'Sleeve', 'Hood', 'FaceShut', 'FaceWide', 'FaceHappy', 'FaceSly', 'FaceHurt', 'Tassel', 'Brooch', 'Rod', 'Bell', 'Arm', 'Line1', 'Line2', 'Line3', 'Line4', 'Line5', 'Line6', 'Hook', 'Rope', 'Fish'];
const PIC = { Line1: 'fxLine', Line2: 'fxLine', Line3: 'fxLine', Line4: 'fxLine', Line5: 'fxLine', Line6: 'fxLine', Hook: 'fxHook', Fish: 'fxFish', DropA: 'fxDrop0', DropB: 'fxDrop1', DropC: 'fxDrop2', DropD: 'fxDrop3', DropE: 'fxDrop3' };
const AT = {}; ORDER.forEach((n, i) => AT[n] = i * 5);
const JOINTS = ['hips', 'waist', 'neck', 'crown', 'shoulder', 'fist', 'ring', 'end', 'hook', 'fish', 'tail'], N = ORDER.length * 5 + JOINTS.length * 2;
const rot = (v, a) => { const c = C(a * D), s = S(a * D); return [c * v[0] - s * v[1], s * v[0] + c * v[1]]; }, plus = (a, b) => [a[0] + b[0], a[1] + b[1]], sub = (a, b) => [a[0] - b[0], a[1] - b[1]], ang = v => Math.atan2(v[1], v[0]) / D;
// name, stiffness, damping, how much movement throws it, which way it hangs, limit, which joint moves it
const CLOTH = [['plumeA', 46, 5.5, .02, -.95, .15, 20, 'neck'], ['plumeB', 58, 6, .02, -.85, .4, 18, 'neck'], ['tail', 44, 5, .024, -.1, 1, 34, 'waist'], ['tip', 40, 4, .03, 0, 1, 44, 'waist'], ['panel', 70, 6, .02, -.2, 1, 16, 'waist'], ['tassel', 80, 5, .024, 0, 1, 34, 'waist'], ['bell', 90, 5, .026, 0, 1, 40, 'ring'], ['line', 26, 2.6, .0062, 0, 1, 46, 'ring'], ['hook', 60, 4, .008, 0, 1, 24, 'ring'], ['fish', 54, 3.2, .016, 0, 1, 40, 'ring'], ['hem', 60, 6, .01, -.3, 1, 9, 'waist']];
function place(p, cl, out) {
  const root = q => { const v = rot([(MID + (q[0] - MID) * p.sp) - GX, (HIGH + (q[1] - HIGH) * p.st) - GY], p.gr); return [v[0] + GX + p.gx, v[1] + GY + p.gy]; };
  const put = (n, x, y, w, h, a) => { const i = AT[n], q = root([x, y]), c = Math.abs(C(a * D)), s = Math.abs(S(a * D)); out[i] = q[0]; out[i + 1] = q[1]; out[i + 2] = w * Math.hypot(c * p.sp, s * p.st); out[i + 3] = h * Math.hypot(c * p.st, s * p.sp); out[i + 4] = a + p.gr; };
  const pic = (n, joint, at, a, on, z) => { const r = ART[PIC[n] || n], k = z || 1, o = rot([(r[0] - joint[0]) * k, (r[1] - joint[1]) * k], a); put(n, at[0] + o[0], at[1] + o[1], on === 0 ? 0 : r[2] * k, r[3] * k, a); };
  // the two halves of the cloak bend at the waist but never far enough to come apart
  const hem = p.tr * .55 + 8 * Math.tanh((p.hr + cl[10] - p.tr * .55) / 8), hips = plus(J.hips, [p.rx, p.ry]), waist = plus(hips, rot(sub(J.waist, J.hips), hem)), H = j => plus(hips, rot(sub(j, J.hips), hem)), T = j => plus(waist, rot(sub(j, J.waist), p.tr));
  // loose snow drifts after the cloak
  DROPS.forEach(([n, q], i) => { const r = ART[PIC[n]], k = cl[2 + i % 3] * .9; put(n, q[0] + p.rx * .5 + k * 1.6 + p.hr * 2, q[1] + p.ry * .6 + (i % 2 ? -1 : 1) * k * 1.4, r[2], r[3], k * 2); });
  pic('Torso', J.waist, waist, p.tr); pic('Lower', J.hips, hips, hem); pic('Panel', J.panel, T(J.panel), p.tr * .6 + hem * .4 + cl[4]);
  const ta = hem + p.ta + cl[2], tail = H(J.tail); pic('Tail', J.tail, tail, ta); const tip = plus(tail, rot(sub(J.tip, J.tail), ta)); pic('Tip', J.tip, tip, ta * .5 + cl[3]);
  const neck = plus(T(J.neck), [p.hx, p.hy]), N_ = q => plus(neck, rot(sub(q, J.neck), p.hd)); pic('Hood', J.neck, neck, p.hd); ['FaceShut', 'FaceWide', 'FaceHappy', 'FaceSly', 'FaceHurt'].forEach((f, i) => pic(f, J.neck, neck, p.hd, p.face === i + 1 ? 1 : 0));
  pic('PlumeA', J.plumeA, N_(J.plumeA), p.hd + cl[0]); pic('PlumeB', J.plumeB, N_(J.plumeB), p.hd + cl[1]);
  pic('Brooch', J.brooch, T(J.brooch), p.tr); pic('Tassel', J.tassel, T(J.tassel), cl[5] - p.gr);
  // the arm, and the rod turning in its fist
  const aw = p.tr * .6 + p.wa, sh = plus(T(J.shoulder), [p.kx, p.ky]), fist = plus(sh, rot(sub(J.fist, J.shoulder), aw)), rw = aw + p.ra, R_ = q => plus(fist, rot(sub(q, J.fist), rw));
  { const a = T([704, 604]), b = plus(sh, rot([20, 10], aw)), d = sub(b, a), L = Math.hypot(d[0], d[1]); put('Sleeve', (a[0] + b[0]) / 2, (a[1] + b[1]) / 2, 92, L + 92, L > 1 ? ang(d) - 90 : aw); }
  pic('Arm', J.shoulder, sh, aw); pic('Rod', J.fist, fist, rw); pic('Bell', J.bell, R_(J.bell), cl[6] - p.gr);
  // the line hangs straight down from the ring unless something swings it or pulls it tight
  const ring = R_(J.ring), swing = p.la + cl[7] * (1 - p.taut) - p.gr, to = sub([p.ax, p.ay], ring), pull = -Math.atan2(to[0], to[1]) / D, a = lerp(swing, pull, p.aim), loop = plus(ring, rot(sub(J.loop, J.ring), a)), end = plus(loop, rot(sub(J.cap, J.loop), a)), far = sub([p.ax, p.ay], end), run = Math.hypot(far[0], far[1]), way = run > 1 ? [far[0] / run, far[1] / run] : [0, 1];
  { const r = ART.Rope, b = rot([r[0] - J.loop[0], r[1] - J.loop[1]], a), m = plus(loop, b); put('Rope', m[0], m[1], r[2], r[3], a); }
  // dz runs from 0 at the rope to 1 at the aim point; the thin line always joins the two
  const cap = plus(end, [way[0] * run * p.dz, way[1] * run * p.dz]), reach = p.out && p.fish !== 3 ? run * p.ln : run * p.dz;
  for (let i = 0; i < 6; i++) { const q = reach * (i + .5) / 6; put('Line' + (i + 1), end[0] + way[0] * q, end[1] + way[1] * q, reach > 6 ? reach / 6 + 10 : 0, 27, ang(way)); }
  const h = a + cl[8] * (1 - p.taut); pic('Hook', J.cap, cap, h, p.out ? 0 : 1, p.hz);
  const eye = p.fish === 3 ? cap : plus(cap, rot([(J.fish[0] - J.cap[0]) * p.hz, (J.fish[1] - J.cap[1]) * p.hz], h)), hang = a * (.4 + .6 * p.taut) + cl[9] * (1 - p.taut) - p.gr * .6 + (p.fish === 3 ? p.fa : 0), free = plus(J.fish, [p.fx, p.fy]), at = [lerp(eye[0], free[0], p.fw), lerp(eye[1], free[1], p.fw)], fa = p.fw > 0 ? lerp(hang, p.fa, p.fw) : hang;
  pic('Fish', J.fish, at, fa, p.fish === 2 || (p.out && p.fish !== 3 && p.fw === 0) ? 0 : 1, p.fs * p.hz);
  const jl = [hips, waist, neck, N_([800, 130]), sh, fist, ring, end, plus(cap, rot([-40 * p.hz, 420 * p.hz], h)), plus(at, rot([-4, 96 * p.fs * p.hz], fa)), tip]; let k = ORDER.length * 5; for (const q of jl) { const r = root(q); out[k++] = r[0]; out[k++] = r[1]; }
  return { neck: root(N_([560, 260])), waist: root(H([560, 960])), ring: root(ring) };
}
function tracks(keys) { const out = {}; for (const k of KEYS) { const l = []; for (const f of keys) if (k in f) l.push([f.t, f[k], (f.$ && f.$[k]) || f.e || 'io']); if (l.length) { if (l[0][0] > 0) l.unshift([0, REST[k], 'io']); out[k] = l; } } return out; }
const last = (list, t, d) => { let v = d; if (list) for (const [s, n] of list) if (t >= s - 1e-6) v = n; return v; };
function pose(c, t) {
  const p = Object.assign({}, REST, c.base); if (c.fn) Object.assign(p, c.fn(t / c.dur, t));
  if (c.tracks) for (const k in c.tracks) { const l = c.tracks[k]; let i = 0; while (i < l.length - 1 && l[i + 1][0] <= t) i++; const a = l[i], b = l[i + 1]; p[k] = !b || t <= a[0] ? a[1] : lerp(a[1], b[1], ease[b[2]]((t - a[0]) / (b[0] - a[0]))); }
  p.face = last(c.face, t, 0); p.out = last(c.out, t, 0); p.fish = last(c.fish, t, 0); if (c.add) c.add(p, t, t / c.dur); return p;
}
function bake(c) {
  if (c.keys && !c.tracks) c.tracks = tracks(c.keys);
  const H = 240, dt = 1 / H, n = Math.round(c.dur * H), cyc = c.loop ? 6 : 1, m = CLOTH.length, th = new Float64Array(m), ve = new Float64Array(m), L = {}, out = new Float64Array(N), frames = [], pre = c.loop ? 0 : 200, waves = Math.max(1, Math.round(c.dur / 1.6));
  for (let i = -pre; i <= n * cyc; i++) {
    const t = i < 0 ? 0 : c.loop ? (i % n) / H : i / H, p = pose(c, Math.min(t, c.dur)), a = place(p, th, out), wt = (c.loop ? t / c.dur * waves : t / 1.6) * TAU, F = {};
    for (const k of ['neck', 'waist', 'ring']) { const q = L[k] || (L[k] = { q: a[k], v: [0, 0], a: [0, 0] }), v = [(a[k][0] - q.q[0]) / dt, (a[k][1] - q.q[1]) / dt], ac = [(v[0] - q.v[0]) / dt, (v[1] - q.v[1]) / dt]; q.a = [lerp(q.a[0], ac[0], .1), lerp(q.a[1], ac[1], .1)]; q.q = a[k]; q.v = v; F[k] = [-clamp(q.a[0], -14000, 14000) - v[0] * 6 - p.wind * 9, -clamp(q.a[1], -14000, 14000) - v[1] * 6]; }
    for (let j = 0; j < m; j++) { const q = CLOTH[j], f = F[q[7]], d = rot([q[4], q[5]], th[j]), aim = (j < 2 ? 3.4 : j === 2 ? 5 : j === 3 ? 7 : j === 10 ? 1.2 : j > 6 ? 1.6 : 2) * S(wt - j * .7); ve[j] += (q[1] * (aim - th[j]) - q[2] * ve[j] + (d[0] * f[1] - d[1] * f[0]) * q[3]) * dt; th[j] += ve[j] * dt; if (Math.abs(th[j] - aim) > q[6]) { th[j] = clamp(th[j], aim - q[6], aim + q[6]); ve[j] *= .4; } }
    if (i >= n * (cyc - 1) && i % 4 === 0) { place(p, th, out); const f = new Float32Array(N + 1); f.set(out); f[N] = p.al; frames.push(f); }
  }
  for (let k = 1; k < frames.length; k++) for (let i = 4; i < ORDER.length * 5; i += 5) { const d = frames[k][i] - frames[k - 1][i]; if (d > 180 || d < -180) frames[k][i] -= 360 * Math.round(d / 360); }
  if (c.loop) { const a = frames[0], b = frames[frames.length - 1]; for (let k = 0; k < frames.length; k++) { const u = k / (frames.length - 1); if (u > .8) { const w = (u - .8) / .2; for (let i = 0; i <= N; i++) { if (steps(i) && (a[i] === 0 || b[i] === 0)) continue; frames[k][i] += (a[i] - b[i]) * ease.io(w); } } } }
  c.frames = frames; return c;
}
const steps = i => i < ORDER.length * 5 && i % 5 === 2; // a picture that appears or vanishes does it at once, it never grows
root.GR = { D, ease, clamp, lerp, REST, ORDER, AT, JOINTS, N, GX, GY, clips: {}, bake, pose, place: p => place(p, new Float64Array(CLOTH.length), new Float64Array(N)).ring,
  HERO: { name: 'IceFisher', out: 'IceFisherMotion', k: .27, fit: { scale: 1440 / 1608, ground: 1303 }, faces: true },
  SKELETON: [['tail', 'hips', 'waist', 'neck', 'crown'], ['waist', 'shoulder', 'fist', 'ring', 'end', 'hook'], ['fish']],
  use(art) { for (const k in art) ART[k] = art[k]; }, rects(reg) { const o = {}; for (const n of ORDER) o[n] = [...reg[PIC[n] || n], 0, 1]; return o; },
  feet(f) { const i = ORDER.length * 5; return { x: f[i] - GX + 60, up: Math.max(0, 860 - f[i + 1]) }; },
  sample(c, t, o) { if (!c.frames) bake(c); const f = clamp(t * 60, 0, c.frames.length - 1), i = Math.min(Math.floor(f), Math.max(0, c.frames.length - 2)), u = f - i, a = c.frames[i], b = c.frames[i + 1] || a; o = o || new Float64Array(N + 1); for (let k = 0; k <= N; k++) o[k] = steps(k) && (a[k] === 0) !== (b[k] === 0) ? a[k] : a[k] + (b[k] - a[k]) * u; return o; },
  blend(a, b, u) { for (let k = 0; k <= N; k++) { if (steps(k) && (a[k] === 0) !== (b[k] === 0)) continue; let d = b[k] - a[k]; if (k < ORDER.length * 5 && k % 5 === 4) d -= 360 * Math.round(d / 360); b[k] = a[k] + d * u; } return b; } };
})(typeof window !== 'undefined' ? window : globalThis);

/* The Slingshot Skater's rig. A clip is a short list of key poses; curls, capelet, bag and the loaded snowball swing on top.
   Units are pixels of the 1440 artboard, angles are degrees clockwise. Everything ends up as one flat list of placed pictures. */
(function (root) {
'use strict';
const D = Math.PI / 180, S = Math.sin, C = Math.cos, TAU = Math.PI * 2, clamp = (x, a, b) => x < a ? a : x > b ? b : x, lerp = (a, b, u) => a + (b - a) * u;
const ease = { lin: u => u, io: u => u * u * (3 - 2 * u), in2: u => u * u, in3: u => u * u * u, out2: u => 1 - (1 - u) ** 2, out3: u => 1 - (1 - u) ** 3, back: u => 1 + 2.4 * (u - 1) ** 3 + 1.4 * (u - 1) ** 2 };
// g*: whole body, sp squashes it sideways for a spin. r*: hips, hr coat, tr chest, hd head. k*: sling hand offset, sa sling tilt.
// o*: free hand offset from its rest in the bag, oa its tilt. pl: 1 = the snowball is pulled back to the free hand. n* toe skate, f* flat skate.
const REST = { gx: 0, gy: 0, gr: 0, sp: 1, al: 1, rx: 0, ry: 0, hr: 0, tr: 0, hd: 0, hx: 0, hy: 0, kx: 0, ky: 0, sa: 0, ox: 0, oy: 0, oa: 0, pl: 0, nx: 0, ny: 0, nr: 0, fx: 0, fy: 0, fr: 0, wind: 0 };
const KEYS = Object.keys(REST), GX = 720, GY = 1340, MID = 690, ART = {};
const J = { hips: [690, 985], waist: [700, 890], neck: [705, 560], hairL: [600, 330], hairR: [860, 330], capeL: [520, 740], capeR: [870, 830], bag: [690, 850], sling: [850, 712], wrist: [948, 752], off: [548, 700], hand: [556, 862], near: [530, 1165], away: [772, 1165] };
const TIPS = [[942, 536], [1062, 556]], DANGLE = [875 - 1002, 658 - 546];
const ORDER = ['HairL', 'HairR', 'CapeL', 'CapeR', 'FarThigh', 'SkateR', 'NearThigh', 'SkateL', 'Coat', 'Body', 'ForeB', 'CuffBack', 'HandB', 'Bag', 'Arm', 'Cuff', 'Upper', 'Neck', 'Cowl', 'Head', 'FaceBlink', 'FaceShout', 'FaceHurt', 'BandA', 'Fork', 'BandB', 'Ball', 'ForeF', 'CuffFront', 'HandF'];
const PIC = { FarThigh: 'Pant', NearThigh: 'Pant', ForeB: 'Sleeve', ForeF: 'Sleeve', Upper: 'Sleeve', Arm: 'Sleeve', CuffBack: 'CuffB', CuffFront: 'CuffB', HandB: 'Fist', HandF: 'Fist', BandA: 'Band', BandB: 'Band' };
const AT = {}; ORDER.forEach((n, i) => AT[n] = i * 5);
const JOINTS = ['hips', 'waist', 'neck', 'crown', 'sling', 'wrist', 'tipA', 'tipB', 'ball', 'off', 'elbow', 'hand', 'near', 'away'], N = ORDER.length * 5 + JOINTS.length * 2;
const rot = (v, a) => { const c = C(a * D), s = S(a * D); return [c * v[0] - s * v[1], s * v[0] + c * v[1]]; }, plus = (a, b) => [a[0] + b[0], a[1] + b[1]], sub = (a, b) => [a[0] - b[0], a[1] - b[1]], ang = v => Math.atan2(v[1], v[0]) / D, mix = (a, b, u) => [lerp(a[0], b[0], u), lerp(a[1], b[1], u)];
// name, stiffness, damping, how much movement throws it, which way it hangs, limit, which joint moves it
const CLOTH = [['hairL', 85, 7, .013, -.8, .6, 13, 'neck'], ['hairR', 95, 8, .011, .8, .6, 11, 'neck'], ['capeL', 62, 7, .024, -.3, .95, 26, 'waist'], ['capeR', 62, 7, .022, .2, .95, 24, 'waist'], ['bag', 70, 6, .015, -.2, .98, 15, 'waist'], ['ball', 48, 3.6, .02, 0, 1, 46, 'wrist'], ['coat', 80, 8, .010, 0, 1, 12, 'waist']];
function place(p, cl, out) {
  const root = q => { const v = rot([(MID + (q[0] - MID) * p.sp) - GX, q[1] - GY], p.gr); return [v[0] + GX + p.gx, v[1] + GY + p.gy]; };
  const put = (n, x, y, w, h, a) => { const i = AT[n], q = root([x, y]), c = Math.abs(C(a * D)), s = Math.abs(S(a * D)), z = p.sp; out[i] = q[0]; out[i + 1] = q[1]; out[i + 2] = w * Math.hypot(c * z, s); out[i + 3] = h * Math.hypot(c, s * z); out[i + 4] = a + p.gr; };
  const pic = (n, joint, at, a, src, on) => { const r = ART[src || n], o = rot([r[0] - joint[0], r[1] - joint[1]], a); put(n, at[0] + o[0], at[1] + o[1], on === 0 ? 0 : r[2], r[3], a); };
  const limb = (n, a, b, w, pad, on) => { const d = sub(b, a); put(n, (a[0] + b[0]) / 2, (a[1] + b[1]) / 2, on === 0 ? 0 : w, Math.hypot(d[0], d[1]) + pad, ang(d) - 90); };
  const hips = plus(J.hips, [p.rx, p.ry]), waist = plus(hips, rot(sub(J.waist, J.hips), p.hr)), T = j => plus(waist, rot(sub(j, J.waist), p.tr)), low = p.tr * .45 + p.hr * .55;
  pic('Body', J.waist, waist, low + cl[6] * .5); { const c = plus(waist, rot([-78, 28], low)); put('Coat', c[0], c[1], 262, 236, low + cl[6]); }
  pic('CapeL', J.capeL, T(J.capeL), p.tr + cl[2]); pic('CapeR', J.capeR, T(J.capeR), p.tr + cl[3]); pic('Bag', J.bag, plus(waist, rot(sub(J.bag, J.waist), low)), low + cl[4]); pic('Cowl', J.waist, waist, p.tr);
  const neck = plus(T(J.neck), [p.hx, p.hy]), N_ = q => plus(neck, rot(sub(q, J.neck), p.hd)); { const c = T([692, 566]); put('Neck', c[0], c[1], 232, 112, p.tr); }
  pic('Head', J.neck, neck, p.hd); pic('HairL', J.hairL, N_(J.hairL), p.hd + cl[0]); pic('HairR', J.hairR, N_(J.hairR), p.hd + cl[1]); ['FaceBlink', 'FaceShout', 'FaceHurt'].forEach((f, i) => pic(f, J.neck, neck, p.hd, null, p.face === i + 1 ? 1 : 0));
  // blades never sink: the lowest corner of the steel rests on the ice
  const foot = (n, j, corners, x, y, r) => { const at = [j[0] + x, j[1] + y + Math.max(...corners.map(c => c[1])) - Math.max(...corners.map(c => rot(c, r)[1]))]; pic(n, j, at, r); return at; };
  const near = foot('SkateL', J.near, [[-22, 175], [-52, 104], [32, 104]], p.nx, p.ny, p.nr), away = foot('SkateR', J.away, [[-72, 126], [118, 136]], p.fx, p.fy, p.fr);
  limb('NearThigh', plus(hips, rot([-92, 16], p.hr)), plus(near, rot([36, -88], p.nr)), 138, 104); limb('FarThigh', plus(hips, rot([72, 16], p.hr)), plus(away, rot([-6, -92], p.fr)), 142, 104);
  // sling arm
  const sh = T(J.sling), wr = plus(T(J.wrist), [p.kx, p.ky]), aim = ang(sub(wr, sh)) - ang(sub(J.wrist, J.sling)); limb('Arm', sh, plus(wr, rot([-34, 14], aim)), 88, 70); pic('Cuff', [936, 764], wr, aim); pic('Fork', J.wrist, wr, p.sa);
  const tips = TIPS.map(q => plus(wr, rot(sub(q, J.wrist), p.sa))), mid = mix(tips[0], tips[1], .5), hang = plus(mid, rot(DANGLE, p.sa + cl[5]));
  // free arm: two bones, elbow hanging down and back; the forearm is drawn in front only while he reaches across
  const so = T(J.off), hand = plus(T(J.hand), [p.ox, p.oy]); let d = sub(hand, so), l = Math.hypot(d[0], d[1]); const L = Math.max(104, l / 1.96), h = Math.sqrt(Math.max(0, L * L - l * l / 4)), el = plus(mix(so, hand, .5), rot([0, h], ang(d) + (d[0] > -20 ? 0 : 180)));
  limb('Upper', so, el, 84, 70); const fa = ang(sub(hand, el)); for (const [f, c, g, on] of [['ForeB', 'CuffBack', 'HandB', p.front ? 0 : 1], ['ForeF', 'CuffFront', 'HandF', p.front ? 1 : 0]]) { const e = plus(hand, rot([-44, 0], fa)); limb(f, el, e, 80, 62, on); put(c, e[0], e[1], on ? 92 : 0, 50, fa - 90); put(g, hand[0], hand[1], on ? 96 : 0, 110, p.oa + (p.front ? 0 : 20)); }
  const ball = mix(hang, plus(hand, [34, -8]), p.pl); put('Ball', ball[0], ball[1], p.ball ? 84 : 0, 84, cl[5] + p.sa);
  [['BandA', tips[0]], ['BandB', tips[1]]].forEach(([n, q]) => { const v = sub(ball, q), len = Math.max(20, Math.hypot(v[0], v[1]) - 30), u = ang(v), m = plus(q, rot([len / 2, 0], u)); put(n, m[0], m[1], len, 16, u); });
  const jl = [hips, waist, neck, N_([720, 170]), sh, wr, tips[0], tips[1], ball, so, el, hand, near, away]; let k = ORDER.length * 5; for (const q of jl) { const r = root(q); out[k++] = r[0]; out[k++] = r[1]; }
  return { neck: root(N_([700, 330])), waist: root(waist), wrist: root(mid) };
}
function tracks(keys) { const out = {}; for (const k of KEYS) { const l = []; for (const f of keys) if (k in f) l.push([f.t, f[k], (f.$ && f.$[k]) || f.e || 'io']); if (l.length) { if (l[0][0] > 0) l.unshift([0, REST[k], 'io']); out[k] = l; } } return out; }
const last = (list, t, d) => { let v = d; if (list) for (const [s, n] of list) if (t >= s - 1e-6) v = n; return v; };
function pose(c, t) {
  const p = Object.assign({}, REST, c.base); if (c.fn) Object.assign(p, c.fn(t / c.dur, t));
  if (c.tracks) for (const k in c.tracks) { const l = c.tracks[k]; let i = 0; while (i < l.length - 1 && l[i + 1][0] <= t) i++; const a = l[i], b = l[i + 1]; p[k] = !b || t <= a[0] ? a[1] : lerp(a[1], b[1], ease[b[2]]((t - a[0]) / (b[0] - a[0]))); }
  if (c.add) c.add(p, t, t / c.dur); p.face = last(c.face, t, 0); p.front = last(c.front, t, 0); p.ball = last(c.ball, t, 1); return p;
}
function bake(c) {
  if (c.keys && !c.tracks) c.tracks = tracks(c.keys);
  const H = 240, dt = 1 / H, n = Math.round(c.dur * H), cyc = c.loop ? 5 : 1, m = CLOTH.length, th = new Float64Array(m), ve = new Float64Array(m), hist = {}, out = new Float64Array(N), frames = [], pre = c.loop ? 0 : 200, waves = Math.max(1, Math.round(c.dur / 1.2));
  for (let i = -pre; i <= n * cyc; i++) {
    const t = i < 0 ? 0 : c.loop ? (i % n) / H : i / H, p = pose(c, Math.min(t, c.dur)), a = place(p, th, out), wt = (c.loop ? t / c.dur * waves : t / 1.2) * TAU, F = {};
    for (const k of ['neck', 'waist', 'wrist']) { const L = hist[k] || (hist[k] = { q: a[k], v: [0, 0], a: [0, 0] }), v = [(a[k][0] - L.q[0]) / dt, (a[k][1] - L.q[1]) / dt], ac = [(v[0] - L.v[0]) / dt, (v[1] - L.v[1]) / dt]; L.a = [lerp(L.a[0], ac[0], .1), lerp(L.a[1], ac[1], .1)]; L.q = a[k]; L.v = v; F[k] = [-clamp(L.a[0], -14000, 14000) - v[0] * 6 - p.wind * 9, -clamp(L.a[1], -14000, 14000) - v[1] * 6]; }
    for (let j = 0; j < m; j++) { const q = CLOTH[j], f = F[q[7]], d = rot([q[4], q[5]], th[j]), aim = j === 5 ? -p.sa * .6 + 3 * S(wt - .8) : (j < 2 ? 1.1 : 1.6) * S(wt - j * .7);
      ve[j] += (q[1] * (aim - th[j]) - q[2] * ve[j] + (d[0] * f[1] - d[1] * f[0]) * q[3]) * dt; th[j] += ve[j] * dt; if (Math.abs(th[j] - aim) > q[6]) { th[j] = clamp(th[j], aim - q[6], aim + q[6]); ve[j] *= .4; } }
    if (i >= n * (cyc - 1) && i % 4 === 0) { place(p, th, out); const f = new Float32Array(N + 1); f.set(out); f[N] = p.al; frames.push(f); }
  }
  for (let k = 1; k < frames.length; k++) for (let i = 4; i < ORDER.length * 5; i += 5) { const d = frames[k][i] - frames[k - 1][i]; if (d > 180 || d < -180) frames[k][i] -= 360 * Math.round(d / 360); }
  if (c.loop) { const a = frames[0], b = frames[frames.length - 1]; for (let k = 0; k < frames.length; k++) { const u = k / (frames.length - 1); if (u > .8) { const w = (u - .8) / .2; for (let i = 0; i <= N; i++) { if (i % 5 === 2 && (a[i] === 0 || b[i] === 0)) continue; frames[k][i] += (a[i] - b[i]) * ease.io(w); } } } }
  c.frames = frames; return c;
}
const steps = i => i < ORDER.length * 5 && i % 5 === 2; // a picture that appears or vanishes does it at once, it never grows
root.GR = { D, ease, clamp, lerp, REST, ORDER, AT, JOINTS, N, GX, GY, clips: {}, bake, pose,
  HERO: { name: 'Skater', out: 'SkaterMotion', k: .28, fit: { scale: 1440 / 1608, ground: 1303 }, faces: true },
  SKELETON: [['near', 'hips', 'waist', 'neck', 'crown'], ['hips', 'away'], ['waist', 'sling', 'wrist', 'tipA', 'ball', 'tipB', 'wrist'], ['waist', 'off', 'elbow', 'hand']],
  use(art) { for (const k in art) ART[k] = art[k]; }, rects(reg) { const o = {}; for (const n of ORDER) o[n] = [...reg[PIC[n] || n], 0, 1]; return o; },
  feet(f) { const i = ORDER.length * 5 + JOINTS.indexOf('near') * 2; return { x: (f[i] + f[i + 2]) / 2 - 651 + 40, up: Math.max(0, 1165 - Math.max(f[i + 1], f[i + 3])) }; },
  sample(c, t, o) { if (!c.frames) bake(c); const f = clamp(t * 60, 0, c.frames.length - 1), i = Math.min(Math.floor(f), Math.max(0, c.frames.length - 2)), u = f - i, a = c.frames[i], b = c.frames[i + 1] || a; o = o || new Float64Array(N + 1); for (let k = 0; k <= N; k++) o[k] = steps(k) && (a[k] === 0) !== (b[k] === 0) ? a[k] : a[k] + (b[k] - a[k]) * u; return o; },
  blend(a, b, u) { for (let k = 0; k <= N; k++) { if (steps(k) && (a[k] === 0) !== (b[k] === 0)) continue; let d = b[k] - a[k]; if (k < ORDER.length * 5 && k % 5 === 4) d -= 360 * Math.round(d / 360); b[k] = a[k] + d * u; } return b; } };
})(typeof window !== 'undefined' ? window : globalThis);

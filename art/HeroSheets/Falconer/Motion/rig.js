/* The Whistler's rig. A clip is a short list of key poses; feathers, braid, scarf, sling and coat swing on top, and Grumble rides in the sling or flies.
   Units are pixels of the 1440 artboard, angles are degrees clockwise. Everything ends up as one flat list of placed pictures. */
(function (root) {
'use strict';
const D = Math.PI / 180, S = Math.sin, C = Math.cos, TAU = Math.PI * 2, clamp = (x, a, b) => x < a ? a : x > b ? b : x, lerp = (a, b, u) => a + (b - a) * u;
const ease = { lin: u => u, io: u => u * u * (3 - 2 * u), in2: u => u * u, in3: u => u * u * u, out2: u => 1 - (1 - u) ** 2, out3: u => 1 - (1 - u) ** 3, back: u => 1 + 2.4 * (u - 1) ** 3 + 1.4 * (u - 1) ** 2 };
// g*: whole body, sp squashes it sideways for a spin. r*: hips, hr coat, tr chest, hd head. ua fa: near arm, upper and lower. k*: whistle hand offset, wa its tilt.
// b*: Grumble in the sling (offset, tilt). p*: Grumble out of it (offset from the sling, tilt). n* near boot, f* far boot.
// Tracks that switch: face, out (0 in the sling, 1 flying, 2 gone, 3 perched with wings folded).
const REST = { gx: 0, gy: 0, gr: 0, sp: 1, al: 1, rx: 0, ry: 0, hr: 0, tr: 0, hd: 0, hx: 0, hy: 0, ua: 0, fa: 0, kx: 0, ky: 0, wa: 0, bx: 0, by: 0, ba: 0, px: 0, py: 0, pa: 0, nx: 0, ny: 0, nr: 0, fx: 0, fy: 0, fr: 0, wind: 0 };
const KEYS = Object.keys(REST), GX = 720, GY = 1338, MID = 770, ART = {};
const J = { hips: [780, 940], waist: [800, 865], neck: [765, 570], near: [635, 1195], away: [870, 1190], shoulder: [645, 752], elbow: [622, 866], far: [940, 706], cuff: [1030, 765], sling: [800, 650], tail: [610, 800], braid: [640, 570], knot: [504, 712], badge: [692, 262], skirt: [810, 900], legN: [700, 990], legF: [870, 1015] };
const RING = [992, 606], NEST = [863, 754.5];
const ORDER = ['Tail', 'BraidEnd', 'Braid', 'SleeveF', 'ShinF', 'BootF', 'PantF', 'ShinN', 'BootN', 'PantN', 'Skirt', 'Torso', 'Owl', 'Sling', 'Head', 'FaceShut', 'FaceHappy', 'FaceHurt', 'FeatherR', 'FeatherW', 'Badge', 'Scarf', 'CordA', 'CordB', 'Upper', 'Fore', 'Poncho', 'Hand', 'WingL', 'WingR', 'OwlOut'];
const PIC = { SleeveF: 'Sleeve', ShinF: 'Shin', ShinN: 'Shin', CordA: 'Cord', CordB: 'Cord', Owl: 'fxOwl', OwlOut: 'fxOwl', WingL: 'fxWingL', WingR: 'fxWingR' };
const AT = {}; ORDER.forEach((n, i) => AT[n] = i * 5);
const JOINTS = ['hips', 'waist', 'neck', 'crown', 'shoulder', 'elbow', 'fist', 'far', 'cuff', 'whistle', 'nest', 'bird', 'near', 'away'], N = ORDER.length * 5 + JOINTS.length * 2;
const rot = (v, a) => { const c = C(a * D), s = S(a * D); return [c * v[0] - s * v[1], s * v[0] + c * v[1]]; }, plus = (a, b) => [a[0] + b[0], a[1] + b[1]], sub = (a, b) => [a[0] - b[0], a[1] - b[1]], ang = v => Math.atan2(v[1], v[0]) / D;
// name, stiffness, damping, how much movement throws it, which way it hangs, limit, which joint moves it
const CLOTH = [['featherR', 90, 6, .016, -.95, .1, 15, 'neck'], ['featherW', 105, 6, .017, -.8, -.5, 15, 'neck'], ['braid', 62, 6.5, .02, -.5, .86, 24, 'neck'], ['end', 48, 5, .028, -.4, .9, 36, 'neck'], ['tail', 52, 6, .024, -.45, .9, 34, 'waist'], ['sling', 95, 8, .008, 0, 1, 7, 'waist'], ['coat', 80, 8, .009, 0, 1, 9, 'waist']];
function place(p, cl, out) {
  const root = q => { const v = rot([(MID + (q[0] - MID) * p.sp) - GX, q[1] - GY], p.gr); return [v[0] + GX + p.gx, v[1] + GY + p.gy]; };
  const put = (n, x, y, w, h, a) => { const i = AT[n], q = root([x, y]), c = Math.abs(C(a * D)), s = Math.abs(S(a * D)), z = p.sp; out[i] = q[0]; out[i + 1] = q[1]; out[i + 2] = w * Math.hypot(c * z, s); out[i + 3] = h * Math.hypot(c, s * z); out[i + 4] = a + p.gr; };
  const pic = (n, joint, at, a, src, on) => { const r = ART[src || n], o = rot([r[0] - joint[0], r[1] - joint[1]], a); put(n, at[0] + o[0], at[1] + o[1], on === 0 ? 0 : r[2], r[3], a); };
  const limb = (n, a, b, w, pad) => { const d = sub(b, a); put(n, (a[0] + b[0]) / 2, (a[1] + b[1]) / 2, w, Math.hypot(d[0], d[1]) + pad, ang(d) - 90); };
  const hips = plus(J.hips, [p.rx, p.ry]), waist = plus(hips, rot(sub(J.waist, J.hips), p.hr)), T = j => plus(waist, rot(sub(j, J.waist), p.tr)), H = j => plus(hips, rot(sub(j, J.hips), p.hr));
  pic('Skirt', J.skirt, H(J.skirt), p.hr + cl[6]); pic('Torso', J.waist, waist, p.tr); pic('Tail', J.tail, T(J.tail), p.tr * .5 + cl[4]);
  const sl = T(J.sling), sa = p.tr + cl[5]; pic('Sling', J.sling, sl, sa); pic('Poncho', [640, 640], T([640, 640]), p.tr + clamp(p.ua * .16, -14, 14));
  const nest = plus(sl, rot(sub(NEST, J.sling), sa)), sit = plus(nest, [p.bx, p.by]); put('Owl', sit[0], sit[1], p.out ? 0 : ART.fxOwl[2], ART.fxOwl[3], sa * .5 + p.ba);
  const neck = plus(T(J.neck), [p.hx, p.hy]), N_ = q => plus(neck, rot(sub(q, J.neck), p.hd)); pic('Head', J.neck, neck, p.hd); ['FaceShut', 'FaceHappy', 'FaceHurt'].forEach((f, i) => pic(f, J.neck, neck, p.hd, null, p.face === i + 1 ? 1 : 0));
  pic('FeatherR', J.badge, N_(J.badge), p.hd + cl[0]); pic('FeatherW', J.badge, N_(J.badge), p.hd + cl[1]); pic('Badge', J.badge, N_(J.badge), p.hd); pic('Scarf', J.neck, plus(T(J.neck), [p.hx * .6, p.hy * .6]), p.tr * .5 + p.hd * .5);
  pic('Braid', J.braid, N_(J.braid), p.hd * .7 + cl[2]); { const k = plus(N_(J.braid), rot(sub(J.knot, J.braid), p.hd * .7 + cl[2])); pic('BraidEnd', J.knot, k, p.hd * .5 + cl[3]); }
  // boots never sink: the lowest corner of the sole rests on the ground
  const foot = (n, j, corners, x, y, r) => { const at = [j[0] + x, j[1] + y + Math.max(...corners.map(c => c[1])) - Math.max(...corners.map(c => rot(c, r)[1]))]; pic(n, j, at, r); return at; };
  const near = foot('BootN', J.near, [[-68, 141], [66, 137]], p.nx, p.ny, p.nr), away = foot('BootF', J.away, [[-82, 118], [108, 124]], p.fx, p.fy, p.fr);
  const leg = (sh, pa, hip, foot, j, r) => { const h = H(hip), a = ang(sub(foot, h)) - ang(sub(j, hip)); limb(sh, plus(h, rot([-20, 110], a)), plus(foot, rot([0, -40], r)), 96, 40); pic(pa, hip, h, a); };
  leg('ShinN', 'PantN', J.legN, near, J.near, p.nr); leg('ShinF', 'PantF', J.legF, away, J.away, p.fr);
  // near arm, painted in two parts
  const sh = T(J.shoulder), el = plus(sh, rot(sub(J.elbow, J.shoulder), p.ua)); pic('Upper', J.shoulder, sh, p.ua); pic('Fore', J.elbow, el, p.fa); const fist = plus(el, rot([4, 76], p.fa));
  // the whistle hand, its sleeve behind the sling and the cord
  const far = T(J.far), cuff = plus(T(J.cuff), [p.kx, p.ky]), hw = p.tr * .4 + p.wa; limb('SleeveF', far, cuff, 78, 60); pic('Hand', J.cuff, cuff, hw); const ring = plus(cuff, rot(sub(RING, J.cuff), hw));
  for (const [n, b] of [['CordA', plus(sl, rot(sub([934, 800], J.sling), sa))], ['CordB', T([934, 668])]]) { const v = sub(b, ring); put(n, (ring[0] + b[0]) / 2, (ring[1] + b[1]) / 2, Math.hypot(v[0], v[1]) + 10, 15, ang(v)); }
  // Grumble on the wing
  const bird = plus(NEST, [p.px, p.py]), fly = p.out === 1, w = p.flap || 0; put('OwlOut', bird[0], bird[1], fly || p.out === 3 ? ART.fxOwl[2] : 0, ART.fxOwl[3], p.pa);
  for (const [n, s] of [['WingL', -1], ['WingR', 1]]) { const a = p.pa + s * w, o = plus(plus(bird, rot([s * 66, -8], p.pa)), rot([s * 63 * 1.22, 4], a)); put(n, o[0], o[1], fly ? 207 : 0, 183, a); }
  const jl = [hips, waist, neck, N_([780, 130]), sh, el, fist, far, cuff, plus(cuff, rot([-88, -246], hw)), nest, p.out === 0 ? sit : bird, near, away]; let k = ORDER.length * 5; for (const q of jl) { const r = root(q); out[k++] = r[0]; out[k++] = r[1]; }
  return { neck: root(N_([700, 330])), waist: root(waist) };
}
function tracks(keys) { const out = {}; for (const k of KEYS) { const l = []; for (const f of keys) if (k in f) l.push([f.t, f[k], (f.$ && f.$[k]) || f.e || 'io']); if (l.length) { if (l[0][0] > 0) l.unshift([0, REST[k], 'io']); out[k] = l; } } return out; }
const last = (list, t, d) => { let v = d; if (list) for (const [s, n] of list) if (t >= s - 1e-6) v = n; return v; };
function pose(c, t) {
  const p = Object.assign({}, REST, c.base); if (c.fn) Object.assign(p, c.fn(t / c.dur, t));
  if (c.tracks) for (const k in c.tracks) { const l = c.tracks[k]; let i = 0; while (i < l.length - 1 && l[i + 1][0] <= t) i++; const a = l[i], b = l[i + 1]; p[k] = !b || t <= a[0] ? a[1] : lerp(a[1], b[1], ease[b[2]]((t - a[0]) / (b[0] - a[0]))); }
  if (c.add) c.add(p, t, t / c.dur); p.face = last(c.face, t, 0); p.out = last(c.out, t, 0); if (p.out === 1) p.flap = -6 + 38 * S(TAU * t * (c.loop ? Math.round(c.dur * 5) / c.dur : 6)); return p;
}
function bake(c) {
  if (c.keys && !c.tracks) c.tracks = tracks(c.keys);
  const H = 240, dt = 1 / H, n = Math.round(c.dur * H), cyc = c.loop ? 5 : 1, m = CLOTH.length, th = new Float64Array(m), ve = new Float64Array(m), L = {}, out = new Float64Array(N), frames = [], pre = c.loop ? 0 : 200, waves = Math.max(1, Math.round(c.dur / 1.2));
  for (let i = -pre; i <= n * cyc; i++) {
    const t = i < 0 ? 0 : c.loop ? (i % n) / H : i / H, p = pose(c, Math.min(t, c.dur)), a = place(p, th, out), wt = (c.loop ? t / c.dur * waves : t / 1.2) * TAU, F = {};
    for (const k of ['neck', 'waist']) { const q = L[k] || (L[k] = { q: a[k], v: [0, 0], a: [0, 0] }), v = [(a[k][0] - q.q[0]) / dt, (a[k][1] - q.q[1]) / dt], ac = [(v[0] - q.v[0]) / dt, (v[1] - q.v[1]) / dt]; q.a = [lerp(q.a[0], ac[0], .1), lerp(q.a[1], ac[1], .1)]; q.q = a[k]; q.v = v; F[k] = [-clamp(q.a[0], -14000, 14000) - v[0] * 6 - p.wind * 9, -clamp(q.a[1], -14000, 14000) - v[1] * 6]; }
    for (let j = 0; j < m; j++) { const q = CLOTH[j], f = F[q[7]], d = rot([q[4], q[5]], th[j]), aim = (j < 2 ? 2 : j === 5 ? .6 : 1.8) * S(wt - j * .7); ve[j] += (q[1] * (aim - th[j]) - q[2] * ve[j] + (d[0] * f[1] - d[1] * f[0]) * q[3]) * dt; th[j] += ve[j] * dt; if (Math.abs(th[j] - aim) > q[6]) { th[j] = clamp(th[j], aim - q[6], aim + q[6]); ve[j] *= .4; } }
    if (i >= n * (cyc - 1) && i % 4 === 0) { place(p, th, out); const f = new Float32Array(N + 1); f.set(out); f[N] = p.al; frames.push(f); }
  }
  for (let k = 1; k < frames.length; k++) for (let i = 4; i < ORDER.length * 5; i += 5) { const d = frames[k][i] - frames[k - 1][i]; if (d > 180 || d < -180) frames[k][i] -= 360 * Math.round(d / 360); }
  if (c.loop) { const a = frames[0], b = frames[frames.length - 1]; for (let k = 0; k < frames.length; k++) { const u = k / (frames.length - 1); if (u > .8) { const w = (u - .8) / .2; for (let i = 0; i <= N; i++) { if (steps(i) && (a[i] === 0 || b[i] === 0)) continue; frames[k][i] += (a[i] - b[i]) * ease.io(w); } } } }
  c.frames = frames; return c;
}
const steps = i => i < ORDER.length * 5 && i % 5 === 2; // a picture that appears or vanishes does it at once, it never grows
root.GR = { D, ease, clamp, lerp, REST, ORDER, AT, JOINTS, N, GX, GY, clips: {}, bake, pose,
  HERO: { name: 'Falconer', out: 'FalconerMotion', k: .27, fit: { scale: 1440 / 1608, ground: 1301 }, faces: true },
  SKELETON: [['near', 'hips', 'waist', 'neck', 'crown'], ['hips', 'away'], ['waist', 'shoulder', 'elbow', 'fist'], ['waist', 'far', 'cuff', 'whistle'], ['waist', 'nest'], ['bird']],
  use(art) { for (const k in art) ART[k] = art[k]; }, rects(reg) { const o = {}; for (const n of ORDER) o[n] = [...reg[PIC[n] || n], 0, 1]; return o; },
  feet(f) { const i = ORDER.length * 5 + JOINTS.indexOf('near') * 2; return { x: (f[i] + f[i + 2]) / 2 - 718, up: Math.max(0, 1195 - Math.max(f[i + 1], f[i + 3])) }; },
  sample(c, t, o) { if (!c.frames) bake(c); const f = clamp(t * 60, 0, c.frames.length - 1), i = Math.min(Math.floor(f), Math.max(0, c.frames.length - 2)), u = f - i, a = c.frames[i], b = c.frames[i + 1] || a; o = o || new Float64Array(N + 1); for (let k = 0; k <= N; k++) o[k] = steps(k) && (a[k] === 0) !== (b[k] === 0) ? a[k] : a[k] + (b[k] - a[k]) * u; return o; },
  blend(a, b, u) { for (let k = 0; k <= N; k++) { if (steps(k) && (a[k] === 0) !== (b[k] === 0)) continue; let d = b[k] - a[k]; if (k < ORDER.length * 5 && k % 5 === 4) d -= 360 * Math.round(d / 360); b[k] = a[k] + d * u; } return b; } };
})(typeof window !== 'undefined' ? window : globalThis);

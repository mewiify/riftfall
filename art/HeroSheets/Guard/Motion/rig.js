/* Guard's rig. A clip is a short list of key poses; pennant, cape and shoulder cloth swing on top.
   Units are pixels of the 1440 artboard, angles are degrees clockwise. Everything ends up as one flat list of placed pictures. */
(function (root) {
'use strict';
const D = Math.PI / 180, S = Math.sin, C = Math.cos, TAU = Math.PI * 2, clamp = (x, a, b) => x < a ? a : x > b ? b : x, lerp = (a, b, u) => a + (b - a) * u;
const ease = { lin: u => u, io: u => u * u * (3 - 2 * u), in2: u => u * u, in3: u => u * u * u, out2: u => 1 - (1 - u) ** 2, out3: u => 1 - (1 - u) ** 3, out5: u => 1 - (1 - u) ** 5,
  back: u => 1 + 2.4 * (u - 1) ** 3 + 1.4 * (u - 1) ** 2 };
// g*: whole body. r*: hips, hr skirt, tr chest, hd helmet. ua fa: free arm. s*: shield offset, tilt, width when it turns; sl 1 = standing on the ground, 0 = carried.
// n* near foot, f* far foot. wind blows cloth back.
const REST = { gx: 0, gy: 0, gr: 0, al: 1, rx: 0, ry: 0, hr: 0, tr: 0, hd: 0, hx: 0, hy: 0, ua: 0, fa: 0, sx: 0, sy: 0, sr: 0, sw: 1, sl: 1, nx: 0, ny: 0, nr: 0, fx: 0, fy: 0, fr: 0, wind: 0 };
const KEYS = Object.keys(REST), GX = 720, GY = 1306;
const J = { hips: [730, 960], waist: [735, 880], neck: [736, 548], shoulder: [612, 640], elbow: [620, 806], far: [868, 640], cape: [650, 668], fold: [560, 860], knob: [742, 204], shield: [940.5, 874.5], near: [628, 1212], away: [850, 1204] };
// picture, rest centre x y, size
const ART = { Cape: [606, 962, 440, 545], CapeFold: [615.5, 1046, 435, 376], RightBoot: [861.5, 1150, 251, 294], LeftBoot: [631, 1160.5, 290, 297], Skirt: [757.5, 773.5, 439, 593], Torso: [757.5, 773.5, 439, 593], Helm: [740.5, 374.5, 321, 391],
  Mantle: [537, 818.5, 254, 299], Pauldron: [606, 604.5, 292, 269], Cuff: [618, 768, 148, 188], Gauntlet: [614, 905, 180, 190], Grip: [974.5, 749, 165, 240], Shield: [940.5, 874.5, 351, 805], Neck: [694, 556, 296, 158] };
const SLICES = 16, PW = 425, PH = 205;
const ORDER = ['Cape', 'FarThigh', 'RightBoot', 'NearThigh', 'LeftBoot', 'CapeFold', 'Skirt', 'Torso', 'FarArm', 'Grip', 'Neck', 'Helm']; for (let i = SLICES - 1; i >= 0; i--) ORDER.push('Pen' + i); ORDER.push('Knob', 'NearArm', 'Cuff', 'Gauntlet', 'Mantle', 'Pauldron', 'Shield');
const AT = {}; ORDER.forEach((n, i) => AT[n] = i * 5);
const JOINTS = ['hips', 'waist', 'neck', 'knob', 'shoulder', 'elbow', 'fist', 'far', 'grip', 'near', 'away', 'p1', 'p2', 'p3', 'p4', 'p5'], N = ORDER.length * 5 + JOINTS.length * 2;
const rot = (v, a) => { const c = C(a * D), s = S(a * D); return [c * v[0] - s * v[1], s * v[0] + c * v[1]]; }, add2 = (a, b) => [a[0] + b[0], a[1] + b[1]], sub = (a, b) => [a[0] - b[0], a[1] - b[1]];
// swinging cloth: name, stiffness, damping, how much movement throws it, which way it hangs, limit
const CLOTH = [['pen0', 95, 9, .03, -1, 0, 30], ['pen1', 80, 8, .042, -1, 0, 44], ['pen2', 66, 7, .055, -1, 0, 58], ['pen3', 56, 6.2, .066, -1, 0, 70], ['pen4', 48, 5.6, .078, -1, 0, 80], ['cape', 60, 8, .02, 0, 1, 34], ['fold', 78, 8, .024, 0, 1, 30], ['mantle', 90, 10, .011, 0, 1, 26]];
function place(p, cl, out) {
  const root = q => { const v = rot([q[0] - GX, q[1] - GY], p.gr); return [v[0] + GX + p.gx, v[1] + GY + p.gy]; }, put = (n, x, y, w, h, a) => { const i = AT[n], q = root([x, y]); out[i] = q[0]; out[i + 1] = q[1]; out[i + 2] = w; out[i + 3] = h; out[i + 4] = a + p.gr; };
  const pic = (n, joint, at, a, wk) => { const r = ART[n], o = rot([r[0] - joint[0], r[1] - joint[1]], a); put(n, at[0] + o[0], at[1] + o[1], r[2] * (wk || 1), r[3], a); };
  const limb = (n, a, b, w, pad) => { const d = sub(b, a), l = Math.hypot(d[0], d[1]); put(n, (a[0] + b[0]) / 2, (a[1] + b[1]) / 2, w, l + pad, Math.atan2(d[1], d[0]) / D - 90); };
  const hips = add2(J.hips, [p.rx, p.ry]), waist = add2(hips, rot(sub(J.waist, J.hips), p.hr)), T = j => add2(waist, rot(sub(j, J.waist), p.tr));
  pic('Skirt', J.hips, hips, p.hr); pic('Torso', J.waist, waist, p.tr);
  const neck = add2(T(J.neck), [p.hx, p.hy]); pic('Neck', J.waist, add2(waist, [p.hx * .5, p.hy * .6]), p.tr); pic('Helm', J.neck, neck, p.hd);
  const knob = add2(neck, rot(sub(J.knob, J.neck), p.hd)); pic('Cape', J.cape, T(J.cape), cl[5]); const fold = add2(T(J.cape), rot(sub(J.fold, J.cape), cl[5])); pic('CapeFold', J.fold, fold, cl[6]);
  // feet never sink: the lowest corner of the sole rests on the ground
  const foot = (n, j, x, y, r) => { const a = rot([-74, GY - j[1]], r)[1], b = rot([j === J.away ? 122 : 74, GY - j[1]], r)[1], at = [j[0] + x, j[1] + y - (Math.max(a, b) - (GY - j[1]))]; pic(n, j, at, r); return at; };
  const near = foot('LeftBoot', J.near, p.nx, p.ny, p.nr), away = foot('RightBoot', J.away, p.fx, p.fy, p.fr);
  limb('NearThigh', add2(hips, rot([-72, 10], p.hr)), add2(near, rot([6, -128], p.nr)), 118, 100); limb('FarThigh', add2(hips, rot([84, 10], p.hr)), add2(away, rot([-6, -122], p.fr)), 112, 100);
  const sh = T(J.shoulder), el = add2(sh, rot(sub(J.elbow, J.shoulder), p.ua)), fist = add2(el, rot([-4, 134], p.fa));
  limb('NearArm', add2(sh, rot([0, -26], p.ua)), el, 112, 104); pic('Gauntlet', J.elbow, el, p.fa); pic('Cuff', J.elbow, el, p.ua); pic('Mantle', J.shoulder, sh, cl[7]); pic('Pauldron', J.shoulder, sh, p.tr + clamp((p.ua - p.tr) * .3, -34, 20));
  // the shield: carried with the chest, or standing on its point
  const far = T(J.far), carried = add2(T(J.shield), [p.sx, p.sy]), stood = [J.shield[0] + p.sx, J.shield[1] + p.sy + 28]; let c = [lerp(carried[0], stood[0], p.sl), lerp(carried[1], stood[1], p.sl)];
  const low = Math.max(rot([0, 403], p.sr)[1], rot([-172 * p.sw, 318], p.sr)[1], rot([172 * p.sw, 330], p.sr)[1]), floor = GY + 2 - (p.gr ? 1e4 * 0 : 0); if (c[1] + low > floor - Math.min(0, p.gy) * 0) c[1] = floor - low;
  pic('Shield', J.shield, c, p.sr, p.sw); const grip = add2(c, rot([20 * p.sw, -110], p.sr)); { const r = ART.Grip; put('Grip', grip[0], grip[1], r[2], r[3], p.sr); } limb('FarArm', far, add2(grip, rot([-58, 0], p.sr)), 92, 84);
  // the pennant is one painting cut into strips along a chain
  let at = add2(knob, rot([4, 2], cl[0])); const seg = PW / 5, st = PW / SLICES, ang = d => { const q = clamp(d / seg - .5, 0, 4), i = Math.min(3, Math.floor(q)); return lerp(cl[i], cl[i + 1], q - i); }, js = [];
  for (let i = 0; i < SLICES; i++) { const a = ang((i + .5) * st), m = add2(at, rot([-st / 2, 0], a)), up = lerp(44, 0, clamp(i / 5, 0, 1)) * 0; put('Pen' + i, m[0] + rot([0, 44], a)[0], m[1] + rot([0, 44], a)[1] + up, st + 18, PH, a); at = add2(at, rot([-st, 0], a)); if (Math.floor((i + 1) * 5 / SLICES) > Math.floor(i * 5 / SLICES)) js.push(at); }
  { const o = rot([10, 1], p.hd); put('Knob', knob[0] + o[0], knob[1] + o[1], 74, 86, p.hd); }
  const jl = [hips, waist, neck, knob, sh, el, fist, far, grip, near, away, ...js]; let k = ORDER.length * 5; for (const q of jl) { const r = root(q); out[k++] = r[0]; out[k++] = r[1]; }
  return { knob: root(knob), cape: root(T(J.cape)), shoulder: root(sh) };
}
function tracks(keys) { const out = {}; for (const k of KEYS) { const l = []; for (const f of keys) if (k in f) l.push([f.t, f[k], (f.$ && f.$[k]) || f.e || 'io']); if (l.length) { if (l[0][0] > 0) l.unshift([0, REST[k], 'io']); out[k] = l; } } return out; }
function pose(c, t) {
  const p = Object.assign({}, REST, c.base); if (c.fn) Object.assign(p, c.fn(t / c.dur, t));
  if (c.tracks) for (const k in c.tracks) { const l = c.tracks[k]; let i = 0; while (i < l.length - 1 && l[i + 1][0] <= t) i++; const a = l[i], b = l[i + 1]; p[k] = !b || t <= a[0] ? a[1] : lerp(a[1], b[1], ease[b[2]]((t - a[0]) / (b[0] - a[0]))); }
  if (c.add) c.add(p, t, t / c.dur); return p;
}
function bake(c) {
  if (c.keys && !c.tracks) c.tracks = tracks(c.keys);
  const H = 240, dt = 1 / H, n = Math.round(c.dur * H), cyc = c.loop ? 5 : 1, m = CLOTH.length, th = new Float64Array(m), ve = new Float64Array(m), last = {}, out = new Float64Array(N), frames = []; const pre = c.loop ? 0 : 200, waves = Math.max(1, Math.round(c.dur / 1.15));
  for (let i = -pre; i <= n * cyc; i++) {
    const t = i < 0 ? 0 : c.loop ? (i % n) / H : i / H, p = pose(c, Math.min(t, c.dur)), a = place(p, th, out), wt = (c.loop ? t / c.dur * waves : t / 1.15) * TAU;
    const F = {}; for (const k of ['knob', 'cape', 'shoulder']) { const L = last[k] || (last[k] = { q: a[k], v: [0, 0], a: [0, 0] }), v = [(a[k][0] - L.q[0]) / dt, (a[k][1] - L.q[1]) / dt], ac = [(v[0] - L.v[0]) / dt, (v[1] - L.v[1]) / dt]; L.a = [lerp(L.a[0], ac[0], .1), lerp(L.a[1], ac[1], .1)]; L.q = a[k]; L.v = v; F[k] = [-clamp(L.a[0], -14000, 14000) - v[0] * 7 - p.wind * 9, -clamp(L.a[1], -14000, 14000) - v[1] * 7]; }
    for (let j = 0; j < m; j++) { const q = CLOTH[j], f = F[j < 5 ? 'knob' : j === 7 ? 'shoulder' : 'cape'], d = rot([q[4], q[5]], th[j]); let aim;
      if (j < 5) aim = p.hd * .35 + (j - 1) * -1.2 + (3 + j * 4.2) * S(wt - j * .95) * (1 + Math.min(1, p.wind / 400) * .6); else if (j === 5) aim = p.tr * .35 + 1.6 * S(wt - .6); else if (j === 6) aim = th[5] * .8 + 1.8 * S(wt - 1.3); else aim = p.tr + clamp((p.ua - p.tr) * .42, -52, 30) + 1.2 * S(wt - .9);
      ve[j] += (q[1] * (aim - th[j]) - q[2] * ve[j] + (d[0] * f[1] - d[1] * f[0]) * q[3]) * dt; th[j] += ve[j] * dt; const lo = aim - q[6], hi = aim + q[6]; if (th[j] < lo || th[j] > hi) { th[j] = clamp(th[j], lo, hi); ve[j] *= .4; } }
    if (i >= n * (cyc - 1) && i % 4 === 0) { place(p, th, out); const f = new Float32Array(N + 1); f.set(out); f[N] = p.al; frames.push(f); }
  }
  for (let k = 1; k < frames.length; k++) for (let i = 4; i < ORDER.length * 5; i += 5) { const d = frames[k][i] - frames[k - 1][i]; if (d > 180 || d < -180) frames[k][i] -= 360 * Math.round(d / 360); }
  if (c.loop) { const a = frames[0], b = frames[frames.length - 1]; for (let k = 0; k < frames.length; k++) { const u = k / (frames.length - 1); if (u > .8) { const w = (u - .8) / .2; for (let i = 0; i <= N; i++) frames[k][i] += (a[i] - b[i]) * ease.io(w); } } }
  c.frames = frames; return c;
}
const rects = reg => { const o = {}; for (const n of ORDER) { if (n.startsWith('Pen')) { const i = +n.slice(3), q = reg.Pennant, w = q[2] / SLICES, pad = 18 / PW * q[2], x1 = q[0] + q[2] - i * w + pad / 2, x0 = x1 - w - pad, a = Math.max(q[0], Math.floor(x0)), b = Math.min(q[0] + q[2], Math.ceil(x1)); o[n] = [a, q[1], b - a, q[3], ((a + b) / 2 - (x0 + x1) / 2) / (x1 - x0), (b - a) / (x1 - x0)]; } else if (n === 'Knob') { const h = reg.Helm; o[n] = [h[0] + 79, h[1] + 1, 41, 48, 0, 1]; } else o[n] = [...reg[{ NearThigh: 'Limb', FarThigh: 'Limb', NearArm: 'Limb', FarArm: 'Limb' }[n] || n], 0, 1]; } return o; };
root.GR = { rects, HERO: { name: 'Guard', out: 'GuardArt', k: .3, soaks: true },
  SKELETON: [['near', 'hips', 'waist', 'neck', 'knob', 'p1', 'p2', 'p3', 'p4', 'p5'], ['hips', 'away'], ['waist', 'shoulder', 'elbow', 'fist'], ['waist', 'far', 'grip']],
  feet(f) { const i = ORDER.length * 5 + JOINTS.indexOf('near') * 2; return { x: (f[i] + f[i + 2]) / 2 - 717, up: Math.max(0, 1212 - Math.max(f[i + 1], f[i + 3])) }; },
   D, ease, clamp, lerp, REST, ORDER, AT, JOINTS, N, SLICES, GX, GY, clips: {}, bake, pose, PW,
  sample(c, t, o) { if (!c.frames) bake(c); const f = clamp(t * 60, 0, c.frames.length - 1), i = Math.min(Math.floor(f), Math.max(0, c.frames.length - 2)), u = f - i, a = c.frames[i], b = c.frames[i + 1] || a; o = o || new Float64Array(N + 1); for (let k = 0; k <= N; k++) o[k] = a[k] + (b[k] - a[k]) * u; return o; },
  blend(a, b, u) { for (let k = 0; k <= N; k++) { let d = b[k] - a[k]; if (k < ORDER.length * 5 && k % 5 === 4) d -= 360 * Math.round(d / 360); b[k] = a[k] + d * u; } return b; } };
})(typeof window !== 'undefined' ? window : globalThis);

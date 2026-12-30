(function (root) {
'use strict';
// Draws a hero's rig and effects on a 1280 x 720 stage. Shared by every hero in art/HeroSheets/<Hero>/Motion.
const R = root.GR, { ease, clamp, lerp, D, ORDER, AT, JOINTS } = R, S = Math.sin, C = Math.cos;
const HOME = [330, 590], FOE = [940, 590], ALLY = [215, 590], K = R.HERO.k;
R.Stage = function (art) { // art: { sheet, regions, bg, foe, ally }
  const reg = art.regions, rects = R.rects(reg), tint = new Map(), mk = (w, h) => { const c = document.createElement('canvas'); c.width = w; c.height = h; return c; };
  const tinted = (n, col) => { const k = n + col; let c = tint.get(k); if (c) return c; const a = reg[n]; c = mk(a[2], a[3]); const g = c.getContext('2d'); g.drawImage(art.sheet, ...a, 0, 0, a[2], a[3]); g.globalCompositeOperation = 'multiply'; g.fillStyle = col; g.fillRect(0, 0, a[2], a[3]); g.globalCompositeOperation = 'destination-in'; g.drawImage(art.sheet, ...a, 0, 0, a[2], a[3]); tint.set(k, c); return c; };
  const put = (g, q) => { const a = reg[q[0]]; g.save(); g.globalAlpha *= q[6]; g.translate(q[1], q[2]); g.rotate(q[5] * D); let w = q[3]; if (w < 0) { g.scale(-1, 1); w = -w; } if (q[7] && q[7] !== '#ffffff') g.drawImage(tinted(q[0], q[7]), -w / 2, -q[4] / 2, w, q[4]); else g.drawImage(art.sheet, a[0], a[1], a[2], a[3], -w / 2, -q[4] / 2, w, q[4]); g.restore(); };
  const state = new Float64Array(R.N + 1);
  function compose(id, t, o) {
    o = o || {}; const c = R.clips[id], s = o.from || R.sample(c, Math.min(t, c.dur), state), k = K * (c.scale || 1), home = c.solo ? [640, 650] : c.homeAt || HOME, foes = c.foeAt || (c.foes ? [FOE] : []), mv = c.move ? c.move(t) * (foes[0][0] - c.stop - home[0]) : 0, hx = home[0] + mv, hy = home[1], L = { back: [], front: [] };
    let cur = L.back, A = [0, 0], an = 'hero'; const base = { hero: [hx, hy], home, foe: foes[0] || FOE, ally: ALLY }, scr = (x, y) => [hx + (x - R.GX) * k - A[0], hy + (y - R.GY) * k - A[1]];
    const E = { game: !!o.game, k: (c.scale || 1), layer: n => { cur = L[n]; }, anchor: n => { A = base[n]; an = n; }, foeAt: () => [foes[0][0] - A[0], foes[0][1] - A[1]],
      put: (n, x, y, w, h, r, a, col) => { if (a == null) a = 1; if (a <= .01 || Math.abs(w) < .5 || Math.abs(h) < .5) return; cur.push([n, x + A[0], y + A[1], w, h, r || 0, Math.min(1, a), col || null, an]); },
      joint: n => { const i = ORDER.length * 5 + JOINTS.indexOf(n) * 2; return scr(s[i], s[i + 1]); }, path: (n, u, w, h, r, a, col) => { const p = c.launch, f = c.ally ? base.foe : foes[0]; if (!f || a <= .01) return; const x0 = hx + p[0], y0 = hy + p[1], dx = f[0] - x0, dy = f[1] - 130 * (R.HERO.k / .3) - y0; cur.push([n, x0 + dx * u, y0 + dy * u, w, h, (r || 0) + Math.atan2(dy, dx) / D, a == null ? 1 : a, col || null, 'path', u, r || 0]); },
      shield: (x, y) => { const i = AT.Shield, a = s[i + 4] * D, w = s[i + 2] / 351; return scr(s[i] + C(a) * x * w - S(a) * y, s[i + 1] + S(a) * x * w + C(a) * y); } };
    if (c.fx && !o.noFx) c.fx(t, E);
    return { c, s, k, hx, hy, foes, back: L.back, front: L.front, ally: c.ally ? ALLY : null, cam: c.cam && !o.noCam ? c.cam(t) : {}, flash: c.flash ? c.flash(t) : 0 };
  }
  function body(g, s, x, y, k) { const T = g.getTransform(); for (const n of ORDER) { const i = AT[n], r = rects[n], w = s[i + 2], h = s[i + 3]; g.setTransform(T); g.translate(x + (s[i] - R.GX) * k, y + (s[i + 1] - R.GY) * k); g.rotate(s[i + 4] * D); g.scale(k, k); g.drawImage(art.sheet, r[0], r[1], r[2], r[3], -w / 2 + (r[4] + .5 - r[5] / 2) * w, -h / 2, w * r[5], h); } g.setTransform(T); }
  let tmp = null; const layer = (g, draw, al, col, ca) => { const W = g.canvas.width, H = g.canvas.height; tmp = tmp || mk(W, H); if (tmp.width !== W || tmp.height !== H) { tmp.width = W; tmp.height = H; } const b = tmp.getContext('2d'), T = g.getTransform(); b.setTransform(1, 0, 0, 1, 0, 0); b.globalCompositeOperation = 'source-over'; b.globalAlpha = 1; b.clearRect(0, 0, W, H); b.setTransform(T); draw(b); if (ca > .02) { b.setTransform(1, 0, 0, 1, 0, 0); b.globalCompositeOperation = 'source-atop'; b.globalAlpha = ca; b.fillStyle = col; b.fillRect(0, 0, W, H); } g.save(); g.setTransform(1, 0, 0, 1, 0, 0); g.globalAlpha *= al; g.drawImage(tmp, 0, 0); g.restore(); };
  function frame(g, id, t, o) { // g is scaled so the stage is 1280 x 720
    o = o || {}; const f = compose(id, t, o), sh = (f.cam.shake || 0) * (o.calm ? 0 : 1); g.save(); g.translate(sh * S(t * 97), sh * C(t * 83) * .8); if (art.bg && !o.bare) g.drawImage(art.bg, -20, -12, 1320, 744);
    const shadow = (x, y, w, a) => { g.save(); g.globalAlpha = .34 * a; g.fillStyle = '#1c2412'; g.beginPath(); g.ellipse(x, y, w, w * .17, 0, 0, 7); g.fill(); g.restore(); };
    const st = R.feet(f.s), mid = st.x, up = Math.min(1, st.up / 900);
    f.foes.forEach(p => shadow(p[0], p[1], 88, 1)); if (f.ally) shadow(f.ally[0], f.ally[1], 88, 1); shadow(f.hx + mid * f.k, f.hy, 100 * (f.c.scale || 1) * (1 - .45 * up), f.s[R.N] * (1 - .7 * up));
    f.back.forEach(p => put(g, p)); const bob = 2 * S(t * 2.6);
    const figure = (im, p, h, e, foot) => { const w = h * im.width / im.height, dr = b => { b.save(); b.translate(p[0] + (e.x || 0), p[1] + (e.y || 0)); b.rotate((e.r || 0) * D); b.drawImage(im, -w * .5, -h * foot + bob * .3, w, h - bob * .3); b.restore(); }; if (e.flash > .03) layer(g, dr, 1, '#fff', e.flash); else dr(g); };
    if (f.ally && art.ally) figure(art.ally, f.ally, art.allyH || 330, {}, art.allyFoot || .965); if (art.foe) f.foes.forEach((p, i) => figure(art.foe, p, 330, (f.c.foe && f.c.foe(t, i)) || {}, .965));
    const al = f.s[R.N]; if (al > .01) { const dr = b => body(b, f.s, f.hx, f.hy, f.k); if (al < .995 || f.flash > .03) layer(g, dr, al, '#fff', f.flash); else dr(g); }
    f.front.forEach(p => put(g, p)); g.restore(); return f;
  }
  return { frame, compose, body };
};
})(typeof window !== 'undefined' ? window : globalThis);

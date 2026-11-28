/* AFFINITY · Atlante neurale (2D e 3D)
 * Mappa a punti di 18.000 parole: la rete le porta in uno spazio a 64 dimensioni, t-SNE le proietta in 2D e in 3D,
 * k-means le raggruppa per significato (64 zone, 14 aree). Zoom/rotazione a tocco, ricerca, vicini, definizione,
 * anelli sulle parole su cui i giocatori hanno insegnato qualcosa alla rete.
 * mount(el, {data, net, entries}) -> {destroy, focus(word), resize, setMode('2d'|'3d')}
 */
(function (root, factory) { if (typeof module === 'object' && module.exports) module.exports = factory(); else root.AffinityAtlas = factory(); })(typeof self !== 'undefined' ? self : this, function () {
  'use strict';
  const clamp = (x, a, b) => Math.max(a, Math.min(b, x));

  function prepare(d) {
    const N = d.n, X = new Float32Array(N), Y = new Float32Array(N), size = new Float32Array(N), X3 = new Float32Array(N), Y3 = new Float32Array(N), Z3 = new Float32Array(N), E = new Uint8Array(N);
    const has3 = !!d.p3;
    for (let i = 0; i < N; i++) {
      X[i] = d.x[i] / 65535; Y[i] = d.y[i] / 65535; size[i] = clamp(1 - (Math.log10(d.r[i] + 1) - 2.3) / 3.6, 0, 1);
      if (has3) { X3[i] = d.p3[0][i] / 65535 - 0.5; Y3[i] = d.p3[1][i] / 65535 - 0.5; Z3[i] = d.p3[2][i] / 65535 - 0.5; }
      if (d.e) E[i] = d.e[i];
    }
    const index = new Map(); d.w.forEach((w, i) => index.set(w, i));
    const byCluster = Array.from({ length: d.clusters.length }, () => []); for (let i = 0; i < N; i++) byCluster[d.c[i]].push(i);
    const c3 = d.clusters.map(() => [0, 0, 0, 0]), m3 = d.macros.map(() => [0, 0, 0, 0]);
    if (has3) for (let i = 0; i < N; i++) { const c = c3[d.c[i]], m = m3[d.clusters[d.c[i]].macro]; for (const a of [c, m]) { a[0] += X3[i]; a[1] += Y3[i]; a[2] += Z3[i]; a[3]++; } }
    for (const a of c3.concat(m3)) if (a[3]) { a[0] /= a[3]; a[1] /= a[3]; a[2] /= a[3]; }
    const order = Array.from({ length: N }, (_, i) => i).sort((a, b) => d.r[a] - d.r[b]);
    return { d, N, X, Y, X3, Y3, Z3, E, size, index, byCluster, c3, m3, has3, order };
  }

  function mount(host, o) {
    const A = prepare(o.data), d = A.d, net = o.net || null, N = A.N;
    host.replaceChildren(); host.style.position = 'relative'; host.style.overflow = 'hidden'; host.style.touchAction = 'none';
    const cv = document.createElement('canvas'); cv.style.cssText = 'position:absolute;inset:0;width:100%;height:100%;display:block;touch-action:none';
    host.appendChild(cv); const ctx = cv.getContext('2d');
    const ui = document.createElement('div'); ui.style.cssText = 'position:absolute;left:0;right:0;top:0;padding:8px 10px;display:flex;flex-direction:column;gap:6px;pointer-events:none;z-index:2';
    const row1 = document.createElement('div'); row1.style.cssText = 'display:flex;gap:6px;pointer-events:auto';
    const inp = document.createElement('input'); inp.placeholder = 'Cerca una parola…'; inp.autocapitalize = 'none'; inp.autocomplete = 'off'; inp.enterKeyHint = 'search';
    inp.style.cssText = 'flex:1;min-width:0;background:#100d26e8;color:#f3efff;border:1px solid #2d2752;border-radius:12px;padding:9px 12px;font:inherit';
    const tgl = t => { const b = document.createElement('button'); b.textContent = t; b.style.cssText = 'background:#1d1940e8;color:#f3efff;border:1px solid #2d2752;border-radius:12px;padding:8px 10px;font:inherit;font-size:13px;white-space:nowrap'; return b };
    const b3 = tgl('3D'), bLearn = tgl('◎'), bHome = tgl('⌂'), bHor = tgl('⟲'); bHor.title = 'Raddrizza l\'orizzonte'; bHor.style.display = 'none';
    row1.append(inp, b3, bHor, bLearn, bHome);
    const chips = document.createElement('div'); chips.style.cssText = 'display:flex;gap:6px;overflow-x:auto;pointer-events:auto;padding-bottom:2px;scrollbar-width:none';
    ui.append(row1, chips); host.appendChild(ui);
    const sheet = document.createElement('div'); sheet.style.cssText = 'position:absolute;left:8px;right:8px;bottom:8px;max-height:34%;overflow:auto;background:#16132eF2;border:1px solid #2d2752;border-radius:16px;padding:10px 12px;display:none;z-index:3;color:#f3efff;font-size:14px;box-shadow:0 8px 30px #0008';
    host.appendChild(sheet);
    const hue = m => (m * 360 / d.macros.length + 20) % 360;
    const colors = d.clusters.map((c, i) => { const k = i % 5; return `hsl(${hue(c.macro)} ${62 + k * 4}% ${58 + (k - 2) * 4}%)`; });

    let W = 0, H = 0, dpr = 1, S = 1, mode = '2d', sel = -1, nbrs = [], showLearn = false, learnedSet = null, raf = 0, destroyed = false, spin = true, lastTouch = 0;
    const V = { x: 0.5, y: 0.5, z: 1 };
    const C = { yaw: 0.6, pitch: -0.35, z: 1, tx: 0, ty: 0, tz: 0, roll: 0 };
    const SX = new Float32Array(N), SY = new Float32Array(N), SD = new Float32Array(N);

    d.macros.forEach(m => { const b = document.createElement('button'); b.textContent = m.label; b.style.cssText = `flex:none;background:hsl(${hue(m.id)} 55% 22% / .92);color:#fff;border:1px solid hsl(${hue(m.id)} 60% 45%);border-radius:99px;padding:4px 10px;font:inherit;font-size:12px`; b.onclick = () => { spin = false; if (mode === '2d') flyTo(m.x / 65535, m.y / 65535, 2.6); else { const a = A.m3[m.id]; fly3(a[0], a[1], a[2], 2.2); } }; chips.appendChild(b) });
    if (!A.has3) b3.style.display = 'none';

    const F = 1.6;
    function project() {
      if (mode === '2d') { const k = S * V.z; for (let i = 0; i < N; i++) { SX[i] = (A.X[i] - V.x) * k + W / 2; SY[i] = (A.Y[i] - V.y) * k + H / 2; SD[i] = 1; } return; }
      const cy = Math.cos(C.yaw), sy = Math.sin(C.yaw), cp = Math.cos(C.pitch), sp = Math.sin(C.pitch), cam = 2.4 / C.z, k = S * F, cr = Math.cos(C.roll), sr = Math.sin(C.roll);
      for (let i = 0; i < N; i++) {
        const x = A.X3[i] - C.tx, y = A.Y3[i] - C.ty, z = A.Z3[i] - C.tz;
        const x1 = x * cy + z * sy, z1 = -x * sy + z * cy, y2 = y * cp - z1 * sp, z2 = y * sp + z1 * cp, dz = z2 + cam;
        if (dz < 0.15) { SX[i] = -9999; SY[i] = -9999; SD[i] = 0; continue; }
        const s = 1 / dz, ax = x1 * s * k, ay = y2 * s * k; SX[i] = ax * cr - ay * sr + W / 2; SY[i] = ax * sr + ay * cr + H / 2; SD[i] = s * cam;
      }
    }
    function proj3(x, y, z) { const cy = Math.cos(C.yaw), sy = Math.sin(C.yaw), cp = Math.cos(C.pitch), sp = Math.sin(C.pitch), cam = 2.4 / C.z; x -= C.tx; y -= C.ty; z -= C.tz; const x1 = x * cy + z * sy, z1 = -x * sy + z * cy, y2 = y * cp - z1 * sp, z2 = y * sp + z1 * cp, dz = z2 + cam; if (dz < 0.15) return null; const s = 1 / dz, ax = x1 * s * S * F, ay = y2 * s * S * F, cr = Math.cos(C.roll), sr = Math.sin(C.roll); return [ax * cr - ay * sr + W / 2, ax * sr + ay * cr + H / 2, s * cam]; }
    const labelPos = (a2x, a2y, a3) => mode === '2d' ? [(a2x / 65535 - V.x) * S * V.z + W / 2, (a2y / 65535 - V.y) * S * V.z + H / 2, 1] : proj3(a3[0], a3[1], a3[2]);
    function resize() { const r = host.getBoundingClientRect(); W = r.width; H = r.height; dpr = Math.min(3, window.devicePixelRatio || 1); cv.width = Math.round(W * dpr); cv.height = Math.round(H * dpr); S = Math.min(W, H) * 0.96; draw(); }
    function need() { if (!raf && !destroyed) raf = requestAnimationFrame(() => { raf = 0; draw(); }); }
    const wrapA = a => { while (a > Math.PI) a -= 2 * Math.PI; while (a < -Math.PI) a += 2 * Math.PI; return a; };
    // movimento libero in 3D: il bersaglio della camera si sposta sul piano dello schermo, qualunque sia l'orientamento
    function pan3(dxs, dys) {
      const cr = Math.cos(-C.roll), sr = Math.sin(-C.roll), ux = dxs * cr - dys * sr, uy = dxs * sr + dys * cr, f = (2.4 / C.z) / (S * F);
      const x1 = -ux * f, y2 = -uy * f, cy = Math.cos(C.yaw), sy = Math.sin(C.yaw), cp = Math.cos(C.pitch), sp = Math.sin(C.pitch);
      const y = y2 * cp, z1 = -y2 * sp, x = x1 * cy - z1 * sy, z = x1 * sy + z1 * cy; C.tx += x; C.ty += y; C.tz += z;
    }
    const ease = k => k < .5 ? 2 * k * k : 1 - Math.pow(-2 * k + 2, 2) / 2;
    function flyTo(x, y, z) { const a = { x: V.x, y: V.y, z: V.z }, t0 = performance.now(); const f = t => { const k = clamp((t - t0) / 520, 0, 1), e = ease(k); V.x = a.x + (x - a.x) * e; V.y = a.y + (y - a.y) * e; V.z = Math.exp(Math.log(a.z) + (Math.log(z) - Math.log(a.z)) * e); draw(); if (k < 1) requestAnimationFrame(f); }; requestAnimationFrame(f); }
    function fly3(x, y, z, zoom) { const a = { tx: C.tx, ty: C.ty, tz: C.tz, z: C.z }, t0 = performance.now(); const f = t => { const k = clamp((t - t0) / 600, 0, 1), e = ease(k); C.tx = a.tx + (x - a.tx) * e; C.ty = a.ty + (y - a.ty) * e; C.tz = a.tz + (z - a.tz) * e; C.z = Math.exp(Math.log(a.z) + (Math.log(zoom) - Math.log(a.z)) * e); draw(); if (k < 1) requestAnimationFrame(f); }; requestAnimationFrame(f); }
    const zoomNow = () => mode === '2d' ? V.z : C.z * 1.4;

    const SPRS = {}; function sprite(k) { if (SPRS[k]) return SPRS[k]; const cv2 = document.createElement('canvas'); cv2.width = cv2.height = 48; const x = cv2.getContext('2d'); const base = k === -1 ? 'hsl(40 100% 70%' : k === -2 ? 'hsl(45 100% 78%' : colors[k].slice(0, -1); const g = x.createRadialGradient(24, 24, 0, 24, 24, 24); g.addColorStop(0, base + ' / .95)'); g.addColorStop(0.22, base + ' / .4)'); g.addColorStop(1, base + ' / 0)'); x.fillStyle = g; x.fillRect(0, 0, 48, 48); return SPRS[k] = cv2; }
    if (!A.rankOf) { A.rankOf = new Int32Array(N); A.order.forEach((id, n) => { A.rankOf[id] = n; }); }
    // filamenti: le ~900 parole più usate si legano alle 2-3 più vicine (nello spazio 2D o 3D), come nella rete delle Novità
    const BAD_HUB = /^(dell|nell|sull|dall|all|quest|quell|un|c|l|d|po|sei|alle|dei|del|nel|che|non|per|con|una|uno|sul|dal|gli|nei|sia|era|ero|poi|ora|più|già)$/; const HUB = A.order.filter(i => d.w[i].length >= 4 && !BAD_HUB.test(d.w[i]) && !d.e?.[i]).slice(0, 1600), EDG = {};
    const HUBSET = new Set(HUB.slice(0, 700));
    function edgesFor(m) {
      if (EDG[m]) return EDG[m]; const X = m === '2d' ? A.X : A.X3, Y = m === '2d' ? A.Y : A.Y3, Z = m === '2d' ? null : A.Z3, out = [], seen = new Set();
      for (let a = 0; a < HUB.length; a++) {
        const i = HUB[a], best = [];
        for (let b = 0; b < HUB.length; b++) { if (a === b) continue; const j = HUB[b], dx = X[i] - X[j], dy = Y[i] - Y[j], dz = Z ? Z[i] - Z[j] : 0, d = dx * dx + dy * dy + dz * dz; if (best.length < 3 || d < best[best.length - 1][0]) { best.push([d, j]); best.sort((u, v) => u[0] - v[0]); if (best.length > 3) best.pop(); } }
        for (const [, j] of best) { const k = i < j ? i + '|' + j : j + '|' + i; if (!seen.has(k)) { seen.add(k); out.push([i, j, ((i * 31 + j) % 7 - 3) * 0.04]); } }
      }
      return EDG[m] = out;
    }
    function draw() {
      if (destroyed) return; const c = ctx; c.setTransform(dpr, 0, 0, dpr, 0, 0); project();
      c.globalCompositeOperation = 'source-over'; c.fillStyle = '#04050b'; c.fillRect(0, 0, W, H);
      const g = c.createRadialGradient(W / 2, H / 2, 10, W / 2, H / 2, Math.max(W, H) * 0.75); g.addColorStop(0, '#0a1124'); g.addColorStop(1, '#04050b'); c.fillStyle = g; c.fillRect(0, 0, W, H);
      c.fillStyle = 'rgba(150,190,255,.28)'; for (let q = 0; q < 70; q++) c.fillRect(((q * 0.6180339 + 0.13) % 1) * W, ((q * 0.4142135 + 0.37) % 1) * H, 1.2, 1.2);
      const z = zoomNow(), rScale = mode === '2d' ? Math.pow(V.z, 0.2) : 1, dim = sel >= 0 ? 0.5 : 0.9, is3 = mode === '3d';
      c.globalCompositeOperation = 'lighter';
      { const dimE = sel >= 0 ? 0.35 : 1; c.lineWidth = 1;
        for (const [i, j, cv] of edgesFor(mode)) {
          if (!SD[i] || !SD[j]) continue; const x1 = SX[i], y1 = SY[i], x2 = SX[j], y2 = SY[j];
          if ((x1 < -20 && x2 < -20) || (x1 > W + 20 && x2 > W + 20) || (y1 < -20 && y2 < -20) || (y1 > H + 20 && y2 > H + 20)) continue;
          const dep = is3 ? clamp((SD[i] + SD[j]) / 2, 0.2, 1) : 1;
          c.strokeStyle = colors[d.c[i]].replace(')', ' / ' + (0.5 * dimE * dep).toFixed(3) + ')');
          c.beginPath(); c.moveTo(x1, y1); c.quadraticCurveTo((x1 + x2) / 2 - (y2 - y1) * cv * 3, (y1 + y2) / 2 + (x2 - x1) * cv * 3, x2, y2); c.stroke(); } }
      for (let k = 0; k < d.clusters.length; k++) {
        const spr = sprite(k); c.fillStyle = colors[k];
        for (const i of A.byCluster[k]) {
          const px = SX[i], py = SY[i]; if (px < -12 || py < -12 || px > W + 12 || py > H + 12) continue;
          const sd = SD[i]; if (!sd) continue; const r = (0.5 + 1.15 * A.size[i]) * rScale * (is3 ? clamp(sd * 1.1, 0.35, 2.6) : 1);
          let al = dim; if (is3) al = sd < 0.8 ? dim * clamp(sd + 0.2, 0.25, 1) : dim;
          c.globalAlpha = al * (A.size[i] > 0.25 ? 0.85 : 0.6) * (is3 ? 0.3 : 1);
          if (HUBSET.has(i)) { const s3 = r * 11; c.globalAlpha = Math.min(1, al * 0.95); c.drawImage(spr, px - s3 / 2, py - s3 / 2, s3, s3); c.fillStyle = 'rgba(255,248,236,.95)'; c.fillRect(px - 1, py - 1, 2, 2); c.fillStyle = colors[k]; } else if (A.rankOf[i] < (is3 ? 1800 : 4000)) { const s2 = r * 7; c.drawImage(spr, px - s2 / 2, py - s2 / 2, s2, s2); } else c.fillRect(px - r, py - r, r * 2, r * 2);
        }
      }
      c.globalCompositeOperation = 'source-over';
      c.globalAlpha = 1;
      if (showLearn && learnedSet) { c.strokeStyle = '#ffe08a'; c.lineWidth = 1.4; for (const i of learnedSet) { const px = SX[i], py = SY[i]; if (!SD[i] || px < -8 || py < -8 || px > W + 8 || py > H + 8) continue; c.beginPath(); c.arc(px, py, 4.5 * Math.min(2, rScale), 0, 6.283); c.stroke(); } }
      if (sel >= 0 && SD[sel]) {
        const sx = SX[sel], sy = SY[sel]; c.lineWidth = 1.2;
        c.globalCompositeOperation = 'lighter'; const tt = performance.now() / 1000;
        for (const n of nbrs) { if (n.i < 0 || !SD[n.i]) continue; const ex = SX[n.i], ey = SY[n.i], cxx = (sx + ex) / 2 - (ey - sy) * 0.14, cyy = (sy + ey) / 2 + (ex - sx) * 0.14, sc = clamp(n.score, 0, 1);
          c.strokeStyle = `rgba(255,214,150,${0.3 + 0.55 * sc})`; c.lineWidth = 1 + sc * 1.4; c.beginPath(); c.moveTo(sx, sy); c.quadraticCurveTo(cxx, cyy, ex, ey); c.stroke();
          const u = (tt * (0.35 + sc * 0.5) + n.i * 0.37) % 1, px2 = (1 - u) * (1 - u) * sx + 2 * (1 - u) * u * cxx + u * u * ex, py2 = (1 - u) * (1 - u) * sy + 2 * (1 - u) * u * cyy + u * u * ey;
          c.fillStyle = 'rgba(255,255,255,.9)'; c.beginPath(); c.arc(px2, py2, 1.8, 0, 6.283); c.fill();
          c.drawImage(sprite(-1), ex - 11, ey - 11, 22, 22); c.fillStyle = 'rgba(255,248,236,.96)'; c.beginPath(); c.arc(ex, ey, 2.6, 0, 6.283); c.fill(); }
        c.drawImage(sprite(-2), sx - 30, sy - 30, 60, 60); c.globalCompositeOperation = 'source-over';
        c.fillStyle = '#fff'; c.beginPath(); c.arc(sx, sy, 4.2, 0, 6.283); c.fill(); c.strokeStyle = 'rgba(255,255,255,.9)'; c.lineWidth = 1.6; c.beginPath(); c.arc(sx, sy, 9, 0, 6.283); c.stroke(); if (!destroyed) need();
      }
      c.textAlign = 'center'; c.textBaseline = 'middle'; c.lineJoin = 'round';
      const halo = (t, x, y, col, a) => { c.globalAlpha = a; c.strokeStyle = '#07061a'; c.lineWidth = 4; c.strokeText(t, x, y); c.fillStyle = col; c.fillText(t, x, y); c.globalAlpha = 1; };
      const box = []; const free = (px, py, t, fs) => { const w = t.length * fs * 0.6, h = fs + 4; for (const b of box) if (Math.abs(b[0] - px) < (b[2] + w) / 2 && Math.abs(b[1] - py) < h) return false; box.push([px, py, w]); return true; };
      const aMac = clamp(2.2 - z * 0.55, 0, 1), aClu = clamp(z * 0.5 - 0.35, 0, 1) * clamp(5 - z * 0.45, 0, 1);
      const inside = p => p && p[0] > -50 && p[1] > -20 && p[0] < W + 50 && p[1] < H + 20;
      if (aMac > 0.02) { c.font = '700 13px system-ui,sans-serif'; for (const m of [...d.macros].sort((a, b) => b.n - a.n)) { const p = labelPos(m.x, m.y, A.m3[m.id]), t = m.label.toUpperCase(); if (inside(p) && free(p[0], p[1], t, 13)) halo(t, p[0], p[1], `hsl(${hue(m.id)} 80% 84%)`, aMac * (is3 ? clamp(p[2], 0.4, 1) : 1)); } }
      if (aClu > 0.02) { c.font = '600 12.5px system-ui,sans-serif'; for (const k of [...d.clusters].sort((a, b) => (b.named - a.named) || (b.n - a.n))) { const p = labelPos(k.x, k.y, A.c3[k.id]); if (inside(p) && free(p[0], p[1], k.label, 12.5)) halo(k.label, p[0], p[1], k.named ? '#ffe9b0' : '#ece8ff', aClu * (k.named ? 1 : 0.8) * (is3 ? clamp(p[2], 0.4, 1) : 1)); } }
      if (z <= (is3 ? 2.4 : 3.2) && sel < 0) {
        c.font = '600 11.5px system-ui,sans-serif'; let dn = 0; const cap0 = 14 + Math.round(z * 12);
        for (const i of HUB) { const px = SX[i], py = SY[i]; if (!SD[i] || px < 8 || py < 8 || px > W - 8 || py > H - 8) continue; if (is3 && SD[i] < 0.85) continue; const t = d.w[i]; if (!free(px, py - 9, t, 11.5)) continue; halo(t, px, py - 9, '#f4f6ff', 0.9); if (++dn >= cap0) break; }
      }
      if (z > (is3 ? 2.4 : 3.2)) {
        c.font = `${clamp(10 + z * 0.35, 11, 15)}px system-ui,sans-serif`; let drawn = 0; const cap = z > 9 ? 400 : 160;
        for (const i of A.order) { const px = SX[i], py = SY[i]; if (!SD[i] || px < 0 || py < 0 || px > W || py > H) continue; if (is3 && SD[i] < 0.9) continue; const t = d.w[i]; if (!free(px, py - 7, t, 12)) continue; halo(t, px, py - 7, A.E[i] ? '#9fe3ff' : '#f3efff', 0.92); if (++drawn >= cap) break; }
      }
      if (sel >= 0 && SD[sel]) { c.font = '700 14px system-ui,sans-serif'; halo(d.w[sel], SX[sel], SY[sel] - 17, '#fff', 1); c.font = '600 12px system-ui,sans-serif'; for (const n of nbrs) if (n.i >= 0 && SD[n.i]) halo(n.w, SX[n.i], SY[n.i] - 11, '#ffe9b0', 1); }
      c.font = '11px system-ui,sans-serif'; c.fillStyle = '#8f89b5'; c.textAlign = 'left'; c.fillText((is3 ? '3D' : '2D') + ' · zoom ×' + (is3 ? C.z : V.z).toFixed(1) + ' · ' + N.toLocaleString('it') + ' parole · azzurro = termini inglesi', 10, H - 8);
    }

    function nearest(px, py, maxPx) { let best = -1, bd = maxPx * maxPx; for (let i = 0; i < N; i++) { if (!SD[i]) continue; const dx = SX[i] - px, dy = SY[i] - py, dd = dx * dx + dy * dy - 0.002 * (1 - A.size[i]) - (mode === '3d' ? 8 * SD[i] : 0); if (dd < bd) { bd = dd; best = i; } } return best; }
    async function select(i, fly) {
      sel = i; nbrs = []; if (i >= 0) spin = false;
      if (i < 0) { sheet.style.display = 'none'; need(); return; }
      const w = d.w[i], cl = d.clusters[d.c[i]];
      if (net) { try { nbrs = net.neighbors(w, 14).map(x => ({ w: x.word, i: A.index.has(x.word) ? A.index.get(x.word) : -1, score: x.score != null ? x.score : (net.sim(w, x.word) || 0) })); } catch (e) {} }
      if (fly) { if (mode === '2d') flyTo(A.X[i], A.Y[i], Math.max(V.z, 5)); else fly3(A.X3[i], A.Y3[i], A.Z3[i], Math.max(C.z, 2.4)); }
      const lr = net && net.learned ? net.learned(w) : null;
      sheet.style.display = 'block'; sheet.replaceChildren();
      const h = document.createElement('div'); h.innerHTML = `<b style="font-size:17px;color:#e9c88d">${w}</b> <span style="color:#a39dc6;font-size:12px">· zona «${cl.label}» · frequenza #${d.r[i].toLocaleString('it')}${A.E[i] ? ' · termine inglese' : ''}</span>`; sheet.appendChild(h);
      if (lr && (lr.pos || lr.neg)) { const l = document.createElement('div'); l.style.cssText = 'color:#ffe08a;font-size:12px;margin:2px 0'; l.textContent = '◎ La rete ha imparato su questa parola: ' + lr.pos + ' conferme, ' + lr.neg + ' rifiuti.'; sheet.appendChild(l); }
      const def = document.createElement('div'); def.style.cssText = 'margin:6px 0;color:#d9d4f2'; sheet.appendChild(def);
      if (o.entries) o.entries(w).then(es => { const e = es && es[0], g = e && e.s && e.s[0] && e.s[0].g && e.s[0].g[0]; if (sel === i) def.textContent = g ? g.replace(/\.$/, '') + '.' : ''; }).catch(() => {});
      const box = document.createElement('div'); box.style.cssText = 'display:flex;flex-wrap:wrap;gap:6px;margin-top:6px';
      for (const n of nbrs) { const b = document.createElement('button'); b.textContent = n.w + ' ' + Math.round(clamp(n.score, 0, 1) * 100) + '%'; b.style.cssText = `background:${n.i >= 0 ? '#2a2360' : '#1b1836'};color:${n.i >= 0 ? '#fff' : '#8f89b5'};border:1px solid #2d2752;border-radius:99px;padding:4px 10px;font:inherit;font-size:13px`; b.onclick = () => { if (n.i >= 0) select(n.i, true); else inp.value = n.w; }; box.appendChild(b); }
      sheet.appendChild(box);
      if (nbrs.some(n => n.i < 0)) { const s = document.createElement('div'); s.style.cssText = 'color:#8f89b5;font-size:11px;margin-top:6px'; s.textContent = 'Le parole in grigio non sono nell\'atlante (ha le 18.000 più comuni); la rete le conosce comunque.'; sheet.appendChild(s); }
      need();
    }
    function search() {
      const q = inp.value.trim().toLowerCase(); if (!q) return;
      let i = A.index.get(q); if (i === undefined) for (const w of A.order) if (d.w[w].startsWith(q)) { i = w; break; }
      if (i === undefined && net) { const id = net.id(q); if (id >= 0) { const base = net.word(id); if (A.index.has(base)) i = A.index.get(base); } }
      if (i === undefined) { sheet.style.display = 'block'; sheet.textContent = '«' + q + '» non è nell\'atlante (contiene le 18.000 parole più comuni).'; return; }
      select(i, true);
    }
    inp.addEventListener('keydown', e => { if (e.key === 'Enter') { search(); inp.blur(); } });
    let loopOn = false;
    const loop = () => { if (loopOn) return; loopOn = true; const f = () => { if (destroyed || mode !== '3d') { loopOn = false; return; } if (spin && performance.now() - lastTouch > 1500 && !P.size) { C.yaw += 0.0035; draw(); } requestAnimationFrame(f); }; requestAnimationFrame(f); };
    function setMode(m) {
      mode = m; b3.style.background = m === '3d' ? '#a28bff' : '#1d1940e8'; b3.style.color = m === '3d' ? '#10091f' : '#f3efff'; b3.textContent = m === '3d' ? '2D' : '3D'; bHor.style.display = m === '3d' ? '' : 'none';
      if (m === '3d') { spin = sel < 0; loop(); if (sel >= 0) { C.tx = A.X3[sel]; C.ty = A.Y3[sel]; C.tz = A.Z3[sel]; C.z = Math.max(C.z, 2); } } need();
    }
    bHor.onclick = () => { spin = false; if (Math.cos(C.pitch) < 0) { C.yaw += Math.PI; C.pitch = wrapA(Math.PI - C.pitch); } C.roll = 0; need(); };
    b3.onclick = () => setMode(mode === '2d' ? '3d' : '2d');
    bHome.onclick = () => { select(-1); if (mode === '2d') flyTo(0.5, 0.5, 1); else { C.tx = C.ty = C.tz = 0; C.z = 1; C.roll = 0; C.pitch = -0.35; spin = true; need(); } };
    bLearn.onclick = () => { showLearn = !showLearn; bLearn.style.background = showLearn ? '#e9c88d' : '#1d1940e8'; bLearn.style.color = showLearn ? '#1a1530' : '#f3efff';
      if (showLearn && !learnedSet) { learnedSet = []; if (net && net.learned) for (let i = 0; i < N; i++) { const l = net.learned(d.w[i]); if (l.pos || l.neg) learnedSet.push(i); } }
      bLearn.textContent = showLearn ? '◎ ' + (learnedSet ? learnedSet.length : 0) : '◎'; need(); };

    const P = new Map(); let g = null, lastTap = 0;
    // un dito: ruota (3D) o sposta (2D / Maiusc); al rilascio la mappa continua a scorrere e rallenta da sola
    const vel = { x: 0, y: 0, t: 0, pan: false }; let inertiaRaf = 0;
    function applyDrag(dx, dy, pan) { if (mode === '2d') { V.x -= dx / (S * V.z); V.y -= dy / (S * V.z); } else if (pan) { pan3(dx, dy); } else { const cr = Math.cos(-C.roll), sr = Math.sin(-C.roll), ox = dx * cr - dy * sr, oy = dx * sr + dy * cr, up = Math.cos(C.pitch) >= 0 ? 1 : -1; C.yaw += ox * 0.008 * up; C.pitch = wrapA(C.pitch + oy * 0.008); } }
    function stopInertia() { if (inertiaRaf) { cancelAnimationFrame(inertiaRaf); inertiaRaf = 0; } }
    function startInertia() { stopInertia(); let last = performance.now(); const f = t => { if (destroyed) return; const dt = Math.min(48, t - last) / 16; last = t; applyDrag(vel.x * dt, vel.y * dt, vel.pan); const k = Math.pow(0.93, dt); vel.x *= k; vel.y *= k; draw(); lastTouch = performance.now(); if (Math.hypot(vel.x, vel.y) > 0.25 && !P.size) inertiaRaf = requestAnimationFrame(f); else inertiaRaf = 0; }; inertiaRaf = requestAnimationFrame(f); }
    cv.addEventListener('pointerdown', e => { cv.setPointerCapture(e.pointerId); stopInertia(); vel.x = vel.y = 0; vel.t = 0; P.set(e.pointerId, { x: e.offsetX, y: e.offsetY, x0: e.offsetX, y0: e.offsetY, t: performance.now(), pan: e.button === 2 || e.shiftKey }); g = null; lastTouch = performance.now(); });
    cv.addEventListener('pointermove', e => {
      const p = P.get(e.pointerId); if (!p) return; const dx = e.offsetX - p.x, dy = e.offsetY - p.y; p.x = e.offsetX; p.y = e.offsetY; lastTouch = performance.now();
      if (P.size === 1) { applyDrag(dx, dy, p.pan); const tn = performance.now(), dt = Math.max(4, tn - (vel.t || tn - 16)); vel.x = vel.x * 0.55 + (dx / dt * 16) * 0.45; vel.y = vel.y * 0.55 + (dy / dt * 16) * 0.45; vel.t = tn; vel.pan = !!p.pan; stopInertia(); need(); }
      else if (P.size === 2) { const [a, b] = [...P.values()], ang = Math.atan2(b.y - a.y, b.x - a.x), dist = Math.hypot(a.x - b.x, a.y - b.y), cx = (a.x + b.x) / 2, cy = (a.y + b.y) / 2;
        if (g) { if (mode === '2d') { const wx = (g.cx - W / 2) / (S * V.z) + V.x, wy = (g.cy - H / 2) / (S * V.z) + V.y; V.z = clamp(V.z * dist / g.dist, 0.3, 90); V.x = wx - (cx - W / 2) / (S * V.z); V.y = wy - (cy - H / 2) / (S * V.z); } else { C.z = clamp(C.z * dist / g.dist, 0.15, 40); C.roll = wrapA(C.roll + wrapA(ang - g.ang)); pan3(cx - g.cx, cy - g.cy); } }
        g = { dist, cx, cy, ang }; need(); }
    });
    const up = e => { const p = P.get(e.pointerId); const was1 = P.size === 1; P.delete(e.pointerId); g = null; const tn = performance.now(); lastTouch = tn;
      if (p && was1 && vel.t && tn - vel.t < 90 && Math.hypot(vel.x, vel.y) > 1.2 && Math.hypot(p.x - p.x0, p.y - p.y0) > 12) { startInertia(); return; }
      if (p && P.size === 0 && Math.hypot(p.x - p.x0, p.y - p.y0) < 7 && performance.now() - p.t < 380) {
        const now = performance.now();
        if (now - lastTap < 320) { lastTap = 0; if (mode === '2d') { const wx = (p.x - W / 2) / (S * V.z) + V.x, wy = (p.y - H / 2) / (S * V.z) + V.y; flyTo(wx, wy, Math.min(90, V.z * 2.6)); } else { const i = nearest(p.x, p.y, 40); if (i >= 0) fly3(A.X3[i], A.Y3[i], A.Z3[i], Math.min(12, C.z * 1.8)); } return; }
        lastTap = now; const i = nearest(p.x, p.y, 20); setTimeout(() => { if (lastTap === now) select(i, false); }, 330);
      } };
    cv.addEventListener('pointerup', up); cv.addEventListener('pointercancel', up);
    cv.addEventListener('wheel', e => { e.preventDefault(); lastTouch = performance.now(); if (mode === '2d') { const wx = (e.offsetX - W / 2) / (S * V.z) + V.x, wy = (e.offsetY - H / 2) / (S * V.z) + V.y; V.z = clamp(V.z * Math.exp(-e.deltaY * 0.0015), 0.8, 90); V.x = wx - (e.offsetX - W / 2) / (S * V.z); V.y = wy - (e.offsetY - H / 2) / (S * V.z); } else { if (e.shiftKey) pan3(-e.deltaX, -e.deltaY); else C.z = clamp(C.z * Math.exp(-e.deltaY * 0.0015), 0.15, 40); } need(); }, { passive: false });
    cv.addEventListener('contextmenu', e => e.preventDefault());
    // tastiera: frecce = ruota, Maiusc+frecce = sposta, + / − = zoom, Q/E = inclina di lato
    window.addEventListener('keydown', e => { if (destroyed || mode !== '3d' || /INPUT|TEXTAREA/.test((e.target || {}).tagName || '')) return; const k = e.key, st = e.shiftKey ? 30 : 12; let used = true;
      if (k === 'ArrowLeft') e.shiftKey ? pan3(st, 0) : C.yaw -= 0.08; else if (k === 'ArrowRight') e.shiftKey ? pan3(-st, 0) : C.yaw += 0.08; else if (k === 'ArrowUp') e.shiftKey ? pan3(0, st) : C.pitch = wrapA(C.pitch - 0.08); else if (k === 'ArrowDown') e.shiftKey ? pan3(0, -st) : C.pitch = wrapA(C.pitch + 0.08);
      else if (k === '+' || k === '=') C.z = clamp(C.z * 1.15, 0.15, 40); else if (k === '-') C.z = clamp(C.z / 1.15, 0.15, 40); else if (k === 'q' || k === 'Q') C.roll = wrapA(C.roll - 0.08); else if (k === 'e' || k === 'E') C.roll = wrapA(C.roll + 0.08); else used = false;
      if (used) { spin = false; lastTouch = performance.now(); e.preventDefault(); need(); } });
    const ro = typeof ResizeObserver !== 'undefined' ? new ResizeObserver(() => resize()) : null; if (ro) ro.observe(host); else window.addEventListener('resize', resize);
    resize();
    return { destroy() { destroyed = true; if (ro) ro.disconnect(); }, focus: w => { inp.value = w; search(); }, resize, select, setMode, state: V, cam: C, get mode() { return mode; }, get selected() { return sel; } };
  }
  return { mount, prepare, version: '0.2.0' };
});

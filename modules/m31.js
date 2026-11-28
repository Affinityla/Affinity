/* AFFINITY 1.41 — ritocchi grafici per iPhone: tocco più reattivo, scorrimento morbido, bordi e testo più curati. Solo CSS. */
(function () {
  const css = `
  html{-webkit-text-size-adjust:100%;-webkit-tap-highlight-color:transparent;scroll-behavior:smooth;overscroll-behavior-y:none}
  body{-webkit-font-smoothing:antialiased;text-rendering:optimizeLegibility}
  button,.modecard,.playorb{-webkit-user-select:none;user-select:none;touch-action:manipulation;transition:transform .14s ease,box-shadow .2s ease,filter .2s ease}
  button:active,.modecard:active{transform:scale(.97);filter:brightness(1.12)}
  .playorb:active{transform:scale(.95)}
  .modecard{box-shadow:0 6px 22px rgba(8,6,30,.45)}
  input,textarea,select{font-size:16px}
  ::-webkit-scrollbar{width:0;height:0}
  @media (prefers-reduced-motion:reduce){*{transition:none!important;animation-duration:.01ms!important}}
  `;
  const st = document.createElement('style'); st.id = 'affinity-stile-141'; st.textContent = css; document.head.appendChild(st);
})();

/* Tastiera su iPhone: la pagina non deve spostarsi né costringere a scorrere. Quando la tastiera si apre
   si nascondono le barre fisse in basso (tranne quella con il campo in uso), si adatta l'altezza alla parte
   visibile e il campo selezionato viene portato al centro; alla chiusura tutto torna com'era. */
(function () {
  const vv = window.visualViewport; if (!vv) return;
  const root = document.documentElement; let aperta = false, nascosti = [];
  const campo = () => { const a = document.activeElement; return a && /^(INPUT|TEXTAREA|SELECT)$/.test(a.tagName) || (a && a.isContentEditable) ? a : null; };
  function barreFisse() {
    const out = [], f = campo();
    document.querySelectorAll('body *').forEach(e => {
      const cs = getComputedStyle(e);
      if (cs.position === 'fixed' && cs.display !== 'none' && parseFloat(cs.bottom) < 4 && e.getBoundingClientRect().height < 140 && !(f && e.contains(f))) out.push(e);
    });
    return out;
  }
  function aggiorna() {
    const kb = Math.max(0, window.innerHeight - vv.height - vv.offsetTop);
    root.style.setProperty('--vvh', vv.height + 'px');
    const ora = kb > 120;
    if (ora && !aperta) { nascosti = barreFisse().map(e => [e, e.style.display]); nascosti.forEach(([e]) => { e.style.display = 'none'; }); root.classList.add('aff-kb'); }
    if (!ora && aperta) { nascosti.forEach(([e, d]) => { e.style.display = d; }); nascosti = []; root.classList.remove('aff-kb'); window.scrollTo(0, 0); }
    aperta = ora;
    if (ora) { const f = campo(); if (f) setTimeout(() => { try { f.scrollIntoView({ block: 'center', behavior: 'smooth' }); } catch (e) {} }, 60); }
  }
  vv.addEventListener('resize', aggiorna);
  vv.addEventListener('scroll', () => { if (aperta && vv.offsetTop > 0) window.scrollTo(0, 0); });
  document.addEventListener('focusin', () => setTimeout(aggiorna, 350));
  const st = document.createElement('style');
  st.textContent = '.aff-kb body{overscroll-behavior:none}.aff-kb [style*="100vh"],.aff-kb [style*="100dvh"]{max-height:var(--vvh)!important}';
  document.head.appendChild(st);
})();

/* Schermata di gioco v2 (1.46): una sola schermata a tutta altezza, come un'app vera. L'indizio è grande e al centro,
   la tastiera occupa lo spazio che resta con tasti comodi, i pulsanti d'azione stanno sotto. Nessuno scorrimento. */
(function () {
  const st = document.createElement('style'); st.id = 'affinity-gioco-v2';
  st.textContent = `
  @media (max-width:600px){
   html.aff-play,html.aff-play body{height:100dvh;overflow:hidden;overscroll-behavior:none}
   .aff-play main{height:100dvh;box-sizing:border-box;display:flex;flex-direction:column;min-height:0;
     padding:calc(env(safe-area-inset-top) + 2px) 12px calc(74px + env(safe-area-inset-bottom))!important}
   .aff-play header{flex:none;zoom:.78;margin:0!important;position:relative}
   .aff-play header .brand{visibility:hidden}
   .aff-play #sessionback{position:absolute;top:calc(env(safe-area-inset-top) + 6px);left:12px;z-index:5;height:34px!important;min-height:0!important;margin:0!important;padding:0 14px!important;font-size:15px}
   .aff-play #game{flex:1 1 auto;min-height:0;display:flex;flex-direction:column;gap:7px;padding:10px 12px 12px!important;margin:0!important;overflow:hidden}
   .aff-play #game>*{flex:none;margin:0!important}
   .aff-play #game .meta{font-size:13px}
   .aff-play #sessionprogress{display:none!important}
   .aff-play #meter{zoom:.62;align-self:center}
   .aff-play #cosmiclabel{display:none!important}
   .aff-play #clues{flex:1 1 auto!important;min-height:0;overflow:auto;display:flex;flex-direction:column;justify-content:center}
   .aff-play #clues .clue{font-size:21px!important;line-height:1.36!important;padding:12px 14px!important;min-height:0!important}
   .aff-play #cosmicgems{transform:scale(.8);margin:-4px 0!important}
   .aff-play #guessform{display:flex;gap:8px}
   .aff-play #guess{height:50px!important;min-height:0!important;font-size:18px!important}
   .aff-play #guessform button{height:50px!important;min-height:0!important;font-size:17px!important}
   .aff-play #affkb{padding:7px!important}
   .aff-play #affkb .r{gap:5px!important;margin:4px 0!important}
   .aff-play #affkb button{height:clamp(36px,4.9dvh,48px)!important;min-height:0!important;padding:0 2px!important;font-size:19px!important;border-radius:11px!important}
   .aff-play #affkbSwitch{height:26px!important;font-size:12px!important;margin-top:2px!important}
   .aff-play #feedback{min-height:0!important;margin:0!important;font-size:14px}
   .aff-play #feedback:empty{display:none}
   .aff-play #actions{display:flex;gap:8px}
   .aff-play #actions button{height:46px!important;min-height:0!important;font-size:15px!important;flex:1}
   .aff-play .footrow{display:flex;justify-content:center}
   .aff-play #skip{height:30px!important;min-height:0!important;font-size:14px!important;width:auto!important;padding:0 18px;border:0!important;background:transparent!important;color:#9d95d4!important;text-decoration:underline;text-underline-offset:3px}
   .aff-play #affkbSwitch{border:0!important;background:transparent!important;color:#9d95d4!important;text-decoration:none!important;font-weight:500}
   .aff-play #history,.aff-play .footer{display:none!important}
  }
  @media (max-width:600px) and (max-height:760px){
   .aff-play header,.aff-play #meter,.aff-play #cosmicgems,.aff-play #sessionprogress{display:none!important}
   .aff-play #affkb button{height:36px!important}
  }`;
  document.head.appendChild(st);
  const g = () => document.getElementById('game');
  setInterval(() => { const e = g(); document.documentElement.classList.toggle('aff-play', !!(e && e.offsetParent !== null)); }, 400);
})();

/* Barra di navigazione in basso (1.47): a tutta larghezza, vetro scuro, icone disegnate, quattro voci. */
(function () {
  const st = document.createElement('style'); st.id = 'affinity-dock-v2';
  st.textContent = `
  .dock{left:0!important;right:0!important;transform:none!important;width:100%!important;border:0!important;border-top:1px solid rgba(217,180,106,.32)!important;border-radius:0!important;
    background:rgba(14,10,36,.88)!important;-webkit-backdrop-filter:blur(18px) saturate(1.4);backdrop-filter:blur(18px) saturate(1.4);
    padding:7px 6px calc(7px + env(safe-area-inset-bottom))!important;box-shadow:0 -10px 30px rgba(0,0,0,.4)!important;gap:2px!important}
  .dock button{display:grid!important;justify-items:center;gap:3px!important;padding:5px 2px!important;font-size:11px!important;font-weight:600;letter-spacing:.02em;color:#9d95d4!important;border-radius:14px!important;position:relative;background:transparent!important;box-shadow:none!important}
  .dock button svg{width:26px;height:26px;stroke:currentColor;fill:none;stroke-width:1.8;stroke-linecap:round;stroke-linejoin:round}
  .dock button.active{color:#f3dfa6!important}
  .dock button.active::before{content:"";position:absolute;top:-8px;left:32%;right:32%;height:3px;border-radius:0 0 4px 4px;background:#f3dfa6;box-shadow:0 0 12px rgba(243,223,166,.9)}
  .dock button.active svg{filter:drop-shadow(0 0 6px rgba(243,223,166,.55))}`;
  document.head.appendChild(st);
  const IC = {
    home: '<path d="M3.5 11.2 12 4l8.5 7.2V19a1.5 1.5 0 0 1-1.5 1.5h-4.2v-5.3H9.2v5.3H5A1.5 1.5 0 0 1 3.5 19z"/>',
    modes: '<rect x="3.5" y="3.5" width="7" height="7" rx="2"/><rect x="13.5" y="3.5" width="7" height="7" rx="2"/><rect x="3.5" y="13.5" width="7" height="7" rx="2"/><path d="M14 17h6.5M17.25 13.75v6.5"/>',
    shop: '<path d="M5.5 8h13l1 12h-15z"/><path d="M9 8a3 3 0 0 1 6 0"/>',
    profile: '<circle cx="12" cy="8.5" r="3.8"/><path d="M4.5 20.5a7.5 7.5 0 0 1 15 0"/>'
  };
  function sistema() {
    const d = document.querySelector('.dock'); if (!d || d.dataset.v2) return !!d;
    d.dataset.v2 = '1';
    d.querySelectorAll('button').forEach((b) => {
      const k = b.dataset.nav || b.dataset.ux; const ic = IC[k]; const g = b.querySelector('b');
      if (ic && g) { g.innerHTML = '<svg viewBox="0 0 24 24" aria-hidden="true">' + ic + '</svg>'; g.style.cssText = 'display:block;line-height:0'; }
    });
    if (!d.querySelector('[data-prof]')) {
      const p = document.createElement('button'); p.type = 'button'; p.setAttribute('data-prof', '1'); p.setAttribute('aria-label', 'Profilo');
      p.innerHTML = '<b aria-hidden="true" style="display:block;line-height:0"><svg viewBox="0 0 24 24" aria-hidden="true">' + IC.profile + '</svg></b>Profilo';
      p.addEventListener('click', () => { try { const r = document.querySelector('.ux-profile-row'); const m = document.getElementById('uxMenu'); if (window.__affAccount) window.__affAccount.apri(); else if (r) r.click(); } catch (e) {} });
      d.appendChild(p);
    }
    return true;
  }
  let n = 0; const t = setInterval(() => { if (sistema() || ++n > 80) clearInterval(t); }, 500);
})();

/* Barra azioni di gioco (1.48): Indizio · Rivela · Salta · Tastiera in un'unica riga, al posto dei pulsanti sparsi sotto la tastiera.
   I pulsanti originali restano (nascosti) e questa barra li aziona: la logica del gioco non cambia. */
(function () {
  const st = document.createElement('style'); st.id = 'affinity-barra-azioni';
  st.textContent = `
  @media (max-width:600px){
   .aff-play #actions,.aff-play .footrow,.aff-play #affkbSwitch{display:none!important}
   #affBar{display:none}
   .aff-play #affBar{display:grid;grid-template-columns:repeat(4,1fr);gap:8px;flex:none;margin:0!important}
   #affBar button{display:grid;justify-items:center;align-content:center;gap:3px;height:56px;padding:0;border-radius:15px;border:1px solid #4a3d85;background:linear-gradient(180deg,#2b2160,#1b1443);color:#e6defc;font:600 12px system-ui;letter-spacing:.02em}
   #affBar button:first-child{border-color:#d9b46a;color:#f3dfa6}
   #affBar button svg{width:22px;height:22px;stroke:currentColor;fill:none;stroke-width:1.8;stroke-linecap:round;stroke-linejoin:round}
   #affBar button:disabled,#affBar button.off{opacity:.38}
   .aff-play #affkb button{height:clamp(38px,5.2dvh,50px)!important}
  }`;
  document.head.appendChild(st);
  const IC = {
    hint: '<path d="M9 18h6M10 21h4"/><path d="M12 3a6 6 0 0 0-3.6 10.8c.7.6 1.1 1.3 1.1 2.2h5c0-.9.4-1.6 1.1-2.2A6 6 0 0 0 12 3z"/>',
    reveal: '<path d="M2.5 12S6 5.5 12 5.5 21.5 12 21.5 12 18 18.5 12 18.5 2.5 12 2.5 12z"/><circle cx="12" cy="12" r="2.8"/>',
    skip: '<path d="M5 5l9 7-9 7z"/><path d="M18 5v14"/>',
    kb: '<rect x="2.5" y="6" width="19" height="12" rx="2.5"/><path d="M6 10h.01M9.5 10h.01M13 10h.01M16.5 10h.01M7 14h10"/>'
  };
  const defs = [['hint', 'Indizio', 'hint'], ['reveal', 'Rivela', 'reveal'], ['skip', 'Salta', 'skip'], ['affkbSwitch', 'Tastiera', 'kb']];
  function barra() {
    const g = document.getElementById('game'); if (!g) return;
    let bar = document.getElementById('affBar');
    if (!bar || bar.parentElement !== g) {
      if (bar) bar.remove();
      bar = document.createElement('div'); bar.id = 'affBar';
      for (const [id, lbl, ic] of defs) {
        const b = document.createElement('button'); b.type = 'button'; b.dataset.t = id;
        b.innerHTML = '<svg viewBox="0 0 24 24" aria-hidden="true">' + IC[ic] + '</svg><span>' + lbl + '</span>';
        b.addEventListener('click', () => { const o = document.getElementById(id); if (o && !o.disabled) o.click(); });
        bar.appendChild(b);
      }
      g.appendChild(bar);
    }
    bar.querySelectorAll('button').forEach((b) => {
      const o = document.getElementById(b.dataset.t); b.classList.toggle('off', !o || o.disabled || o.hidden);
      if (b.dataset.t === 'affkbSwitch' && o) b.querySelector('span').textContent = /telefono/i.test(o.textContent) ? 'Tastiera' : 'Tast. gioco';
    });
  }
  setInterval(() => { if (document.documentElement.classList.contains('aff-play')) barra(); }, 350);
})();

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

/* Schermata di gioco compatta: tutto in una sola schermata, senza scorrere (iPhone). */
(function () {
  const st = document.createElement('style'); st.id = 'affinity-gioco-compatto';
  st.textContent = `
  @media (max-width:600px){
   .aff-play main{padding-bottom:84px!important}
   .aff-play header{zoom:.72}
   .aff-play #sessionback{min-height:0!important;height:34px!important;margin:2px 0!important;padding:0 12px!important}
   .aff-play #game{padding:8px 12px 10px!important;margin-top:6px!important}
   .aff-play #game>*{margin-top:0!important}
   .aff-play #meter{zoom:.45;margin:0 auto!important}
   .aff-play #sessionprogress{margin-bottom:4px!important}
   .aff-play #cosmiclabel{margin-bottom:2px!important}
   .aff-play #cosmicgems{margin-bottom:4px!important}
   .aff-play #feedback{min-height:0!important;margin:0 0 2px!important}
   .aff-play #clues .clue{min-height:0!important;padding:6px 10px!important}
   .aff-play #guessform{margin:6px 0!important}
   .aff-play #guess{height:42px!important;min-height:0!important}
   .aff-play #affkb{padding:6px!important;margin:6px 0!important}
   .aff-play #affkb .r{gap:4px!important;margin:3px 0!important}
   .aff-play #affkb button{height:34px!important;min-height:0!important;padding:0 2px!important;font-size:16px!important;border-radius:9px!important}
   .aff-play #affkbSwitch{height:28px!important;font-size:13px!important}
   .aff-play #actions{margin:6px 0 0!important;gap:8px!important}
   .aff-play #actions button{height:40px!important;min-height:0!important}
   .aff-play .footrow{margin:4px 0 0!important}
   .aff-play #skip{height:32px!important;min-height:0!important}
   .aff-play #history,.aff-play .footer{display:none!important}
  }
  @media (max-width:600px) and (max-height:740px){
   .aff-play header,.aff-play #meter,.aff-play #cosmicgems,.aff-play #sessionprogress,.aff-play #cosmiclabel{display:none!important}
   .aff-play #affkb button{height:30px!important}
  }`;
  document.head.appendChild(st);
  const g = () => document.getElementById('game');
  setInterval(() => { const e = g(); document.documentElement.classList.toggle('aff-play', !!(e && e.offsetParent !== null)); }, 400);
})();

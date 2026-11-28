/* AFFINITY 1.41 — ritocchi grafici per iPhone: tocco più reattivo, scorrimento morbido, bordi e testo più curati. Solo CSS. */
(function () {
  const css = `
  html{-webkit-text-size-adjust:100%;-webkit-tap-highlight-color:transparent;scroll-behavior:smooth;overscroll-behavior-y:none}
  body{-webkit-font-smoothing:antialiased;text-rendering:optimizeLegibility}
  button,.modecard,.playorb{-webkit-user-select:none;user-select:none;touch-action:manipulation;transition:transform .14s ease,box-shadow .2s ease,filter .2s ease}
  button:active,.modecard:active{transform:scale(.97);filter:brightness(1.12)}
  .playorb:active{transform:scale(.95)}
  .modecard{box-shadow:0 6px 22px rgba(8,6,30,.45)}
  button{min-height:40px}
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

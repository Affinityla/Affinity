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

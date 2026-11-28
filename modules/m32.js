/* AFFINITY 1.45 — piccola libreria grafica condivisa (finestre a scheda dal basso). */
(function () {
  if (!document.getElementById('aff-sheet-css')) {
    const st = document.createElement('style'); st.id = 'aff-sheet-css';
    st.textContent = `
    .affSheetBg{position:fixed;inset:0;z-index:2147482000;background:rgba(6,4,22,.66);backdrop-filter:blur(4px);-webkit-backdrop-filter:blur(4px);display:flex;align-items:flex-end;justify-content:center;animation:affFade .18s ease}
    .affSheet{width:min(100%,520px);max-height:calc(var(--vvh,100dvh) - 24px);overflow:auto;-webkit-overflow-scrolling:touch;box-sizing:border-box;padding:20px 18px calc(20px + env(safe-area-inset-bottom));border-radius:22px 22px 0 0;background:linear-gradient(180deg,#2a2060,#150f35);border:1px solid #6f5aa8;border-bottom:0;color:#f1ecff;font:16px/1.45 Inter,system-ui,sans-serif;box-shadow:0 -12px 40px rgba(0,0,0,.5);animation:affUp .22s ease}
    @keyframes affFade{from{opacity:0}}@keyframes affUp{from{transform:translateY(40px);opacity:.4}}
    .affSheet h3{margin:0 0 4px;font:700 22px Georgia,serif;color:#f3dfa6;letter-spacing:.02em}
    .affSheet .sub{margin:0 0 14px;color:#b9b2e6;font-size:14px}
    .affSheet label{display:block;margin:10px 0 4px;font-size:13px;color:#cfc7ff}
    .affSheet input{width:100%;box-sizing:border-box;height:46px;padding:0 12px;border-radius:12px;border:1px solid #5d4d98;background:#120d2c;color:#fff;font-size:16px}
    .affSheet input:focus{outline:none;border-color:#d9b46a;box-shadow:0 0 0 3px rgba(217,180,106,.25)}
    .affSheet .hint{min-height:18px;margin:4px 2px 0;font-size:13px;color:#b9b2e6}.affSheet .hint.ko{color:#ff9aa8}.affSheet .hint.ok{color:#8be3a7}
    .affSheet .btn{display:block;width:100%;height:48px;margin:12px 0 0;border-radius:14px;border:1px solid #d9b46a;background:linear-gradient(180deg,#f3dfa6,#c9a45c);color:#2a1d05;font:700 16px system-ui;cursor:pointer}
    .affSheet .btn.sec{background:#201a4a;color:#f1ecff;border-color:#5d4d98;font-weight:600}
    .affSheet .tabs{display:flex;gap:6px;margin:0 0 6px;padding:4px;border-radius:14px;background:#120d2c}
    .affSheet .tabs button{flex:1;height:38px;border:0;border-radius:10px;background:transparent;color:#b9b2e6;font:600 15px system-ui}
    .affSheet .tabs button.on{background:#3b2d78;color:#fff4d2}
    .affSheet .big{font-size:58px;text-align:center;line-height:1.1;margin:4px 0 6px}
    .affSheet .chip{display:inline-block;padding:5px 12px;border-radius:99px;font-size:13px;font-weight:600}
    .affSheet .chip.on{background:#1f5a3a;color:#bff5d3}.affSheet .chip.off{background:#4a3a1f;color:#f3dfa6}
    .affSheet .sep{display:flex;align-items:center;gap:10px;margin:16px 0 8px;color:#8f86c4;font-size:13px}.affSheet .sep:before,.affSheet .sep:after{content:"";flex:1;height:1px;background:#3b3270}
    .affSheet .affrow{padding:12px 14px;border-radius:14px;background:#1a1440;border:1px solid #3b3270;margin:0 0 8px}
    .affSheet .affrow b{color:#f3dfa6}.affSheet small{color:#9d95d4}
    `;
    document.head.appendChild(st);
  }
  window.affSheet = function (build) {
    const bg = document.createElement('div'); bg.className = 'affSheetBg';
    const sh = document.createElement('div'); sh.className = 'affSheet'; bg.appendChild(sh);
    const close = () => { bg.remove(); };
    bg.addEventListener('click', (e) => { if (e.target === bg) close(); });
    build(sh, close); document.body.appendChild(bg); return { close, el: sh };
  };
  window.affEl = function (tag, cls, text) { const e = document.createElement(tag); if (cls) e.className = cls; if (text != null) e.textContent = text; return e; };
})();

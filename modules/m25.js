/* AFFINITY 1.45 — toccando un badge del profilo si apre una scheda con nome, descrizione e stato. */
(function () {
  document.addEventListener('click', (ev) => {
    const b = ev.target && ev.target.closest && ev.target.closest('.affB'); if (!b || !window.affSheet) return;
    ev.stopImmediatePropagation(); ev.preventDefault();
    const t = (b.getAttribute('title') || '').split(' — '), nome = t[0] || 'Badge', desc = t.slice(1).join(' — ') || '', sbloccato = !b.classList.contains('off');
    const em = b.querySelector('.em'); const E = window.affEl;
    window.affSheet((sh, close) => {
      const big = E('div', 'big', em ? em.textContent : '🏅'); if (!sbloccato) big.style.filter = 'grayscale(1) opacity(.55)';
      sh.append(big, E('h3', null, nome)); sh.lastChild.style.textAlign = 'center';
      const d = E('p', 'sub', desc ? 'Come si ottiene: ' + desc + '.' : ''); d.style.textAlign = 'center'; d.style.fontSize = '16px'; sh.append(d);
      const c = E('div'); c.style.textAlign = 'center'; c.append(E('span', 'chip ' + (sbloccato ? 'on' : 'off'), sbloccato ? '✅ Sbloccato' : '🔒 Ancora da sbloccare')); sh.append(c);
      const x = E('button', 'btn sec', 'Chiudi'); x.onclick = close; sh.append(x);
    });
  }, true);
})();

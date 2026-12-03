/* AFFINITY 1.45 — account permanenti: registrazione con nome, nickname ed email, accesso, Google (se attivo),
   codice identificativo univoco, salvataggio dei progressi nel cloud e scheda «Il tuo contributo». */
(function () {
  const E = (t, c, x) => window.affEl(t, c, x);
  const LS = () => { try { return window.localStorage } catch (e) { return null } };
  const lget = (k) => { try { return LS().getItem(k) } catch (e) { return null } };
  const lput = (k, v) => { try { LS().setItem(k, v) } catch (e) {} };
  let A = null; try { A = JSON.parse(lget('affinity-acc') || 'null'); } catch (e) {}
  const save = () => lput('affinity-acc', JSON.stringify(A));
  async function api(p, body, get) {
    const h = { 'content-type': 'application/json' }; if (A && A.token) h.authorization = 'Bearer ' + A.token;
    const r = await fetch('/api/acc/' + p, { method: get ? 'GET' : 'POST', headers: h, body: get ? undefined : JSON.stringify(body || {}) });
    let j = {}; try { j = await r.json(); } catch (e) {}
    if (!r.ok) { if (r.status === 401 && A && A.token && p !== 'entra') { A = null; lput('affinity-acc', 'null'); } throw new Error(j.errore || 'Errore di rete (' + r.status + ')'); }
    return j;
  }
  /* ---- dati da salvare nel cloud ---- */
  function locali() {
    const st = window.AffinityStorage; let v = []; try { v = st.capture().values || []; } catch (e) {}
    v = v.filter(([k, x]) => typeof x === 'string' && x.length <= 600000).sort((a, b) => a[1].length - b[1].length);
    const out = {}; let tot = 0; for (const [k, x] of v) { if (tot + x.length > 1300000) break; out[k] = x; tot += x.length; } return out;
  }
  let ultimoSig = lget('affinity-acc-sig') || '';
  const sig = (o) => { const s = JSON.stringify(o); let h = 5381; for (let i = 0; i < s.length; i++) h = ((h << 5) + h + s.charCodeAt(i)) | 0; return s.length + ':' + h; };
  async function salvaCloud(force) {
    if (!A || !A.token) return false;
    try { const d = locali(), g = sig(d); if (!force && g === ultimoSig) return false; await api('salva', { dati: d }); ultimoSig = g; lput('affinity-acc-sig', g); lput('affinity-acc-quando', String(Date.now())); return true; } catch (e) { return false; }
  }
  function ripristina(salv) {
    const st = window.AffinityStorage; const d = salv && salv.dati || {}; let n = 0;
    for (const k of Object.keys(d)) { if (k.startsWith('affinity-')) { try { st.setItem(k, d[k]); n++; } catch (e) {} } }
    try { st.flush && st.flush(); } catch (e) {}
    setTimeout(() => location.reload(), 400); return n;
  }
  async function dopoAccesso(r, close) {
    A = { token: r.token, profilo: r.profilo }; save(); aggiornaMenu();
    if (r.salvataggio && r.salvataggio.dati && Object.keys(r.salvataggio.dati).length) {
      const q = 'Nel tuo account c\'è un salvataggio del ' + new Date(r.salvataggio.quando).toLocaleString('it-IT') + '.\nCaricarlo su questo dispositivo? (OK = carica il salvataggio, Annulla = tieni i dati di questo dispositivo e sovrascrivi il cloud)';
      if (confirm(q)) { ripristina(r.salvataggio); return; }
    }
    await salvaCloud(true); close(); apri(r.nuovo ? 'profilo' : null);
  }
  /* ---- contributo dell'utente ---- */
  function contributo() {
    const o = []; let rep = null; try { rep = window.__affDir && window.__affDir.chatReport && window.__affDir.chatReport(); } catch (e) {}
    const num = (x) => (typeof x === 'number' ? x : 0), sum = (m) => Object.values(m || {}).reduce((a, b) => a + num(b), 0);
    if (rep) {
      const g = rep.giudizi_chat || {};
      o.push(['Frasi insegnate da te', num(rep.frasi_insegnate_da_te)]);
      o.push(['Giudizi dati alle risposte', sum(g.bene) + sum(g.male)]);
      if (rep.personaggi) o.push(['Commenti dei personaggi valutati', num(rep.personaggi.commenti)]);
    }
    let ul = null; try { ul = JSON.parse(lget('affinity-neural-lists') || 'null'); } catch (e) {}
    o.push(['Invii automatici dei dati di gioco', +lget('affinity-sync-n') || 0]);
    return o;
  }
  /* ---- schede ---- */
  function apri(vista) {
    window.affSheet((sh, close) => {
      const msg = E('div', 'hint'); const campo = (lbl, tipo, ph, val, ac) => { const l = E('label', null, lbl), i = E('input'); i.type = tipo; i.placeholder = ph || ''; if (val) i.value = val; if (ac) i.setAttribute('autocomplete', ac); i.setAttribute('autocapitalize', 'none'); i.setAttribute('autocorrect', 'off'); return [l, i]; };
      const err = (t) => { msg.className = 'hint ko'; msg.textContent = t; }, ok = (t) => { msg.className = 'hint ok'; msg.textContent = t; };
      if (A && A.profilo) {
        const p = A.profilo;
        sh.append(E('h3', null, 'Il tuo account'), E('p', 'sub', vista === 'profilo' ? 'Scegli il tuo nickname e il tuo nome.' : 'Accesso effettuato: i progressi si salvano da soli.'));
        const r1 = E('div', 'affrow'); r1.append(E('b', null, p.nome), E('br'), E('small', null, '@' + p.nick + ' · ' + (p.email || ''))); sh.append(r1);
        const r2 = E('div', 'affrow'); r2.append(E('small', null, 'Il tuo codice identificativo'), E('br')); const cod = E('b', null, p.codice || '—'); cod.style.cssText = 'font-size:20px;letter-spacing:.06em'; r2.append(cod);
        if (p.codice) { const cp = E('button', 'btn sec', 'Copia codice'); cp.style.cssText = 'height:38px;margin-top:8px;font-size:14px'; cp.onclick = async () => { try { await navigator.clipboard.writeText(p.codice); cp.textContent = 'Copiato ✓'; } catch (e) { prompt('Copia il codice:', p.codice); } }; r2.append(cp); }
        sh.append(r2);
        const [l1, iNome] = campo('Nome', 'text', 'Il tuo nome', p.nome, 'given-name'), [l2, iNick] = campo('Nickname', 'text', 'nickname', p.nick, 'username');
        iNome.maxLength = 24; iNick.maxLength = 16; sh.append(l1, iNome, l2, iNick, msg);
        const b1 = E('button', 'btn', 'Salva modifiche'); b1.onclick = async () => { try { const r = await api('profilo', { nome: iNome.value, nick: iNick.value }); A.profilo = r.profilo; save(); aggiornaMenu(); ok('Profilo aggiornato ✓'); } catch (e) { err(e.message); } }; sh.append(b1);
        sh.append(E('div', 'sep', 'Il tuo contributo')); for (const [k, v] of contributo()) { const r = E('div', 'affrow'); r.style.display = 'flex'; r.style.justifyContent = 'space-between'; r.append(E('span', null, k), E('b', null, String(v))); sh.append(r); }
        const b2 = E('button', 'btn sec', 'Salva i progressi nel cloud ora'); b2.onclick = async () => { b2.textContent = 'Salvataggio…'; const okk = await salvaCloud(true); b2.textContent = okk ? 'Salvato ✓' : 'Non riuscito, riprova'; }; sh.append(b2);
        const b3 = E('button', 'btn sec', 'Ripristina dal cloud'); b3.onclick = async () => { try { const r = await api('io', null, true); if (!r.salvataggio) return err('Nessun salvataggio nel cloud.'); if (confirm('Sostituire i dati di questo dispositivo con il salvataggio del ' + new Date(r.salvataggio.quando).toLocaleString('it-IT') + '?')) ripristina(r.salvataggio); } catch (e) { err(e.message); } }; sh.append(b3);
        const b4 = E('button', 'btn sec', 'Esci dall\'account'); b4.onclick = async () => { try { await salvaCloud(true); await api('esci', {}); } catch (e) {} A = null; lput('affinity-acc', 'null'); aggiornaMenu(); close(); }; sh.append(b4);
        const b5 = E('button', 'btn sec', 'Chiudi'); b5.onclick = close; sh.append(b5); return;
      }
      sh.append(E('h3', null, 'Account Allusive'), E('p', 'sub', 'Crea il tuo profilo permanente: nome, nickname e progressi restano tuoi su ogni dispositivo.'));
      const tabs = E('div', 'tabs'), tR = E('button', 'on', 'Registrati'), tA = E('button', null, 'Accedi'); tabs.append(tR, tA); sh.append(tabs);
      const box = E('div'); sh.append(box, msg);
      const vR = () => {
        box.replaceChildren(); const [a1, iNome] = campo('Il tuo nome', 'text', 'Es. Andrei', '', 'given-name'), [a2, iNick] = campo('Nickname (lo vedono gli altri)', 'text', 'es. andrei_x', '', 'username'), [a3, iMail] = campo('Email', 'email', 'nome@email.it', '', 'email'), [a4, iPw] = campo('Password (almeno 8 caratteri)', 'password', '', '', 'new-password');
        iNome.maxLength = 24; iNick.maxLength = 16; const hn = E('div', 'hint'); let tm = 0;
        iNick.oninput = () => { clearTimeout(tm); hn.className = 'hint'; hn.textContent = ''; const v = iNick.value.trim().toLowerCase(); if (v.length < 3) return; tm = setTimeout(async () => { try { const r = await api('nick?n=' + encodeURIComponent(v), null, true); hn.className = 'hint ' + (r.libero ? 'ok' : 'ko'); hn.textContent = r.libero ? 'Nickname libero ✓' : (r.motivo || 'Nickname già preso'); } catch (e) {} }, 400); };
        const b = E('button', 'btn', 'Crea account'); b.onclick = async () => { b.disabled = true; try { const r = await api('registra', { nome: iNome.value, nick: iNick.value, email: iMail.value, password: iPw.value }); await dopoAccesso(r, close); } catch (e) { err(e.message); } b.disabled = false; };
        box.append(a1, iNome, a2, iNick, hn, a3, iMail, a4, iPw, b); google(box);
      };
      const vA = () => {
        box.replaceChildren(); const [a1, iC] = campo('Email o nickname', 'text', '', '', 'username'), [a2, iPw] = campo('Password', 'password', '', '', 'current-password');
        const b = E('button', 'btn', 'Accedi'); b.onclick = async () => { b.disabled = true; try { const r = await api('entra', { chi: iC.value, password: iPw.value }); await dopoAccesso(r, close); } catch (e) { err(e.message); } b.disabled = false; };
        box.append(a1, iC, a2, iPw, b); google(box);
      };
      tR.onclick = () => { tR.className = 'on'; tA.className = ''; msg.textContent = ''; vR(); }; tA.onclick = () => { tA.className = 'on'; tR.className = ''; msg.textContent = ''; vA(); };
      vR(); const x = E('button', 'btn sec', 'Chiudi'); x.onclick = close; sh.append(x);
      sh.append(E('p', 'sub', 'Facebook e Apple arriveranno più avanti.')); sh.lastChild.style.cssText = 'text-align:center;margin-top:12px;font-size:13px';
    });
  }
  /* ---- Google ---- */
  let cfg = null;
  async function google(box) {
    try {
      if (!cfg) cfg = await (await fetch('/api/acc/config')).json();
      if (!cfg.google) return;
      box.append(E('div', 'sep', 'oppure')); const holder = E('div'); holder.style.cssText = 'display:flex;justify-content:center;min-height:44px'; box.append(holder);
      if (!window.google || !window.google.accounts) await new Promise((res, rej) => { const s = document.createElement('script'); s.src = 'https://accounts.google.com/gsi/client'; s.onload = res; s.onerror = rej; document.head.appendChild(s); });
      window.google.accounts.id.initialize({ client_id: cfg.google, callback: async (resp) => { try { const r = await api('google', { credential: resp.credential }); const bg = document.querySelector('.affSheetBg'); await dopoAccesso(r, () => bg && bg.remove()); } catch (e) { alert(e.message); } } });
      window.google.accounts.id.renderButton(holder, { theme: 'filled_black', size: 'large', text: 'continue_with', locale: 'it', shape: 'pill', width: 280 });
    } catch (e) {}
  }
  /* ---- menu e riga profilo ---- */
  function aggiornaMenu() {
    const dd = document.getElementById('uxDropdown'); if (!dd) return false;
    let b = dd.querySelector('[data-account]');
    if (!b) { b = document.createElement('button'); b.setAttribute('data-account', '1'); b.addEventListener('click', () => apri()); const rif = dd.querySelector('[data-condividi]') || dd.querySelector('.affClose'); dd.insertBefore(b, rif || null); }
    b.textContent = A && A.profilo ? '👤 ' + A.profilo.nome + ' · @' + A.profilo.nick : '👤 Crea account / Accedi';
    const bb = dd.querySelector('.ux-profile-row b'); if (bb && A && A.profilo) bb.textContent = A.profilo.nome;
    return true;
  }
  setInterval(aggiornaMenu, 1500);
  setInterval(() => { if (A && A.token && !document.hidden) salvaCloud(false); }, 180000);
  document.addEventListener('visibilitychange', () => { if (document.hidden) salvaCloud(false); });
  window.__affAccount = { apri, stato: () => A && A.profilo };
})();

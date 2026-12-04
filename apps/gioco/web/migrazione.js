// La vecchia pagina conservava la sessione in localStorage e la partita anche in IndexedDB.
function leggiVecchiaPartita() {
  return new Promise(resolve => {
    let chiusa = false;
    function completa(valore) {
      if (chiusa) return;
      chiusa = true;
      clearTimeout(timer);
      resolve(valore);
    }
    const timer = setTimeout(() => completa(null), 2000);
    const richiesta = indexedDB.open('AFFINITY_Persistent_V1');
    richiesta.onupgradeneeded = () => richiesta.transaction.abort();
    richiesta.onerror = richiesta.onblocked = () => completa(null);
    richiesta.onsuccess = () => {
      const db = richiesta.result;
      if (chiusa || !db.objectStoreNames.contains('kv')) { db.close(); completa(null); return; }
      const tx = db.transaction('kv');
      const voce = tx.objectStore('kv').get('affinity-mini-v1');
      voce.onsuccess = () => completa(voce.result);
      tx.oncomplete = tx.onabort = () => { db.close(); completa(null); };
    };
  });
}
window.allusiveMigrazione = (async () => {
  const archivio = localStorage;
  const fine = 'allusive-web-migrazione-1';
  if (archivio.getItem(fine)) return;
  const importa = (nome, dati) => {
    const chiave = 'flutter.' + nome;
    if (archivio.getItem(chiave) === null) archivio.setItem(chiave, JSON.stringify(JSON.stringify(dati)));
  };
  const lettura = testo => { try { return JSON.parse(testo); } catch { return null; } };
  const precedente = lettura(archivio.getItem('affinity-acc'));
  if (typeof precedente?.token === 'string' && precedente.token && precedente.profilo) {
    const {nick, codice, email} = precedente.profilo;
    if (archivio.getItem('flutter.affinity-account-v1') === null) {
      archivio.setItem('flutter.allusive-web-ripristino', 'true');
      importa('affinity-account-v1', {token: precedente.token, nick, codice, email});
    }
  }
  const nellaPagina = archivio.getItem('affinity-mini-v1');
  const partita = lettura(await leggiVecchiaPartita().catch(() => null)) || lettura(nellaPagina);
  if (partita && typeof partita.solved === 'object' && partita.solved) {
    const intero = n => Number.isSafeInteger(n) && n >= 0 ? n : 0;
    const risolti = Object.keys(partita.solved);
    importa('affinity-progressi-v1', {monete: intero(partita.coins), punti: intero(partita.xp),
      risolti, vittorie: risolti.length, partite: risolti.length, perfetti: intero(partita.perfect),
      tentativi: intero(partita.attempts), recenti: Array.isArray(partita.seen) ? partita.seen.slice(-60) : []});
  }
  archivio.setItem(fine, '1');
})().catch(() => {});

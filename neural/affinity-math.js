/* AFFINITY · Matematica: calcolo esatto in italiano (numeri in lettere o cifre). Non "indovina": calcola.
 * Risponde a: «quanto fa tre per sette», «12 + 30», «radice quadrata di 144», «il 20% di 150», «è primo 97?», «divisori di 36», «mcm di 12 e 18». */
(function (root, factory) { if (typeof module === 'object' && module.exports) module.exports = factory(); else root.AffinityMath = factory(); })(typeof self !== 'undefined' ? self : this, function () {
  'use strict';
  const U = { zero: 0, uno: 1, un: 1, una: 1, due: 2, tre: 3, tré: 3, quattro: 4, cinque: 5, sei: 6, sette: 7, otto: 8, nove: 9, dieci: 10, undici: 11, dodici: 12, tredici: 13, quattordici: 14, quindici: 15, sedici: 16, diciassette: 17, diciotto: 18, diciannove: 19 };
  const T = { venti: 20, trenta: 30, quaranta: 40, cinquanta: 50, sessanta: 60, settanta: 70, ottanta: 80, novanta: 90 };
  const stem = k => k.slice(0, -1);
  function below100(s) {
    if (s in U) return U[s]; if (s in T) return T[s];
    for (const [k, v] of Object.entries(T)) { for (const st of [k, stem(k)]) { if (s.startsWith(st)) { const r = s.slice(st.length); if (r in U && U[r] >= 1 && U[r] <= 9) return v + U[r]; } } }
    return null;
  }
  function below1000(s) {
    if (!s) return 0; const b = below100(s); if (b !== null) return b;
    const i = s.indexOf('cent'); if (i < 0) return null;
    let m = 1; if (i > 0) { m = U[s.slice(0, i)]; if (m === undefined || m < 2) return null; }
    let r = s.slice(i + 4);
    const rest = (r === '' || r === 'o') ? 0 : (below100(r) ?? (r.startsWith('o') ? below100(r.slice(1)) : null)); if (rest === null) return null; return m * 100 + rest;
  }
  /** "centoventitré" -> 123, "tremilaquattrocento" -> 3400, "due milioni" -> 2000000; null se non è un numero */
  function wordsToInt(str) {
    let s = String(str).toLowerCase().replace(/[^a-zàèéìòù]/g, ''); if (!s) return null; if (s === 'zero') return 0;
    let total = 0; let m = s.match(/^(.*?)(milioni|milione)(.*)$/);
    if (m) { const a = m[1] === '' ? 1 : (below1000(m[1]) ?? null); if (a === null) return null; total += a * 1e6; s = m[3]; }
    m = s.match(/^(.*?)(mila|mille)(.*)$/);
    if (m) { const a = m[1] === '' ? 1 : (m[2] === 'mille' ? null : below1000(m[1])); if (a === null) return null; total += a * 1000; s = m[3]; }
    if (s) { const r = below1000(s); if (r === null) return null; total += r; }
    return total;
  }
  const UW = ['zero', 'uno', 'due', 'tre', 'quattro', 'cinque', 'sei', 'sette', 'otto', 'nove', 'dieci', 'undici', 'dodici', 'tredici', 'quattordici', 'quindici', 'sedici', 'diciassette', 'diciotto', 'diciannove'];
  const TW = ['', '', 'venti', 'trenta', 'quaranta', 'cinquanta', 'sessanta', 'settanta', 'ottanta', 'novanta'];
  function w100(n) { if (n < 20) return UW[n]; let t = TW[Math.floor(n / 10)], u = n % 10; if (!u) return t; if (u === 1 || u === 8) t = t.slice(0, -1); return t + (u === 3 ? 'tré' : UW[u]); }
  function w1000(n) { if (n < 100) return w100(n); const c = Math.floor(n / 100), r = n % 100; let h = (c === 1 ? '' : UW[c]) + 'cento'; if (r >= 80 && r < 90) h = h.slice(0, -1); return h + (r ? w100(r) : ''); }
  function intToWords(n) {
    if (!Number.isInteger(n) || Math.abs(n) > 999999999999) return String(n); if (n < 0) return 'meno ' + intToWords(-n); if (n === 0) return 'zero';
    let out = ''; const mi = Math.floor(n / 1e6), th = Math.floor((n % 1e6) / 1000), r = n % 1000;
    if (mi) out += mi === 1 ? 'un milione ' : intToWords(mi) + ' milioni ';
    if (th) out += th === 1 ? 'mille' : w1000(th) + 'mila'; if (r) out += (th ? '' : '') + w1000(r);
    return out.trim().replace(/\s+/g, ' ');
  }
  const fmt = n => Number.isInteger(n) ? String(n).replace(/\B(?=(\d{3})+(?!\d))/g, '.') : String(+n.toFixed(6)).replace('.', ',');
  const say = n => Number.isInteger(n) && Math.abs(n) < 1e12 ? fmt(n) + ' (' + intToWords(n) + ')' : fmt(n);
  /** estrae i numeri (cifre o lettere) nell'ordine in cui compaiono */
  function numbers(q) {
    const out = [], re = /\d+(?:[.,]\d+)?|[a-zàèéìòù]+/gi; let m;
    const toks = []; while ((m = re.exec(q))) toks.push(m[0]);
    for (let i = 0; i < toks.length; i++) {
      const t = toks[i]; if (/^\d/.test(t)) { out.push({ v: parseFloat(t.replace(/\./g, '').replace(',', '.')), i }); continue; }
      let best = null; for (let j = Math.min(toks.length, i + 4); j > i; j--) { const v = wordsToInt(toks.slice(i, j).join('')); if (v !== null && !/^\d/.test(toks[i])) { best = { v, i, j }; break; } }
      if (best && !['un', 'una', 'uno', 'tre', 'sei', 'otto', 'nove'].includes(t) || (best && toks.length <= 8)) { out.push({ v: best.v, i }); i = best.j - 1; }
    }
    return out.map(x => x.v);
  }
  const gcd = (a, b) => b ? gcd(b, a % b) : Math.abs(a), lcm = (a, b) => Math.abs(a * b) / gcd(a, b);
  const isPrime = n => { if (n < 2) return false; for (let i = 2; i * i <= n; i++) if (n % i === 0) return false; return true; };
  const divisors = n => { const d = []; for (let i = 1; i * i <= n; i++) if (n % i === 0) { d.push(i); if (i * i !== n) d.push(n / i); } return d.sort((a, b) => a - b); };
  function factors(n) { const f = []; for (let p = 2; p * p <= n; p++) while (n % p === 0) { f.push(p); n /= p; } if (n > 1) f.push(n); return f; }
  /** Restituisce {text, kind} oppure null se la domanda non è matematica */
  function answer(q) {
    const s = String(q).toLowerCase().replace(/[?!]+$/, '').trim(); const nums = numbers(s); if (!nums.length) return null;
    const a = nums[0], b = nums[1];
    let m;
    if ((m = s.match(/(\d+(?:[.,]\d+)?|[a-zà-ù]+)\s*(?:%|per ?cento)\s*di/)) && nums.length >= 2) { const p = nums[0], x = nums[1]; return { kind: 'percentuale', text: 'Il ' + fmt(p) + '% di ' + fmt(x) + ' è ' + fmt(p * x / 100) + '.' }; }
    if (/radice quadrata|radice di/.test(s) && a >= 0) { const r = Math.sqrt(a); return { kind: 'radice', text: 'La radice quadrata di ' + fmt(a) + ' è ' + fmt(+r.toFixed(6)) + (Number.isInteger(r) ? ' (' + intToWords(r) + ')' : ', circa') + '.' }; }
    if (/al quadrato|quadrato di/.test(s)) return { kind: 'potenza', text: fmt(a) + ' al quadrato fa ' + say(a * a) + '.' };
    if (/al cubo|cubo di/.test(s)) return { kind: 'potenza', text: fmt(a) + ' al cubo fa ' + say(a * a * a) + '.' };
    if (/\b(primo|numero primo)\b/.test(s) && Number.isInteger(a)) return { kind: 'primo', text: fmt(a) + (isPrime(a) ? ' è un numero primo.' : ' non è un numero primo' + (a > 1 ? ': ' + factors(a).join(' × ') + '.' : '.')) };
    if (/divisori/.test(s) && a > 0) return { kind: 'divisori', text: 'I divisori di ' + fmt(a) + ' sono: ' + divisors(a).join(', ') + '.' };
    if (/fattori|scomponi|scomposizione/.test(s) && a > 1) return { kind: 'fattori', text: fmt(a) + ' = ' + factors(a).join(' × ') + '.' };
    if (/\b(mcd|massimo comune divisore)\b/.test(s) && b !== undefined) return { kind: 'mcd', text: 'Il massimo comune divisore di ' + fmt(a) + ' e ' + fmt(b) + ' è ' + gcd(a, b) + '.' };
    if (/\b(mcm|minimo comune multiplo)\b/.test(s) && b !== undefined) return { kind: 'mcm', text: 'Il minimo comune multiplo di ' + fmt(a) + ' e ' + fmt(b) + ' è ' + lcm(a, b) + '.' };
    if (/pari o dispari|è pari|è dispari/.test(s) && Number.isInteger(a)) return { kind: 'pari', text: fmt(a) + (a % 2 ? ' è dispari.' : ' è pari.') };
    if (b === undefined) { if (/in lettere|come si scrive/.test(s) && Number.isInteger(a)) return { kind: 'lettere', text: fmt(a) + ' si scrive «' + intToWords(a) + '».' }; return null; }
    let r = null, op = '';
    if (/\b(più|piu|somma|aggiungi)\b|\+/.test(s)) { r = a + b; op = ' + '; }
    else if (/\b(meno|sottrai|differenza)\b|[-−–]/.test(s)) { r = a - b; op = ' − '; }
    else if (/\b(per|moltiplicato|volte|prodotto)\b|[x×*]/.test(s)) { r = a * b; op = ' × '; }
    else if (/\b(diviso|fratto|diviso per)\b|[\/÷:]/.test(s)) { if (b === 0) return { kind: 'divisione', text: 'Non si può dividere per zero.' }; r = a / b; op = ' ÷ '; }
    else if (/\b(elevato|alla|potenza)\b|\^/.test(s)) { r = Math.pow(a, b); op = ' ^ '; }
    if (r === null) return null;
    return { kind: 'operazione', text: fmt(a) + op + fmt(b) + ' = ' + say(+r.toFixed(6)) + '.' };
  }
  return { answer, wordsToInt, intToWords, numbers, isPrime, divisors, factors, version: '0.1.0' };
});

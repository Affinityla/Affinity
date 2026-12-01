// Chiamate a RunPod con riserva (1/12/2026). Il server usa la REST API v2 (api.runpod.io/v2, la v1 è stata spenta il 15/11/2026).
// Se la v2 risponde 404 (percorso che RunPod non riconosce), si passa alla GraphQL di RunPod, che esiste da anni,
// e si restituisce una risposta con la stessa forma della v2: così il resto del server non cambia.
// Con la GraphQL non si possono correggere porte/variabili/comando del pod (PATCH): si risponde 501 e si salta quel passo.

const GQL = "https://api.runpod.io/graphql";
const json = (o, st = 200) => new Response(JSON.stringify(o), { status: st, headers: { "content-type": "application/json" } });

async function gql(chiama, chiave, query) {
  const r = await chiama(GQL + "?api_key=" + encodeURIComponent(chiave), {
    method: "POST", headers: { "content-type": "application/json", authorization: "Bearer " + chiave },
    body: JSON.stringify({ query }), signal: AbortSignal.timeout(15000),
  });
  const j = await r.json().catch(() => ({}));
  if (!r.ok || (j.errors && j.errors.length)) throw new Error("GraphQL RunPod " + r.status + ": " + JSON.stringify(j.errors || j).slice(0, 300));
  return j.data;
}
// pod della GraphQL nella forma della v2
function comeV2(p) {
  return { id: p.id, name: p.name, status: p.desiredStatus === "RUNNING" ? "RUNNING" : p.desiredStatus || "EXITED",
    desiredStatus: p.desiredStatus, gpu: { displayName: (p.machine && p.machine.gpuDisplayName) || "" }, gpuCount: p.gpuCount,
    lastStartedAt: p.lastStatusChange || null, viaGraphql: true };
}
const CAMPI = "id name desiredStatus gpuCount lastStatusChange machine { gpuDisplayName }";
const idSicuro = (id) => String(id || "").replace(/[^a-zA-Z0-9]/g, "").slice(0, 40);

async function viaGraphql(chiama, chiave, url, opz) {
  const u = new URL(url), parti = u.pathname.split("/").filter(Boolean); // ["v2","pods",id?,"action"?]
  const metodo = (opz && opz.method) || "GET", id = idSicuro(parti[2]);
  if (parti.length === 2 && metodo === "GET") {
    const d = await gql(chiama, chiave, `query { myself { pods { ${CAMPI} } } }`);
    return json({ pods: ((d.myself && d.myself.pods) || []).map(comeV2) });
  }
  if (parti.length === 3 && metodo === "GET") {
    const d = await gql(chiama, chiave, `query { pod(input: { podId: "${id}" }) { ${CAMPI} } }`);
    return d.pod ? json(comeV2(d.pod)) : json({ title: "Not Found", detail: "The requested Pod does not exist." }, 404);
  }
  if (parti.length === 3 && metodo === "PATCH") return json({ title: "Not Implemented", detail: "Impostazioni del pod non modificabili dalla GraphQL." }, 501);
  if (parti.length === 4 && parti[3] === "action" && metodo === "POST") {
    let azione = "start"; try { azione = JSON.parse(opz.body || "{}").action || "start"; } catch (e) {}
    const avvia = () => gql(chiama, chiave, `mutation { podResume(input: { podId: "${id}", gpuCount: 1 }) { id desiredStatus } }`);
    const ferma = () => gql(chiama, chiave, `mutation { podStop(input: { podId: "${id}" }) { id desiredStatus } }`);
    if (azione === "start") await avvia();
    else if (azione === "stop") await ferma();
    else if (azione === "restart") { await ferma(); await avvia(); }
    else return json({ title: "Bad Request", detail: "Azione non disponibile dalla GraphQL: " + azione }, 400);
    return json({ ok: true, viaGraphql: true });
  }
  return null;
}

// Da usare al posto di fetch per tutte le chiamate a https://api.runpod.io/v2/pods…
export async function runpodFetch(url, opz = {}, chiama = fetch) {
  let r = null, errore = null;
  try { r = await chiama(url, opz); } catch (e) { errore = e; }
  if (r && r.status !== 404) return r;
  const chiave = String((opz.headers && (opz.headers.authorization || opz.headers.Authorization)) || "").replace(/^Bearer\s+/i, "");
  if (!chiave) { if (errore) throw errore; return r; }
  try {
    const g = await viaGraphql(chiama, chiave, url, opz);
    if (g) return g;
  } catch (e) {
    // anche la GraphQL non va: si mostra la risposta della v2 (o l'errore di rete) insieme a quella della GraphQL
    const prima = r ? `v2 ${r.status}: ${(await r.clone().text().catch(() => "")).slice(0, 200)}` : String(errore);
    return json({ title: "RunPod non raggiungibile", detail: prima + " · " + String(e.message || e) }, r ? r.status : 502);
  }
  if (errore) throw errore;
  return r;
}

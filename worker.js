import { DurableObject } from "cloudflare:workers";
const TOKEN = "9EY4DA-hObtHiWN_nQqaxq24olHfLHMU";
export class Raccolta extends DurableObject {
  async fetch(req) {
    if (req.method === "POST") {
      const b = await req.text();
      let j; try { j = JSON.parse(b); } catch (e) { return new Response("json", { status: 400 }); }
      const dev = String(j.dispositivo || "x").replace(/[^\w-]/g, "").slice(0, 40) || "x";
      await this.ctx.storage.put("r:" + dev, { ricevuto: new Date().toISOString(), dati: j });
      return new Response("ok");
    }
    const m = await this.ctx.storage.list({ prefix: "r:" });
    return Response.json(Object.fromEntries(m));
  }
}
export default {
  async fetch(req, env) {
    const u = new URL(req.url);
    if (u.pathname === "/api/fb") {
      const stub = env.RACCOLTA.get(env.RACCOLTA.idFromName("principale"));
      if (req.method === "POST") {
        const len = +(req.headers.get("content-length") || 0);
        if (len > 1500000) return new Response("grande", { status: 413 });
        return stub.fetch(req);
      }
      if (req.method === "GET" && u.searchParams.get("k") === TOKEN) return stub.fetch(req);
      return new Response("no", { status: 403 });
    }
    return env.ASSETS.fetch(req);
  },
};

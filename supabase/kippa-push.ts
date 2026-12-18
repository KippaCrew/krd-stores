// =====================================================================
//  KIPPA CREW — phone notification sender (Supabase Edge Function)
//
//  Name the function:  kippa-push
//  Then turn OFF "Verify JWT" (Enforce JWT verification) for it.
//
//  What it does
//  ------------
//  * {action:"init"}  -> creates this project's notification keys the first
//                        time (stored in your database) and returns the
//                        public key. Safe to call again; it never replaces keys.
//  * {action:"send"}  -> called only by your database (it must include the
//                        secret the database holds). Looks up the phones of the
//                        people listed and sends each one a notification.
//
//  Uses only standard Web Crypto (no add-on libraries), following the Web
//  Push standards: RFC 8291 (message encryption) and RFC 8292 (VAPID).
// =====================================================================

const SB_URL = (Deno.env.get("SUPABASE_URL") || "").replace(/\/+$/, "");
const SERVICE_KEY: string = (() => {
  try {
    const keys = JSON.parse(Deno.env.get("SUPABASE_SECRET_KEYS") || "");
    const k = keys.default || Object.values(keys)[0];
    if (k) return String(k);
  } catch (_) { /* fall back to the legacy key */ }
  return Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") || "";
})();
const FUNCTION_NAME = "kippa-push";

const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
function json(data: unknown, status = 200) {
  return new Response(JSON.stringify(data), { status, headers: { ...CORS, "Content-Type": "application/json" } });
}

// ---------- small helpers ----------
const enc = new TextEncoder();
function b64url(bytes: Uint8Array): string {
  let s = "";
  for (let i = 0; i < bytes.length; i++) s += String.fromCharCode(bytes[i]);
  return btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}
function unb64url(s: string): Uint8Array {
  s = s.replace(/-/g, "+").replace(/_/g, "/");
  while (s.length % 4) s += "=";
  const bin = atob(s), out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}
function concat(...parts: Uint8Array[]): Uint8Array {
  const out = new Uint8Array(parts.reduce((n, p) => n + p.length, 0));
  let o = 0;
  for (const p of parts) { out.set(p, o); o += p.length; }
  return out;
}
function randomHex(n: number): string {
  return Array.from(crypto.getRandomValues(new Uint8Array(n)), (b) => b.toString(16).padStart(2, "0")).join("");
}

// ---------- database (service key, server side only) ----------
function dbHeaders(extra: Record<string, string> = {}) {
  const h: Record<string, string> = { apikey: SERVICE_KEY, "Content-Type": "application/json", ...extra };
  if (SERVICE_KEY.startsWith("eyJ")) h.Authorization = "Bearer " + SERVICE_KEY;
  return h;
}
async function db(path: string, init: RequestInit = {}) {
  const res = await fetch(SB_URL + "/rest/v1/" + path, { ...init, headers: dbHeaders((init.headers as Record<string, string>) || {}) });
  if (!res.ok) throw new Error("Database error " + res.status + ": " + (await res.text()).slice(0, 200));
  const t = await res.text();
  return t ? JSON.parse(t) : null;
}
async function getSettings(keys: string[]): Promise<Record<string, string>> {
  const rows = await db("settings?select=key,value&key=in.(" + keys.join(",") + ")");
  const out: Record<string, string> = {};
  for (const r of rows || []) out[r.key] = r.value || "";
  return out;
}
async function putSettings(values: Record<string, string>) {
  await db("settings", {
    method: "POST",
    headers: { Prefer: "resolution=merge-duplicates,return=minimal" },
    body: JSON.stringify(Object.entries(values).map(([key, value]) => ({ key, value }))),
  });
}

// ---------- VAPID (RFC 8292) ----------
async function createVapidKeys() {
  const pair = await crypto.subtle.generateKey({ name: "ECDSA", namedCurve: "P-256" }, true, ["sign", "verify"]);
  const pub = new Uint8Array(await crypto.subtle.exportKey("raw", pair.publicKey));
  const jwk = await crypto.subtle.exportKey("jwk", pair.privateKey);
  return { publicKey: b64url(pub), privateJwk: JSON.stringify({ kty: jwk.kty, crv: jwk.crv, x: jwk.x, y: jwk.y, d: jwk.d }) };
}
async function vapidAuth(endpoint: string, publicKey: string, privateJwk: string, subject: string) {
  const key = await crypto.subtle.importKey("jwk", JSON.parse(privateJwk), { name: "ECDSA", namedCurve: "P-256" }, false, ["sign"]);
  const header = b64url(enc.encode(JSON.stringify({ typ: "JWT", alg: "ES256" })));
  const claims = b64url(enc.encode(JSON.stringify({
    aud: new URL(endpoint).origin,
    exp: Math.floor(Date.now() / 1000) + 12 * 3600,
    sub: subject,
  })));
  const unsigned = header + "." + claims;
  const sig = new Uint8Array(await crypto.subtle.sign({ name: "ECDSA", hash: "SHA-256" }, key, enc.encode(unsigned)));
  return "vapid t=" + unsigned + "." + b64url(sig) + ", k=" + publicKey;
}

// ---------- message encryption (RFC 8291, aes128gcm) ----------
async function hkdf(salt: Uint8Array, ikm: Uint8Array, info: Uint8Array, bytes: number) {
  const key = await crypto.subtle.importKey("raw", ikm, "HKDF", false, ["deriveBits"]);
  return new Uint8Array(await crypto.subtle.deriveBits({ name: "HKDF", hash: "SHA-256", salt, info }, key, bytes * 8));
}
export async function encryptPayload(p256dh: string, authSecret: string, plaintext: Uint8Array) {
  const uaPublic = unb64url(p256dh), auth = unb64url(authSecret);
  const uaKey = await crypto.subtle.importKey("raw", uaPublic, { name: "ECDH", namedCurve: "P-256" }, false, []);
  const local = await crypto.subtle.generateKey({ name: "ECDH", namedCurve: "P-256" }, true, ["deriveBits"]);
  const asPublic = new Uint8Array(await crypto.subtle.exportKey("raw", local.publicKey));
  const ecdhSecret = new Uint8Array(await crypto.subtle.deriveBits({ name: "ECDH", public: uaKey }, local.privateKey, 256));
  const ikm = await hkdf(auth, ecdhSecret, concat(enc.encode("WebPush: info\0"), uaPublic, asPublic), 32);
  const salt = crypto.getRandomValues(new Uint8Array(16));
  const cek = await hkdf(salt, ikm, enc.encode("Content-Encoding: aes128gcm\0"), 16);
  const nonce = await hkdf(salt, ikm, enc.encode("Content-Encoding: nonce\0"), 12);
  const aes = await crypto.subtle.importKey("raw", cek, "AES-GCM", false, ["encrypt"]);
  const record = concat(plaintext, new Uint8Array([2]));     // single, final record
  const cipher = new Uint8Array(await crypto.subtle.encrypt({ name: "AES-GCM", iv: nonce }, aes, record));
  const rs = new Uint8Array([0, 0, 16, 0]);                    // record size 4096
  return concat(salt, rs, new Uint8Array([asPublic.length]), asPublic, cipher);
}

async function sendOne(sub: { endpoint: string; p256dh: string; auth: string }, payload: string,
                       keys: { publicKey: string; privateJwk: string; subject: string }, urgent: boolean) {
  const body = await encryptPayload(sub.p256dh, sub.auth, enc.encode(payload));
  const res = await fetch(sub.endpoint, {
    method: "POST",
    headers: {
      Authorization: await vapidAuth(sub.endpoint, keys.publicKey, keys.privateJwk, keys.subject),
      "Content-Encoding": "aes128gcm",
      "Content-Type": "application/octet-stream",
      TTL: "86400",
      Urgency: urgent ? "high" : "normal",
    },
    body,
  });
  return res.status;
}

// ---------- handlers ----------
async function init() {
  const s = await getSettings(["vapid_public", "vapid_private", "push_secret", "push_url"]);
  const updates: Record<string, string> = {};
  if (!s.vapid_public || !s.vapid_private) {
    const k = await createVapidKeys();
    updates.vapid_public = k.publicKey; updates.vapid_private = k.privateJwk;
    s.vapid_public = k.publicKey;
  }
  if (!s.push_secret) updates.push_secret = randomHex(32);
  const url = SB_URL + "/functions/v1/" + FUNCTION_NAME;
  if (s.push_url !== url) updates.push_url = url;
  if (Object.keys(updates).length) await putSettings(updates);
  return json({ ok: true, publicKey: s.vapid_public });
}

async function send(msg: any) {
  const s = await getSettings(["vapid_public", "vapid_private", "push_secret", "alert_email", "app_url"]);
  if (!s.push_secret || msg.secret !== s.push_secret) return json({ ok: false, error: "Not allowed" }, 403);
  const ids: string[] = (Array.isArray(msg.recipients) ? msg.recipients : []).filter((x: string) => /^[0-9a-f-]{36}$/i.test(x));
  if (!ids.length) return json({ ok: true, sent: 0 });
  const subs = await db("push_subscriptions?select=id,endpoint,p256dh,auth&staff_id=in.(" + ids.join(",") + ")");
  const subject = s.alert_email && s.alert_email.includes("@") ? "mailto:" + s.alert_email.split(",")[0].trim()
                : (s.app_url && s.app_url.startsWith("https://") ? s.app_url : SB_URL);
  const keys = { publicKey: s.vapid_public, privateJwk: s.vapid_private, subject };
  const payload = JSON.stringify({
    title: String(msg.title || "Kippa Crew").slice(0, 80),
    body: String(msg.body || "").slice(0, 240),
    url: String(msg.url || "#/"),
    tag: String(msg.tag || "kippa"),
    urgent: !!msg.urgent,
  });
  const gone: number[] = [];
  let sent = 0;
  await Promise.all((subs || []).map(async (sub: any) => {
    try {
      const status = await sendOne(sub, payload, keys, !!msg.urgent);
      if (status === 404 || status === 410) gone.push(sub.id);          // phone unsubscribed / app removed
      else if (status >= 200 && status < 300) sent++;
    } catch (_) { /* one bad phone shouldn't stop the rest */ }
  }));
  if (gone.length) await db("push_subscriptions?id=in.(" + gone.join(",") + ")", { method: "DELETE" });
  return json({ ok: true, sent, removed: gone.length });
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: CORS });
  if (req.method !== "POST") return json({ ok: false, error: "POST only" }, 405);
  if (!SB_URL || !SERVICE_KEY) return json({ ok: false, error: "Function is missing its Supabase settings" }, 500);
  try {
    const msg = await req.json();
    if (msg.action === "init") return await init();
    if (msg.action === "send") return await send(msg);
    return json({ ok: false, error: "Unknown action" }, 400);
  } catch (e) {
    return json({ ok: false, error: String((e as Error).message || e) }, 500);
  }
});

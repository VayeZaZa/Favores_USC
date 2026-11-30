// Servidor gratuito de notificaciones push (Cloudflare Workers).
// Hace lo mismo que backend/notificaciones (Cloud Functions), sin el plan Blaze:
// la app crea la notificación en Firestore y luego llama a POST /notificar con
// su ID token; el Worker comprueba que quien llama es el emisor y envía el push
// por FCM a los dispositivos del destinatario.
//
// Secretos (wrangler secret put): FIREBASE_SA = JSON de la cuenta de servicio.
// Variable (wrangler.toml): PROJECT_ID.

const TIPOS = ["favor", "objeto", "chat", "solicitud", "insignia"];
const JWKS_URL =
  "https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com";

let jwksCache = { keys: null, hasta: 0 };
let accesoCache = { token: null, hasta: 0 };

const b64url = {
  encode: (bytes) =>
    btoa(String.fromCharCode(...new Uint8Array(bytes)))
      .replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, ""),
  decode: (txt) => {
    const s = atob(txt.replace(/-/g, "+").replace(/_/g, "/") + "===".slice((txt.length + 3) % 4));
    return Uint8Array.from(s, (c) => c.charCodeAt(0));
  },
};
const json64 = (obj) => b64url.encode(new TextEncoder().encode(JSON.stringify(obj)));
const respuesta = (status, cuerpo) =>
  new Response(JSON.stringify(cuerpo), { status, headers: { "Content-Type": "application/json" } });

// ---------- Verificación del ID token de Firebase Auth ----------
async function clavesPublicas() {
  if (jwksCache.keys && Date.now() < jwksCache.hasta) return jwksCache.keys;
  const r = await fetch(JWKS_URL);
  const edad = Number((r.headers.get("cache-control") || "").match(/max-age=(\d+)/)?.[1] || 3600);
  jwksCache = { keys: (await r.json()).keys, hasta: Date.now() + edad * 1000 };
  return jwksCache.keys;
}

async function verificarIdToken(token, proyecto) {
  const partes = token.split(".");
  if (partes.length !== 3) throw new Error("token");
  const cabecera = JSON.parse(new TextDecoder().decode(b64url.decode(partes[0])));
  const datos = JSON.parse(new TextDecoder().decode(b64url.decode(partes[1])));
  const jwk = (await clavesPublicas()).find((k) => k.kid === cabecera.kid);
  if (cabecera.alg !== "RS256" || !jwk) throw new Error("token");
  const clave = await crypto.subtle.importKey(
    "jwk", jwk, { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["verify"]);
  const ok = await crypto.subtle.verify(
    "RSASSA-PKCS1-v1_5", clave, b64url.decode(partes[2]),
    new TextEncoder().encode(`${partes[0]}.${partes[1]}`));
  const ahora = Math.floor(Date.now() / 1000);
  if (!ok || datos.aud !== proyecto ||
      datos.iss !== `https://securetoken.google.com/${proyecto}` ||
      !(datos.exp > ahora) || !(datos.iat <= ahora + 300) ||
      typeof datos.sub !== "string" || !datos.sub) throw new Error("token");
  return datos.sub;
}

// ---------- Acceso a Google con la cuenta de servicio ----------
async function tokenAcceso(env) {
  if (accesoCache.token && Date.now() < accesoCache.hasta) return accesoCache.token;
  const sa = JSON.parse(env.FIREBASE_SA);
  const ahora = Math.floor(Date.now() / 1000);
  const sinFirma = `${json64({ alg: "RS256", typ: "JWT" })}.${json64({
    iss: sa.client_email,
    scope: "https://www.googleapis.com/auth/datastore https://www.googleapis.com/auth/firebase.messaging",
    aud: "https://oauth2.googleapis.com/token", iat: ahora, exp: ahora + 3600,
  })}`;
  const pem = sa.private_key.replace(/-----[^-]+-----/g, "").replace(/\s+/g, "");
  const clave = await crypto.subtle.importKey(
    "pkcs8", b64url.decode(pem.replace(/\+/g, "-").replace(/\//g, "_")),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["sign"]);
  const firma = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5", clave, new TextEncoder().encode(sinFirma));
  const r = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion: `${sinFirma}.${b64url.encode(firma)}`,
    }),
  });
  if (!r.ok) throw new Error("No se obtuvo acceso a Google");
  const j = await r.json();
  accesoCache = { token: j.access_token, hasta: Date.now() + (j.expires_in - 120) * 1000 };
  return accesoCache.token;
}

// ---------- Firestore REST ----------
const valor = (v) => v?.stringValue ?? v?.booleanValue ?? v?.integerValue;

function valido(id, n) {
  const identificador = (v) => typeof v === "string" && v.length > 0 &&
    v.length <= 128 && !v.includes("/") && v !== "." && v !== "..";
  return identificador(id) && identificador(n.idDestinatario) &&
    identificador(n.idEmisor) && identificador(n.idReferencia) &&
    TIPOS.includes(n.tipo) &&
    typeof n.titulo === "string" && n.titulo.length > 0 && n.titulo.length <= 200 &&
    typeof n.mensaje === "string" && n.mensaje.length <= 1000;
}

async function notificar(env, uid, id) {
  const acceso = await tokenAcceso(env);
  const base = `https://firestore.googleapis.com/v1/projects/${env.PROJECT_ID}/databases/(default)/documents`;
  const cab = { Authorization: `Bearer ${acceso}`, "Content-Type": "application/json" };

  const rDoc = await fetch(`${base}/notificaciones/${encodeURIComponent(id)}`, { headers: cab });
  if (rDoc.status === 404) return respuesta(404, { error: "no existe" });
  if (!rDoc.ok) throw new Error("Firestore");
  const f = (await rDoc.json()).fields || {};
  const n = Object.fromEntries(
    ["idDestinatario", "idEmisor", "idReferencia", "tipo", "titulo", "mensaje"]
      .map((k) => [k, valor(f[k])]));
  // Solo quien creó la notificación puede pedir su envío, y una sola vez.
  if (n.idEmisor !== uid) return respuesta(403, { error: "no autorizado" });
  if (!valido(id, n)) return respuesta(400, { error: "inválida" });
  if (valor(f.pushEnviado) === true) return respuesta(200, { enviados: 0, repetida: true });

  const rDisp = await fetch(
    `${base}/usuarios/${encodeURIComponent(n.idDestinatario)}/dispositivosPush?pageSize=20`,
    { headers: cab });
  const dispositivos = rDisp.ok ? (await rDisp.json()).documents || [] : [];

  let enviados = 0;
  for (const d of dispositivos) {
    const token = valor(d.fields?.token);
    if (!token) continue;
    const r = await fetch(
      `https://fcm.googleapis.com/v1/projects/${env.PROJECT_ID}/messages:send`, {
        method: "POST", headers: cab,
        body: JSON.stringify({ message: {
          token,
          notification: { title: n.titulo, body: n.mensaje },
          data: { idNotificacion: id, idDestinatario: n.idDestinatario,
            tipo: n.tipo, idReferencia: n.idReferencia },
          android: { priority: "HIGH", ttl: "86400s",
            notification: { channel_id: "favores_usc", icon: "ic_notificacion", tag: id } },
        } }),
      });
    if (r.ok) { enviados++; continue; }
    const err = await r.json().catch(() => ({}));
    const codigo = (err.error?.details || []).map((x) => x.errorCode).join(",");
    if (r.status === 404 || codigo.includes("UNREGISTERED") || codigo.includes("INVALID_ARGUMENT")) {
      // Token revocado o de otra instalación: se limpia el registro.
      await fetch(`https://firestore.googleapis.com/v1/${d.name}`, { method: "DELETE", headers: cab });
    }
  }

  await fetch(
    `${base}/notificaciones/${encodeURIComponent(id)}?updateMask.fieldPaths=pushEnviado`, {
      method: "PATCH", headers: cab,
      body: JSON.stringify({ fields: { pushEnviado: { booleanValue: true } } }),
    });
  return respuesta(200, { enviados });
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (request.method !== "POST" || url.pathname !== "/notificar") {
      return respuesta(404, { error: "ruta" });
    }
    let uid;
    try {
      const auth = request.headers.get("Authorization") || "";
      uid = await verificarIdToken(auth.replace(/^Bearer\s+/i, ""), env.PROJECT_ID);
    } catch (_) {
      return respuesta(401, { error: "sesión inválida" });
    }
    try {
      const { id } = await request.json();
      if (typeof id !== "string" || !id || id.length > 128 || id.includes("/")) {
        return respuesta(400, { error: "id" });
      }
      return await notificar(env, uid, id);
    } catch (_) {
      return respuesta(500, { error: "envío fallido" });
    }
  },
};

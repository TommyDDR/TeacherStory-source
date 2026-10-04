// Jetons de téléchargement et limites d'envoi.

// --- Jetons --------------------------------------------------------------------------
//
// Le lien d'un rapport dans l'issue est /report/<id>?t=<jeton>, jeton =
// HMAC-SHA256(DOWNLOAD_SECRET, id) en base64url. Sans le secret, impossible de
// fabriquer le lien d'un rapport ; changer le secret invalide tous les liens.

async function hmacKey(secret, usage) {
  return crypto.subtle.importKey("raw", new TextEncoder().encode(secret), { name: "HMAC", hash: "SHA-256" }, false, [usage]);
}

export async function signReportId(secret, id) {
  const key = await hmacKey(secret, "sign");
  const signature = await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(id));
  return toBase64Url(new Uint8Array(signature));
}

// Vérification par crypto.subtle.verify : comparaison en temps constant.
export async function verifyReportToken(secret, id, token) {
  if (typeof token !== "string" || !/^[A-Za-z0-9_-]{43}$/.test(token)) return false;
  const key = await hmacKey(secret, "verify");
  return crypto.subtle.verify("HMAC", key, fromBase64Url(token), new TextEncoder().encode(id));
}

function toBase64Url(bytes) {
  let binary = "";
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

function fromBase64Url(text) {
  const binary = atob(text.replace(/-/g, "+").replace(/_/g, "/"));
  return Uint8Array.from(binary, (c) => c.charCodeAt(0));
}

// --- Limites d'envoi ---------------------------------------------------------------
//
// Compteurs en KV des rapports ACCEPTÉS : par IP et par heure, et pour tout le
// monde par jour (garde-fou contre un spam venu de plusieurs IP, qui protège
// aussi le quota d'issues GitHub). Le KV n'est pas atomique : des envois
// simultanés peuvent dépasser la limite de quelques unités, d'où la limite de
// rafale (binding de rate limiting) en amont dans index.js.

const HOUR_SECONDS = 3600;
const DAY_SECONDS = 86400;
// Durée de vie des clés : un peu plus que leur fenêtre (60 s minimum en KV).
const KEY_TTL_MARGIN_SECONDS = 120;

function hourKey(ip, nowSeconds) {
  return `ip:${ip}:${Math.floor(nowSeconds / HOUR_SECONDS)}`;
}

function dayKey(nowSeconds) {
  return `day:${Math.floor(nowSeconds / DAY_SECONDS)}`;
}

// { allowed, retryAfter } : retryAfter = secondes jusqu'à la fin de la fenêtre
// pleine (pour l'en-tête Retry-After).
export async function checkUploadLimits(kv, ip, nowSeconds, limits) {
  const [perIp, perDay] = await Promise.all([kv.get(hourKey(ip, nowSeconds)), kv.get(dayKey(nowSeconds))]);
  if (Number(perIp) >= limits.perIpPerHour) {
    return { allowed: false, retryAfter: HOUR_SECONDS - (nowSeconds % HOUR_SECONDS) };
  }
  if (Number(perDay) >= limits.perDay) {
    return { allowed: false, retryAfter: DAY_SECONDS - (nowSeconds % DAY_SECONDS) };
  }
  return { allowed: true, retryAfter: 0 };
}

// Compte un rapport accepté. Une écriture KV en échec (quota du jour) ne fait
// pas échouer l'envoi : le rapport est déjà enregistré.
export async function recordUpload(kv, ip, nowSeconds) {
  const keys = [
    [hourKey(ip, nowSeconds), HOUR_SECONDS],
    [dayKey(nowSeconds), DAY_SECONDS],
  ];
  await Promise.all(
    keys.map(async ([key, window]) => {
      try {
        const count = Number(await kv.get(key)) + 1;
        await kv.put(key, String(count), { expirationTtl: window + KEY_TTL_MARGIN_SECONDS });
      } catch (error) {
        console.error(`Compteur ${key.split(":")[0]} non mis à jour : ${error}`);
      }
    }),
  );
}

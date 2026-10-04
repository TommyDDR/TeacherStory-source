// Worker des rapports de bug de Teacher Story (issue #1097).
//
//   POST /report        corps = le zip du rapport (application/zip, 10 Mo au
//                       plus), envoyé par le jeu ou le launcher. Le zip part
//                       dans le bucket R2 privé, une issue est créée dans le
//                       dépôt privé (label bug-joueur) avec un lien vers lui.
//                       201 {"ref": "..."} ; 4xx si la requête est refusée ;
//                       502 si GitHub ou R2 échoue (rien n'est gardé).
//   GET /report/<id>?t=<jeton>
//                       le zip, pour qui a le lien de l'issue (jeton HMAC).
//
// Aucun secret côté jeu : l'exe peut être extrait, il ne contient que
// l'adresse de ce Worker. Le jeton GitHub (Issues en écriture sur le seul dépôt
// privé) et le secret des liens sont des secrets du Worker. Mise en service :
// worker/README.md.

import {
  ReportError,
  buildIssueBody,
  buildIssueTitle,
  looksLikeZip,
  readReportJson,
  reportFileName,
  validateReport,
} from "./report.js";
import { checkUploadLimits, recordUpload, signReportId, verifyReportToken } from "./security.js";

const GITHUB_API = "https://api.github.com";
const REPORT_PATH = "/report";
const DOWNLOAD_PATH = /^\/report\/([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})$/;
// Préfixe des zips dans le bucket (cible de la règle de conservation). Pas
// d'export : le module principal d'un Worker n'exporte que des handlers.
const OBJECT_PREFIX = "reports/";

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (url.pathname === REPORT_PATH) {
      if (request.method !== "POST") return errorResponse(405, "method_not_allowed", { Allow: "POST" });
      return handleUpload(request, env, url);
    }
    const download = DOWNLOAD_PATH.exec(url.pathname);
    if (download) {
      if (request.method !== "GET") return errorResponse(405, "method_not_allowed", { Allow: "GET" });
      return handleDownload(env, download[1], url.searchParams.get("t"));
    }
    return errorResponse(404, "not_found");
  },
};

// --- Envoi -----------------------------------------------------------------------------

async function handleUpload(request, env, url) {
  if (!env.GITHUB_TOKEN || !env.DOWNLOAD_SECRET) {
    console.error("Secrets GITHUB_TOKEN ou DOWNLOAD_SECRET absents (worker/README.md)");
    return errorResponse(503, "not_configured");
  }
  const maxBytes = Number(env.MAX_REPORT_BYTES);
  const contentType = (request.headers.get("Content-Type") || "").split(";")[0].trim().toLowerCase();
  if (contentType !== "application/zip") return errorResponse(415, "zip_expected");

  // Taille contrôlée AVANT de lire le corps.
  const declared = request.headers.get("Content-Length");
  if (declared === null || !/^\d+$/.test(declared)) return errorResponse(411, "length_required");
  if (Number(declared) === 0) return errorResponse(400, "empty_body");
  if (Number(declared) > maxBytes) return errorResponse(413, "too_large");

  // Rafale (binding de rate limiting, compte chaque tentative), puis quotas
  // horaire par IP et journalier global (KV, rapports acceptés seulement).
  const ip = request.headers.get("CF-Connecting-IP") || "inconnue";
  if (env.UPLOAD_BURST) {
    const { success } = await env.UPLOAD_BURST.limit({ key: ip });
    if (!success) return errorResponse(429, "too_many_requests", { "Retry-After": "60" });
  }
  const nowSeconds = Math.floor(Date.now() / 1000);
  const limits = { perIpPerHour: Number(env.LIMIT_PER_IP_PER_HOUR), perDay: Number(env.LIMIT_PER_DAY) };
  const quota = await checkUploadLimits(env.RATE_LIMIT, ip, nowSeconds, limits);
  if (!quota.allowed) return errorResponse(429, "too_many_requests", { "Retry-After": String(quota.retryAfter) });

  const bytes = new Uint8Array(await request.arrayBuffer());
  if (bytes.length > maxBytes) return errorResponse(413, "too_large");
  if (!looksLikeZip(bytes)) return errorResponse(400, "not_a_zip");

  let report;
  try {
    report = validateReport(readReportJson(bytes));
  } catch (error) {
    if (error instanceof ReportError) return errorResponse(400, "invalid_report", {}, error.message);
    throw error;
  }

  const id = crypto.randomUUID();
  const ref = id.slice(0, 8);
  const key = `${OBJECT_PREFIX}${id}.zip`;
  const fileName = reportFileName(report);
  try {
    await env.REPORTS.put(key, bytes, {
      httpMetadata: { contentType: "application/zip" },
      customMetadata: { fileName, type: report.type, gameVersion: report.game_version },
    });
  } catch (error) {
    console.error(`Rapport ${ref} : enregistrement R2 impossible : ${error}`);
    return errorResponse(502, "storage_failed");
  }

  const token = await signReportId(env.DOWNLOAD_SECRET, id);
  const attachment = {
    fileName,
    url: `${url.origin}/report/${id}?t=${token}`,
    size: bytes.length,
    ref,
    retentionDays: env.REPORT_RETENTION_DAYS,
  };
  const issue = await createIssue(env, buildIssueTitle(report), buildIssueBody(report, attachment));
  if (issue === null) {
    // Sans issue, personne ne verrait le zip : on le retire, le joueur garde
    // le sien en local.
    await env.REPORTS.delete(key).catch(() => {});
    return errorResponse(502, "issue_failed");
  }

  await recordUpload(env.RATE_LIMIT, ip, nowSeconds);
  console.log(`Rapport ${ref} (${report.type}, ${bytes.length} octets) : issue #${issue}`);
  return jsonResponse(201, { ref });
}

// Numéro de l'issue créée, null en cas d'échec (détail dans les logs du Worker).
async function createIssue(env, title, body) {
  let response;
  try {
    response = await fetch(`${GITHUB_API}/repos/${env.GITHUB_REPO}/issues`, {
      method: "POST",
      headers: {
        Authorization: `Bearer ${env.GITHUB_TOKEN}`,
        Accept: "application/vnd.github+json",
        "X-GitHub-Api-Version": "2022-11-28",
        "User-Agent": "teacherstory-reports-worker",
        "Content-Type": "application/json",
      },
      body: JSON.stringify({ title, body, labels: [env.GITHUB_LABEL] }),
    });
  } catch (error) {
    console.error(`GitHub injoignable : ${error}`);
    return null;
  }
  if (response.status !== 201) {
    const detail = (await response.text().catch(() => "")).slice(0, 300);
    console.error(`Issue non créée : HTTP ${response.status} ${detail}`);
    return null;
  }
  const created = await response.json();
  return created.number;
}

// --- Téléchargement ----------------------------------------------------------------

async function handleDownload(env, id, token) {
  // Lien invalide et rapport absent répondent pareil : rien ne dit si l'id existe.
  if (!env.DOWNLOAD_SECRET) return errorResponse(503, "not_configured");
  if (!(await verifyReportToken(env.DOWNLOAD_SECRET, id, token))) return errorResponse(404, "not_found");
  const object = await env.REPORTS.get(`${OBJECT_PREFIX}${id}.zip`);
  if (object === null) return errorResponse(404, "not_found");

  const fileName = /^[0-9A-Za-z.-]{1,100}\.zip$/.test(object.customMetadata?.fileName || "") ? object.customMetadata.fileName : `${id}.zip`;
  return new Response(object.body, {
    status: 200,
    headers: {
      "Content-Type": "application/zip",
      "Content-Disposition": `attachment; filename="${fileName}"`,
      "Cache-Control": "private, no-store",
      "X-Content-Type-Options": "nosniff",
    },
  });
}

// --- Réponses ----------------------------------------------------------------------

function jsonResponse(status, data, headers = {}) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { "Content-Type": "application/json; charset=utf-8", "Cache-Control": "no-store", ...headers },
  });
}

// {"error": code} et, pour un rapport refusé, la raison (aide au débogage du
// client ; elle ne contient rien du rapport).
function errorResponse(status, code, headers = {}, detail = "") {
  return jsonResponse(status, detail ? { error: code, detail } : { error: code }, headers);
}

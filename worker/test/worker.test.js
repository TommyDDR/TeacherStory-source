// Tests du Worker complet : envoi, refus, échecs en aval, téléchargement.

import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import worker from "../src/index.js";
import { FakeRateLimiter, WORKER_ORIGIN, makeEnv, makeZip, mockGitHub, sampleReport, uploadRequest } from "./helpers.js";

async function upload(env, body, headers) {
  return worker.fetch(uploadRequest(body, headers), env);
}

// Lien du rapport tel qu'il figure dans le corps de l'issue.
function downloadLink(issueBody) {
  const match = /\((https:\/\/[^)\s]+\/report\/[^)\s]+)\)/.exec(issueBody);
  assert.ok(match, "lien de téléchargement dans l'issue");
  return match[1];
}

test("rapport accepté : zip dans R2, issue créée, compteurs, référence renvoyée", async () => {
  const env = makeEnv();
  const github = mockGitHub(201, 42);
  try {
    const zip = makeZip(sampleReport(), { "game.log": new Uint8Array([1, 2, 3]) });
    const response = await upload(env, zip);
    assert.equal(response.status, 201);
    const { ref } = await response.json();
    assert.match(ref, /^[0-9a-f]{8}$/);

    assert.equal(env.REPORTS.objects.size, 1);
    const [[key, object]] = [...env.REPORTS.objects];
    assert.match(key, /^reports\/[0-9a-f-]{36}\.zip$/);
    assert.ok(key.startsWith(`reports/${ref}`));
    assert.deepEqual(object.body, zip);
    assert.equal(object.customMetadata.fileName, "TeacherStory-player-0.2.0-20261003-215501.zip");

    assert.equal(github.calls.length, 1);
    const call = github.calls[0];
    assert.equal(call.url, "https://api.github.com/repos/TommyDDR/TeacherStory/issues");
    assert.equal(call.init.headers.Authorization, "Bearer github_pat_test");
    assert.ok(call.init.headers["User-Agent"], "User-Agent exigé par l'API GitHub");
    assert.deepEqual(call.body.labels, ["bug-joueur"]);
    assert.equal(call.body.title, "Le bouton Valider ne répond plus");
    assert.ok(call.body.body.includes(`Référence : \` ${ref} \``));
    assert.ok(downloadLink(call.body.body).startsWith(`${WORKER_ORIGIN}/report/`));

    const counters = [...env.RATE_LIMIT.values.entries()];
    assert.deepEqual(counters.map(([, value]) => value), ["1", "1"], "quota horaire de l'IP et quota du jour comptés");
    assert.ok(counters.some(([name]) => name.startsWith("ip:203.0.113.7:")));
    assert.ok([...env.RATE_LIMIT.ttls.values()].every((ttl) => ttl >= 3600));
  } finally {
    github.restore();
  }
});

test("zip créé par le tar.exe de Windows (comme BugReport_Create) : accepté", async () => {
  const env = makeEnv();
  const github = mockGitHub();
  try {
    const zip = new Uint8Array(readFileSync(new URL("./fixtures/tar-report.zip", import.meta.url)));
    const response = await upload(env, zip);
    assert.equal(response.status, 201);
    assert.equal(github.calls[0].body.title, "L’élève ne bouge plus");
    assert.ok(github.calls[0].body.body.includes("après un clic."));
  } finally {
    github.restore();
  }
});

test("lien de l'issue : télécharge le zip sous son nom ; jeton faux ou absent : 404", async () => {
  const env = makeEnv();
  const github = mockGitHub();
  try {
    const zip = makeZip(sampleReport());
    await upload(env, zip);
    const link = downloadLink(github.calls[0].body.body);

    const response = await worker.fetch(new Request(link), env);
    assert.equal(response.status, 200);
    assert.equal(response.headers.get("Content-Type"), "application/zip");
    assert.equal(response.headers.get("Content-Disposition"), 'attachment; filename="TeacherStory-player-0.2.0-20261003-215501.zip"');
    assert.match(response.headers.get("Cache-Control"), /no-store/);
    assert.deepEqual(new Uint8Array(await response.arrayBuffer()), zip);

    const url = new URL(link);
    const token = url.searchParams.get("t");
    const forged = token.slice(0, -1) + (token.endsWith("A") ? "B" : "A");
    for (const bad of [`${url.origin}${url.pathname}`, `${url.origin}${url.pathname}?t=${forged}`, `${url.origin}${url.pathname}?t=abc`]) {
      assert.equal((await worker.fetch(new Request(bad), env)).status, 404, bad);
    }
    const otherId = url.pathname.replace(/[0-9a-f]{4}$/, "0000");
    assert.equal((await worker.fetch(new Request(`${url.origin}${otherId}?t=${token}`), env)).status, 404, "jeton d'un autre rapport");
    const otherSecret = makeEnv({ REPORTS: env.REPORTS, DOWNLOAD_SECRET: "autre-secret" });
    assert.equal((await worker.fetch(new Request(link), otherSecret)).status, 404, "secret changé : anciens liens invalides");
  } finally {
    github.restore();
  }
});

test("rapport expiré (retiré de R2) : 404", async () => {
  const env = makeEnv();
  const github = mockGitHub();
  try {
    await upload(env, makeZip(sampleReport()));
    env.REPORTS.objects.clear();
    assert.equal((await worker.fetch(new Request(downloadLink(github.calls[0].body.body)), env)).status, 404);
  } finally {
    github.restore();
  }
});

test("requêtes refusées avant toute lecture : méthode, chemin, type, taille", async () => {
  const env = makeEnv();
  const github = mockGitHub();
  try {
    const zip = makeZip(sampleReport());
    assert.equal((await worker.fetch(new Request(`${WORKER_ORIGIN}/report`), env)).status, 405);
    assert.equal((await worker.fetch(new Request(`${WORKER_ORIGIN}/`), env)).status, 404);
    assert.equal((await worker.fetch(new Request(`${WORKER_ORIGIN}/autre`, { method: "POST", body: zip }), env)).status, 404);
    assert.equal((await upload(env, zip, { "Content-Type": "application/json" })).status, 415);
    assert.equal((await upload(env, new Uint8Array(0))).status, 400);

    const small = makeEnv({ MAX_REPORT_BYTES: "100" });
    assert.ok(zip.length > 100);
    assert.equal((await upload(small, zip)).status, 413, "Content-Length au-delà de la limite");

    assert.equal(github.calls.length, 0);
    assert.equal(env.REPORTS.objects.size + small.REPORTS.objects.size, 0);
  } finally {
    github.restore();
  }
});

test("contenu refusé : pas un zip, zip sans report.json, report.json invalide", async () => {
  const env = makeEnv();
  const github = mockGitHub();
  try {
    const cases = [
      ["pas un zip", new TextEncoder().encode("bonjour, je ne suis pas un zip"), "not_a_zip"],
      ["zip tronqué", makeZip(sampleReport()).slice(0, 40), "invalid_report"],
      ["zip sans report.json", makeZip(undefined, { "game.log": new Uint8Array([1]) }), "invalid_report"],
      ["report.json pas du JSON", makeZip("{ pas du json"), "invalid_report"],
      ["format inconnu", makeZip(sampleReport({ format: 2 })), "invalid_report"],
      ["type inconnu", makeZip(sampleReport({ type: "autre" })), "invalid_report"],
      ["signalement sans description", makeZip(sampleReport({ description: "  \r\n " })), "invalid_report"],
      ["fps non numérique", makeZip(sampleReport({ fps: "beaucoup" })), "invalid_report"],
      ["version trop longue", makeZip(sampleReport({ game_version: "9".repeat(500) })), "invalid_report"],
      ["report.json énorme", makeZip(sampleReport({ description: "x".repeat(70 * 1024) })), "invalid_report"],
    ];
    for (const [label, body, code] of cases) {
      const response = await upload(env, body);
      assert.equal(response.status, 400, label);
      assert.equal((await response.json()).error, code, label);
    }
    assert.equal(github.calls.length, 0);
    assert.equal(env.REPORTS.objects.size, 0);
    assert.equal(env.RATE_LIMIT.values.size, 0, "un refus ne consomme pas de quota");
  } finally {
    github.restore();
  }
});

test("quotas : 5 rapports par heure et par IP, 100 par jour pour tous, rafales", async () => {
  const github = mockGitHub();
  try {
    const env = makeEnv();
    const zip = makeZip(sampleReport());
    for (let i = 0; i < 5; i++) assert.equal((await upload(env, zip)).status, 201, `envoi ${i + 1}`);
    const refused = await upload(env, zip);
    assert.equal(refused.status, 429);
    assert.ok(Number(refused.headers.get("Retry-After")) > 0);
    assert.equal((await upload(env, zip, { "CF-Connecting-IP": "198.51.100.9" })).status, 201, "autre IP non bloquée");

    const daily = makeEnv({ LIMIT_PER_DAY: "2" });
    assert.equal((await upload(daily, zip, { "CF-Connecting-IP": "192.0.2.1" })).status, 201);
    assert.equal((await upload(daily, zip, { "CF-Connecting-IP": "192.0.2.2" })).status, 201);
    assert.equal((await upload(daily, zip, { "CF-Connecting-IP": "192.0.2.3" })).status, 429, "plafond du jour atteint");

    const burst = makeEnv({ UPLOAD_BURST: new FakeRateLimiter(1) });
    const notZip = new TextEncoder().encode("x");
    assert.equal((await upload(burst, notZip)).status, 400);
    assert.equal((await upload(burst, zip)).status, 429, "rafale : chaque tentative compte, même refusée");
  } finally {
    github.restore();
  }
});

test("GitHub en échec : zip retiré de R2, 502, quota non consommé", async () => {
  for (const status of [401, 500, "network"]) {
    const env = makeEnv();
    const github = mockGitHub(status);
    try {
      const response = await upload(env, makeZip(sampleReport()));
      assert.equal(response.status, 502, String(status));
      assert.equal(env.REPORTS.objects.size, 0, `R2 nettoyé (${status})`);
      assert.equal(env.RATE_LIMIT.values.size, 0);
    } finally {
      github.restore();
    }
  }
});

test("R2 en échec : 502, pas d'issue", async () => {
  const env = makeEnv();
  env.REPORTS.failPut = true;
  const github = mockGitHub();
  try {
    assert.equal((await upload(env, makeZip(sampleReport()))).status, 502);
    assert.equal(github.calls.length, 0);
  } finally {
    github.restore();
  }
});

test("secrets absents : 503 sans rien enregistrer", async () => {
  const github = mockGitHub();
  try {
    const env = makeEnv({ GITHUB_TOKEN: undefined });
    assert.equal((await upload(env, makeZip(sampleReport()))).status, 503);
    assert.equal(env.REPORTS.objects.size, 0);
    assert.equal(github.calls.length, 0);
  } finally {
    github.restore();
  }
});

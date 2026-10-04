// Outils des tests du Worker : rapport type, zip, environnement simulé (R2, KV,
// rate limiting) et API GitHub simulée.

import { strToU8, zipSync } from "fflate";

export const WORKER_ORIGIN = "https://teacherstory-reports.example.workers.dev";

// report.json tel que l'écrit BugReport_BuildJson, pour un signalement.
export function sampleReport(overrides = {}) {
  return {
    format: 1,
    type: "player",
    created_at: "2026-10-03T21:55:01+02:00",
    game_version: "0.2.0",
    launcher_version: "",
    os: "WIN_11 26200 X64",
    exit_code: null,
    message: "",
    description: "Le bouton Valider ne répond plus\r\naprès un clic droit.",
    contact: "Bob#1234",
    scene: "ecole",
    screen: "bilan",
    mission: "6e B, Maths, difficulte 2",
    course: "2/5",
    turn: "4/10",
    fps: 487,
    save_included: false,
    files: ["screenshot.png", "game.log"],
    ...overrides,
  };
}

// Zip contenant report.json (objet ou texte brut) et d'éventuels autres fichiers.
export function makeZip(report, extraFiles = {}) {
  const files = { ...extraFiles };
  if (report !== undefined) files["report.json"] = strToU8(typeof report === "string" ? report : JSON.stringify(report));
  return zipSync(files);
}

export function uploadRequest(body, headers = {}) {
  return new Request(`${WORKER_ORIGIN}/report`, {
    method: "POST",
    body,
    headers: {
      "Content-Type": "application/zip",
      "Content-Length": String(body.length),
      "CF-Connecting-IP": "203.0.113.7",
      ...headers,
    },
  });
}

class FakeBucket {
  constructor() {
    this.objects = new Map();
    this.failPut = false;
  }
  async put(key, value, options) {
    if (this.failPut) throw new Error("R2 indisponible");
    this.objects.set(key, { body: new Uint8Array(value), ...options });
  }
  async get(key) {
    const object = this.objects.get(key);
    if (!object) return null;
    return { body: object.body, customMetadata: object.customMetadata, httpMetadata: object.httpMetadata };
  }
  async delete(key) {
    this.objects.delete(key);
  }
}

class FakeKv {
  constructor() {
    this.values = new Map();
    this.ttls = new Map();
  }
  async get(key) {
    return this.values.has(key) ? this.values.get(key) : null;
  }
  async put(key, value, options = {}) {
    this.values.set(key, value);
    this.ttls.set(key, options.expirationTtl);
  }
}

// Binding de rate limiting : $limit tentatives par clé.
class FakeRateLimiter {
  constructor(limit) {
    this.limit_ = limit;
    this.counts = new Map();
  }
  async limit({ key }) {
    const count = (this.counts.get(key) || 0) + 1;
    this.counts.set(key, count);
    return { success: count <= this.limit_ };
  }
}

export function makeEnv(overrides = {}) {
  return {
    GITHUB_REPO: "TommyDDR/TeacherStory",
    GITHUB_LABEL: "bug-joueur",
    GITHUB_TOKEN: "github_pat_test",
    DOWNLOAD_SECRET: "secret-de-test",
    MAX_REPORT_BYTES: "10485760",
    LIMIT_PER_IP_PER_HOUR: "5",
    LIMIT_PER_DAY: "100",
    REPORT_RETENTION_DAYS: "180",
    REPORTS: new FakeBucket(),
    RATE_LIMIT: new FakeKv(),
    UPLOAD_BURST: new FakeRateLimiter(100),
    ...overrides,
  };
}

export { FakeRateLimiter };

// Remplace fetch (API GitHub) le temps d'un test : enregistre les appels et
// répond $status. Renvoie { calls, restore }.
export function mockGitHub(status = 201, number = 42) {
  const original = globalThis.fetch;
  const calls = [];
  globalThis.fetch = async (url, init) => {
    calls.push({ url: String(url), init, body: JSON.parse(init.body) });
    if (status === "network") throw new TypeError("fetch failed");
    return new Response(JSON.stringify(status === 201 ? { number } : { message: "Bad credentials" }), { status });
  };
  return { calls, restore: () => (globalThis.fetch = original) };
}

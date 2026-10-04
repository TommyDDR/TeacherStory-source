// Tests de la mise en forme de l'issue : titre, corps, neutralisation du texte
// du joueur.

import { test } from "node:test";
import assert from "node:assert/strict";
import {
  buildIssueBody,
  buildIssueTitle,
  codeBlock,
  describeExitCode,
  formatSize,
  inlineCode,
  reportFileName,
  validateReport,
} from "../src/report.js";
import { sampleReport } from "./helpers.js";

const ATTACHMENT = {
  fileName: "TeacherStory-player-0.2.0-20261003-215501.zip",
  url: "https://w.example/report/id?t=jeton",
  size: 1536 * 1024,
  ref: "0a1b2c3d",
  retentionDays: "180",
};

function crashReport(overrides = {}) {
  return validateReport(
    sampleReport({
      type: "crash",
      launcher_version: "0.2.1",
      exit_code: 1,
      message: '"TeacherStoryGame.exe" (41234) : ==> Variable used without being declared.:',
      description: "",
      contact: "",
      scene: "",
      screen: "",
      mission: "",
      course: "",
      turn: "",
      fps: null,
      files: ["game.log", "launcher.log"],
      ...overrides,
    }),
  );
}

test("titre d'un signalement : première ligne non vide de la description, bornée", () => {
  assert.equal(buildIssueTitle(validateReport(sampleReport({ description: "\r\n  Élève   figé\r\nsuite" }))), "Élève figé");
  const long = buildIssueTitle(validateReport(sampleReport({ description: "a".repeat(200) })));
  assert.equal(Array.from(long).length, 80);
  assert.ok(long.endsWith("…"));
});

test("titre d'un crash : description du joueur, sinon message sans l'en-tête AutoIt, sinon code", () => {
  assert.equal(buildIssueTitle(crashReport()), "Crash : Variable used without being declared");
  assert.equal(buildIssueTitle(crashReport({ description: "Je changeais de salle" })), "Crash : Je changeais de salle");
  assert.equal(buildIssueTitle(crashReport({ message: "Erreur SQLite au demarrage\r\ndetail" })), "Crash : Erreur SQLite au demarrage");
  assert.equal(buildIssueTitle(crashReport({ message: "", exit_code: 3221225477 })), "Crash : code de sortie 3221225477");
  assert.equal(buildIssueTitle(crashReport({ message: "", exit_code: null })), "Crash : arrêt brutal");
});

test("corps d'un signalement : métadonnées, description, contact, lien", () => {
  const body = buildIssueBody(validateReport(sampleReport({ save_included: true })), ATTACHMENT);
  assert.ok(body.startsWith("**Signalement du joueur"));
  assert.ok(body.includes("| Version du jeu | ` 0.2.0 ` |"));
  assert.ok(body.includes("| Écran | ` bilan ` |"));
  assert.ok(body.includes("| Mission | ` 6e B, Maths, difficulte 2 ` |"));
  assert.ok(body.includes("| FPS | ` 487 ` |"));
  assert.ok(body.includes("| Sauvegarde jointe | ` oui ` |"));
  assert.ok(body.includes("| Fichiers | ` report.json, screenshot.png, game.log ` |"));
  assert.ok(!body.includes("| Launcher |"), "valeur vide : ligne omise");
  assert.ok(!body.includes("Code de sortie"));
  assert.ok(body.includes("### Description\n\n```text\nLe bouton Valider ne répond plus\naprès un clic droit.\n```"));
  assert.ok(body.includes("### Contact\n\n` Bob#1234 `"));
  assert.ok(!body.includes("Message d'erreur"));
  assert.ok(body.includes("[TeacherStory-player-0.2.0-20261003-215501.zip](https://w.example/report/id?t=jeton) (1,5 Mo, conservé 180 jours)"));
  assert.ok(body.includes("Référence : ` 0a1b2c3d `"));
});

test("corps d'un crash : code de sortie, message en bloc, pas de description", () => {
  const body = buildIssueBody(crashReport({ exit_code: 0xc0000005 }), ATTACHMENT);
  assert.ok(body.startsWith("**Crash détecté par le launcher**"));
  assert.ok(body.includes("| Launcher | ` 0.2.1 ` |"));
  assert.ok(body.includes("| Code de sortie | ` 0xC0000005 ` |"));
  assert.ok(body.includes("| Sauvegarde jointe | ` non ` |"));
  assert.ok(body.includes("### Message d'erreur\n\n```text\n\"TeacherStoryGame.exe\" (41234)"));
  assert.ok(!body.includes("### Description"));
  assert.ok(!body.includes("### Contact"));
});

test("texte du joueur neutralisé : mentions, HTML, Markdown, tableau, blocs", () => {
  const hostile = "@TommyDDR regarde <img src=x onerror=alert(1)> **gras** [lien](https://evil)\n```\nfin du bloc ?\n```";
  const block = codeBlock(hostile);
  assert.ok(block.startsWith("````text\n"), "délimiteur plus long que les ``` du texte");
  assert.ok(block.endsWith("\n````"));
  const body = buildIssueBody(validateReport(sampleReport({ description: hostile, contact: "a|b `c`", scene: "x\n| y |" })), ATTACHMENT);
  const outsideCode = body.replace(/````text\n[\s\S]*?\n````/g, "").replace(/(`+) [^\n]*? \1/g, "");
  assert.ok(!outsideCode.includes("@TommyDDR"), "mention seulement dans du code");
  assert.ok(!outsideCode.includes("<img"), "HTML seulement dans du code");
  assert.equal(inlineCode("a|b `c`"), "`` a\\|b `c` ``");
  assert.ok(body.includes("| Scène | ` x \\| y \\| ` |"), "retours à la ligne et | d'une cellule neutralisés");
});

test("textes longs coupés dans l'issue", () => {
  const body = buildIssueBody(validateReport(sampleReport({ description: "y".repeat(15000) })), ATTACHMENT);
  assert.ok(body.length < 10000);
  assert.ok(body.includes("y…\n```"));
});

test("nom du zip, code de sortie, taille", () => {
  assert.equal(reportFileName(crashReport()), "TeacherStory-crash-0.2.0-20261003-215501.zip");
  assert.equal(reportFileName(validateReport(sampleReport({ game_version: "../x", created_at: "" }))), "TeacherStory-player.zip");
  assert.equal(describeExitCode(1), "1");
  assert.equal(describeExitCode(3221225477), "0xC0000005");
  assert.equal(formatSize(200), "1 Ko");
  assert.equal(formatSize(340 * 1024), "340 Ko");
  assert.equal(formatSize(1536 * 1024), "1,5 Mo");
});

test("validation : clés absentes tolérées, types contrôlés", () => {
  const minimal = validateReport({ format: 1, type: "crash" });
  assert.equal(minimal.description, "");
  assert.equal(minimal.exit_code, null);
  assert.deepEqual(minimal.files, []);
  assert.equal(minimal.save_included, false);
  for (const bad of [null, [], "x", { format: 1, type: "crash", files: "game.log" }, { format: 1, type: "crash", save_included: "oui" }]) {
    assert.throws(() => validateReport(bad), /invalide|objet/);
  }
});

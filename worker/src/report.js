// Lecture d'un rapport de bug et mise en forme de son issue GitHub.
//
// Le zip envoyé par le jeu ou le launcher contient report.json (format décrit
// en tête de src/BugReport.au3) : c'est lui qui porte les métadonnées, le
// client n'envoie rien d'autre. Tout son contenu vient du joueur, ou de
// n'importe qui imitant le jeu : chaque valeur est contrôlée, bornée, et
// neutralisée avant d'entrer dans l'issue (ni @mention, ni Markdown, ni HTML).

import { unzipSync, strFromU8 } from "fflate";

export const REPORT_FORMAT = 1;
export const REPORT_JSON_NAME = "report.json";
export const REPORT_TYPES = ["crash", "player"];

// report.json fait moins de 2 Ko en temps normal : au-delà de 64 Ko, le zip
// n'est pas un rapport du jeu (et la décompression est bornée d'avance).
const MAX_REPORT_JSON_BYTES = 64 * 1024;
const MAX_FILES = 20;
const MAX_FILE_NAME = 100;
// Champs courts (version, scène...) et longs (texte du joueur, message
// d'erreur), en caractères. Les longs sont coupés dans l'issue, pas refusés.
const MAX_SHORT_FIELD = 200;
const MAX_LONG_FIELD = 20000;
const ISSUE_LONG_FIELD = 8000;
const ISSUE_TITLE_LENGTH = 80;

const SHORT_FIELDS = [
  "created_at", "game_version", "launcher_version", "os", "language",
  "contact", "scene", "screen", "mission", "course", "turn",
];
const LONG_FIELDS = ["message", "description"];

export class ReportError extends Error {
  constructor(message) {
    super(message);
    this.name = "ReportError";
  }
}

// Le corps commence-t-il comme un zip (en-tête local "PK\x03\x04") ?
export function looksLikeZip(bytes) {
  return bytes.length >= 4 && bytes[0] === 0x50 && bytes[1] === 0x4b && bytes[2] === 0x03 && bytes[3] === 0x04;
}

// report.json du zip, décodé (UTF-8) et analysé. Seul ce fichier est
// décompressé, et seulement s'il annonce une taille raisonnable.
export function readReportJson(bytes) {
  let entries;
  try {
    entries = unzipSync(bytes, {
      filter: (file) => file.name === REPORT_JSON_NAME && file.originalSize <= MAX_REPORT_JSON_BYTES,
    });
  } catch {
    throw new ReportError("zip illisible");
  }
  const raw = entries[REPORT_JSON_NAME];
  if (!raw) throw new ReportError("report.json absent ou trop gros");
  if (raw.length > MAX_REPORT_JSON_BYTES) throw new ReportError("report.json trop gros");
  try {
    return JSON.parse(strFromU8(raw));
  } catch {
    throw new ReportError("report.json n'est pas du JSON");
  }
}

// Rapport contrôlé : toutes les clés du format 1 présentes, aux bons types et
// tailles. Une clé absente prend sa valeur vide (le format autorise l'ajout de
// clés, pas leur retrait, mais un vieux client reste lisible). Lève
// ReportError sinon.
export function validateReport(data) {
  if (data === null || typeof data !== "object" || Array.isArray(data)) throw new ReportError("report.json n'est pas un objet");
  if (data.format !== REPORT_FORMAT) throw new ReportError("format de rapport inconnu");
  if (!REPORT_TYPES.includes(data.type)) throw new ReportError("type de rapport inconnu");

  const report = { format: REPORT_FORMAT, type: data.type };
  for (const key of SHORT_FIELDS) report[key] = readString(data, key, MAX_SHORT_FIELD);
  for (const key of LONG_FIELDS) report[key] = readString(data, key, MAX_LONG_FIELD);
  report.exit_code = readNumberOrNull(data, "exit_code");
  report.fps = readNumberOrNull(data, "fps");
  if (data.save_included !== undefined && typeof data.save_included !== "boolean") throw new ReportError("save_included invalide");
  report.save_included = data.save_included === true;

  const files = data.files === undefined ? [] : data.files;
  if (!Array.isArray(files) || files.length > MAX_FILES) throw new ReportError("files invalide");
  for (const name of files) {
    if (typeof name !== "string" || name.length === 0 || name.length > MAX_FILE_NAME) throw new ReportError("nom de fichier invalide");
  }
  report.files = files;

  // Un signalement sans description ne dit rien : le jeu l'exige déjà.
  if (report.type === "player" && report.description.trim() === "") throw new ReportError("description absente");
  return report;
}

function readString(data, key, maxLength) {
  const value = data[key];
  if (value === undefined) return "";
  if (typeof value !== "string" || value.length > maxLength) throw new ReportError(`${key} invalide`);
  return value;
}

function readNumberOrNull(data, key) {
  const value = data[key];
  if (value === undefined || value === null) return null;
  if (typeof value !== "number" || !Number.isFinite(value)) throw new ReportError(`${key} invalide`);
  return value;
}

// Nom du zip au téléchargement, comme celui du joueur :
// TeacherStory-player-0.2.0-20261003-215501.zip (version douteuse omise).
export function reportFileName(report) {
  const stamp = /^(\d{4})-(\d\d)-(\d\d)T(\d\d):(\d\d):(\d\d)/.exec(report.created_at);
  let name = `TeacherStory-${report.type}`;
  if (/^[0-9A-Za-z.-]{1,32}$/.test(report.game_version)) name += `-${report.game_version}`;
  if (stamp) name += `-${stamp[1]}${stamp[2]}${stamp[3]}-${stamp[4]}${stamp[5]}${stamp[6]}`;
  return `${name}.zip`;
}

// --- Issue -------------------------------------------------------------------------

// Titre : la description du joueur (sa première ligne), précédée de "Crash : "
// pour un crash ; à défaut, le message d'erreur sans son en-tête AutoIt.
export function buildIssueTitle(report) {
  const description = firstLine(report.description);
  if (report.type === "player") return truncate(description || "Signalement sans description", ISSUE_TITLE_LENGTH);
  let subject = description;
  if (!subject) {
    const message = firstLine(report.message);
    const fatal = /==>\s*(.+)$/.exec(message);
    subject = fatal ? fatal[1].replace(/[.:\s]+$/, "") : message;
  }
  if (!subject) subject = report.exit_code === null ? "arrêt brutal" : `code de sortie ${report.exit_code}`;
  return truncate(`Crash : ${subject}`, ISSUE_TITLE_LENGTH);
}

// Corps de l'issue : origine, tableau des métadonnées, textes en blocs de code,
// lien vers le zip.
export function buildIssueBody(report, attachment) {
  const origin = report.type === "crash" ? "Crash détecté par le launcher" : "Signalement du joueur (F12 ou bouton du jeu)";
  const rows = [
    ["Version du jeu", report.game_version],
    ["Launcher", report.launcher_version],
    ["Windows", report.os],
    ["Langue", report.language],
    ["Créé le", report.created_at],
    ["Scène", report.scene],
    ["Écran", report.screen],
    ["Mission", report.mission],
    ["Cours", report.course],
    ["Tour", report.turn],
    ["FPS", report.fps === null ? "" : String(report.fps)],
    ["Code de sortie", report.exit_code === null ? "" : describeExitCode(report.exit_code)],
    ["Sauvegarde jointe", report.save_included ? "oui" : "non"],
    ["Fichiers", [REPORT_JSON_NAME, ...report.files].join(", ")],
  ];

  const lines = [`**${origin}**`, "", "| | |", "|---|---|"];
  for (const [label, value] of rows) {
    if (value === "") continue;
    lines.push(`| ${label} | ${inlineCode(value)} |`);
  }
  if (report.description.trim() !== "") lines.push("", "### Description", "", codeBlock(truncate(report.description, ISSUE_LONG_FIELD)));
  if (report.contact.trim() !== "") lines.push("", "### Contact", "", inlineCode(report.contact));
  if (report.message.trim() !== "") lines.push("", "### Message d'erreur", "", codeBlock(truncate(report.message, ISSUE_LONG_FIELD)));
  lines.push(
    "",
    "### Rapport complet",
    "",
    `[${attachment.fileName}](${attachment.url}) (${formatSize(attachment.size)}, conservé ${attachment.retentionDays} jours)`,
    "",
    `Référence : ${inlineCode(attachment.ref)}`,
  );
  return lines.join("\n");
}

// Code de sortie lisible, comme Launcher_DescribeExitCode : hexadécimal pour
// une exception Windows (0xC0000005 = accès mémoire invalide).
export function describeExitCode(code) {
  if (Number.isInteger(code) && code > 0xffff) return `0x${code.toString(16).toUpperCase().padStart(8, "0")}`;
  return String(code);
}

// Taille en Ko / Mo, à la française.
export function formatSize(bytes) {
  if (bytes < 1024 * 1024) return `${Math.max(1, Math.round(bytes / 1024))} Ko`;
  return `${(bytes / (1024 * 1024)).toFixed(1).replace(".", ",")} Mo`;
}

function firstLine(text) {
  const line = text.split(/\r?\n/).find((part) => part.trim() !== "");
  return line === undefined ? "" : line.replace(/\s+/g, " ").trim();
}

function truncate(text, maxLength) {
  const chars = Array.from(text);
  if (chars.length <= maxLength) return text;
  return `${chars.slice(0, maxLength - 1).join("")}…`;
}

// Valeur sur une ligne en code inline : rien n'y est interprété. Délimiteur
// plus long que toute suite d'accents graves du texte ; "|" échappé pour ne
// pas couper la cellule du tableau.
export function inlineCode(value) {
  const text = String(value).replace(/[\r\n\t]+/g, " ").replace(/[\u0000-\u001f\u007f]/g, "").replace(/\|/g, "\\|");
  const fence = "`".repeat(longestRun(text, "`") + 1);
  return `${fence} ${text} ${fence}`;
}

// Texte sur plusieurs lignes en bloc de code : ni @mention, ni lien, ni HTML.
export function codeBlock(value) {
  const text = String(value).replace(/\r\n?/g, "\n").replace(/[\u0000-\u0008\u000b-\u001f\u007f]/g, "");
  const fence = "`".repeat(Math.max(3, longestRun(text, "`") + 1));
  return `${fence}text\n${text}\n${fence}`;
}

function longestRun(text, char) {
  let longest = 0;
  let current = 0;
  for (const c of text) {
    current = c === char ? current + 1 : 0;
    if (current > longest) longest = current;
  }
  return longest;
}

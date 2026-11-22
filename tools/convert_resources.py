# -*- coding: utf-8 -*-
"""
Convertit les ressources texte exportees du jeu d'origine (docs/textes/)
vers le format des fichiers de langue consommes par src/Localization.au3.

Auteur-time uniquement : a relancer si une source de docs/textes/ change.

    python tools/convert_resources.py            # toutes les locales
    python tools/convert_resources.py en es      # locales choisies

Sources par locale :
    fr  8__res._texts.bin + 9__res._xml_customizer.bin + 11__res._random.bin
    en  text_en.xml + text_generator_en.xml
    es  text_es.xml + text_generator_es.xml

Produit, pour chaque locale :
    lang/<loc>/ui.txt      key=value  (textes UI/dialogues + labels customizer)
    lang/<loc>/random.txt  grammaire de generation procedurale (groupes nommes)

Le fichier existant n'est jamais perdu :
    - la section « # ENTREES MANUELLES » de ui.txt (textes ajoutes au portage)
      et la section « # GROUPES MANUELS » de random.txt (groupes traduits a la
      main) sont recopiees telles quelles a la fin ;
    - une cle de la section generee absente de la source (ajout manuel) est
      gardee, a la suite de la cle qui la precedait ;
    - une cle deplacee dans la section manuelle n'est plus regeneree.

Les corrections de markup faites a la main sur certaines cles d'origine sont
rejouees par KEY_FIXUPS, pour toutes les locales.

Conventions de cle ui.txt :
    <t id="X">          -> X
    customizer <k>      -> Cust_<id>
    customizer <l text> -> CustUnlock_<id>_<i>
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "docs", "textes")
LANG_DIR = os.path.join(ROOT, "lang")

BOM = "﻿"
MANUAL_MARKER = "# ENTREES MANUELLES"
RANDOM_MANUAL_MARKER = "# GROUPES MANUELS"

LOCALES = ("fr", "en", "es")

SOURCES = {
    "fr": {"texts": "8__res._texts.bin", "customizer": "9__res._xml_customizer.bin",
           "random": "11__res._random.bin"},
    "en": {"texts": "text_en.xml", "customizer": None, "random": "text_generator_en.xml"},
    "es": {"texts": "text_es.xml", "customizer": None, "random": "text_generator_es.xml"},
}

# Caracteres absents des polices du jeu (assets/fonts/1893_small.ttf et
# 1894_big.ttf) : remplaces par leur equivalent ASCII.
TYPO_MAP = {
    "‘": "'",
    "’": "'",
    "“": '"',
    "”": '"',
    "…": "...",
}


def normalize_typo(text):
    for src, dst in TYPO_MAP.items():
        text = text.replace(src, dst)
    return text


def fix_font_markup(text):
    """<font ... color='0xRRGGBB'>X</font> -> [0xRRGGBB]X ; **X** -> X."""
    text = re.sub(r"<font[^>]*color=['\"](?:0x|#)([0-9A-Fa-f]{6})['\"][^>]*>(.*?)</font>",
                  lambda m: "[0x%s]%s" % (m.group(1).upper(), m.group(2)), text)
    return text.replace("**", "")


def strip_label_brackets(text):
    """[NOM :] -> NOM : (crochets d'etiquette, sans le markup [0x...])."""
    return re.sub(r"\[(?!0x)([^\]]*)\]", r"\1", text)


# Corrections faites a la main sur des cles d'origine (cf. lang/fr/ui.txt) :
# le rendu du jeu ne lit ni <font> ni ** dans ces cles.
KEY_FIXUPS = {
    "LateNote": strip_label_brackets,
    "PetActionUnlocked": fix_font_markup,
}


def read(name):
    with open(os.path.join(SRC, name), "r", encoding="utf-8-sig") as f:
        return f.read()


def parse_texts(name):
    """Fichier <t id="X">value</t> -> [(key, value)]."""
    raw = read(name)
    pairs = []
    for m in re.finditer(r'<t\s+id="([^"]+)">(.*?)</t>', raw, re.DOTALL):
        key, val = m.group(1), m.group(2)
        # valeurs sur une seule ligne dans la source ; on neutralise tout
        # retour de ligne accidentel pour rester en key=value mono-ligne.
        val = val.replace("\r", "").replace("\n", " ").strip()
        pairs.append((key, val))
    return pairs


def parse_customizer(name):
    """Customizer -> labels <k> + messages de deblocage <l text>."""
    raw = read(name)
    pairs = []
    for m in re.finditer(r'<k\s+id="([^"]+)"\s+name="([^"]*)"\s*/>', raw):
        pairs.append(("Cust_" + m.group(1), m.group(2).strip()))

    # messages de deblocage : dedupliques par (id, texte), index incremental par id.
    seen = {}
    counters = {}
    for m in re.finditer(r"<l\b([^>]*)>", raw):
        attrs = m.group(1)
        mid = re.search(r'id="([^"]+)"', attrs)
        mtext = re.search(r'text="([^"]*)"', attrs)
        if not mid or not mtext:
            continue
        idv = mid.group(1)
        text = mtext.group(1).strip()
        if not text:
            continue
        if (idv, text) in seen:
            continue
        seen[(idv, text)] = True
        i = counters.get(idv, 0) + 1
        counters[idv] = i
        pairs.append(("CustUnlock_%s_%d" % (idv, i), text))
    return pairs


def parse_random(name):
    """Grammaire de generation -> liste ordonnee [(groupe, [entrees])]."""
    raw = read(name)
    groups = []
    current = None
    header_re = re.compile(r"^(\w+)\s*:\s*$")
    for line in raw.split("\n"):
        line = line.replace("\r", "")
        stripped = line.strip()
        if not stripped:
            continue
        if stripped.startswith("<!--"):
            continue
        # header = non indente et de la forme "nom :"
        if line[:1] not in (" ", "\t"):
            hm = header_re.match(line)
            if hm:
                current = (hm.group(1), [])
                groups.append(current)
                continue
        # sinon, entree du groupe courant
        if current is not None:
            current[1].append(normalize_typo(stripped))
    return groups


def read_existing_ui(path):
    """Fichier ui.txt existant -> ([(key, value)] generees, texte de la section manuelle)."""
    if not os.path.exists(path):
        return [], ""
    with open(path, "r", encoding="utf-8-sig") as f:
        content = f.read().replace("\r\n", "\n")
    lines = content.split("\n")
    generated = []
    manual_start = None
    for i, line in enumerate(lines):
        if line.startswith(MANUAL_MARKER):
            # le bandeau de la section commence a la ligne de '=' qui precede
            manual_start = i - 1 if i > 0 and lines[i - 1].startswith("# ====") else i
            break
        if line and not line.startswith("#") and "=" in line:
            k, v = line.split("=", 1)
            generated.append((k.strip(), v))
    manual = ""
    if manual_start is not None:
        manual = "\n".join(lines[manual_start:]).rstrip("\n") + "\n"
    return generated, manual


def manual_keys(manual):
    keys = set()
    for line in manual.split("\n"):
        if line and not line.startswith("#") and "=" in line:
            keys.add(line.split("=", 1)[0].strip())
    return keys


def merge_ui(source_pairs, existing_pairs, manual):
    """Source + cles ajoutees a la main dans la section generee, hors cles manuelles."""
    in_manual = manual_keys(manual)
    source_keys = {k for k, _ in source_pairs}
    out = [(k, v) for k, v in source_pairs if k not in in_manual]

    # Ajouts manuels de la section generee : reinseres apres leur predecesseur.
    prev = None
    for k, v in existing_pairs:
        if k not in source_keys and k not in in_manual:
            pos = 0
            if prev is not None:
                for i, (ok, _) in enumerate(out):
                    if ok == prev:
                        pos = i + 1
                        break
            out.insert(pos, (k, v))
        prev = k
    return out


def default_manual_section(locale):
    return "\n".join([
        "# ============================================================================",
        MANUAL_MARKER + " (issue #473)",
        "# Textes d'ecrans ajoutes apres l'export du jeu d'origine : absents de",
        "# docs/textes/, donc NON regeneres par tools/convert_resources.py.",
        "# Une cle absente ici retombe sur lang/fr/ui.txt : la liste a traduire",
        "# est donnee par tools/audit_l10n_coverage.py %s." % locale,
        "# ============================================================================",
    ]) + "\n"


def write_ui(path, pairs, manual):
    lines = [
        "# Fichier de langue UI - genere par tools/convert_resources.py",
        "# Format : cle=valeur (une entree par ligne, split sur le 1er '=').",
        "# Lignes vides et lignes '#...' ignorees.",
        "",
    ]
    for key, val in pairs:
        lines.append("%s=%s" % (key, val))
    lines.append("")
    write_file(path, "\n".join(lines) + "\n" + manual)
    return len(pairs)


def read_existing_random_manual(path):
    """Section « # GROUPES MANUELS » d'un random.txt existant (texte brut, "" si absente)."""
    if not os.path.exists(path):
        return ""
    with open(path, "r", encoding="utf-8-sig") as f:
        lines = f.read().replace("\r\n", "\n").split("\n")
    for i, line in enumerate(lines):
        if line.startswith(RANDOM_MANUAL_MARKER):
            start = i - 1 if i > 0 and lines[i - 1].startswith("# ====") else i
            return "\n".join(lines[start:]).rstrip("\n") + "\n"
    return ""


def manual_random_groups(manual):
    return set(re.findall(r"^(\w+)\s*:\s*$", manual, re.M))


def write_random(path, groups):
    # Groupes ajoutes a la main (traductions absentes de la source) : gardes en
    # fin de fichier, et plus regeneres depuis la source s'ils y apparaissent.
    manual = read_existing_random_manual(path)
    in_manual = manual_random_groups(manual)
    groups = [(n, e) for n, e in groups if n not in in_manual]
    lines = [
        "# Grammaire de generation procedurale - genere par tools/convert_resources.py",
        "# 'nom:' demarre un groupe ; lignes indentees = entrees.",
        "# %groupe% = expansion recursive ; ::token:: = parametre runtime.",
        "",
    ]
    for name, entries in groups:
        lines.append(name + ":")
        for e in entries:
            lines.append("\t" + e)
        lines.append("")
    write_file(path, "\n".join(lines) + "\n" + manual)
    return sum(len(e) for _, e in groups), len(groups)


def write_file(path, content):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    # UTF-8 avec BOM : coherent avec les fichiers source du jeu et lu tel quel
    # par AutoIt (FileRead detecte le BOM).
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(BOM + content)


def convert(locale):
    src = SOURCES[locale]
    out_dir = os.path.join(LANG_DIR, locale)

    pairs = parse_texts(src["texts"])
    if src["customizer"]:
        pairs += parse_customizer(src["customizer"])
    pairs = [(k, normalize_typo(KEY_FIXUPS[k](v) if k in KEY_FIXUPS else v)) for k, v in pairs]

    # garde-fou : pas de cle en double (la derniere ecraserait la premiere a la lecture)
    seen = set()
    dups = [k for k, _ in pairs if k in seen or seen.add(k)]
    if dups:
        print("ATTENTION %s : cles ui en double : %s" % (locale, dups))

    ui_path = os.path.join(out_dir, "ui.txt")
    existing, manual = read_existing_ui(ui_path)
    if not manual:
        manual = default_manual_section(locale)
    n_ui = write_ui(ui_path, merge_ui(pairs, existing, manual), manual)
    n_rand, n_groups = write_random(os.path.join(out_dir, "random.txt"), parse_random(src["random"]))
    print("%s : ui.txt %d entrees generees, random.txt %d entrees dans %d groupes"
          % (locale, n_ui, n_rand, n_groups))


def main(argv):
    locales = argv or list(LOCALES)
    for loc in locales:
        if loc not in SOURCES:
            print("Locale inconnue : %s (attendu : %s)" % (loc, ", ".join(LOCALES)))
            return 1
        convert(loc)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

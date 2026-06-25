# -*- coding: utf-8 -*-
"""
Convertit les ressources texte exportees du jeu d'origine (docs/textes/*.bin)
vers le format des fichiers de langue consommes par src/Localization.au3.

Auteur-time uniquement : a relancer si docs/textes/*.bin change.

    python tools/convert_resources.py

Produit :
    lang/fr/ui.txt      key=value  (textes UI/dialogues + labels customizer)
    lang/fr/random.txt  grammaire de generation procedurale (groupes nommes)

Conventions de cle ui.txt :
    <t id="X">         -> X
    customizer <k>     -> Cust_<id>
    customizer <l text>-> CustUnlock_<id>_<i>
"""
import os
import re

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "docs", "textes")
OUT = os.path.join(ROOT, "lang", "fr")

BOM = "﻿"


def read(name):
    with open(os.path.join(SRC, name), "r", encoding="utf-8-sig") as f:
        return f.read()


def parse_texts():
    """8__res._texts.bin -> [(key, value)] depuis <t id="X">value</t>."""
    raw = read("8__res._texts.bin")
    pairs = []
    for m in re.finditer(r'<t\s+id="([^"]+)">(.*?)</t>', raw, re.DOTALL):
        key, val = m.group(1), m.group(2)
        # valeurs sur une seule ligne dans la source ; on neutralise tout
        # retour de ligne accidentel pour rester en key=value mono-ligne.
        val = val.replace("\r", "").replace("\n", " ").strip()
        pairs.append((key, val))
    return pairs


def parse_customizer():
    """9__res._xml_customizer.bin -> labels <k> + messages de deblocage <l text>."""
    raw = read("9__res._xml_customizer.bin")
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


def parse_random():
    """11__res._random.bin -> dict ordonne groupe -> [entrees]."""
    raw = read("11__res._random.bin")
    groups = []  # [(name, [entries])]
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
            current[1].append(stripped)
    return groups


def write_ui(pairs):
    lines = [
        "# Fichier de langue UI - genere par tools/convert_resources.py",
        "# Format : cle=valeur (une entree par ligne, split sur le 1er '=').",
        "# Lignes vides et lignes '#...' ignorees.",
        "",
    ]
    for key, val in pairs:
        lines.append("%s=%s" % (key, val))
    write_file(os.path.join(OUT, "ui.txt"), "\n".join(lines) + "\n")
    return len(pairs)


def write_random(groups):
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
    write_file(os.path.join(OUT, "random.txt"), "\n".join(lines) + "\n")
    return sum(len(e) for _, e in groups), len(groups)


def write_file(path, content):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    # UTF-8 avec BOM : coherent avec les fichiers source du jeu et lu tel quel
    # par AutoIt (FileRead detecte le BOM).
    with open(path, "w", encoding="utf-8") as f:
        f.write(BOM + content)


def main():
    ui = parse_texts() + parse_customizer()
    # garde-fou : pas de cle en double (la derniere ecraserait la premiere a la lecture)
    seen = {}
    dups = []
    for k, _ in ui:
        if k in seen:
            dups.append(k)
        seen[k] = True
    if dups:
        print("ATTENTION cles ui en double :", dups)

    n_ui = write_ui(ui)
    n_rand, n_groups = write_random(parse_random())
    print("ui.txt     : %d entrees" % n_ui)
    print("random.txt : %d entrees dans %d groupes" % (n_rand, n_groups))


if __name__ == "__main__":
    main()

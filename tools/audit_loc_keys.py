# -*- coding: utf-8 -*-
"""
Audit i18n : pour chaque texte affiche code en dur dans src/*.au3, indique si
une cle correspondante existe deja dans lang/fr/ui.txt.

    python tools/audit_loc_keys.py

Heuristique : on extrait les litteraux "..." des .au3, on ne garde que ceux qui
ressemblent a du texte affiche (lettres + espace, accents ou ponctuation FR), et
on les rapproche des valeurs de ui.txt par comparaison NORMALISEE (on neutralise
le balisage qui differe entre code et ui.txt : [0xRRGGBB], <font>, **gras**,
{token}, ::param::, ellipses, espaces). Resultat : MATCH (cle existante) ou GAP.
"""
import os, re, unicodedata

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "src")
UI = os.path.join(ROOT, "lang", "fr", "ui.txt")

# Fichiers de donnees/SQL : textes stockes en base, hors perimetre ui.txt.
# Editeurs (outils auteur, jamais affiches au joueur) : hors perimetre.
SKIP_FILES = {"SaveSchema.au3", "CutsceneEditor.au3", "NodeEditor.au3",
              "EditorCommon.au3", "CutsceneFormat.au3"}

# Mots-outils FR frequents : signalent une vraie phrase affichee (pas un id).
FR_WORDS = re.compile(r"\b(le|la|les|un|une|des|de|du|vous|votre|vos|est|et|"
                      r"pour|pas|plus|peut|avec|dans|sur|sa|son|ses|qui|que|"
                      r"ce|cet|cette|tout|tous|ne|au|aux|en|par|chaque|elle|il)\b",
                      re.IGNORECASE)


def norm(s):
    """Normalise pour comparaison : retire balisage, ponctuation, accents, casse."""
    s = s.replace("''", "'")                       # echappement AutoIt
    s = re.sub(r"\[0x[0-9A-Fa-f]+\]", " ", s)      # couleurs [0xRRGGBB]
    s = re.sub(r"<[^>]+>", " ", s)                 # balises <font>...</font>
    s = re.sub(r"\{[^}]+\}", " ", s)               # icones {life}
    s = re.sub(r"::\w+::", " ", s)                 # params ::name::
    s = s.replace("**", " ").replace("…", " ").replace("...", " ")
    s = unicodedata.normalize("NFD", s)
    s = "".join(c for c in s if unicodedata.category(c) != "Mn")  # accents
    s = re.sub(r"[^0-9a-zA-Z]+", " ", s).strip().lower()
    return re.sub(r"\s+", " ", s)


def load_ui():
    keys = {}  # norm(value) -> [keys]
    with open(UI, encoding="utf-8-sig") as f:
        for line in f:
            line = line.rstrip("\n")
            if not line or line.startswith("#") or "=" not in line:
                continue
            k, v = line.split("=", 1)
            n = norm(v)
            if n:
                keys.setdefault(n, []).append(k.strip())
    return keys


def is_display(s):
    if len(s) < 6:
        return False
    # rejette inconditionnellement chemins, SQL et cles de hit-test internes
    if re.search(r"(assets/|images/|\.png|\.au3|INSERT INTO|SELECT |ORDER BY|"
                 r"-hover:|-active:|\|\w+:)", s):
        return False
    # rejette identifiant/token technique 100% ASCII (pas d'accent, pas de phrase)
    if re.search(r"(0x[0-9A-Fa-f]{6}|::\w+$|^\w+\|\w+$|^[\w%#/| .\-]+$)", s):
        if not re.search(r"[À-ÿ]", s):
            return False
    if not re.search(r"[A-Za-zÀ-ÿ]", s):
        return False
    n = norm(s)
    if len(n) < 6:
        return False
    has_accent = re.search(r"[À-ÿ]", s) is not None
    n_words = len(n.split())
    # vraie phrase affichee : plusieurs mots avec mots-outils FR, OU accent + 2 mots
    if FR_WORDS.search(s) and n_words >= 2:
        return True
    if has_accent and n_words >= 2:
        return True
    # phrase ponctuee (se termine par ! ? . :) avec minuscules et 2+ mots
    if re.search(r"[!?.:]\s*$", s) and n_words >= 2 and re.search(r"[a-zà-ÿ]", s):
        return True
    return False


LIT = re.compile(r'"((?:[^"]|"")*)"')


def main():
    ui = load_ui()
    matched, gaps = [], []
    seen = set()
    for fn in sorted(os.listdir(SRC)):
        if not fn.endswith(".au3") or fn in SKIP_FILES:
            continue
        path = os.path.join(SRC, fn)
        with open(path, encoding="utf-8-sig", errors="replace") as f:
            for i, line in enumerate(f, 1):
                stripped = line.lstrip()
                if stripped.startswith(";"):       # commentaire AutoIt
                    continue
                for m in LIT.finditer(line):
                    lit = m.group(1)
                    n = norm(lit)
                    if len(n) < 3:
                        continue
                    rec = (fn, i, lit)
                    if n in ui:                      # cle existante : toujours retenu
                        if ("M", n) in seen:
                            continue
                        seen.add(("M", n))
                        matched.append((rec, ui[n]))
                    elif is_display(lit):            # prose FR sans cle : GAP
                        if ("G", n) in seen:
                            continue
                        seen.add(("G", n))
                        gaps.append(rec)

    out = []
    out.append("=== TEXTES AFFICHES AVEC CLE ui.txt EXISTANTE (%d) ===" % len(matched))
    for (fn, i, lit), ks in sorted(matched, key=lambda x: x[0][0]):
        out.append("  [%s] %s:%d  \"%s\"" % (",".join(ks), fn, i, lit[:70]))
    out.append("")
    out.append("=== TEXTES AFFICHES SANS CLE (GAP) (%d) ===" % len(gaps))
    for fn, i, lit in sorted(gaps):
        out.append("  %s:%d  \"%s\"" % (fn, i, lit[:90]))

    res = "\n".join(out)
    print(res)
    with open(os.path.join(ROOT, "tools", "loc_audit_result.txt"), "w", encoding="utf-8") as f:
        f.write(res + "\n")


if __name__ == "__main__":
    main()

# -*- coding: utf-8 -*-
"""
Couverture des traductions par rapport au francais, langue de reference
(issue #1415) : la liste de ce qui reste a traduire, par locale.

    python tools/audit_l10n_coverage.py              # resume en + es
    python tools/audit_l10n_coverage.py en -v        # detail des cles d'une locale

Controle, pour chaque locale :
    ui.txt      cles de lang/fr/ui.txt absentes ou vides (le jeu affiche le francais)
    random.txt  groupes de tirage absents (le jeu tire dans le francais)
    data.txt    donnees de reference non traduites (valeur vide)
et, pour ce qui est traduit, les jetons ::param::, {icone} et %groupe% qui
different du francais : un jeton perdu ou renomme n'est plus substitue en jeu.

Code de sortie : 1 si un jeton differe, 0 sinon (les manques ne sont pas des
erreurs, c'est le travail de traduction restant).
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LANG_DIR = os.path.join(ROOT, "lang")
REFERENCE = "fr"
LOCALES = ("en", "es")

# Jetons substitues ou expanses par le jeu.
TOKEN_RE = re.compile(r"::\w+::|\{\w+\}|%\w+%")

# Cles dont l'original anglais/espagnol n'a pas les memes jetons que le
# francais : ecart de l'original lui-meme, garde tel quel par fidelite.
KNOWN_TOKEN_GAPS = {"QR_Hit"}


def read_lines(path):
    if not os.path.exists(path):
        return []
    with open(path, "r", encoding="utf-8-sig") as f:
        return f.read().replace("\r\n", "\n").split("\n")


def read_kv(path):
    """Fichier cle=valeur -> dict (valeurs vides comprises)."""
    out = {}
    for line in read_lines(path):
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, value = line.split("=", 1)
        out[key.strip()] = value
    return out


def read_data_with_french(path):
    """data.txt -> dict cle -> (texte francais du commentaire, traduction)."""
    out = {}
    previous_comment = ""
    for line in read_lines(path):
        if line.startswith("# "):
            previous_comment = line[2:]
            continue
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, value = line.split("=", 1)
        out[key.strip()] = (previous_comment, value)
        previous_comment = ""
    return out


def read_random_groups(path):
    groups = {}
    current = None
    for line in read_lines(path):
        if not line.strip() or line.startswith("#"):
            continue
        if line[:1] not in (" ", "\t"):
            m = re.match(r"^(\w+):\s*$", line)
            if m:
                current = m.group(1)
                groups[current] = []
                continue
        if current is not None:
            groups[current].append(line.strip())
    return groups


def tokens(text):
    return sorted(set(TOKEN_RE.findall(text)))


def audit(locale, verbose):
    fr_ui = read_kv(os.path.join(LANG_DIR, REFERENCE, "ui.txt"))
    ui = read_kv(os.path.join(LANG_DIR, locale, "ui.txt"))
    fr_random = read_random_groups(os.path.join(LANG_DIR, REFERENCE, "random.txt"))
    random_groups = read_random_groups(os.path.join(LANG_DIR, locale, "random.txt"))
    data = read_data_with_french(os.path.join(LANG_DIR, locale, "data.txt"))

    missing_ui = [k for k in fr_ui if not ui.get(k)]
    missing_random = [g for g in fr_random if g not in random_groups]
    missing_data = [k for k, (_, v) in data.items() if not v]

    token_errors = []
    for key, value in ui.items():
        if value and key in fr_ui and key not in KNOWN_TOKEN_GAPS and tokens(value) != tokens(fr_ui[key]):
            token_errors.append("ui %s : %s au lieu de %s" % (key, tokens(value), tokens(fr_ui[key])))
    for key, (french, value) in data.items():
        if value and tokens(value) != tokens(french):
            token_errors.append("data %s : %s au lieu de %s" % (key, tokens(value), tokens(french)))
    for key in ui:
        if key not in fr_ui:
            token_errors.append("ui %s : cle inconnue du francais" % key)

    print("== %s" % locale)
    print("  ui.txt     : %d / %d cles traduites, %d a traduire"
          % (len(fr_ui) - len(missing_ui), len(fr_ui), len(missing_ui)))
    print("  random.txt : %d / %d groupes traduits, %d a traduire"
          % (len(fr_random) - len(missing_random), len(fr_random), len(missing_random)))
    print("  data.txt   : %d / %d cellules traduites, %d a traduire"
          % (len(data) - len(missing_data), len(data), len(missing_data)))
    if verbose:
        if missing_ui:
            print("  -- cles ui a traduire :")
            for k in missing_ui:
                print("     %s=%s" % (k, fr_ui[k]))
        if missing_random:
            print("  -- groupes de tirage a traduire : " + ", ".join(missing_random))
        if missing_data:
            tables = {}
            for k in missing_data:
                tables[k.split(".", 1)[0]] = tables.get(k.split(".", 1)[0], 0) + 1
            print("  -- donnees a traduire par table : " +
                  ", ".join("%s %d" % (t, n) for t, n in tables.items()))
    if token_errors:
        print("  -- jetons differents du francais (%d) :" % len(token_errors))
        for e in token_errors:
            print("     " + e)
    return len(token_errors)


def main(argv):
    verbose = "-v" in argv
    locales = [a for a in argv if not a.startswith("-")] or list(LOCALES)
    errors = 0
    for loc in locales:
        errors += audit(loc, verbose)
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

#!/usr/bin/env bash
# Regenere le pseudo-code des classes de regles de l'original.
# Entree : docs/swf_extracted/swf-extracted/client.fr-deobfu.swf
# Sorties : docs/swf_extracted/pcode/ (hors depot, comme le SWF).
cd "$(dirname "$0")/../.." || exit 1
S=docs/swf_extracted/swf-extracted/client.fr-deobfu.swf
T=tools/swf
P=docs/swf_extracted/pcode
mkdir -p "$P"
python "$T/abcdump.py" "$S" list > "$P/classes.txt"
python "$T/abcdump.py" "$S" dump "logic.xU" > "$P/Solver.txt"
python "$T/abcdump.py" "$S" dump "logic.Teacher" > "$P/Teacher.txt"
python "$T/abcdump.py" "$S" dump "logic.Data" > "$P/Data.txt"
python "$T/abcdump.py" "$S" dump "_St" > "$P/St.txt"
# Tout le SWF (client compris) : pour chercher une constante ou un usage.
python "$T/abcdump.py" "$S" dump "*" > "$P/_all.txt"
wc -l "$P"/*.txt

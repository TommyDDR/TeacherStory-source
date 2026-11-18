# -*- coding: utf-8 -*-
"""Affiche les valeurs par defaut des parametres optionnels de methodes ABC.

Usage : python abcopt.py <swf> <index-methode> [<index-methode> ...]
(les index sont ceux affiches entre crochets par abcdump.py)
"""
import sys
import os

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import abcdump as A


def main():
    # Le SWF porte deux blocs ABC : le jeu est le plus gros.
    data = max((d for _, d in A.read_swf_abcs(sys.argv[1])), key=len)
    want = set(int(x) for x in sys.argv[2:])
    r = A.Reader(data)
    r.u16()
    r.u16()
    n = r.u30()
    ints = [0] + [r.s32() for _ in range(max(0, n - 1))]
    n = r.u30()
    for _ in range(max(0, n - 1)):
        r.u30()
    n = r.u30()
    dbl = [0] + [r.d64() for _ in range(max(0, n - 1))]
    n = r.u30()
    for _ in range(max(0, n - 1)):
        ln = r.u30()
        r.p += ln
    n = r.u30()
    for _ in range(max(0, n - 1)):
        r.u8()
        r.u30()
    n = r.u30()
    for _ in range(max(0, n - 1)):
        c = r.u30()
        for _ in range(c):
            r.u30()
    n = r.u30()
    for _ in range(max(0, n - 1)):
        k = r.u8()
        if k in (0x07, 0x0D, 0x09, 0x0E):
            r.u30()
            r.u30()
        elif k in (0x0F, 0x10, 0x1B, 0x1C):
            r.u30()
        elif k == 0x1D:
            r.u30()
            c = r.u30()
            for _ in range(c):
                r.u30()
    n = r.u30()
    for m in range(n):
        pc = r.u30()
        r.u30()
        for _ in range(pc):
            r.u30()
        r.u30()
        fl = r.u8()
        opts = []
        if fl & 0x08:
            oc = r.u30()
            for _ in range(oc):
                v = r.u30()
                k = r.u8()
                opts.append((v, k))
        if fl & 0x80:
            for _ in range(pc):
                r.u30()
        if m in want:
            out = []
            for v, k in opts:
                if k == 0x03:
                    out.append(ints[v])
                elif k == 0x06:
                    out.append(dbl[v])
                elif k == 0x0B:
                    out.append(True)
                elif k == 0x0A:
                    out.append(False)
                elif k == 0x0C:
                    out.append(None)
                else:
                    out.append(("kind", k, v))
            print(m, "params", pc, "optionnels (derniers)", out)


if __name__ == "__main__":
    main()

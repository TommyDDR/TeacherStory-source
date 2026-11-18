# -*- coding: utf-8 -*-
"""Desassembleur AVM2 minimal : relit le bytecode du SWF de l'original pour
obtenir des `switch` fiables (tables de saut de lookupswitch) et un pseudo-code
a goto, sans dependre d'un decompilateur.

Usage :
  python abcdump.py <swf> list                     liste classes et methodes
  python abcdump.py <swf> dump <motif-classe> [motif-methode]   pseudo-code
  python abcdump.py <swf> raw  <motif-classe> [motif-methode]   p-code brut
"""
import struct
import sys
import zlib
import io


# --------------------------------------------------------------------------
# Lecture SWF
# --------------------------------------------------------------------------
def read_swf_abcs(path):
    data = open(path, "rb").read()
    sig = data[:3]
    if sig == b"CWS":
        body = zlib.decompress(data[8:])
    elif sig == b"FWS":
        body = data[8:]
    else:
        raise SystemExit("signature SWF inconnue : %r" % sig)
    # RECT
    nbits = body[0] >> 3
    rect_bytes = (5 + 4 * nbits + 7) // 8
    pos = rect_bytes + 4
    abcs = []
    while pos < len(body):
        (hdr,) = struct.unpack_from("<H", body, pos)
        pos += 2
        code = hdr >> 6
        length = hdr & 0x3F
        if length == 0x3F:
            (length,) = struct.unpack_from("<I", body, pos)
            pos += 4
        tag = body[pos:pos + length]
        pos += length
        if code == 82:  # DoABC2
            end = tag.index(b"\0", 4)
            abcs.append((tag[4:end].decode("utf8", "replace"), tag[end + 1:]))
        elif code == 72:  # DoABC
            abcs.append(("", tag))
        elif code == 0:
            break
    return abcs


def clean(name):
    """Rend imprimable un identifiant obfusque (caracteres de controle)."""
    out = []
    for ch in name:
        o = ord(ch)
        if o < 0x21 or o == 0x7F:
            out.append("\\x%02x" % o)
        else:
            out.append(ch)
    return "".join(out)


# --------------------------------------------------------------------------
# Lecture ABC
# --------------------------------------------------------------------------
class Reader:
    def __init__(self, data, pos=0):
        self.d = data
        self.p = pos

    def u8(self):
        v = self.d[self.p]
        self.p += 1
        return v

    def u16(self):
        v = struct.unpack_from("<H", self.d, self.p)[0]
        self.p += 2
        return v

    def s24(self):
        b = self.d[self.p:self.p + 3]
        self.p += 3
        v = b[0] | (b[1] << 8) | (b[2] << 16)
        if v & 0x800000:
            v -= 0x1000000
        return v

    def u30(self):
        result = 0
        shift = 0
        while True:
            b = self.d[self.p]
            self.p += 1
            result |= (b & 0x7F) << shift
            shift += 7
            if not (b & 0x80) or shift >= 35:
                break
        return result & 0xFFFFFFFF

    def s32(self):
        v = self.u30()
        if v & 0x80000000:
            v -= 0x100000000
        return v

    def d64(self):
        v = struct.unpack_from("<d", self.d, self.p)[0]
        self.p += 8
        return v


class Abc:
    def __init__(self, data):
        r = Reader(data)
        self.minor = r.u16()
        self.major = r.u16()
        n = r.u30()
        self.ints = [0] + [r.s32() for _ in range(max(0, n - 1))]
        n = r.u30()
        self.uints = [0] + [r.u30() for _ in range(max(0, n - 1))]
        n = r.u30()
        self.doubles = [float("nan")] + [r.d64() for _ in range(max(0, n - 1))]
        n = r.u30()
        self.strings = [""]
        for _ in range(max(0, n - 1)):
            ln = r.u30()
            self.strings.append(r.d[r.p:r.p + ln].decode("utf8", "replace"))
            r.p += ln
        n = r.u30()
        self.namespaces = [(0, 0)]
        for _ in range(max(0, n - 1)):
            kind = r.u8()
            self.namespaces.append((kind, r.u30()))
        n = r.u30()
        self.ns_sets = [[]]
        for _ in range(max(0, n - 1)):
            c = r.u30()
            self.ns_sets.append([r.u30() for _ in range(c)])
        n = r.u30()
        self.multinames = [("any",)]
        for _ in range(max(0, n - 1)):
            kind = r.u8()
            if kind in (0x07, 0x0D):
                ns = r.u30()
                name = r.u30()
                self.multinames.append(("q", ns, name))
            elif kind in (0x0F, 0x10):
                self.multinames.append(("rtq", r.u30()))
            elif kind in (0x11, 0x12):
                self.multinames.append(("rtql",))
            elif kind in (0x09, 0x0E):
                name = r.u30()
                nss = r.u30()
                self.multinames.append(("m", name, nss))
            elif kind in (0x1B, 0x1C):
                self.multinames.append(("ml", r.u30()))
            elif kind == 0x1D:
                qn = r.u30()
                c = r.u30()
                self.multinames.append(("gen", qn, [r.u30() for _ in range(c)]))
            else:
                raise SystemExit("multiname kind inconnu 0x%x" % kind)
        # methodes
        n = r.u30()
        self.methods = []
        for _ in range(n):
            pc = r.u30()
            ret = r.u30()
            params = [r.u30() for _ in range(pc)]
            name = r.u30()
            flags = r.u8()
            if flags & 0x08:
                oc = r.u30()
                for _ in range(oc):
                    r.u30()
                    r.u8()
            if flags & 0x80:
                for _ in range(pc):
                    r.u30()
            self.methods.append({"params": params, "ret": ret, "name": name,
                                 "flags": flags, "label": None})
        # metadata
        n = r.u30()
        for _ in range(n):
            r.u30()
            c = r.u30()
            for _ in range(c):
                r.u30()
                r.u30()
        # instances / classes
        n = r.u30()
        self.instances = []
        for _ in range(n):
            name = r.u30()
            sup = r.u30()
            flags = r.u8()
            if flags & 0x08:
                r.u30()
            ic = r.u30()
            for _ in range(ic):
                r.u30()
            iinit = r.u30()
            traits = self.read_traits(r)
            self.instances.append({"name": name, "super": sup, "iinit": iinit,
                                   "traits": traits})
        self.classes = []
        for _ in range(n):
            cinit = r.u30()
            traits = self.read_traits(r)
            self.classes.append({"cinit": cinit, "traits": traits})
        n = r.u30()
        self.scripts = []
        for _ in range(n):
            init = r.u30()
            traits = self.read_traits(r)
            self.scripts.append({"init": init, "traits": traits})
        n = r.u30()
        self.bodies = {}
        for _ in range(n):
            m = r.u30()
            max_stack = r.u30()
            local_count = r.u30()
            r.u30()
            r.u30()
            cl = r.u30()
            code = r.d[r.p:r.p + cl]
            r.p += cl
            ec = r.u30()
            exc = []
            for _ in range(ec):
                exc.append((r.u30(), r.u30(), r.u30(), r.u30(), r.u30()))
            traits = self.read_traits(r)
            self.bodies[m] = {"code": code, "locals": local_count, "exc": exc,
                              "traits": traits, "max_stack": max_stack}
        self.label_methods()

    def read_traits(self, r):
        n = r.u30()
        out = []
        for _ in range(n):
            name = r.u30()
            kind = r.u8()
            k = kind & 0x0F
            t = {"name": name, "kind": k}
            if k in (0, 6):
                t["slot"] = r.u30()
                t["type"] = r.u30()
                vi = r.u30()
                t["vindex"] = vi
                if vi:
                    t["vkind"] = r.u8()
            elif k in (1, 2, 3):
                r.u30()
                t["method"] = r.u30()
            elif k == 4:
                t["slot"] = r.u30()
                t["class"] = r.u30()
            elif k == 5:
                t["slot"] = r.u30()
                t["method"] = r.u30()
            if kind & 0x40:
                mc = r.u30()
                for _ in range(mc):
                    r.u30()
            out.append(t)
        return out

    def mn(self, i):
        if i >= len(self.multinames):
            return "mn#%d" % i
        m = self.multinames[i]
        if m[0] == "q":
            ns = self.strings[self.namespaces[m[1]][1]] if m[1] < len(self.namespaces) else ""
            name = clean(self.strings[m[2]])
            return (ns + "." + name) if ns else name
        if m[0] == "m":
            return clean(self.strings[m[1]])
        if m[0] == "rtq":
            return clean(self.strings[m[1]])
        if m[0] == "gen":
            return self.mn(m[1]) + ".<" + ",".join(self.mn(x) for x in m[2]) + ">"
        if m[0] == "any":
            return "*"
        return "<%s>" % m[0]

    def mn_short(self, i):
        if i < len(self.multinames):
            m = self.multinames[i]
            if m[0] == "q":
                return clean(self.strings[m[2]])
        return self.mn(i)

    def load_enums(self, labels):
        """Releve __constructs__ de chaque enum Haxe : {classe: {membre: libelle}}."""
        self.enums = {}
        # les tableaux __constructs__ sont poses par l'init de script (ou Boot),
        # pas par le cinit de l'enum : on balaie tous les corps.
        for midx, body in self.bodies.items():
            if b"\x56" not in body["code"]:
                continue
            pending = []
            lastlex = None
            owner = None
            for off, name, args in disasm(body["code"]):
                if name in ("getlex", "findpropstrict", "findproperty"):
                    lastlex = self.mn_short(args[0])
                elif name == "pushstring":
                    if not pending:
                        owner = lastlex
                    pending.append(self.strings[args[0]])
                elif name == "newarray":
                    if not pending:
                        owner = lastlex
                    arr = pending[len(pending) - args[0]:] if args[0] else []
                    pending = [arr]
                elif name in ("setproperty", "initproperty"):
                    if (self.mn_short(args[0]) == "__constructs__" and pending
                            and isinstance(pending[-1], list) and owner):
                        cname = owner
                        names = labels.get(cname, [])
                        table = {}
                        for k, member in enumerate(pending[-1]):
                            lab = names[k] if k < len(names) and names[k] else ""
                            table[clean(member)] = "%s.%d%s" % (
                                cname.lstrip("_"), k, ("<" + lab + ">") if lab else "")
                        self.enums[cname] = table
                    pending = []
                elif name not in ("getproperty", "coerce_a", "coerce", "debugline", "label"):
                    pending = []

    def is_runtime_name(self, i):
        m = self.multinames[i]
        return m[0] in ("ml", "rtql"), m[0] in ("rtq", "rtql")

    def label_methods(self):
        for idx, inst in enumerate(self.instances):
            cname = self.mn(inst["name"])
            self.methods[inst["iinit"]]["label"] = (cname, "<init>")
            self.methods[self.classes[idx]["cinit"]]["label"] = (cname, "<cinit>")
            for t in inst["traits"]:
                if "method" in t:
                    pre = {2: "get ", 3: "set "}.get(t["kind"], "")
                    self.methods[t["method"]]["label"] = (cname, pre + self.mn_short(t["name"]))
            for t in self.classes[idx]["traits"]:
                if "method" in t:
                    pre = {2: "get ", 3: "set "}.get(t["kind"], "")
                    self.methods[t["method"]]["label"] = (cname, "static " + pre + self.mn_short(t["name"]))
        for s in self.scripts:
            for t in s["traits"]:
                if "method" in t:
                    self.methods[t["method"]]["label"] = ("<script>", self.mn_short(t["name"]))


# --------------------------------------------------------------------------
# Table d'opcodes
# --------------------------------------------------------------------------
# operandes : u = u30, b = octet signe, B = octet non signe, j = s24 (saut)
OPS = {
    0x01: ("bkpt", ""), 0x02: ("nop", ""), 0x03: ("throw", ""),
    0x04: ("getsuper", "u"), 0x05: ("setsuper", "u"), 0x06: ("dxns", "u"),
    0x07: ("dxnslate", ""), 0x08: ("kill", "u"), 0x09: ("label", ""),
    0x0C: ("ifnlt", "j"), 0x0D: ("ifnle", "j"), 0x0E: ("ifngt", "j"),
    0x0F: ("ifnge", "j"), 0x10: ("jump", "j"), 0x11: ("iftrue", "j"),
    0x12: ("iffalse", "j"), 0x13: ("ifeq", "j"), 0x14: ("ifne", "j"),
    0x15: ("iflt", "j"), 0x16: ("ifle", "j"), 0x17: ("ifgt", "j"),
    0x18: ("ifge", "j"), 0x19: ("ifstricteq", "j"), 0x1A: ("ifstrictne", "j"),
    0x1B: ("lookupswitch", "S"), 0x1C: ("pushwith", ""), 0x1D: ("popscope", ""),
    0x1E: ("nextname", ""), 0x1F: ("hasnext", ""), 0x20: ("pushnull", ""),
    0x21: ("pushundefined", ""), 0x23: ("nextvalue", ""), 0x24: ("pushbyte", "b"),
    0x25: ("pushshort", "u"), 0x26: ("pushtrue", ""), 0x27: ("pushfalse", ""),
    0x28: ("pushnan", ""), 0x29: ("pop", ""), 0x2A: ("dup", ""), 0x2B: ("swap", ""),
    0x2C: ("pushstring", "u"), 0x2D: ("pushint", "u"), 0x2E: ("pushuint", "u"),
    0x2F: ("pushdouble", "u"), 0x30: ("pushscope", ""), 0x31: ("pushnamespace", "u"),
    0x32: ("hasnext2", "uu"),
    0x35: ("li8", ""), 0x36: ("li16", ""), 0x37: ("li32", ""), 0x38: ("lf32", ""),
    0x39: ("lf64", ""), 0x3A: ("si8", ""), 0x3B: ("si16", ""), 0x3C: ("si32", ""),
    0x3D: ("sf32", ""), 0x3E: ("sf64", ""),
    0x40: ("newfunction", "u"), 0x41: ("call", "u"), 0x42: ("construct", "u"),
    0x43: ("callmethod", "uu"), 0x44: ("callstatic", "uu"), 0x45: ("callsuper", "uu"),
    0x46: ("callproperty", "uu"), 0x47: ("returnvoid", ""), 0x48: ("returnvalue", ""),
    0x49: ("constructsuper", "u"), 0x4A: ("constructprop", "uu"),
    0x4C: ("callproplex", "uu"), 0x4E: ("callsupervoid", "uu"),
    0x4F: ("callpropvoid", "uu"), 0x50: ("sxi1", ""), 0x51: ("sxi8", ""),
    0x52: ("sxi16", ""), 0x53: ("applytype", "u"), 0x55: ("newobject", "u"),
    0x56: ("newarray", "u"), 0x57: ("newactivation", ""), 0x58: ("newclass", "u"),
    0x59: ("getdescendants", "u"), 0x5A: ("newcatch", "u"),
    0x5D: ("findpropstrict", "u"), 0x5E: ("findproperty", "u"), 0x5F: ("finddef", "u"),
    0x60: ("getlex", "u"), 0x61: ("setproperty", "u"), 0x62: ("getlocal", "u"),
    0x63: ("setlocal", "u"), 0x64: ("getglobalscope", ""), 0x65: ("getscopeobject", "B"),
    0x66: ("getproperty", "u"), 0x67: ("getouterscope", "u"), 0x68: ("initproperty", "u"),
    0x6A: ("deleteproperty", "u"), 0x6C: ("getslot", "u"), 0x6D: ("setslot", "u"),
    0x6E: ("getglobalslot", "u"), 0x6F: ("setglobalslot", "u"),
    0x70: ("convert_s", ""), 0x71: ("esc_xelem", ""), 0x72: ("esc_xattr", ""),
    0x73: ("convert_i", ""), 0x74: ("convert_u", ""), 0x75: ("convert_d", ""),
    0x76: ("convert_b", ""), 0x77: ("convert_o", ""), 0x78: ("checkfilter", ""),
    0x80: ("coerce", "u"), 0x81: ("coerce_b", ""), 0x82: ("coerce_a", ""),
    0x83: ("coerce_i", ""), 0x84: ("coerce_d", ""), 0x85: ("coerce_s", ""),
    0x86: ("astype", "u"), 0x87: ("astypelate", ""), 0x88: ("coerce_u", ""),
    0x89: ("coerce_o", ""), 0x90: ("negate", ""), 0x91: ("increment", ""),
    0x92: ("inclocal", "u"), 0x93: ("decrement", ""), 0x94: ("declocal", "u"),
    0x95: ("typeof", ""), 0x96: ("not", ""), 0x97: ("bitnot", ""),
    0xA0: ("add", ""), 0xA1: ("subtract", ""), 0xA2: ("multiply", ""),
    0xA3: ("divide", ""), 0xA4: ("modulo", ""), 0xA5: ("lshift", ""),
    0xA6: ("rshift", ""), 0xA7: ("urshift", ""), 0xA8: ("bitand", ""),
    0xA9: ("bitor", ""), 0xAA: ("bitxor", ""), 0xAB: ("equals", ""),
    0xAC: ("strictequals", ""), 0xAD: ("lessthan", ""), 0xAE: ("lessequals", ""),
    0xAF: ("greaterthan", ""), 0xB0: ("greaterequals", ""), 0xB1: ("instanceof", ""),
    0xB2: ("istype", "u"), 0xB3: ("istypelate", ""), 0xB4: ("in", ""),
    0xC0: ("increment_i", ""), 0xC1: ("decrement_i", ""), 0xC2: ("inclocal_i", "u"),
    0xC3: ("declocal_i", "u"), 0xC4: ("negate_i", ""), 0xC5: ("add_i", ""),
    0xC6: ("subtract_i", ""), 0xC7: ("multiply_i", ""),
    0xD0: ("getlocal_0", ""), 0xD1: ("getlocal_1", ""), 0xD2: ("getlocal_2", ""),
    0xD3: ("getlocal_3", ""), 0xD4: ("setlocal_0", ""), 0xD5: ("setlocal_1", ""),
    0xD6: ("setlocal_2", ""), 0xD7: ("setlocal_3", ""),
    0xEF: ("debug", "BuBu"), 0xF0: ("debugline", "u"), 0xF1: ("debugfile", "u"),
    0xF2: ("bkptline", "u"),
}

BRANCHES = {"ifnlt", "ifnle", "ifngt", "ifnge", "iftrue", "iffalse", "ifeq",
            "ifne", "iflt", "ifle", "ifgt", "ifge", "ifstricteq", "ifstrictne"}


def disasm(code):
    """Retourne la liste [(offset, nom, operandes)] ; les sauts portent une
    adresse absolue ; lookupswitch porte (defaut, [cibles])."""
    r = Reader(code)
    out = []
    while r.p < len(code):
        off = r.p
        op = r.u8()
        if op not in OPS:
            out.append((off, "??0x%02x" % op, []))
            continue
        name, spec = OPS[op]
        args = []
        if spec == "S":
            default = off + r.s24()
            count = r.u30()
            cases = [off + r.s24() for _ in range(count + 1)]
            args = [default, cases]
        else:
            for ch in spec:
                if ch == "u":
                    args.append(r.u30())
                elif ch == "b":
                    v = r.u8()
                    args.append(v - 256 if v > 127 else v)
                elif ch == "B":
                    args.append(r.u8())
                elif ch == "j":
                    rel = r.s24()
                    args.append(r.p + rel)
        out.append((off, name, args))
    return out


# --------------------------------------------------------------------------
# Pseudo-code a goto (execution symbolique de la pile)
# --------------------------------------------------------------------------
BINOPS = {"add": "+", "subtract": "-", "multiply": "*", "divide": "/",
          "modulo": "%", "lshift": "<<", "rshift": ">>", "urshift": ">>>",
          "bitand": "&", "bitor": "|", "bitxor": "^", "equals": "==",
          "strictequals": "===", "lessthan": "<", "lessequals": "<=",
          "greaterthan": ">", "greaterequals": ">=", "instanceof": "instanceof",
          "in": "in", "add_i": "+", "subtract_i": "-", "multiply_i": "*",
          "istypelate": "is", "astypelate": "as"}
CONDS = {"ifnlt": "!(%s < %s)", "ifnle": "!(%s <= %s)", "ifngt": "!(%s > %s)",
         "ifnge": "!(%s >= %s)", "ifeq": "%s == %s", "ifne": "%s != %s",
         "iflt": "%s < %s", "ifle": "%s <= %s", "ifgt": "%s > %s",
         "ifge": "%s >= %s", "ifstricteq": "%s === %s", "ifstrictne": "%s !== %s"}
NOOP_CONV = {"convert_s", "convert_i", "convert_u", "convert_d", "convert_b",
             "convert_o", "coerce_b", "coerce_a", "coerce_i", "coerce_d",
             "coerce_s", "coerce_u", "coerce_o", "coerce", "sxi1", "sxi8",
             "sxi16", "checkfilter", "esc_xelem", "esc_xattr"}


def paren(e):
    if any(c in e for c in " ?") and not (e.startswith("(") and e.endswith(")") and e.count("(") == 1):
        return "(" + e + ")"
    return e


class Pseudo:
    def __init__(self, abc, midx):
        self.abc = abc
        self.midx = midx
        self.body = abc.bodies[midx]
        self.ins = disasm(self.body["code"])
        self.index = {off: i for i, (off, _, _) in enumerate(self.ins)}
        self.targets = set()
        for off, name, args in self.ins:
            if name in BRANCHES or name == "jump":
                self.targets.add(args[0])
            elif name == "lookupswitch":
                self.targets.add(args[0])
                self.targets.update(args[1])
        for e in self.body["exc"]:
            self.targets.add(e[2])
        self.nparams = len(abc.methods[midx]["params"])
        self.nested = []

    def local(self, n):
        if n == 0:
            return "this"
        if n <= self.nparams:
            return "arg%d" % n
        return "L%d" % n

    def name_operands(self, i, stack):
        """Depile les composantes runtime d'un multiname ; retourne le texte
        d'acces (".nom" ou "[expr]")."""
        m = self.abc.multinames[i]
        if m[0] == "ml":
            idx = stack.pop() if stack else "?"
            return "[" + idx + "]"
        if m[0] == "rtql":
            idx = stack.pop() if stack else "?"
            if stack:
                stack.pop()
            return "[" + idx + "]"
        if m[0] == "rtq":
            if stack:
                stack.pop()
            return "." + clean(self.abc.strings[m[1]])
        return "." + self.abc.mn_short(i)

    def render(self):
        abc = self.abc
        lines = []
        stack = []
        dead = False
        entry_depth = {}

        def emit(off, text):
            lines.append("%6d  %s" % (off, text))

        def pop():
            return stack.pop() if stack else "?"

        def spill(off):
            # avant un saut / une etiquette : les valeurs restant sur la pile
            # passent dans des variables de pile s0, s1...
            for k, e in enumerate(stack):
                if e != "s%d" % k:
                    emit(off, "    s%d = %s" % (k, e))
                    stack[k] = "s%d" % k

        for i, (off, name, args) in enumerate(self.ins):
            if off in self.targets:
                if not dead:
                    spill(off)
                    entry_depth.setdefault(off, len(stack))
                depth = entry_depth.get(off, 0)
                stack[:] = ["s%d" % k for k in range(depth)]
                for e in self.body["exc"]:
                    if e[2] == off:
                        stack[:] = ["<exception>"]
                lines.append("L%d:" % off)
                dead = False
            if dead:
                continue
            a = args
            if name in ("label", "nop", "debug", "debugline", "debugfile",
                        "bkpt", "bkptline", "kill"):
                continue
            if name in NOOP_CONV:
                continue
            if name == "astype":
                continue
            if name == "istype":
                stack.append("(%s is %s)" % (pop(), abc.mn_short(a[0])))
            elif name.startswith("getlocal"):
                n = a[0] if a else int(name[-1])
                stack.append(self.local(n))
            elif name.startswith("setlocal"):
                n = a[0] if a else int(name[-1])
                emit(off, "%s = %s" % (self.local(n), pop()))
            elif name in ("inclocal", "inclocal_i", "declocal", "declocal_i"):
                # i++ dont l'ancienne valeur est encore sur la pile : on la fige
                # dans un temporaire, sinon la lecture afficherait la nouvelle.
                loc = self.local(a[0])
                if loc in stack:
                    tmp = "t%d" % off
                    emit(off, "%s = %s" % (tmp, loc))
                    stack[:] = [tmp if e == loc else e for e in stack]
                emit(off, "%s%s" % (loc, "++" if name.startswith("inc") else "--"))
            elif name == "pushbyte" or name == "pushshort":
                v = a[0]
                if name == "pushshort" and v > 32767:
                    v -= 65536 if v < 65536 else 0
                stack.append(str(v))
            elif name == "pushint":
                stack.append(str(abc.ints[a[0]]))
            elif name == "pushuint":
                stack.append(str(abc.uints[a[0]]))
            elif name == "pushdouble":
                stack.append(repr(abc.doubles[a[0]]))
            elif name == "pushstring":
                stack.append('"%s"' % abc.strings[a[0]].replace("\n", "\\n"))
            elif name == "pushtrue":
                stack.append("true")
            elif name == "pushfalse":
                stack.append("false")
            elif name == "pushnull":
                stack.append("null")
            elif name == "pushundefined":
                stack.append("undefined")
            elif name == "pushnan":
                stack.append("NaN")
            elif name == "pushnamespace":
                stack.append("<ns>")
            elif name in ("pushscope", "pushwith"):
                pop()
            elif name == "popscope":
                pass
            elif name == "pop":
                e = pop()
                if "(" in e and not e.startswith("s"):
                    emit(off, e)
                elif "(" in e:
                    emit(off, e)
            elif name == "dup":
                e = pop()
                if "(" in e or "new " in e or "++" in e:
                    # evite de dupliquer un appel : on le nomme
                    tmp = "t%d" % off
                    emit(off, "%s = %s" % (tmp, e))
                    e = tmp
                stack.append(e)
                stack.append(e)
            elif name == "swap":
                x = pop()
                y = pop()
                stack.append(x)
                stack.append(y)
            elif name in BINOPS:
                y = pop()
                x = pop()
                stack.append("(%s %s %s)" % (x, BINOPS[name], y))
            elif name in ("negate", "negate_i"):
                stack.append("-" + paren(pop()))
            elif name in ("increment", "increment_i"):
                stack.append("(%s + 1)" % pop())
            elif name in ("decrement", "decrement_i"):
                stack.append("(%s - 1)" % pop())
            elif name == "not":
                stack.append("!" + paren(pop()))
            elif name == "bitnot":
                stack.append("~" + paren(pop()))
            elif name == "typeof":
                stack.append("typeof " + paren(pop()))
            elif name in ("getlex", "findpropstrict", "findproperty", "finddef"):
                if name == "getlex":
                    stack.append(abc.mn_short(a[0]))
                else:
                    stack.append("<scope>")
            elif name in ("getglobalscope",):
                stack.append("<global>")
            elif name == "getscopeobject":
                stack.append("<act>")
            elif name == "getouterscope":
                stack.append("<outer>")
            elif name == "newactivation":
                stack.append("<act>")
            elif name == "getslot":
                o = pop()
                stack.append("%s.slot%d" % (o, a[0]))
            elif name == "setslot":
                v = pop()
                o = pop()
                emit(off, "%s.slot%d = %s" % (o, a[0], v))
            elif name == "getproperty":
                acc = self.name_operands(a[0], stack)
                o = pop()
                if o in ("<scope>", "<global>"):
                    stack.append(acc.lstrip("."))
                elif o in abc.enums and acc[1:] in abc.enums[o]:
                    stack.append(abc.enums[o][acc[1:]])
                else:
                    stack.append(o + acc)
            elif name in ("setproperty", "initproperty"):
                v = pop()
                acc = self.name_operands(a[0], stack)
                o = pop()
                if o in ("<scope>", "<global>"):
                    emit(off, "%s = %s" % (acc.lstrip("."), v))
                else:
                    emit(off, "%s%s = %s" % (o, acc, v))
            elif name == "deleteproperty":
                acc = self.name_operands(a[0], stack)
                o = pop()
                stack.append("delete %s%s" % (o, acc))
            elif name in ("getsuper",):
                acc = self.name_operands(a[0], stack)
                pop()
                stack.append("super" + acc)
            elif name == "setsuper":
                v = pop()
                acc = self.name_operands(a[0], stack)
                pop()
                emit(off, "super%s = %s" % (acc, v))
            elif name in ("callproperty", "callproplex", "callpropvoid",
                          "callsuper", "callsupervoid", "constructprop"):
                argv = [pop() for _ in range(a[1])][::-1]
                acc = self.name_operands(a[0], stack)
                o = pop()
                if name.startswith("callsuper"):
                    o = "super"
                if o in ("<scope>", "<global>"):
                    call = "%s(%s)" % (acc.lstrip("."), ", ".join(argv))
                elif o in abc.enums and acc[1:] in abc.enums[o]:
                    call = "%s(%s)" % (abc.enums[o][acc[1:]], ", ".join(argv))
                else:
                    call = "%s%s(%s)" % (o, acc, ", ".join(argv))
                if name == "constructprop":
                    call = "new " + call
                if name in ("callpropvoid", "callsupervoid"):
                    emit(off, call)
                else:
                    stack.append(call)
            elif name == "call":
                argv = [pop() for _ in range(a[0])][::-1]
                pop()
                f = pop()
                stack.append("%s(%s)" % (f, ", ".join(argv)))
            elif name == "construct":
                argv = [pop() for _ in range(a[0])][::-1]
                f = pop()
                stack.append("new %s(%s)" % (f, ", ".join(argv)))
            elif name == "constructsuper":
                argv = [pop() for _ in range(a[0])][::-1]
                pop()
                emit(off, "super(%s)" % ", ".join(argv))
            elif name in ("callstatic", "callmethod"):
                argv = [pop() for _ in range(a[1])][::-1]
                o = pop()
                stack.append("%s.<method%d>(%s)" % (o, a[0], ", ".join(argv)))
            elif name == "applytype":
                argv = [pop() for _ in range(a[0])][::-1]
                o = pop()
                stack.append("%s.<%s>" % (o, ", ".join(argv)))
            elif name == "newobject":
                items = []
                for _ in range(a[0]):
                    v = pop()
                    k = pop()
                    items.append("%s: %s" % (k.strip('"'), v))
                stack.append("{" + ", ".join(items[::-1]) + "}")
            elif name == "newarray":
                argv = [pop() for _ in range(a[0])][::-1]
                stack.append("[" + ", ".join(argv) + "]")
            elif name == "newfunction":
                self.nested.append(a[0])
                stack.append("<function #%d>" % a[0])
            elif name == "newclass":
                pop()
                stack.append("<class %d>" % a[0])
            elif name == "newcatch":
                stack.append("<catch>")
            elif name == "hasnext2":
                stack.append("hasnext2(%s, %s)" % (self.local(a[0]), self.local(a[1])))
            elif name == "hasnext":
                y = pop()
                x = pop()
                stack.append("hasnext(%s, %s)" % (x, y))
            elif name in ("nextname", "nextvalue"):
                y = pop()
                x = pop()
                stack.append("%s(%s, %s)" % (name, x, y))
            elif name == "returnvoid":
                emit(off, "return")
                dead = True
                stack[:] = []
            elif name == "returnvalue":
                emit(off, "return %s" % pop())
                dead = True
                stack[:] = []
            elif name == "throw":
                emit(off, "throw %s" % pop())
                dead = True
                stack[:] = []
            elif name == "jump":
                spill(off)
                entry_depth.setdefault(a[0], len(stack))
                emit(off, "goto L%d" % a[0])
                dead = True
            elif name in ("iftrue", "iffalse"):
                c = pop()
                spill(off)
                entry_depth.setdefault(a[0], len(stack))
                emit(off, "if (%s%s) goto L%d" % ("" if name == "iftrue" else "!", paren(c) if name == "iffalse" else c, a[0]))
            elif name in CONDS:
                y = pop()
                x = pop()
                spill(off)
                entry_depth.setdefault(a[0], len(stack))
                emit(off, "if (%s) goto L%d" % (CONDS[name] % (x, y), a[0]))
            elif name == "lookupswitch":
                v = pop()
                spill(off)
                default, cases = a
                groups = {}
                for idx, tgt in enumerate(cases):
                    groups.setdefault(tgt, []).append(idx)
                    entry_depth.setdefault(tgt, len(stack))
                entry_depth.setdefault(default, len(stack))
                emit(off, "switch (%s) {" % v)
                for tgt in sorted(groups):
                    if tgt == default:
                        continue
                    emit(off, "    case %s: goto L%d" % (", ".join(map(str, groups[tgt])), tgt))
                extra = ""
                if default in groups:
                    extra = "   // = cas %s" % ", ".join(map(str, groups[default]))
                emit(off, "    default: goto L%d%s" % (default, extra))
                emit(off, "}")
                dead = True
            elif name in ("dxns", "dxnslate"):
                if name == "dxnslate":
                    pop()
            elif name in ("li8", "li16", "li32", "lf32", "lf64"):
                stack.append("%s(%s)" % (name, pop()))
            elif name in ("si8", "si16", "si32", "sf32", "sf64"):
                addr = pop()
                v = pop()
                emit(off, "%s(%s, %s)" % (name, v, addr))
            elif name == "getdescendants":
                acc = self.name_operands(a[0], stack)
                stack.append(pop() + ".." + acc)
            elif name in ("getglobalslot",):
                stack.append("<global>.slot%d" % a[0])
            elif name == "setglobalslot":
                emit(off, "<global>.slot%d = %s" % (a[0], pop()))
            else:
                emit(off, "?? %s %s" % (name, a))
        return lines


def method_sig(abc, midx):
    m = abc.methods[midx]
    lbl = m["label"] or ("?", "anon#%d" % midx)
    params = ", ".join("arg%d:%s" % (k + 1, abc.mn_short(p)) for k, p in enumerate(m["params"]))
    return "%s :: %s(%s):%s   [method %d]" % (lbl[0], lbl[1], params, abc.mn_short(m["ret"]), midx)


def load_labels():
    """Noms lisibles des membres d'enum, lus dans docs/wiki/textes.json
    (l'index @n de chaque section = index de l'enum)."""
    import json
    import os
    here = os.path.dirname(os.path.abspath(__file__))
    path = os.path.join(here, "..", "..", "docs", "wiki", "textes.json")
    if not os.path.exists(path):
        return {}
    data = json.load(open(path, encoding="utf8"))
    sections = {"skills": "_TAction", "etats": "_SState",
                "attaques_eleves": "_SAction", "caracteres": "_SChar",
                "actions": "_TObject", "objets": "_CItem",
                "unlockable-skills": "_TComp", "assistants": "_Helper"}
    out = {}
    for sec, cls in sections.items():
        out[cls] = [(row.get("short-name") or row.get("name") or "")
                    for row in data.get(sec, [])]
    return out


def main():
    out = io.TextIOWrapper(sys.stdout.buffer, encoding="utf8", newline="\n")
    path, mode = sys.argv[1], sys.argv[2]
    cpat = sys.argv[3] if len(sys.argv) > 3 else ""
    mpat = sys.argv[4] if len(sys.argv) > 4 else ""
    labels = load_labels()
    for tagname, data in read_swf_abcs(path):
        abc = Abc(data)
        abc.load_enums(labels)
        if mode == "list":
            for idx, inst in enumerate(abc.instances):
                cname = abc.mn(inst["name"])
                if cpat and cpat not in cname:
                    continue
                out.write("class %s extends %s\n" % (cname, abc.mn(inst["super"])))
                for t in inst["traits"]:
                    if "method" in t:
                        out.write("    %s\n" % method_sig(abc, t["method"]))
                    else:
                        out.write("    var %s : %s\n" % (abc.mn_short(t["name"]), abc.mn_short(t.get("type", 0))))
                for t in abc.classes[idx]["traits"]:
                    if "method" in t:
                        out.write("    %s\n" % method_sig(abc, t["method"]))
                    else:
                        out.write("    static var %s\n" % abc.mn_short(t["name"]))
            continue
        for midx in sorted(abc.bodies):
            lbl = abc.methods[midx]["label"] or ("?", "anon#%d" % midx)
            if cpat and cpat != "*" and cpat not in lbl[0]:
                continue
            if mpat and mpat not in lbl[1] and mpat != str(midx):
                continue
            out.write("\n==== %s\n" % method_sig(abc, midx))
            if mode == "raw":
                for off, name, args in disasm(abc.bodies[midx]["code"]):
                    out.write("%6d  %s %s\n" % (off, name, args))
            else:
                todo = [midx]
                first = True
                while todo:
                    cur = todo.pop(0)
                    if not first:
                        out.write("\n  ---- fonction locale #%d (de la methode %d)\n" % (cur, midx))
                    first = False
                    if cur not in abc.bodies:
                        continue
                    ps = Pseudo(abc, cur)
                    for line in ps.render():
                        out.write(line + "\n")
                    todo.extend(ps.nested)
    out.flush()


if __name__ == "__main__":
    main()

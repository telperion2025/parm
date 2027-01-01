#!/usr/bin/env python3
"""Writes the unit metal from the output of readheaders.py:

    python3 makepas.py metal.json ../src/metal.pas ../tests/layout.m ../tests/tlayout.pp

The last two are a C and a Pascal program that print the sizes of all records
and the values of all constants, to be compared on a Mac.
"""
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
COCOA = os.path.join(HERE, "..", "..", "cocoaint", "src")

RESERVED = set("""and array as asm begin case class const constructor destructor div do
downto else end except exports file finalization finally for function goto if implementation
in inherited initialization inline interface is label library mod nil not object of on
operator or out packed procedure program property raise record repeat resourcestring set shl
shr string then threadvar to try type unit until uses var while with xor self result""".split())

BASIC = {
    "void": None, "float": "single", "double": "double", "char": "AnsiChar",
    "signed char": "cint8", "unsigned char": "cuint8", "short": "cint16",
    "unsigned short": "cuint16", "int": "cint", "unsigned int": "cuint",
    "long": "clong", "unsigned long": "culong", "long long": "clonglong",
    "unsigned long long": "culonglong", "int8_t": "cint8", "uint8_t": "cuint8",
    "int16_t": "cint16", "uint16_t": "cuint16", "int32_t": "cint32",
    "uint32_t": "cuint32", "int64_t": "cint64", "uint64_t": "cuint64",
    "size_t": "size_t", "bool": "cbool", "_Bool": "cbool", "BOOL": "ObjCBOOL",
    "NSInteger": "NSInteger", "NSUInteger": "NSUInteger", "CGFloat": "CGFloat",
    "CGSize": "CGSize", "CGRect": "CGRect", "CGColorSpaceRef": "CGColorSpaceRef",
    "NSRange": "NSRange", "CFTimeInterval": "CFTimeInterval",
    "NSTimeInterval": "NSTimeInterval", "IOSurfaceRef": "IOSurfaceRef",
    "kern_return_t": "cint", "task_id_token_t": "cuint32", "mach_port_t": "cuint32",
    "dispatch_queue_t": "dispatch_queue_t", "dispatch_data_t": "dispatch_data_t",
    "dispatch_block_t": "dispatch_block_t", "instancetype": "id",
    "SEL": "SEL", "id": "id", "Class": "pobjc_class",
    "NSErrorDomain": "NSString", "NSNotificationName": "NSString",
    "NSErrorUserInfoKey": "NSString", "NSRunLoopMode": "NSString",
    "CFStringRef": "CFStringRef",
}
POINTERS = {
    "single": "psingle", "double": "pdouble", "AnsiChar": "PAnsiChar", "cint8": "pcint8",
    "cuint8": "pcuint8", "cint": "pcint", "cuint": "pcuint", "cint32": "pcint32",
    "cuint32": "pcuint32", "cint64": "pcint64", "cuint64": "pcuint64", "culong": "pculong",
    "NSUInteger": "NSUIntegerPtr", "NSInteger": "NSIntegerPtr", "NSRange": "NSRangePtr",
    "ObjCBOOL": "ObjCBOOLPtr", "id": "idPtr", "pointer": "ppointer",
}
# written by hand in metal.inc
INLINE = {
    "MTLSizeMake", "MTLOriginMake", "MTLRegionMake1D", "MTLRegionMake2D", "MTLRegionMake3D",
    "MTLClearColorMake", "MTLSamplePositionMake", "MTLCoordinate2DMake",
    "MTLTextureSwizzleChannelsMake", "MTLIndirectCommandBufferExecutionRangeMake",
    "MTLPackedFloat3Make", "MTLPackedFloatQuaternionMake", "MTL4BufferRangeMake",
}


# the methods of the protocols of CocoaAll, for the classes that adopt them
ADOPTED = {
    "NSCopying": ["function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';"],
    "NSCoding": ["procedure encodeWithCoder(aCoder: NSCoder); message 'encodeWithCoder:';",
                 "function initWithCoder(aDecoder: NSCoder): id; message 'initWithCoder:';"],
    "NSFastEnumeration": [
        "function countByEnumeratingWithState_objects_count(state: NSFastEnumerationStatePtr; "
        "buffer: idPtr; len: NSUInteger): NSUInteger; "
        "message 'countByEnumeratingWithState:objects:count:';"],
}
ADOPTED["NSSecureCoding"] = ADOPTED["NSCoding"] + [
    "class function supportsSecureCoding: ObjCBOOL; message 'supportsSecureCoding';"]
MAX_NAME = 127  # the compiler ignores the rest of an identifier
MAX_SELECTOR = 255


class Skip(Exception):
    pass


def cocoa_classes():
    """The names of the classes that the unit CocoaAll declares."""
    names = set()
    for framework in ("Foundation", "QuartzCore", "CoreData", "AppKit"):
        with open(os.path.join(COCOA, "DefinedClasses%s.pas" % framework)) as f:
            names.update(re.findall(r"^\s*(\w+) = objcclass", f.read(), re.M))
    return names


class Generator:
    def __init__(self, data):
        self.sdk = data["sdk"]
        self.enums, self.records, self.typedefs = {}, {}, {}
        self.protocols, self.classes, self.categories = {}, {}, {}
        self.functions, self.variables, self.constants = {}, {}, {}
        self.loose = []  # constants of enumerations without a name
        self.blocks = {}
        self.constant_names = {}
        self.pointers = {}
        self.skipped = []
        self.cocoa = cocoa_classes()
        last = None
        for d in data["decls"]:
            self.read(d, last)
            last = d
        # an enumeration without a name: its constants come one by one
        named = {c[0] for e in self.enums.values() for c in e[1]}
        self.loose = [c for c in self.loose if c[0] not in named]

    def read(self, d, last):
        kind, name, inner = d["kind"], d.get("name"), d.get("inner", [])
        if kind == "EnumDecl" and name:
            if inner:
                self.enums[name] = (d.get("fixedUnderlyingType", "int"), self.values(inner))
        elif kind == "EnumConstantDecl":
            self.loose += self.values([d])
        elif kind == "RecordDecl":
            if d.get("completeDefinition"):
                self.records[name or "?"] = d
        elif kind == "TypedefDecl":
            if last and last["kind"] == "RecordDecl" and last.get("completeDefinition"):
                tag = last.get("name", "?")
                if tag in self.records and (tag == "?" or d["type"] == "struct " + tag):
                    self.records[name] = self.records.pop(tag)
                    return
            if d["type"] not in ("enum " + name, "struct " + name):
                self.typedefs[name] = d["type"]
        elif kind == "ObjCProtocolDecl":
            self.merge(self.protocols, d)
        elif kind == "ObjCInterfaceDecl":
            self.merge(self.classes, d)
        elif kind == "ObjCCategoryDecl":
            self.categories[(d["interface"], name)] = d
        elif kind == "FunctionDecl":
            self.functions.setdefault(name, d)
        elif kind == "VarDecl":
            (self.constants if d.get("storageClass") == "static" else self.variables)[name] = d

    @staticmethod
    def merge(where, d):
        """A forward declaration doesn't replace the real one."""
        if d["name"] not in where or "inner" in d or \
                ("super" in d and "inner" not in where[d["name"]]):
            where[d["name"]] = d

    def evaluate(self, n):
        kind, inner = n["kind"], n.get("inner", [])
        if kind in ("ConstantExpr", "IntegerLiteral") and "value" in n:
            return int(n["value"])
        if kind == "UnaryOperator":
            v = self.evaluate(inner[0])
            return {"~": ~v, "-": -v, "+": v}[n["opcode"]]
        if kind == "BinaryOperator":
            a, b = (self.evaluate(i) for i in inner)
            return {"|": a | b, "+": a + b, "-": a - b, "*": a * b, "&": a & b,
                    "<<": a << b if b >= 0 else 0, ">>": a >> b if b >= 0 else 0}[n["opcode"]]
        if kind == "DeclRefExpr":
            for _, values in self.enums.values():
                for c, v in values:
                    if c == n["referencedDecl"]:
                        return v
            raise Skip("unknown constant " + n["referencedDecl"])
        if inner:
            return self.evaluate(inner[0])
        raise Skip("no value")

    def values(self, nodes):
        out, value = [], -1
        for n in nodes:
            if n["kind"] == "EnumConstantDecl":
                value = self.evaluate(n["inner"][0]) if "inner" in n else value + 1
                out.append((n["name"], value))
        return out

    # ---- types

    @staticmethod
    def clean(t):
        t = re.sub(r"\b(const|volatile|__strong|__weak|__autoreleasing|__unsafe_unretained|"
                   r"_Nullable|_Nonnull|_Null_unspecified|_Nullable_result|__kindof|struct|enum|"
                   r"restrict|oneway|(?:API|NS|CA|CF)_[A-Z_]+)\b", " ", t)
        t = re.sub(r"__attribute__\(\(.*?\)\)+", " ", t)
        return re.sub(r"\s+", " ", t).strip()

    @staticmethod
    def split(s):
        out, depth, cur = [], 0, ""
        for c in s:
            if c in "(<[":
                depth += 1
            elif c in ")>]":
                depth -= 1
            if c == "," and depth == 0:
                out.append(cur)
                cur = ""
            else:
                cur += c
        return [p.strip() for p in out + [cur] if p.strip() not in ("", "void")]

    def block(self, t, name):
        m = re.match(r"(.*?)\(\s*\^\s*\)\s*\((.*)\)$", t)
        if not m:
            raise Skip("unknown type " + t)
        result = self.pascal(m.group(1))
        args = "; ".join("arg%d: %s" % (i + 1, self.pascal(a))
                         for i, a in enumerate(self.split(m.group(2))))
        text = "reference to " + ("procedure" if result is None else "function")
        text += "(%s)" % args if args else ""
        text += ": " + result if result else ""
        for known, other in self.blocks.items():
            if other == text and known == name:
                return known
        self.blocks[name] = text
        return name

    def pascal(self, t, context=None):
        """The Pascal type for a C type; None for void."""
        t = self.clean(t)
        if "^" in t:
            return self.block(t, context or "Block")
        if "(*)" in t:
            raise Skip("function pointer " + t)
        m = re.match(r"(.*?)\s*\[(\d*)\]$", t)
        if m:
            return self.pointer(self.pascal(m.group(1)))
        if t.endswith("*"):
            base = t[:-1].strip()
            plain = re.sub(r"<.*>$", "", base)
            if plain in self.classes or plain in self.cocoa:
                return plain
            return self.pointer(self.pascal(base))
        m = re.match(r"(id|Class)\s*<(.*)>$", t)
        if m:
            names = self.split(m.group(2))
            if m.group(1) == "id" and len(names) == 1 and names[0] in self.protocols:
                return names[0] + "Protocol"
            return "id" if m.group(1) == "id" else "pobjc_class"
        if t in BASIC:
            return BASIC[t]
        if t in self.enums or t in self.records or t in self.typedefs:
            return t
        raise Skip("unknown type " + t)

    def pointer(self, t):
        if t is None:
            return "pointer"
        if t in POINTERS:
            return POINTERS[t]
        if t in self.cocoa:
            return t + "Ptr"
        self.pointers[t] = t + "Ptr"
        return t + "Ptr"

    # ---- methods

    def methods(self, d, members):
        out, seen = [], set()
        for m in d.get("inner", []):
            if m["kind"] != "ObjCMethodDecl":
                continue
            key = (m["name"], m.get("instance", False))
            if key in seen:
                continue
            seen.add(key)
            try:
                out.append(self.method(m, d["name"], members))
            except Skip as e:
                self.skipped.append("%s %s: %s" % (d["name"], m["name"], e))
        return out

    @staticmethod
    def identifier(name, taken=()):
        while name.lower() in RESERVED or name.lower() in taken:
            name += "_"
        return name

    @staticmethod
    def method_name(selector):
        """Without the parts before the last one if the name is too long."""
        parts = selector.rstrip(":").split(":")
        while len("_".join(parts)) > MAX_NAME:
            del parts[-2]
        return "_".join(parts)

    def member_names(self, d):
        """Everything that is visible in a class or protocol, in lower case."""
        names = set()
        while d:
            for m in d.get("inner", []):
                if m["kind"] == "ObjCMethodDecl":
                    names.add(self.method_name(m["name"]).lower())
            for p in d.get("protocols", []):
                if p in self.protocols and self.protocols[p] is not d:
                    names |= self.member_names(self.protocols[p])
            d = self.classes.get(d.get("super"))
        return names

    def method(self, m, owner, members):
        selector = m["name"]
        if len(selector) > MAX_SELECTOR:
            raise Skip("the compiler only supports selectors of %d characters" % MAX_SELECTOR)
        name = self.identifier(self.method_name(selector))
        static = not m.get("instance", False)
        if static and any(o == (selector, True) for o in self.current):
            name += "_"
        args, used = [], {name.lower()} | members
        for p in m.get("inner", []):
            if p["kind"] != "ParmVarDecl":
                continue
            context = owner + "_" + self.method_name(selector) + "_Block"
            t = self.pascal(p["type"], context)
            if m.get("isImplicit") and selector.startswith("set"):
                p = dict(p, name="newValue")
            arg = self.identifier(p.get("name", "arg%d" % (len(args) + 1)), used)
            used = used | {arg.lower()}
            args.append("%s: %s" % (arg, t))
        result = self.pascal(m["returnType"])
        text = "class " if static else ""
        text += "procedure " if result is None else "function "
        text += name
        text += "(%s)" % "; ".join(args) if args else ""
        text += ": " + result if result else ""
        return "    %s; message '%s';" % (text, selector)

    def body(self, d):
        self.current = {(m["name"], m.get("instance", False)) for m in d.get("inner", [])
                        if m["kind"] == "ObjCMethodDecl"}
        return self.methods(d, self.member_names(d))

    def adopted(self, d):
        """A class must declare the methods of its protocols again."""
        out, own = [], {m["name"] for m in d.get("inner", []) if m["kind"] == "ObjCMethodDecl"}
        for p in d.get("protocols", []):
            lines = ["    " + line for line in ADOPTED.get(p, [])]
            if p in self.protocols:
                lines = self.body(self.protocols[p]) + self.adopted(self.protocols[p])
            out += [line for line in lines if line not in out and
                    re.search("message '(.*)'", line).group(1) not in own]
        return out

    def ordered(self, where, parents):
        """Parents before children."""
        out = []

        def visit(name):
            if name in where and name not in out:
                for p in parents(where[name]):
                    visit(p)
                out.append(name)
        for name in where:
            visit(name)
        return out

    def protocol_list(self, names, known):
        out = []
        for p in names:
            if p in self.protocols or p in ("NSObject", "NSCopying", "NSSecureCoding", "NSCoding",
                                            "NSFastEnumeration"):
                out.append(p + "Protocol")
            elif p not in known:
                self.skipped.append("protocol " + p)
        return out

    # ---- records

    def fields(self, d, indent):
        inner = d.get("inner", [])
        lines = []
        for i, f in enumerate(inner):
            if f["kind"] == "FieldDecl" and f.get("name"):
                t = self.clean(f["type"])
                m = re.match(r"(.*?)((?:\[\d+\])+)$", t)
                if m:
                    dims = re.findall(r"\d+", m.group(2))
                    t = "array[%s] of %s" % (",".join("0..%d" % (int(n) - 1) for n in dims),
                                             self.pascal(m.group(1)))
                else:
                    t = self.pascal(t)
                lines.append("%s%s: %s;" % (indent, self.identifier(f["name"]), t))
            elif f["kind"] == "RecordDecl":
                if f.get("tagUsed") != "union":
                    raise Skip("nested record")
                if any(g["kind"] == "FieldDecl" and g.get("name") for g in inner[i + 1:]):
                    raise Skip("union before other fields")
                lines.append(indent + "case longint of")
                nr = 0
                for g in f["inner"]:
                    if g["kind"] == "RecordDecl":
                        part = self.fields(g, "")
                    elif g["kind"] == "FieldDecl" and g.get("name"):
                        part = self.fields({"inner": [g]}, "")
                    else:
                        continue
                    lines.append("%s  %d: (%s);" % (indent, nr, " ".join(part).rstrip(";")))
                    nr += 1
        return lines

    def field_names(self, d):
        """Also those in unions and records without a name."""
        out = []
        for f in d.get("inner", []):
            if f["kind"] == "FieldDecl" and f.get("name"):
                out.append(f["name"])
            elif f["kind"] == "RecordDecl" and not f.get("name"):
                out += self.field_names(f)
        return out

    def record_names(self):
        def parents(d):
            out = []
            for f in d.get("inner", []):
                if f["kind"] == "FieldDecl":
                    t = self.clean(re.sub(r"\[.*", "", f["type"]))
                    t = re.sub(r"^_", "", t) if t not in self.records else t
                    out.append(t)
            return out
        return self.ordered(self.records, parents)

    def constant(self, name, value):
        """The name for Pascal; None for one that differs only in case from another."""
        known = self.constant_names.setdefault(name.lower(), (name, value))
        if known[0] == name:
            return name
        if known[1] == value:
            return None
        return name + "_"

    # ---- output

    def unit(self):
        # the tag of a record is used in some headers: _MTLSize for MTLSize
        for name in list(self.records):
            if name.startswith("_"):
                self.records[name[1:]] = self.records.pop(name)
        records, enums, consts = [], [], []
        for name, (base, values) in self.enums.items():
            enums += ["type", "  %s = %s;" % (name, self.pascal(base)),
                      "  %sPtr = ^%s;" % (name, name), "", "const"]
            enums += ["  %s = %s;" % (self.constant(n, v), v if v < 2**64 - 1 else "High(NSUInteger)")
                      for n, v in values if self.constant(n, v)] + [""]
        for name in self.record_names():
            try:
                records += ["  %s = record" % name] + self.fields(self.records[name], "    ") + \
                           ["  end;", "  %sPtr = ^%s;" % (name, name), ""]
            except Skip as e:
                self.skipped.append("%s: %s" % (name, e))
        for name, value in self.loose:
            consts.append("  %s = %d;" % (name, value))
        for name, d in self.constants.items():
            try:
                value = self.evaluate(d["inner"][0])
                t = self.pascal(d["type"])
                if value < 0 and t in ("NSUInteger", "cuint64"):
                    value += 2**64
                consts.append("  %s = %s(%d);" % (name, t, value))
                self.loose.append((name, value))
            except Skip as e:
                self.skipped.append("%s: %s" % (name, e))

        simple, aliases, bodies = [], [], []
        for name, t in self.typedefs.items():
            if name in self.records or name in self.enums or "_" + name in self.records:
                continue
            try:
                result = self.pascal(t, name)
                if result != name:
                    # the records use some of these
                    (simple if result in BASIC.values() else aliases).append(
                        "  %s = %s;" % (name, result))
            except Skip as e:
                self.skipped.append("%s: %s" % (name, e))
        for name in self.ordered(self.protocols, lambda d: d.get("protocols", [])):
            d = self.protocols[name]
            up = self.protocol_list(d.get("protocols", []), ())
            bodies += ["  %sProtocol = objcprotocol external name '%s'%s" %
                       (name, name, " (%s)" % ", ".join(up) if up else "")]
            bodies += self.body(d) + ["  end;", ""]
        for name in self.ordered(self.classes, lambda d: [d.get("super")]):
            d = self.classes[name]
            if "super" not in d:  # only mentioned in the headers
                if name not in self.protocols and name not in self.cocoa:
                    self.skipped.append("class %s: no declaration" % name)
                continue
            up = [d["super"]] + self.protocol_list(d.get("protocols", []), ())
            bodies += ["  %s = objcclass external (%s)" % (name, ", ".join(up))]
            bodies += self.body(d) + self.adopted(d) + ["  end;", ""]
        for (owner, name), d in self.categories.items():
            bodies += ["  %s_%s = objccategory external (%s)" % (owner, name, owner)]
            bodies += self.body(dict(d, name=owner)) + ["  end;", ""]

        functions, variables = [], []
        for name, d in self.functions.items():
            if d.get("inline"):
                if name not in INLINE:
                    self.skipped.append("inline function " + name)
                continue
            try:
                result = self.pascal(d["type"].split("(")[0])
                args = ["%s: %s" % (self.identifier(p.get("name", "arg%d" % i)),
                                    self.pascal(p["type"], name + "_Block"))
                        for i, p in enumerate(d.get("inner", [])) if p["kind"] == "ParmVarDecl"]
                functions.append("%s %s%s%s; cdecl; external;" % (
                    "procedure" if result is None else "function", name,
                    "(%s)" % "; ".join(args) if args else "", ": " + result if result else ""))
            except Skip as e:
                self.skipped.append("%s: %s" % (name, e))
        for name, d in self.variables.items():
            try:
                variables.append("  %s: %s; cvar; external;" % (name, self.pascal(d["type"])))
            except Skip as e:
                self.skipped.append("%s: %s" % (name, e))

        forward = ["  %sProtocol = objcprotocol;" % p for p in self.protocols]
        forward += ["  %s = objcclass;" % c for c in self.classes if "super" in self.classes[c]]
        pointers = ["  %s = ^%s;" % (p, t) for t, p in self.pointers.items()
                    if t not in self.records and t not in self.enums]
        blocks = ["  %s = %s; cdecl; cblock;" % b for b in self.blocks.items()]
        with open(os.path.join(HERE, "metal.template")) as f:
            text = f.read()
        for key, lines in (("SIMPLE", simple), ("ENUMS", enums), ("RECORDS", records), ("CONSTANTS", consts),
                           ("FORWARD", forward), ("POINTERS", pointers), ("ALIASES", aliases),
                           ("BLOCKS", blocks), ("BODIES", bodies), ("FUNCTIONS", functions),
                           ("VARIABLES", variables), ("SDK", [self.sdk])):
            text = text.replace("@%s@" % key, "\n".join(lines).rstrip())
        return text

    def layout(self):
        """Programs that print the sizes of the records and the constants."""
        records = [r for r in self.record_names() if not any(s.startswith(r + ":") for s in self.skipped)]
        values = [c for e in self.enums.values() for c in e[1]] + self.loose
        # some of the constants are for iOS only
        c = ["/* Generated by utils/makepas.py */", "#include <os/availability.h>",
             "#undef API_UNAVAILABLE", "#define API_UNAVAILABLE(...)", "#import <Metal/Metal.h>",
             "#import <QuartzCore/CAMetalLayer.h>", "#import <QuartzCore/CAMetalDisplayLink.h>",
             "#include <stddef.h>", "#include <stdio.h>", "int main(void) {"]
        p = ["{ Generated by utils/makepas.py }", "program tlayout;", "{$mode objfpc}",
             "uses CocoaAll, metal;", "begin"]
        for r in records:
            fields = self.field_names(self.records[r])
            c.append('  printf("%s %%zu\\n", sizeof(%s));' % (r, r))
            p.append("  writeln('%s ',sizeof(%s));" % (r, r))
            for f in fields:
                c.append('  printf("%s.%s %%zu\\n", __builtin_offsetof(%s, %s));' % (r, f, r, f))
                p.append("  writeln('%s.%s ',PtrUInt(@%sPtr(nil)^.%s));" %
                         (r, f, r, self.identifier(f)))
        for n, v in values:
            c.append('  printf("%s %%llu\\n", (unsigned long long)%s);' % (n, n))
            p.append("  writeln('%s ',QWord(%s));" % (n, self.constant(n, v) or n))
        return "\n".join(c + ["}", ""]), "\n".join(p + ["end.", ""])


def main():
    with open(sys.argv[1]) as f:
        g = Generator(json.load(f))
    with open(sys.argv[2], "w") as f:
        f.write(g.unit())
    if len(sys.argv) > 3:
        for path, text in zip(sys.argv[3:5], g.layout()):
            with open(path, "w") as f:
                f.write(text)
    print("%d protocols, %d classes, %d enumerations, %d records, %d functions" % (
        len(g.protocols), len(g.classes), len(g.enums), len(g.records), len(g.functions)))
    for s in g.skipped:
        print("left out:", s)


main()

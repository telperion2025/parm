#!/usr/bin/env python3
"""Reads Apple's Metal headers with clang and writes the declarations as JSON.

Only works on a Mac with Xcode or its command line tools:

    python3 readheaders.py metal.json

makepas.py turns the result into ../src/metal.pas.
"""
import json
import subprocess
import sys

SOURCE = """
#import <Metal/Metal.h>
#import <QuartzCore/CAMetalLayer.h>
#import <QuartzCore/CAMetalDisplayLink.h>
"""
FILTERS = ["MTL", "CAMetal", "CAEDRMetadata", "CAFrameRateRange"]
# the names of the nodes that describe a declaration or a constant value
KINDS = {
    "EnumDecl", "EnumConstantDecl", "TypedefDecl", "RecordDecl", "FieldDecl",
    "ObjCProtocolDecl", "ObjCInterfaceDecl", "ObjCCategoryDecl", "ObjCMethodDecl",
    "ParmVarDecl", "FunctionDecl", "VarDecl", "ConstantExpr", "IntegerLiteral",
    "UnaryOperator", "BinaryOperator", "ParenExpr", "ImplicitCastExpr",
    "CStyleCastExpr", "DeclRefExpr", "PackedAttr", "AlignedAttr",
}
KEYS = {
    "kind", "name", "instance", "isImplicit", "tagUsed", "completeDefinition",
    "inline", "storageClass", "value", "opcode", "variadic", "init",
}


def trim(node):
    out = {k: v for k, v in node.items() if k in KEYS}
    for key in ("type", "returnType", "fixedUnderlyingType"):
        if key in node:
            t = node[key]
            out[key] = t["qualType"]
            if "desugaredQualType" in t:
                out[key + "Plain"] = t["desugaredQualType"]
    for key in ("super", "interface", "referencedDecl"):
        # a class that is only announced has a super without a name
        if "name" in node.get(key, {}):
            out[key] = node[key]["name"]
    if "protocols" in node:
        out["protocols"] = [p["name"] for p in node["protocols"]]
    inner = [trim(n) for n in node.get("inner", []) if n.get("kind") in KINDS]
    if inner:
        out["inner"] = inner
    return out


def read(name_filter):
    sdk = subprocess.run(["xcrun", "--show-sdk-path"], check=True,
                         capture_output=True, text=True).stdout.strip()
    text = subprocess.run(
        ["xcrun", "clang", "-target", "arm64-apple-macos", "-isysroot", sdk,
         "-x", "objective-c", "-fsyntax-only", "-fblocks", "-fobjc-arc",
         "-Xclang", "-ast-dump=json", "-Xclang", "-ast-dump-filter=" + name_filter, "-"],
        input=SOURCE, check=True, capture_output=True, text=True).stdout
    decoder = json.JSONDecoder()
    pos = 0
    while True:
        while pos < len(text) and text[pos].isspace():
            pos += 1
        if pos >= len(text):
            return
        node, pos = decoder.raw_decode(text, pos)
        if node.get("kind") in KINDS:
            yield trim(node)


def main():
    version = subprocess.run(["xcrun", "--show-sdk-version"], check=True,
                             capture_output=True, text=True).stdout.strip()
    decls = [d for f in FILTERS for d in read(f)]
    with open(sys.argv[1], "w") as f:
        json.dump({"sdk": version, "decls": decls}, f, indent=0, separators=(",", ":"))
    print(len(decls), "declarations, SDK", version)


main()

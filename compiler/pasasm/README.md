# An assembler in Pascal

This began as the assembler of Gioconda, and is under the MIT licence
(`LICENSE`), not the compiler's. Nothing in this folder uses the compiler's
units, so that it can go back there as it is.

| file | what it does |
| --- | --- |
| `armcode.pas` | the instructions of 64-bit ARM: from a name and operands to 32 bits |
| `armregs.inc` | the names of system registers and operations, for it |
| `objfile.pas` | object files: sections, symbols, relocations; written as 64-bit ELF or as Mach-O |
| `asmtext.pas` | reads the text of an assembler file, for any processor |
| `asmarm.pas` | the operands of 64-bit ARM in such a text |
| `as.pas` | the program, `as [-f elf\|macho] [-o file.o] file.s` |

PARMA uses only the first two, for ARM. `compiler/aarch64/agcpumacho.pas` and
`agcpuelf.pas`, which are the compiler's and under its licence, give them the
instructions directly, without writing and reading a text in between. When the
code is not made by LLVM this is the usual way:

| system | the usual way | the other way |
| --- | --- | --- |
| macOS | `-Amacho` | `-Aclang`, clang does it |
| Linux | `-Aelf` | `-Aas`, GNU's `as` does it |

Only the RTL itself still has a few files for `as` (`prt0.as` and the like);
`as.pas` can translate them too.

`as.pas` here does without Intel's instructions, which stayed in Gioconda:

    fpc -O2 -dONLYARM as.pas

## Is it right?

The measure is clang: the same words, relocations and symbols in the same
places. Two scripts compare them. They need Python and clang, Apple's or
another. A third tries what has to be an error.

    test/instructions.py ./as 1 300000
    test/instructions.py ./as test/spellings.s
    test/objects.py --as ./as test/reader.s
    test/refused.sh ./as

The first makes up instructions, or takes the lines of files; the second
compares whole files. Files of
the compiler itself are compared after `-al -Amacho` with

    test/objects.py units/aarch64-darwin/*.s

Apple's own way to write vectors, `add.16b v0, v1, v2`, is not known and is an
error; `add v0.16b, v1.16b, v2.16b` is what to write. Four things are
different on purpose:

- A distance between two places that the linker may move apart becomes a
  relocation. clang settles it at once if it can.
- Code is always aligned to 4 bytes.
- Nothing can be aligned after a `.uleb128` or `.sleb128` of a distance in the
  same section: its length is known only at the end. It is an error.
- Some instructions that do something unpredictable, such as `ldp x1,x1,[x2]`,
  are refused in more cases.

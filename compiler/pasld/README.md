# A linker in Pascal

This began as the linker of Gioconda, and is under the MIT licence
(`LICENSE`), not the compiler's. Nothing in this folder uses the compiler's
units or `SysUtils`, so that it can go back there as it is.

| file | what it does |
| --- | --- |
| `objfiles.pas` | what is in an ELF file, and buffered output; Gioconda's, unchanged |
| `linkcore.pas` | reads object files, archives, shared libraries and linker scripts; finds what is used; fills in the addresses |
| `linkelf.pas` | programs and shared libraries for Linux |
| `linkgio.pas` | programs and kernels for Gioconda |
| `ld.pas` | the program `ld` |

It is for 64-bit Intel and 64-bit ARM, and either can link for the other.

## In PARM

`compiler/ownlink.pas`, which is the compiler's and under its licence, gives
`linkelf` the options that GNU's linker would have got. No other program is
started. This linker is used

- if the option `-XLP` says so (`-XLP-` turns it off again);
- if there is no `ld` for the target, and neither `-XLL` nor LTO is asked
  for. A hint tells it.

Programs that use the C library still need its files (`crt1.o`, `libc.so`
and so on, on Debian the package `libc6-dev`). Programs that do not, need
nothing: PARM writes the object files for Intel and ARM itself too. Only `-Xg`
(debug information in a file of its own) calls GNU's `objcopy`.

## By itself

    fpc -O2 ld.pas
    ./ld -f linux -o program ...

After `-f linux` come the options of GNU's `ld`. Without it the output is
for Gioconda, as before.

## What it can do

- static programs, programs with shared libraries, and shared libraries
- `--gc-sections`, `--as-needed`, `--whole-archive`, `-Bsymbolic`,
  `--export-dynamic`, `-rpath`, `-soname`, `-z now`, `-z relro`, `-Map`, `-s`,
  `-S` and others
- `--build-id`; every kind of hash is SHA-1
- linker scripts as far as `INPUT`, `GROUP`, `SEARCH_DIR`, `ENTRY` and the
  lists of names in version scripts and in the scripts the compiler writes
- C++: groups of sections, weak symbols, tables for exceptions
- threadvars of every kind, versions of symbols, IFUNC

What it cannot:

- `-pie` and `-r`, plugins and thus LTO. It says so.
- 32-bit processors
- code of more than 128 MB for ARM: there are no stubs for longer jumps. It
  says so then.
- put equal strings together. Programs with much C in them are a little
  larger.
- go round the faults of the Cortex-A53 (Raspberry Pi 3).
  `--fix-cortex-a53-843419` is accepted, because gcc always gives it, and
  does nothing. PARM does not ask GNU's linker for it either.

On ARM it is tested with an emulator only, not yet with a real processor.
Static Pascal programs with the C library (`-Xt`) do not link for ARM, with
GNU's linker neither: PARM leaves out what defines `_dl_relocate_static_pie`.

## Is it right?

The measure is GNU's linker: the program must do the same. `test/programs.py`
links 40 combinations of programs in C and C++ and options both ways and
compares what they print. It needs Python and gcc:

    test/programs.py ./ld
    test/programs.py ./ld --cc aarch64-linux-gnu-gcc \
        --run "qemu-aarch64 -L /usr/aarch64-linux-gnu"

Something to know when changing the places of things: a Pascal program finds
its own beginning by walking down from its code, page by page. See `together`
in `linkelf.pas`.

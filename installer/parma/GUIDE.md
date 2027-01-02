# PARMA: install and use

PARMA, short for Pascal for ARM (And Others), is a branch of Free Pascal whose own code generator makes programs that run about as fast as C. It can also compile through LLVM.

## Install

PARMA needs a Mac with Apple silicon (M1 or later), macOS 11 or later, and Apple's command line tools. If you don't have the tools, run `xcode-select --install` first.

Unpack the package and run its installer in Terminal:

```
tar -xzf parma-VERSION-aarch64-darwin.tar.gz
sh parma-VERSION-aarch64-darwin/install.sh --path
```

- PARMA goes into `~/.parma`, so no administrator password is needed. For another folder, add `--prefix FOLDER`.
- `--path` adds PARMA to your PATH, in `~/.zprofile`. Leave it out if you'd rather do that yourself.
- The programs aren't signed with an Apple certificate. The installer removes the "downloaded" mark from its own copy, because macOS would otherwise refuse to start them.

To check it, open a new Terminal window and run `parma -iV`, which prints the Free Pascal version that PARMA is based on.

**Update:** run the installer of the new package in the same way. It replaces the old version and keeps your settings in `etc/parma-user.cfg`.

**Update from PARM:** PARMA was called PARM up to version 0.9.1. The installer moves `~/.parm` to `~/.parma` with your settings, and leaves a link in its place. The command `parm` still works.

**Remove:** delete `~/.parma`, the link `~/.parm` if there is one, and the PARMA or PARM lines in `~/.zprofile`.

## Compile a program

```
parma -O3 hello.pas
./hello
```

`parma` takes the same options as Free Pascal's `fpc`. Without an option such as `-O3`, the program isn't optimised.

| For | Use |
|---|---|
| Fastest program | `-O3` |
| Finding mistakes | `-dDEBUG`: debug information, line numbers in error reports, and checks on ranges, overflow, input/output, stack and object types |
| Finished program without symbols | `-dRELEASE`: `-O3` and a smaller file |
| Debugging in lldb | `-gw -O-` |
| Range checks in a fast program | `-O3 -Cr` |

With `-dDEBUG` you get a folder such as `hello.dSYM` next to the program. Keep them together, because error reports take their line numbers from it. With `-gw`, keep the `.o` files, which hold the information for lldb.

To use an option for all your programs, put it in `~/.parma/etc/parma-user.cfg`, one per line.

## Compile through LLVM

```
parma -Vllvm -O3 hello.pas
```

PARMA has two code generators. Without an option it uses its own. With `-Vllvm`, it compiles through LLVM, as PARMA did up to version 0.9.3. Which one makes the faster program depends on the program, so try both if speed matters.

- Put `-Vllvm` on the command line. It doesn't work in `parma-user.cfg`.
- The two can't use each other's compiled units. If you change from one to the other, add `-B` to compile your units again.
- From `-O2`, LLVM may calculate with several floats at once, as C compilers do. Dividing a float by zero then gives infinity. `-OoNORELAXFP` prevents that, and makes array maths slower.
- `-OoFASTMATH` also lets the compiler reorder calculations, so results can differ slightly.

## If something goes wrong

- **The SDK, clang or the linker isn't found, or Xcode was installed, updated or removed:** run `~/.parma/bin/parma-setup`. It finds the tools again and compiles a test program.
- **"Can't find unit system":** look for a file `~/.fpc.cfg` from another Free Pascal. It is read instead of PARMA's settings, so rename it.
- **The linker warns "no platform load command found" for a file ending in `.or`:** that is a program's resources. The warning is harmless.
- **`windres` isn't found:** PARMA can't read `.rc` files on a Mac without that extra program. Use a `.res` file.
- **A unit was compiled by another version:** delete the `.ppu` and `.o` files that Free Pascal made in your project, and compile again.

## Licences

PARMA is based on Free Pascal. The compiler is under the GPL. The run-time library and packages are under the LGPL, with an exception that lets you distribute your own programs under any terms. The texts are in the `doc` folder. If you pass this package on, pass on the source package of the same version with it.

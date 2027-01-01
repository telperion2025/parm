#!/bin/bash
# Builds PARMA and packs it for the kind of computer it runs on: a Mac with
# Apple silicon, or Linux on ARM64 or x86-64. The package holds two compilers,
# each with its own compiled units: the one with PARMA's own code generator,
# and the one that compiles through LLVM, which "parma -Vllvm" starts.
#
# usage: package.sh BOOTSTRAP_COMPILER WORK [COMMIT]
#   BOOTSTRAP_COMPILER  ppca64 or ppcx64 of Free Pascal 3.2.2
#   WORK    folder for the build, the logs and the finished files
#   COMMIT  what to build, HEAD if left out. Uncommitted changes are left out.
#           Not used in an unpacked source package, which is built as it is.
#   JOBS    packages to build at the same time, 4 if left out
set -eo pipefail
[ $# -ge 2 ] || { sed -n '2,13s/^# \{0,1\}//p' "$0"; exit 1; }
here=$(cd "$(dirname "$0")" && pwd -P)
repo=$(cd "$here/../.." && pwd -P)
boot=$(cd "$(dirname "$1")" && pwd -P)/$(basename "$1")
mkdir -p "$2"; work=$(cd "$2" && pwd -P)
jobs=${JOBS:-4}

case $(uname -m) in
  arm64|aarch64) cpu=aarch64; ppc=ppca64;;
  x86_64) cpu=x86_64; ppc=ppcx64;;
  *) echo "unsupported processor" >&2; exit 1;;
esac
if [ "$(uname)" = Darwin ]; then
  target=$cpu-darwin
  # what the oldest Macs with Apple silicon run. No -Cp here: the default
  # processor is the one that all of them can run.
  export MACOSX_DEPLOYMENT_TARGET=11.0
else
  target=$cpu-linux
fi
src=$work/src; srcllvm=$work/src-llvm; log=$work/log; stage=$work/stage; clean=$work/source
case $work/ in "$repo"/*) echo "WORK has to be outside the source" >&2; exit 1;; esac
rm -rf "$src" "$srcllvm" "$log" "$stage" "$clean"; mkdir -p "$log" "$stage" "$clean"

step() { # NAME command...
  local name=$1; shift; echo "$(date +%H:%M:%S) $name"
  "$@" > "$log/$name.log" 2>&1 || { tail -25 "$log/$name.log"; echo "FAILED, see $log/$name.log" >&2; exit 1; }
}

# a source package has the file COMMIT, a clone has .git
if [ -f "$repo/COMMIT" ]; then
  cp -Rp "$repo/." "$clean/"
else
  commit=$(git -C "$repo" rev-parse "${3:-HEAD}")
  git -C "$repo" archive "$commit" | tar -x -C "$clean"
  echo "$commit" > "$clean/COMMIT"
fi
commit=$(cat "$clean/COMMIT")
# -p, because the compiler compares the dates of source files: with new dates it
# takes its own cgbase.pas for the source of the macOS unit CGBase
cp -Rp "$clean" "$src"
version=$(cat "$src/installer/parma/VERSION")
name=parma-$version-$target
files=$src/installer/parma

# SYS and LLVM: the same settings that parma-setup writes on the user's computer
mkdir -p "$work/probe/bin" "$work/probe/etc"
sed '/^if \[ -f "\$HOME/,$d' "$files/parma-setup" > "$work/probe/bin/parma-setup"
sh "$work/probe/bin/parma-setup"
llvm=$(grep '^-Clv' "$work/probe/etc/parma-local.cfg")
sys=$(grep '^-[FX]' "$work/probe/etc/parma-local.cfg" | tr '\n' ' ')

# Free Pascal 3.2.2 can't assemble the vector instructions in the run-time
# library for ARM64. So there it first builds this version's compiler with its
# own units, and that compiler starts the cycle.
first() (
  units=$(dirname "$boot")/units/$target
  mkdir -p "$work/first/units" && cp -R "$src/compiler" "$work/first/src" && cd "$work/first/src" &&
  "$boot" -n "-Fu$units/rtl" $sys -FU../units -FE.. utils/msg2inc.pp &&
  ../msg2inc msg/errore.msg msg msg &&
  "$boot" -n "-Fu$units/*" "-Fu$units/rtl" $sys -O2 -Sgic -d$cpu -Fuarmgen -Fupasasm -Fupasld \
    -Fu$cpu -Fi$cpu -Fusystems -Fi. -FU../units -FE.. -o../$ppc pp.pas
)
if [ $cpu = aarch64 ]; then
  rm -rf "$work/first"
  step first-compiler first
  boot=$work/first/$ppc
fi

step compiler make -C "$src/compiler" cycle FPC="$boot" OPT="-O2 $sys"
new=$src/compiler/$ppc
opt="-O2 $sys"
step rtl make -C "$src/rtl" clean all FPC="$new" OPT="$opt"
step packages make -C "$src/packages" all FPC="$new" OPT="$opt" FPMAKEOPT="-T $jobs"
step tools make -C "$src/compiler/utils" all FPC="$new" OPT="$opt"
step utils make -C "$src/utils" all FPC="$new" OPT="$opt" FPMAKEOPT="-T $jobs"
# the run-time library writes its package description with this
fpcmake=$(ls "$src"/utils/fpcm/bin/*/fpcmake)

cp -Rp "$clean" "$srcllvm"
step llvm-compiler make -C "$srcllvm/compiler" cycle LLVM=1 FPC="$new" OPT="-O2 $sys" OPTNEW="$llvm"
newllvm=$srcllvm/compiler/$ppc
optllvm="-O2 $llvm $sys"
step llvm-rtl make -C "$srcllvm/rtl" clean all FPC="$newllvm" OPT="$optllvm"
step llvm-packages make -C "$srcllvm/packages" all FPC="$newllvm" OPT="$optllvm" FPMAKEOPT="-T $jobs"

root=$stage/$name; base=$work/installed; basellvm=$work/installed-llvm; rm -rf "$base" "$basellvm"
for d in rtl packages compiler/utils utils; do
  step "install-$(echo $d | tr / -)" make -C "$src/$d" install FPC="$new" OPT="$opt" \
    FPCMAKE="$fpcmake" INSTALL_PREFIX="$base"
done
for d in rtl packages; do
  step "install-llvm-$d" make -C "$srcllvm/$d" install FPC="$newllvm" OPT="$optllvm" \
    FPCMAKE="$fpcmake" INSTALL_PREFIX="$basellvm"
done
fpc=$("$new" -iV)
mkdir -p "$root/bin" "$root/etc" "$root/lib/fpc/$fpc" "$root/src" "$root/doc"
cp "$new" "$root/bin/"
cp "$newllvm" "$root/bin/$ppc-llvm"
# fppkg and fpcmkcfg are left out: they are set up for Free Pascal itself
for t in fpc fpcres fpcreslipo ppudump ppumove ppufiles ppdep ptop h2pas instantfpc fpcmake delp rstconv data2inc; do
  [ ! -f "$base/bin/$t" ] || cp "$base/bin/$t" "$root/bin/"
done
ln -s fpc "$root/bin/parma"
# the names from when PARMA was called PARM
ln -s fpc "$root/bin/parm"
ln -s parma-setup "$root/bin/parm-setup"
ln -s parma.json "$root/parm.json"
cp "$files/parma-setup" "$root/bin/"
cp -R "$base/lib/fpc/$fpc/units" "$root/lib/fpc/$fpc/"
cp -R "$basellvm/lib/fpc/$fpc/units" "$root/lib/fpc/$fpc/units-llvm"
cp "$files/fpc.cfg" "$files/parma-user.cfg" "$root/etc/"
cp "$work/probe/etc/parma-local.cfg" "$root/etc/"
cp -Rp "$clean/rtl" "$clean/packages" "$root/src/"
cp "$files/install.sh" "$root/"
cp "$files/GUIDE.md" "$root/doc/"
cp "$src/compiler/COPYING.txt" "$root/doc/COPYING-compiler.txt"
cp "$src/rtl/COPYING.txt" "$root/doc/COPYING-libraries.txt"
cp "$src/rtl/COPYING.FPC" "$root/doc/COPYING-libraries-exception.txt"
chmod 755 "$root"/bin/* "$root/install.sh"
cat > "$root/parma.json" <<J
{
  "name": "PARMA",
  "version": "$version",
  "commit": "$commit",
  "fpcVersion": "$fpc",
  "compiler": "bin/fpc",
  "target": "$target",
  "source": "src"
}
J

echo "$(date +%H:%M:%S) packing"
# without the name of the user, and without macOS's extra ._ files
if [ "$(uname)" = Darwin ]; then
  export COPYFILE_DISABLE=1
  owner="--no-xattrs --uid 0 --gid 0 --uname root --gname root"
else
  owner="--owner=root:0 --group=root:0"
fi
tar -C "$stage" $owner -czf "$work/$name.tar.gz" "$name"
# the licences ask for the complete source next to a package that is shared
mv "$clean" "$stage/parma-$version-source"
tar -C "$stage" $owner -czf "$work/parma-$version-source.tar.gz" "parma-$version-source"
cd "$work"
{ shasum -a 256 "$name.tar.gz" "parma-$version-source.tar.gz" 2>/dev/null ||
  sha256sum "$name.tar.gz" "parma-$version-source.tar.gz"; } | tee SHA256SUMS
ls -lh "$name.tar.gz" "parma-$version-source.tar.gz"

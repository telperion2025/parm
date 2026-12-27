#!/bin/bash
# Compares the native code generator with the LLVM backend of the same source
# tree on macOS/AArch64: run time, compile time and code size, and which of
# LLVM's optimisations matter. Everything is written to WORK.
#
# usage: codegen.sh BOOTSTRAP_COMPILER TREE WORK build|run|compile
#   BOOTSTRAP_COMPILER  native ppca64 that knows the vector instructions in
#                       rtl/aarch64, such as "native" from run.sh; 3.2.2 doesn't
#   TREE                source tree; it is built in, so use a scratch copy
#   LLVMVER             -Clv version of the clang on the PATH
#   REPS                timing rounds (default 7)
set -eo pipefail
BOOT=$1; TREE=$(cd "$2" && pwd); mkdir -p "$3"; WORK=$(cd "$3" && pwd); PART=$4
HERE=$(cd "$(dirname "$0")" && pwd); REPS=${REPS:-7}; OUT=$WORK/out; mkdir -p "$OUT"
SYS="-XR$(xcrun --show-sdk-path)"; CLANG="-Clv${LLVMVER:-Xcode-16}"; P=$TREE/packages
PKG="-Fu$P/rtl-generics/src -Fi$P/rtl-generics/src/inc -Fu$P/rtl-objpas/src/inc -Fi$P/rtl-objpas/src/inc -Fu$P/rtl-extra/src/inc -Fu$P/fcl-hash/src"
CDIRS="-daarch64 -Fu$TREE/compiler/armgen -Fu$TREE/compiler/aarch64 -Fi$TREE/compiler/aarch64 -Fu$TREE/compiler/systems -Fi$TREE/compiler -Fu$TREE/compiler -Sgic"
run() { local log=$WORK/$1.log; shift; "$@" > "$log" 2>&1 || { echo "FAILED, see $log"; tail -15 "$log"; exit 1; }; }
rtl() { # COMPILER UNITS LOG opts
  run "$3" make -j4 -C "$TREE/rtl" clean all FPC="$1" OPT="$4"
  rm -rf "$2"; mv "$TREE/rtl/units/aarch64-darwin" "$2"
}
prog() { # native|llvm NAME SOURCE opts; PARM_XOPT goes to clang
  local c=$1 n=$2 s=$3; shift 3; rm -rf "$WORK/$n.d"; mkdir -p "$WORK/$n.d"
  run "$n" "$WORK/$c/ppc" -n -Fu"$WORK/$c.units" $SYS $PKG -O3 "$@" -FU"$WORK/$n.d" -o"$OUT/$n" "$HERE/$s"
}
abl() { # NAME clang options
  local n=$1; shift; PARM_XOPT="$*" prog llvm "$n" bench.pas $CLANG
}

case $PART in
build)
  mkdir -p "$WORK/native" "$WORK/llvm"
  run native-compiler make -C "$TREE" compiler_cycle OVERRIDEVERSIONCHECK=1 FPC="$BOOT" OPT="-O2 $SYS"
  cp "$TREE/compiler/ppca64" "$WORK/native/ppc"
  rtl "$WORK/native/ppc" "$WORK/native.units" native-rtl "-O2 $SYS"
  mkdir -p "$WORK/llvm.cu"
  # both compilers are compiled by the native one, so that their speed compares
  (cd "$TREE/compiler" && run llvm-compiler "$WORK/native/ppc" -n -Fu"$WORK/native.units" $SYS -O2 \
    -dllvm -Fullvm $CDIRS -FU"$WORK/llvm.cu" -o"$WORK/llvm/ppc" pp.pas)
  rtl "$WORK/llvm/ppc" "$WORK/llvm.units" llvm-rtl "-O2 $CLANG $SYS"
  # FPC looks for clang next to itself first: a wrapper that adds PARM_XOPT
  printf '#!/bin/sh\nexec %s "$@" $PARM_XOPT\n' "$(xcrun -f clang)" > "$WORK/llvm/clang"; chmod +x "$WORK/llvm/clang"
  run clang clang++ -O3 "$HERE/bench.cpp" -o "$OUT/clang"
  prog native native bench.pas
  prog native native-fast bench.pas -OoFASTMATH
  prog native hand hand.pas
  prog llvm hand-llvm hand.pas $CLANG
  prog llvm llvm bench.pas $CLANG
  prog llvm llvm-strictfp bench.pas $CLANG -OoNORELAXFP
  abl no-vector -fno-vectorize -fno-slp-vectorize
  abl no-unroll -fno-unroll-loops
  abl no-inline -mllvm -inline-threshold=-10000
  abl no-sched -mllvm -enable-misched=false -mllvm -enable-post-misched=false
  abl plain -fno-vectorize -fno-slp-vectorize -fno-unroll-loops -mllvm -inline-threshold=-10000 -mllvm -enable-misched=false -mllvm -enable-post-misched=false
  size "$OUT/native" "$OUT/llvm"
  ;;
run)
  python3 "$HERE/run.py" "$OUT" "$WORK/results.csv" "$REPS" \
    clang native native-fast llvm llvm-strictfp no-vector no-unroll no-inline no-sched plain | tee "$WORK/results.txt"
  echo "hand versions, best ms of $REPS (median)" | tee -a "$WORK/results.txt"
  for i in $(seq "$REPS"); do
    for t in "matmul 0 600" "matmul 1 600" "matmul 2 600" "matmul 3 600" "matmul 4 600" \
        "intloop 0 200000" "intloop 1 200000" "intloop 2 200000" "intloop 3 200000" \
        "nbody 0 3000000" "nbody 1 3000000" "sha 0 800000" "sha 1 800000" \
        "hash 0 2000000" "hash 1 2000000" "frame 0 10000000" "frame 1 10000000"; do
      for v in hand hand-llvm; do echo "$v $t $("$OUT/$v" $t)"; done
    done
  done > "$WORK/hand.txt"
  python3 - "$WORK/hand.txt" <<'PY' | tee -a "$WORK/results.txt"
import sys
d={};r={}
for l in open(sys.argv[1]):
    v,t,n,_,res,ms=l.split(); d.setdefault((t,n),{}).setdefault(v,[]).append(float(ms))
    assert r.setdefault(t,res)==res,(t,n,v,res)
for k,x in d.items():
    print("%-8s %s"%k,*["%s %8.1f (%.1f)  "%(v,min(m),sorted(m)[len(m)//2]) for v,m in x.items()])
PY
  ;;
compile)
  t() { # LABEL command...: user+sys and elapsed seconds, best of 5
    local l=$1; shift
    rm -rf "$WORK/t.d"; mkdir -p "$WORK/t.d"; run compile-check "$@"
    for i in 1 2 3 4 5; do rm -rf "$WORK/t.d"; mkdir -p "$WORK/t.d"; /usr/bin/time -p "$@" 2>&1 >/dev/null | awk '{a[$1]=$2} END{print a["real"],a["user"]+a["sys"]}'; done |
      sort -n | awk -v l="$l" 'NR==1||$2<c{c=$2} NR==1{e=$1} END{printf "%-40s elapsed %6.2f  cpu %6.2f\n",l,e,c}'
  }
  for c in ${COMPILERS:-native llvm}; do
    # NOLLVM: compile the same source with both
    X=; [ $c = llvm ] && X="$CLANG -dNOLLVM"
    F="$WORK/$c/ppc -n -Fu$WORK/$c.units $SYS -FU$WORK/t.d -o$WORK/t.d/x $X"
    t "$c small program (hand.pas) -O3" $F -O3 "$HERE/hand.pas"
    t "$c bench.pas and its units -O3" $F $PKG -O3 "$HERE/bench.pas"
    t "$c the compiler itself -O-" $F $CDIRS -O- "$TREE/compiler/pp.pas"
    t "$c the compiler itself -O2" $F $CDIRS -O2 "$TREE/compiler/pp.pas"
    t "$c the compiler itself -O3" $F $CDIRS -O3 "$TREE/compiler/pp.pas"
    t "$c the compiler itself -O2 -s (no assembler, no linker)" $F $CDIRS -O2 -s "$TREE/compiler/pp.pas"
  done | tee "$WORK/compile.txt"
  ;;
esac

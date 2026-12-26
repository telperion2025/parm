#!/bin/sh
# Installs PARM from the unpacked package that this file is in. Run it in
# Terminal: sh install.sh [--prefix FOLDER] [--path]
#   --prefix  where to install, ~/.parm if left out
#   --path    also add PARM to the PATH, in ~/.zprofile (~/.profile on Linux)
set -e
here=$(cd "$(dirname "$0")" && pwd -P)
prefix=$HOME/.parm
path=
fail() { echo "install.sh: $*" >&2; exit 1; }
while [ $# -gt 0 ]; do
  case $1 in
    --prefix) [ $# -gt 1 ] || fail "--prefix needs a folder"; prefix=$2; shift;;
    --path) path=1;;
    *) sed -n '2,5s/^# //p' "$0"; exit 1;;
  esac
  shift
done
case $prefix in /*) ;; *) prefix=$PWD/$prefix;; esac
prefix=${prefix%/}
[ -f "$here/parm.json" ] || fail "run this from the unpacked PARM package"

target=$(sed -n 's/.*"target": *"\([^"]*\)".*/\1/p' "$here/parm.json")
case $(uname -s)-$(uname -m) in
  Darwin-arm64) this=aarch64-darwin;;
  # a Terminal that runs under Rosetta says x86_64
  Darwin-x86_64) if [ "$(sysctl -n hw.optional.arm64 2>/dev/null)" = 1 ]
    then this=aarch64-darwin; else this=x86_64-darwin; fi;;
  Linux-aarch64) this=aarch64-linux;;
  Linux-x86_64) this=x86_64-linux;;
  *) this=$(uname -s)-$(uname -m);;
esac
[ "$this" = "$target" ] || fail "this package is for $target, but this computer is $this"

# replace only an earlier PARM, never another folder
if [ -e "$prefix" ] && [ ! -f "$prefix/parm.json" ] && [ -n "$(ls -A "$prefix")" ]; then
  fail "$prefix already exists and isn't PARM. Choose another folder with --prefix"
fi
[ "$here" != "$prefix" ] || fail "this is already the installed copy"
new=$prefix.new.$$
old=$prefix.old.$$
trap 'rm -rf "$new"' EXIT
mkdir -p "$(dirname "$prefix")"
cp -R "$here" "$new"
[ ! -f "$prefix/etc/parm-user.cfg" ] || cp "$prefix/etc/parm-user.cfg" "$new/etc/parm-user.cfg"
# macOS marks downloaded files and would refuse to start each of the programs,
# because they aren't signed with an Apple certificate
[ "$(uname)" != Darwin ] || xattr -dr com.apple.quarantine "$new" 2>/dev/null || true
"$new/bin/parm-setup" >/dev/null
[ ! -e "$prefix" ] || mv "$prefix" "$old"
mv "$new" "$prefix"
rm -rf "$old"
"$prefix/bin/parm-setup"

if [ -n "$path" ]; then
  if [ "$(uname)" = Darwin ]; then profile=$HOME/.zprofile; else profile=$HOME/.profile; fi
  line="export PATH=\"$prefix/bin:\$PATH\""
  grep -qxF "$line" "$profile" 2>/dev/null || printf '\n# PARM\n%s\n' "$line" >> "$profile"
  echo "Added to the PATH in $profile. Open a new Terminal window to use it."
else
  echo "To type just \"parm\", run this again with --path, or add $prefix/bin to your PATH."
fi

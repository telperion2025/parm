#!/bin/sh
# Installs PARMA from the unpacked package that this file is in. Run it in
# Terminal: sh install.sh [--prefix FOLDER] [--path]
#   --prefix  where to install, ~/.parma if left out
#   --path    also add PARMA to the PATH, in ~/.zprofile (~/.profile on Linux)
set -e
here=$(cd "$(dirname "$0")" && pwd -P)
prefix=$HOME/.parma
former=$HOME/.parm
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
[ -f "$here/parma.json" ] || fail "run this from the unpacked PARMA package"

target=$(sed -n 's/.*"target": *"\([^"]*\)".*/\1/p' "$here/parma.json")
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

# PARMA was called PARM up to version 0.9.1
installed() { [ -f "$1/parma.json" ] || [ -f "$1/parm.json" ]; }
# replace only an earlier PARMA, never another folder
if [ -e "$prefix" ] && ! installed "$prefix" && [ -n "$(ls -A "$prefix")" ]; then
  fail "$prefix already exists and isn't PARMA. Choose another folder with --prefix"
fi
[ "$here" != "$prefix" ] || fail "this is already the installed copy"
# an installed PARM moves to the new folder. Its old folder becomes a link, so
# that a PATH and other programs that name it still work.
if [ "$prefix" != "$HOME/.parma" ] || [ -L "$former" ] || ! installed "$former"; then former=; fi
new=$prefix.new.$$
old=$prefix.old.$$
trap 'rm -rf "$new"' EXIT
mkdir -p "$(dirname "$prefix")"
cp -R "$here" "$new"
for cfg in "$prefix/etc/parma-user.cfg" "$prefix/etc/parm-user.cfg" ${former:+"$former/etc/parm-user.cfg"}; do
  if [ -f "$cfg" ]; then cp "$cfg" "$new/etc/parma-user.cfg"; break; fi
done
# macOS marks downloaded files and would refuse to start each of the programs,
# because they aren't signed with an Apple certificate
[ "$(uname)" != Darwin ] || xattr -dr com.apple.quarantine "$new" 2>/dev/null || true
"$new/bin/parma-setup" >/dev/null
[ ! -e "$prefix" ] || mv "$prefix" "$old"
mv "$new" "$prefix"
rm -rf "$old"
if [ -n "$former" ]; then
  mv "$former" "$old"
  ln -s .parma "$former"
  rm -rf "$old"
  echo "Moved $former to $prefix, and left a link in its place"
fi
"$prefix/bin/parma-setup"

if [ -n "$path" ]; then
  if [ "$(uname)" = Darwin ]; then profile=$HOME/.zprofile; else profile=$HOME/.profile; fi
  line="export PATH=\"$prefix/bin:\$PATH\""
  grep -qxF "$line" "$profile" 2>/dev/null || printf '\n# PARMA\n%s\n' "$line" >> "$profile"
  echo "Added to the PATH in $profile. Open a new Terminal window to use it."
else
  echo "To type just \"parma\", run this again with --path, or add $prefix/bin to your PATH."
fi

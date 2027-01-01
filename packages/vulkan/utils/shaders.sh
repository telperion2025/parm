#!/bin/sh
# Translates the shaders of vulkanrender to SPIR-V and writes them as Pascal arrays
# to src/vkshaders.inc. Needs glslangValidator and spirv-opt.
set -e
cd "$(dirname "$0")/../src"
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
{
  echo '{ Made by utils/shaders.sh from the files in the directory shaders }'
  echo 'const'
  for Name in vert frag; do
    glslangValidator --quiet -V --target-env vulkan1.0 -o "$T/a" shaders/mesh.$Name >&2
    spirv-opt -O --strip-debug "$T/a" -o "$T/b"
    od -An -v -tx4 -w32 "$T/b" | awk -v Name=$Name '
      { for (I=1;I<=NF;I++) { Line=Line (Line==""?"":",") "$" $I; N++ }
        Lines[++L]=Line; Line="" }
      END {
        printf "  %s : array[0..%d] of LongWord = (\n",Name=="vert"?"VertexShader":"FragmentShader",N-1
        for (I=1;I<=L;I++) print "    " Lines[I] (I<L?",":"")
        print "  );" }'
  done
} > "$T/c"
cp "$T/c" vkshaders.inc

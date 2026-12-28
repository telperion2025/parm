#!/bin/sh
# refused.sh AS: what must be an error, and not an object file that is wrong
as=$1; t=$(mktemp -d); bad=0
trap 'rm -rf "$t"' EXIT
while IFS= read -r line; do
  printf "$line\n" > "$t/a.s"
  if "$as" -m aarch64 -f elf -o "$t/a.o" "$t/a.s" 2> "$t/log"; then echo "accepted: $line"; bad=1
  elif ! grep -q Error: "$t/log"; then echo "no message: $line"; bad=1; fi
done <<'END'
x: nop\n.set x, 4
.set x, 4\nx: nop
100: nop
.ascii "\\q"
.ascii "\\x"
.section .g,"aG",%%progbits
.section .g,"a",%%zork
.fill 1,-1,0
mrs x0, no_such_register
.section .bss\n.quad somewhere
str q0, somewhere
ldr q0, =1
ldr x0, [x1]!
b #6
.uleb128 somewhere
a: .uleb128 c-a\n.p2align 3\nc: nop
END
[ $bad = 0 ] && echo "all refused"
exit $bad

#!/usr/bin/env python3
"""instructions.py AS [SEED [COUNT]]: compare the instructions with clang's

COUNT random words go through objdump; what it can read is text that both
clang and AS (as.pas, compiled) translate back. The words have to be the same,
and what clang refuses must not be accepted here either. Both clang and
objdump have to be in the path; Apple's are fine."""
import collections, os, random, re, subprocess, sys, tempfile
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import machofile

AS = os.path.abspath(sys.argv[1])
seed = int(sys.argv[2]) if len(sys.argv) > 2 else 1
count = int(sys.argv[3]) if len(sys.argv) > 3 else 300000
FEATURES = 'neon aes sha2 sha3 fp-armv8 lse crc rdm dotprod fullfp16 fp16fml complxnum jsconv rcpc pauth i8mm sb dit ccpp'.split()
CLANG = ['clang', '-target', 'arm64-apple-macos11', '-c',
         '-march=armv8.5-a+aes+sha2+sha3+fp16+fp16fml+dotprod+i8mm+rcpc+pauth+crc+lse+rdm+sb']
OBJDUMP = ['objdump', '-d', '--no-show-raw-insn', '--mattr=' + ','.join('+' + f for f in FEATURES)]
if subprocess.run(['objdump', '--version'], capture_output=True, text=True).stdout.find('LLVM') < 0:
    OBJDUMP[0] = 'llvm-objdump'
# what depends on where it is, and names of the system that as.pas does not have
SKIP = re.compile(r'(b|bl|cbn?z|tbn?z|adrp?|sysl?|gcs\w*|rprfm|ps?ssbb|ssbb|dfb|tcancel|udf)$|bc?\.')
PLACE = re.compile(r'(ldr|ldrsw|prfm)\s+\S+,\s*(#|0x)')
STRICTER = ('two different', 'address changes', 'unknown system register')

random.seed(seed)
TOPS = [0x1a, 0x1e, 0x5e, 0x7e, 0xd4, 0xd5, 0x38, 0x08, 0x4e, 0x6e, 0x2e, 0x0e, 0x0c, 0x4c, 0x0d, 0x4d,
        0x0f, 0x2f, 0x4f, 0x6f, 0x5f, 0x7f, 0xda, 0x9a, 0xce]
words = []
for _ in range(count):
    w, r = random.getrandbits(32), random.random()
    if r < .35: w = w & 0x9fffffff | 0x0e000000                 # vectors
    elif r < .45: w = w & 0x01ffffff | random.choice(TOPS) << 24
    if random.random() < .3: w = w & ~(31 << 16) | random.choice([0, 1, 31]) << 16
    if random.random() < .1: w |= 31 << 5
    if random.random() < .1: w |= 31
    words.append(w)

tmp = tempfile.TemporaryDirectory()
at = lambda name: os.path.join(tmp.name, name)

def write(name, lines):
    with open(at(name), 'w') as f: f.write('\n'.join(lines) + '\n')

def text(name):
    d = machofile.load(at(name))
    b = d['1 __TEXT,__text bytes']
    return [int.from_bytes(b[i:i + 4], 'little') for i in range(0, len(b), 4)]

def clang():
    write('a.s', ['.text'] + lines)
    e = subprocess.run(CLANG + ['-ferror-limit=0', '-o', at('a.o'), at('a.s')], capture_output=True, text=True).stderr
    return {int(n) - 2 for n in re.findall(r'a\.s:(\d+):\d+: error', e)}

def ours(lines):
    """the words, or what is wrong with a line"""
    wrong, todo = {}, list(lines)
    while True:
        write('b.s', ['.text'] + todo)
        r = subprocess.run([AS, '-f', 'macho', '-m', 'aarch64', '-e', '1000000', '-o', at('b.o'), at('b.s')], capture_output=True, text=True)
        if not r.returncode: break
        found = {int(n) - 2: why for n, why in re.findall(r'b\.s:(\d+): Error: (.*)', r.stderr)}
        if not found: sys.exit(r.stderr)
        for i, why in found.items():
            wrong.setdefault(i, why)
            todo[i] = 'nop'
    return [wrong.get(i, w) for i, w in enumerate(text('b.o'))]

write('w.s', ['.text'] + ['.inst 0x%08x' % w for w in words])
# for ELF, because objdump writes add.16b v0, v1, v2 for Mach-O
subprocess.run(['clang', '-target', 'aarch64-linux-gnu', '-c', '-o', at('w.o'), at('w.s')], check=True)
seen = {}
for l in subprocess.run(OBJDUMP + [at('w.o')], capture_output=True, text=True).stdout.splitlines():
    m = re.match(r'\s*[0-9a-f]+:\s+(.*)', l)
    if not m or m[1].startswith(('<', '.')): continue
    l = re.split(r'\s*(?:;|//|<)', m[1])[0].strip()
    if SKIP.match(l.split()[0]) or PLACE.match(l) or re.search(r'\b[Ss][01]_', l): continue
    seen[l] = 1
lines = list(seen)

bad = clang()
refused = [l for i, l in enumerate(lines) if i in bad]
lines = [l for i, l in enumerate(lines) if i not in bad]
if clang(): sys.exit('clang is not content')
theirs = text('a.o')
accepted = [l for l, w in zip(refused, ours(refused)) if isinstance(w, int)] if refused else []
different = collections.defaultdict(list)
for l, a, b in zip(lines, theirs, ours(lines)):
    if a != b and not (isinstance(b, str) and any(s in b for s in STRICTER)):
        different[l.split()[0]].append('%s: %08x, here %s' % (l, a, b if isinstance(b, str) else '%08x' % b))
print('%d instructions with %d names, %d different; clang refuses %d more, %d of them are accepted here' % (
    len(lines), len({l.split()[0] for l in lines}), sum(map(len, different.values())), len(refused), len(accepted)))
for l in sorted(different)[:40]: print(' ', len(different[l]), different[l][0])
for l in accepted[:10]: print('  accepted:', l)
sys.exit(bool(different or accepted))

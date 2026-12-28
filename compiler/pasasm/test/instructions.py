#!/usr/bin/env python3
"""instructions.py AS [SEED [COUNT]] | AS FILES.s: compare the instructions with clang's

COUNT random words go through objdump; what it can read is text that both
clang and AS (as.pas, compiled) translate back. The words have to be the same,
and what clang refuses must not be accepted here either. Both clang and
objdump have to be in the path; Apple's are fine.

With files, their lines are what is compared, each on its own. An instruction
can often be written in more ways than the one that objdump has."""
import collections, os, random, re, subprocess, sys, tempfile
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import machofile

AS = os.path.abspath(sys.argv[1])
files = [a for a in sys.argv[2:] if not a.isdigit()]
numbers = [int(a) for a in sys.argv[2:] if a.isdigit()] if not files else []
seed, count = (numbers + [1, 300000][len(numbers):])[:2]
FEATURES = 'neon aes sha2 sha3 fp-armv8 lse crc rdm dotprod fullfp16 fp16fml complxnum jsconv rcpc pauth i8mm sb dit ccpp'.split()
CLANG = ['clang', '-target', 'arm64-apple-macos11', '-c', '-x', 'assembler',
         '-march=armv8.5-a+aes+sha2+sha3+fp16+fp16fml+dotprod+i8mm+rcpc+pauth+crc+lse+rdm+sb']
OBJDUMP = ['objdump', '-d', '--no-show-raw-insn', '--mattr=' + ','.join('+' + f for f in FEATURES)]
if subprocess.run(['objdump', '--version'], capture_output=True, text=True).stdout.find('LLVM') < 0:
    OBJDUMP[0] = 'llvm-objdump'
# what depends on where it is, and names of the system that as.pas does not have
SKIP = re.compile(r'(b|bl|cbn?z|tbn?z|adrp?|sysl?|gcs\w*|rprfm|ps?ssbb|ssbb|dfb|tcancel|udf)$|bc?\.')
# lines of files that are not instructions, or ways that as.pas does not have: add.16b v0, v1, v2
SPECIAL = re.compile(r'\.req|\b\d+[bf]$|^(?!b\.)[\w]+\.|\bv\d+\[|^rprfm|@', re.I)
PLACE = re.compile(r'(ldr|ldrsw|prfm)\s+\S+,\s*(#|0x)')
LIMIT = 40
STRICTER = ('two different', 'address changes')

tmp = tempfile.TemporaryDirectory()
at = lambda name: os.path.join(tmp.name, name)

def write(name, lines):
    with open(at(name), 'w') as f: f.write('\n'.join(lines) + '\n')

def text(name):
    d = machofile.load(at(name))
    b = d['1 __TEXT,__text bytes']
    return [int.from_bytes(b[i:i + 4], 'little') for i in range(0, len(b), 8)]

def spread(lines):
    # each has 8 bytes, so that one that becomes two does not move the others
    return ['.text'] + [x for l in lines for x in (l, '.p2align 3')]

said = ''

def clang():
    global said
    write('a.s', spread(lines))
    e = subprocess.run(CLANG + ['-ferror-limit=0', '-o', at('a.o'), at('a.s')], capture_output=True, text=True).stderr
    said = e
    if 'error:' in e and not re.search(r'a\.s:\d+:\d+: error', e): sys.exit(e[:1000])
    return {(int(n) - 2) // 2 for n in re.findall(r'a\.s:(\d+):\d+: error', e)}

def ours(lines):
    """the words, or what is wrong with a line"""
    wrong, todo = {}, list(lines)
    while True:
        write('b.s', spread(todo))
        r = subprocess.run([AS, '-f', 'macho', '-m', 'aarch64', '-e', '1000000', '-o', at('b.o'), at('b.s')], capture_output=True, text=True)
        if not r.returncode: break
        found = {(int(n) - 2) // 2: why for n, why in re.findall(r'b\.s:(\d+): Error: (.*)', r.stderr)}
        if not found: sys.exit(r.stderr)
        for i, why in found.items():
            wrong.setdefault(i, why)
            todo[i] = 'nop'
    return [wrong.get(i, w) for i, w in enumerate(text('b.o'))]

seen = {}

def fromfiles():
    for f in files:
        for l in open(f, errors='replace'):
            l = re.split(r'//|;|/\*', l)[0].strip()
            l = re.sub(r'(?<![\w.@])L(?=\w)', '_L', l)     # or they would have to be here
            if re.match(r'[a-zA-Z][\w.]*(\s+[^:=]*)?$', l) and not l.startswith('.') and not SPECIAL.search(l): seen[' '.join(l.split())] = 1

def fromwords():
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

    write('w.s', ['.text'] + ['.inst 0x%08x' % w for w in words])
    # for ELF, because objdump writes add.16b v0, v1, v2 for Mach-O
    subprocess.run(['clang', '-target', 'aarch64-linux-gnu', '-c', '-o', at('w.o'), at('w.s')], check=True)
    for l in subprocess.run(OBJDUMP + [at('w.o')], capture_output=True, text=True).stdout.splitlines():
        m = re.match(r'\s*[0-9a-f]+:\s+(.*)', l)
        if not m or m[1].startswith(('<', '.')): continue
        l = re.split(r'\s*(?:;|//|<)', m[1])[0].strip()
        if SKIP.match(l.split()[0]) or PLACE.match(l) or re.search(r'\b[Ss][01]_', l): continue
        seen[l] = 1

if files: fromfiles()
else: fromwords()
lines = list(seen)

refused = []
while True:     # some mistakes it only finds once the others are gone
    bad = {i for i in clang() if i < len(lines)}
    if not bad:
        if 'error:' in said: sys.exit(said[:1000])
        break
    refused += [l for i, l in enumerate(lines) if i in bad]
    lines = [l for i, l in enumerate(lines) if i not in bad]
theirs = text('a.o')
# names of what newer processors have are no mistake
NEWER = re.compile(r'(msr|mrs|dc|at|tlbi|ctz|sys)\b', re.I)
accepted = [l for l, w in zip(refused, ours(refused)) if isinstance(w, int) and not NEWER.match(l)] if refused else []
different = collections.defaultdict(list)
for l, a, b in zip(lines, theirs, ours(lines)):
    if a != b and not (isinstance(b, str) and any(s in b for s in STRICTER)):
        different[l.split()[0]].append('%s: %08x, here %s' % (l, a, b if isinstance(b, str) else '%08x' % b))
print('%d instructions with %d names, %d different; clang refuses %d more, %d of them are accepted here' % (
    len(lines), len({l.split()[0] for l in lines}), sum(map(len, different.values())), len(refused), len(accepted)))
for l in sorted(different)[:LIMIT]: print(' ', len(different[l]), different[l][0])
for l in accepted[:LIMIT]: print('  accepted:', l)
sys.exit(bool(different or accepted))

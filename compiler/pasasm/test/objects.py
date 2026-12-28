#!/usr/bin/env python3
"""objects.py [--as AS] FILES.s: compare whole object files with clang's

Without --as: the compiler wrote the files with -al -Amacho, and its own .o
next to each is compared with what clang makes of the .s. With --as: as.pas,
compiled, makes the other one from the same .s."""
import collections, concurrent.futures, os, subprocess, sys, tempfile
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import machofile

files = sys.argv[1:]
AS = None
if files[:1] == ['--as']: AS, files = os.path.abspath(files[1]), files[2:]
tmp = tempfile.TemporaryDirectory()

def one(job):
    n, s = job
    a, b = os.path.join(tmp.name, '%d.a.o' % n), s[:-2] + '.o'
    try:
        r = subprocess.run(['clang', '-target', 'arm64-apple-macos11', '-c', '-o', a, s], capture_output=True, text=True)
        if r.returncode: return s, ['clang: ' + r.stderr[:300]]
        if AS:
            b = os.path.join(tmp.name, '%d.b.o' % n)
            r = subprocess.run([AS, '-f', 'macho', '-m', 'aarch64', '-o', b, s], capture_output=True, text=True)
            if r.returncode: return s, [r.stderr[:300]]
        if not os.path.exists(b): return s, ['there is no ' + b]
        return s, [' '.join(str(p)[:300] for p in d) for d in machofile.diff(a, b)]
    finally:
        for f in [a] + [b] * bool(AS):
            if os.path.exists(f): os.remove(f)

same = 0
with concurrent.futures.ThreadPoolExecutor(os.cpu_count()) as pool:
    for s, d in pool.map(one, enumerate(files)):
        if not d: same += 1
        else: print(s, *d[:5], sep='\n    ')
print('%d of %d the same' % (same, len(files)))
sys.exit(same != len(files))

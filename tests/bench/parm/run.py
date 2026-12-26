#!/usr/bin/env python3
"""Interleaved timing of the bench programs; checks that all variants print the
same results. usage: run.py BINDIR OUT.csv REPS variant..."""
import csv, shutil, subprocess, sys

TESTS = [("nbody", 3000000), ("spectral", 1500), ("matmul", 600), ("mandel", 1400),
         ("fannkuch", 10), ("intloop", 200000), ("sort", 4000000), ("hash", 2000000),
         ("trees", 17), ("sha", 800000), ("strings", 4000000), ("dict", 3000000)]
# these rely on wrap-around, so they can't run with range checks on
WRAPS = {"intloop", "sort", "hash", "sha", "dict"}

bindir, out, reps, variants = sys.argv[1], sys.argv[2], int(sys.argv[3]), sys.argv[4:]
pin = ["taskset", "-c", "2"] if shutil.which("taskset") else []
ref, best, rows = {}, {}, []
for rep in range(reps):
    for test, n in TESTS:
        k = rep % len(variants)
        for v in variants[k:] + variants[:k]:
            if v.endswith("-checks") and test in WRAPS:
                continue
            res, ms = subprocess.run(pin + [f"{bindir}/{v}", test, str(n)], capture_output=True,
                                     text=True, check=True).stdout.split()
            exp = ref.setdefault(test, res)
            if res != exp and not ("." in res and abs(float(res) - float(exp)) <= 1e-6 * abs(float(exp))):
                sys.exit(f"{test}: {v} printed {res}, expected {exp}")
            rows.append((test, v, rep, ms))
            best.setdefault((test, v), []).append(float(ms))
with open(out, "w", newline="") as f:
    csv.writer(f).writerows([("bench", "variant", "rep", "ms")] + rows)
print("best ms (median above best)")
print("%-9s" % "", *["%15s" % v for v in variants])
for test, _ in TESTS:
    cells = []
    for v in variants:
        t = sorted(best.get((test, v), []))
        cells.append("%8.1f(%3.0f%%)  " % (t[0], 100 * (t[len(t) // 2] / t[0] - 1)) if t else "%15s" % "-")
    print("%-9s" % test, *cells)

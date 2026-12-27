#!/usr/bin/env python3
"""programs.py - links small C and C++ programs with ld and with GNU's
linker, runs them and compares what they say.

    test/programs.py path/to/ld [--cc gcc] [--run command]

For ARM on another computer:

    test/programs.py path/to/ld --cc aarch64-linux-gnu-gcc \\
        --run "qemu-aarch64 -L /usr/aarch64-linux-gnu"
"""
import argparse, os, subprocess, sys, tempfile

LIB = r'''
#include <stdio.h>
int counter = 7; int *where(void) { return &counter; }
__thread int mine = 40; int more_mine(void) { return ++mine; }
static __thread int inner = 3; static __thread char inner2 = 1; int inside(void) { return inner++ + inner2; }
int twice(int x) { return 2 * x; }
int (*pick(void))(int) { return twice; }
extern int fromprogram(int) __attribute__((weak)); int back(int x) { return fromprogram ? fromprogram(x) : -1; }
static const char *const words[] = { "one", "two", "three" }; const char *word(int i) { return words[i]; }
__attribute__((constructor)) static void hello(void) { puts("library starts"); }
__attribute__((destructor)) static void bye(void) { puts("library ends"); }
__attribute__((visibility("hidden"))) int secret = 5; int tell(void) { return secret; }
'''
MAIN = r'''
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include <pthread.h>
extern int counter; int *where(void); extern __thread int mine; int more_mine(void); int inside(void);
int twice(int); int (*pick(void))(int); int back(int); const char *word(int); int tell(void);
int fromprogram(int x) { return x + 100; }
int (*table[])(int) = { twice, fromprogram };
static __thread int own = 9; __thread long big[4] = { 1, 2, 3, 4 }; __thread char zeros[100];
static int zero[1000]; int common; extern int nobody __attribute__((weak)); void nothing(void) __attribute__((weak));
static void *run(void *p) { own++; big[2]++; zeros[5] = 1; return (void *)(long)(own + big[2] + mine + zeros[5]); }
__attribute__((constructor(101))) static void a(void) { puts("first"); }
__attribute__((constructor)) static void b(void) { puts("second"); }
static void end(void) { puts("at exit"); }
int main(int argc, char **argv)
{
    pthread_t t; void *r; char buf[64];
    atexit(end);
    counter++; printf("%d %d %d\n", counter, *where(), where() == &counter);
    printf("%d %d %d\n", more_mine(), mine, more_mine()); printf("%d %d\n", inside(), inside());
    printf("%d %d %d\n", table[0](4), table[1](4), pick() == twice);
    printf("%d %s %d\n", back(1), word(2), tell());
    pthread_create(&t, 0, run, 0); pthread_join(t, &r); printf("%ld %d %ld\n", (long)r, own, big[2]);
    snprintf(buf, 64, "%.3f %zu %d", sin(argc), strlen(argv[0]) > 0 ? sizeof zero : 0, common); fprintf(stdout, "%s\n", buf);
    printf("%d %d\n", &nobody == 0, nothing == 0); if (nothing) nothing();
    qsort(buf, 4, 1, (int (*)(const void *, const void *))strcmp);
    return 3;
}
'''
CPP = r'''
#include <iostream>
#include <stdexcept>
#include <map>
#include <string>
#include <vector>
#include <typeinfo>
struct Base { virtual ~Base() {} virtual int f() const { return 1; } }; struct Other : Base { int f() const override { return 2; } };
struct Guard { const char *n; ~Guard() { std::cout << "leaving " << n << "\n"; } };
thread_local std::string mine = "threaded";
template<class T> T largest(const std::vector<T> &v) { T r = v.at(0); for (auto &x : v) if (r < x) r = x; return r; }
int deep(int n) { Guard g{"deep"}; if (n == 0) throw std::runtime_error("bottom"); return deep(n - 1) + 1; }
int main()
{
    std::map<std::string, int> m{{"b", 2}, {"a", 1}}; for (auto &p : m) std::cout << p.first << p.second << " "; std::cout << mine << "\n";
    try { deep(2); } catch (const std::exception &e) { std::cout << e.what() << " " << typeid(e).name() << "\n"; }
    try { std::vector<int>().at(3); } catch (const std::out_of_range &) { std::cout << "range\n"; }
    Base *b = new Other; std::cout << b->f() << dynamic_cast<Other *>(b)->f() << largest<double>({1, 5, 3}) << "\n"; delete b;
}
'''
IFUNC = r'''
#include <stdio.h>
#include <string.h>
static int fast(int x) { return x + 1; } static void *choose(void) { return fast; }
int chosen(int) __attribute__((ifunc("choose"))); int (*volatile p)(int) = chosen;
int main(void) { char a[40]; memset(a, 'x', 39); a[39] = 0; printf("%d %d %d %zu\n", chosen(1), p(2), p == chosen, strlen(a)); return 0; }
'''
MARKS = r'''
#include <stdio.h>
struct item { int a, b; };
__attribute__((section("items"), used)) static struct item x = { 1, 2 }; __attribute__((section("items"), used)) static struct item y = { 3, 4 };
extern struct item __start_items[], __stop_items[]; extern char etext[], edata[], end[];
static int unused(void) { return 77; } int alsounused(void) { return unused(); }
int main(void) { int s = 0; for (struct item *p = __start_items; p < __stop_items; p++) s += p->a * p->b; printf("%d %d\n", s, etext < edata && edata <= end); return 0; }
'''

ap = argparse.ArgumentParser()
ap.add_argument('ld'); ap.add_argument('--cc', default='gcc'); ap.add_argument('--run', default='')
args = ap.parse_args()
cxx = args.cc.replace('gcc', 'g++').replace('clang', 'clang++')
failed = 0

with tempfile.TemporaryDirectory() as d:
    os.mkdir(d + '/bin')
    with open(d + '/bin/ld', 'w') as f:
        f.write('#!/bin/sh\nexec "%s" -f linux "$@"\n' % os.path.abspath(args.ld))
    os.chmod(d + '/bin/ld', 0o755)
    for name, text in [('lib.c', LIB), ('main.c', MAIN), ('cpp.cpp', CPP), ('ifunc.c', IFUNC), ('marks.c', MARKS)]:
        with open(d + '/' + name, 'w') as f:
            f.write(text)

    def compile(source, out, *options):
        subprocess.run([cxx if source.endswith('cpp') else args.cc, '-c', '-O1', '-w', *options, d + '/' + source, '-o', d + '/' + out], check=True)

    def program(title, inputs, *options, cpp=False, before=None):
        """before: arguments to make a library first, with the same linker"""
        global failed
        said = []
        for which in ('gnu', 'own'):
            use = ['-fno-use-linker-plugin'] + (['-B' + d + '/bin/'] if which == 'own' else [])
            out = d + '/' + which
            os.makedirs(out, exist_ok=True)
            cc = cxx if cpp else args.cc
            steps = []
            if before:
                steps.append([args.cc, '-shared', *before, '-o', out + '/libthing.so', *use])
            steps.append([cc, *inputs, '-o', out + '/program', *(['-L' + out, '-lthing', '-Wl,-rpath,' + out] if before else []), '-lm', *options, *use])
            text = ''
            for s in steps:
                r = subprocess.run([x.replace('@', d + '/') if x.startswith('@') else x for x in s], capture_output=True, text=True)
                if r.returncode:
                    text += r.stderr
            if not text:
                r = subprocess.run(args.run.split() + [out + '/program'], capture_output=True, text=True)
                text = '%s%s(%d)' % (r.stdout, r.stderr, r.returncode)
            said.append(text)
        if said[0] == said[1]:
            print('ok   ', title)
        else:
            failed += 1
            print('WRONG', title, "\n--- GNU's\n%s\n--- ours\n%s" % (said[0], said[1]))

    for how, pic in (('', []), (', program with -fPIC', ['-fPIC'])):
        compile('main.c', 'main.o', '-fno-pie', *pic)
        for debug in ([], ['-g']):
            compile('lib.c', 'libpic.o', '-fPIC', *debug)
            t = how + (', -g' if debug else '')
            program('shared library' + t, ['@main.o'], '-no-pie', before=['@libpic.o'])
            program('shared library, now' + t, ['@main.o'], '-no-pie', '-Wl,-z,now', before=['@libpic.o', '-Wl,-z,now'])
            program('shared library, gc, stripped' + t, ['@main.o'], '-no-pie', '-Wl,--gc-sections', '-s', before=['@libpic.o', '-Wl,--gc-sections', '-s'])
            program('all in one' + t, ['@main.o', '@libpic.o'], '-no-pie')
            program('static' + t, ['@main.o', '@libpic.o'], '-static')
            program('static, gc' + t, ['@main.o', '@libpic.o'], '-static', '-Wl,--gc-sections')
    for o in ([], ['-ffunction-sections', '-fdata-sections']):
        compile('cpp.cpp', 'cpp.o', '-fno-pie', *o)
        t = ', sections' if o else ''
        program('C++' + t, ['@cpp.o'], '-no-pie', cpp=True)
        program('C++, gc' + t, ['@cpp.o'], '-no-pie', '-Wl,--gc-sections', cpp=True)
        program('C++, static' + t, ['@cpp.o'], '-static', cpp=True)
        program('C++, static, gc' + t, ['@cpp.o'], '-static', '-Wl,--gc-sections', cpp=True)
    for pic in ('-fno-pie', '-fPIC'):
        compile('ifunc.c', 'ifunc.o', pic)
        compile('marks.c', 'marks.o', pic, '-ffunction-sections')
        for how in ('-no-pie', '-static'):
            program('ifunc %s %s' % (pic, how), ['@ifunc.o'], how)
            program('sections with names %s %s' % (pic, how), ['@marks.o'], how, '-Wl,--gc-sections')
print('%d wrong' % failed if failed else 'all the same')
sys.exit(failed > 0)

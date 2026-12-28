#!/usr/bin/env python3
"""macprograms.py - links small programs in C, C++ and Objective-C with ld
and with Apple's linker, runs them and compares what they say.

    test/macprograms.py path/to/ld [--arch x86_64] [--without-sdk]

With --without-sdk ld gets no SDK and has to do with what is in macOS.

On another system programs can only be linked, which finds the coarse
mistakes. It needs clang and, for C, the header files of a Mac:

    test/macprograms.py path/to/ld --only-link --sdk folder --cflags "-isystem ..."
"""
import argparse, os, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor

LIB = r'''
#include <stdio.h>
int counter = 7; int *where(void) { return &counter; }
__thread int mine = 40; int more_mine(void) { return ++mine; }
static __thread int inner = 3; static __thread char inner2 = 1; int inside(void) { return inner++ + inner2; }
int twice(int x) { return 2 * x; }
int (*pick(void))(int) { return twice; }
static const char *const words[] = { "one", "two", "three" }; const char *word(int i) { return words[i]; }
__attribute__((constructor)) static void hello(void) { puts("library starts"); }
__attribute__((destructor)) static void bye(void) { puts("library ends"); }
__attribute__((visibility("hidden"))) int secret = 5; int tell(void) { return secret; }
__attribute__((weak)) int either(void) { return 1; } int which(void) { return either(); }
int unseen(void) { return 12; }
'''
MAIN = r'''
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include <pthread.h>
extern int counter; int *where(void); extern __thread int mine; int more_mine(void); int inside(void);
int twice(int); int (*pick(void))(int); const char *word(int); int tell(void); int which(void);
__attribute__((weak)) int either(void) { return 2; }
int plus(int x) { return x + 100; }
int (*table[])(int) = { twice, plus }; struct __attribute__((packed)) { char c; const char *s; int *p; } odd = { 'x', "packed", &counter };
static __thread int own = 9; __thread long big[4] = { 1, 2, 3, 4 }; __thread char zeros[100]; __thread long double wide __attribute__((aligned(64))) = 2.5;
static int zero[1000]; int common; int common2[64] __attribute__((aligned(256)));
extern int nobody(void) __attribute__((weak_import));
struct item { int a, b; };
__attribute__((section("__DATA,items"), used)) static struct item x = { 1, 2 }; __attribute__((section("__DATA,items"), used)) static struct item y = { 3, 4 };
extern struct item first __asm("section$start$__DATA$items"), last __asm("section$end$__DATA$items");
static void *run(void *p) { own++; big[2]++; zeros[5] = 1; return (void *)(long)(own + big[2] + mine + zeros[5] + (int)(wide * 2) + (((long)&wide & 63) != 0)); }
__attribute__((constructor(101))) static void a(void) { puts("first"); }
__attribute__((constructor)) static void b(void) { puts("second"); }
static void end(void) { puts("at exit"); }
int choose(int i) { switch (i) { case 1: return 11; case 2: return 7; case 3: return 19; case 4: return 2; case 5: return 77; case 6: return 1; default: return 0; } }
int main(int argc, char **argv)
{
    pthread_t t; void *r; char buf[64]; int s = 0;
    atexit(end);
    counter++; printf("%d %d %d\n", counter, *where(), where() == &counter);
    printf("%d ", more_mine()); printf("%d ", mine); printf("%d\n", more_mine()); printf("%d ", inside()); printf("%d\n", inside());
    printf("%d %d %d\n", table[0](4), table[1](4), pick() == twice);
    printf("%s %d %d %d\n", word(2), tell(), which(), which() == either());
    printf("%c %s %d\n", odd.c, odd.s, *odd.p);
    pthread_create(&t, 0, run, 0); pthread_join(t, &r); printf("%ld %d %ld\n", (long)r, own, big[2]);
    snprintf(buf, 64, "%.3f %zu %d", sin(argc), strlen(argv[0]) > 0 ? sizeof zero : 0, common + common2[3]); fprintf(stdout, "%s\n", buf);
    for (struct item *p = &first; p < &last; p++) s += p->a * p->b;
    printf("%d %d %d\n", s, ((long)common2 & 255) == 0, choose(argc + 4));
    fflush(stdout);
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
#include <cstdlib>
#include <new>
struct Base { virtual ~Base() {} virtual int f() const { return 1; } }; struct Other : Base { int f() const override { return 2; } };
struct Guard { const char *n; ~Guard() { std::cout << "leaving " << n << "\n"; } };
thread_local std::string mine = "threaded"; static int news;
void *operator new(std::size_t n) { news++; return std::malloc(n); } void operator delete(void *p) noexcept { std::free(p); }
template<class T> T largest(const std::vector<T> &v) { T r = v.at(0); for (auto &x : v) if (r < x) r = x; return r; }
int deep(int n) { Guard g{"deep"}; if (n == 0) throw std::runtime_error("bottom"); return deep(n - 1) + 1; }
int main()
{
    std::map<std::string, int> m{{"b", 2}, {"a", 1}}; for (auto &p : m) std::cout << p.first << p.second << " "; std::cout << mine << "\n";
    try { deep(2); } catch (const std::exception &e) { std::cout << e.what() << " " << typeid(e).name() << "\n"; }
    try { std::vector<int>().at(3); } catch (const std::out_of_range &) { std::cout << "range\n"; }
    Base *b = new Other; std::cout << b->f() << dynamic_cast<Other *>(b)->f() << largest<double>({1, 5, 3}) << (news > 0) << "\n"; delete b;
}
'''
CPPLIB = r'''
#include <stdexcept>
#include <string>
struct __attribute__((visibility("default"))) Trouble : std::runtime_error { using runtime_error::runtime_error; };
template<class T> struct Count { static int n; static int more() { return ++n; } }; template<class T> int Count<T>::n = 5;
inline int &shared() { static int s = 1; return s; }
#ifdef LIBRARY
void trouble(int i) { std::string s(i, 'x'); if (i > 2) throw Trouble(s); } int libcount() { shared()++; return Count<int>::more(); }
#else
#include <cstdio>
void trouble(int); int libcount();
int main() { try { trouble(1); trouble(4); } catch (Trouble &t) { printf("caught %s\n", t.what()); } printf("%d ", libcount()); printf("%d ", Count<int>::more()); printf("%d %d\n", libcount(), shared()); }
#endif
'''
OBJC = r'''
#import <Foundation/Foundation.h>
@protocol Speaks <NSObject> - (NSString *)speak; @optional - (int)maybe; @end
@interface Animal : NSObject <Speaks> { int legs; } @property (copy) NSString *name; - (instancetype)initWithName:(NSString *)n; + (int)count; @end
static int animals;
@implementation Animal
+ (void)load { printf("load\n"); }
+ (void)initialize { if (self == [Animal class]) printf("initialize\n"); }
- (instancetype)initWithName:(NSString *)n { if ((self = [super init])) { self.name = n; legs = 4; animals++; } return self; }
- (NSString *)speak { return [NSString stringWithFormat:@"%@ with %d legs", self.name, legs]; }
+ (int)count { return animals; }
@end
@interface Dog : Animal @end @implementation Dog - (NSString *)speak { return [[super speak] stringByAppendingString:@" barks"]; } @end
@interface NSString (Mine) - (NSString *)twiceMine; @end @implementation NSString (Mine) - (NSString *)twiceMine { return [self stringByAppendingString:self]; } @end
int main(void) { @autoreleasepool {
    Animal *a = [[Dog alloc] initWithName:@"Rex"]; printf("%s %d\n", [[a speak] UTF8String], [Animal count]);
    printf("%s %d %d\n", [[@"ab" twiceMine] UTF8String], [a conformsToProtocol:@protocol(Speaks)], [a respondsToSelector:@selector(maybe)]);
    NSArray *s = [@[@3, @1, @2] sortedArrayUsingComparator:^(id x, id y) { return [x compare:y]; }]; printf("%s\n", [[s componentsJoinedByString:@","] UTF8String]);
    @try { [@[] objectAtIndex:5]; } @catch (NSException *e) { printf("%s\n", [[e name] UTF8String]); } @finally { printf("finally\n"); }
    @try { @throw a; } @catch (Dog *d) { printf("a dog\n"); }
    NSMutableDictionary *d = [NSMutableDictionary dictionary]; d[@"k"] = @1.5; printf("%s\n", [[d description] UTF8String]);
} return 0; }
'''
CATEGORY = r'''
#import <Foundation/Foundation.h>
@interface NSNumber (Archived) - (int)archived; @end @implementation NSNumber (Archived) - (int)archived { return [self intValue] + 1; } @end
'''
USECATEGORY = r'''
#import <Foundation/Foundation.h>
@interface NSNumber (Archived) - (int)archived; @end
int main(void) { printf("%d\n", [@41 archived]); return 0; }
'''
WINDOW = r'''
#import <Cocoa/Cocoa.h>
@interface View : NSView @end @implementation View - (void)drawRect:(NSRect)r { [[NSColor redColor] set]; NSRectFill(r); } @end
int main(void) { @autoreleasepool { [NSApplication sharedApplication]; NSWindow *w = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 90, 90) styleMask:NSWindowStyleMaskTitled backing:NSBackingStoreBuffered defer:YES];
    View *v = [[View alloc] initWithFrame:NSMakeRect(0, 0, 90, 90)]; [w setContentView:v]; NSBitmapImageRep *b = [v bitmapImageRepForCachingDisplayInRect:[v bounds]]; [v cacheDisplayInRect:[v bounds] toBitmapImageRep:b];
    NSColor *c = [[b colorAtX:5 y:5] colorUsingColorSpace:[NSColorSpace genericRGBColorSpace]]; printf("%d %d\n", [c redComponent] > 0.8, [c greenComponent] < 0.3); } return 0; }
'''
BUNDLE = r'''
int frommain(int); extern int number; __attribute__((visibility("default"))) int entry(int x) { return frommain(x) + number; }
'''
LOADS = r'''
#include <dlfcn.h>
#include <stdio.h>
int number = 1000; int frommain(int x) { return x * 3; }
int main(int c, char **v) { char n[1000]; snprintf(n, 1000, "%s.bundle", v[0]); void *h = dlopen(n, RTLD_NOW); if (!h) { puts(dlerror()); return 1; }
    int (*e)(int) = (int (*)(int))dlsym(h, "entry"); printf("%d %d\n", e(5), dlsym(RTLD_DEFAULT, "number") == &number); return dlclose(h); }
'''
ASM = r'''
.section __TEXT,__text,regular,pure_instructions
.globl _alone
.p2align 2
_alone:
    ret
.section __DATA,__data
.globl _apart
.p2align 3
_apart: .quad _end - _begin
_begin: .space 24
_end:
.quad _alone + 4
.subsections_via_symbols
'''
USEASM = r'''
#include <stdio.h>
extern long apart[]; void alone(void); int main(void) { alone(); printf("%ld %ld\n", apart[0], apart[4] - (long)alone); return 0; }
'''
# this one has no short form for exceptions
ODD = r'''
.section __TEXT,__text,regular,pure_instructions
.globl _odd
.p2align 2
_odd:
.cfi_startproc
.cfi_personality 155, ___gxx_personality_v0
.cfi_lsda 16, Lex
 sub sp, sp, #48
 .cfi_def_cfa_offset 48
 stp x20, x30, [sp, #32]
 .cfi_offset w30, -8
 .cfi_offset w20, -16
Lb: bl _boom
Le:
 ldp x20, x30, [sp, #32]
 add sp, sp, #48
 ret
Lpad:
 bl ___cxa_begin_catch
 bl ___cxa_end_catch
 mov w0, #77
 b Le
.cfi_endproc
.section __TEXT,__gcc_except_tab
.p2align 2
Lex: .byte 255, 155
 .uleb128 Lt-Ls
Ls: .byte 1
 .uleb128 Lc-Lc0
Lc0: .uleb128 Lb-_odd
 .uleb128 Le-Lb
 .uleb128 Lpad-_odd
 .byte 1
Lc:
 .byte 1,0
 .p2align 2
 .long 0
Lt:
.subsections_via_symbols
'''
USEODD = r'''
#include <cstdio>
extern "C" int odd(); extern "C" void boom() { throw 3; }
int main() { int x = odd(); printf("%d\n", x); try { boom(); } catch (int i) { printf("%d\n", i); } }
'''
FILES = {'lib.c': LIB, 'main.c': MAIN, 'cpp.cpp': CPP, 'cpplib.cpp': CPPLIB, 'objc.m': OBJC, 'category.m': CATEGORY, 'usecategory.m': USECATEGORY,
         'window.m': WINDOW, 'bundle.c': BUNDLE, 'loads.c': LOADS, 'asm.s': ASM, 'useasm.c': USEASM, 'odd.s': ODD, 'useodd.cpp': USEODD}

ap = argparse.ArgumentParser()
ap.add_argument('ld'); ap.add_argument('--arch', default='arm64'); ap.add_argument('--cc', default='clang'); ap.add_argument('--cflags', default='')
ap.add_argument('--min', default='11.0'); ap.add_argument('--sdk'); ap.add_argument('--without-sdk', action='store_true')
ap.add_argument('--only-link', action='store_true'); ap.add_argument('--other', default='ld', help='the linker to compare with')
ap.add_argument('--keep', help='a folder for what is made')
args = ap.parse_args()
if not args.sdk:
    args.sdk = subprocess.run(['xcrun', '--show-sdk-path'], capture_output=True, text=True, check=True).stdout.strip()
apple = not args.only_link
target = ['--target=%s-apple-macos%s' % (args.arch, args.min)]
wrong = []

def run(command, **more):
    return subprocess.run(command, capture_output=True, text=True, **more)

def compile(d, source, out, *options):
    r = run([args.cc, *target, '-isysroot', args.sdk, '-c', '-O1', '-w', *args.cflags.split(), *options, d + '/' + source, '-o', d + '/' + out])
    if r.returncode:
        sys.exit(r.stderr)

def link(which, d, *arguments):
    """arguments for the linker; @ is the folder of the output, % that of the objects, \\1 a real @"""
    out = d + '/' + which
    a = [x.replace('@', out + '/').replace('%', d + '/').replace('\1', '@') for x in arguments]
    a += ['-arch', args.arch, '-platform_version', 'macos', args.min, args.min, '-lSystem']
    if which == 'own':
        command = [os.path.abspath(args.ld), '-f', 'macos'] + a
        if not args.without_sdk:
            command += ['-syslibroot', args.sdk]
    else:
        command = [args.other] + a + ['-syslibroot', args.sdk]
    return run(command)

def program(title, d, *steps, name='program', check=None):
    said = []
    for which in ('apple', 'own'):
        out = d + '/' + which
        text = ''
        for s in steps:
            r = link(which, d, *s)
            if r.returncode:
                text += 'NOT LINKED ' + r.stdout + r.stderr
        if not text and which == 'own' and apple:
            for s in steps:
                made = s[s.index('-o') + 1].replace('@', out + '/')
                r = run(['codesign', '--verify', '--strict', made])
                if r.returncode and args.arch == 'arm64':
                    text += 'SIGNATURE ' + r.stderr
        if not text and apple:
            try:
                r = run([out + '/' + name], timeout=60)
                text = '%s%s(%d)' % (r.stdout, r.stderr.replace(out, ''), r.returncode)
            except subprocess.TimeoutExpired:
                text = 'does not end'
        if not text.startswith('NOT') and check:
            text += check(out)
        said.append(text)
    good = said[0] == said[1] and 'NOT LINKED' not in said[1]
    return title, good, said

def traces(out):
    """can a debugger find the lines?"""
    if not apple:
        return ''
    r = run(['lldb', '-b', '-o', 'breakpoint set -n plus', '-o', 'run', '-o', 'bt 2', '-o', 'frame variable x', out + '/program'], timeout=60)
    lines = [l.strip().split(' at ')[-1] for l in r.stdout.splitlines() if 'frame #' in l]
    s = run(['dsymutil', out + '/program', '-o', out + '/program.dSYM'])
    n = run(['dwarfdump', '--statistics', out + '/program.dSYM'])
    functions = [l for l in n.stdout.replace(',', '\n').splitlines() if '"#functions"' in l]
    return '\n'.join(lines + [str('(int) x = 4' in r.stdout)] + functions)

with tempfile.TemporaryDirectory() as temporary:
    d = args.keep or temporary
    os.makedirs(d, exist_ok=True)
    for n in ('apple', 'own'):
        os.makedirs(d + '/' + n, exist_ok=True)
    for name, text in FILES.items():
        with open(d + '/' + name, 'w') as f:
            f.write(text)
    jobs = []
    pool = ThreadPoolExecutor(4)

    def later(title, *steps, **more):
        """each in a folder of its own, with links to the objects"""
        n = d + '/%d' % len(jobs)
        os.makedirs(n + '/apple', exist_ok=True)
        os.makedirs(n + '/own', exist_ok=True)
        for f in os.listdir(d):
            if f.endswith(('.o', '.a', '.txt')) and not os.path.lexists(n + '/' + f):
                os.symlink(d + '/' + f, n + '/' + f)
        jobs.append(pool.submit(program, title, n, *steps, **more))

    with open(d + '/shown.txt', 'w') as f:
        f.write('_counter\n_where\n_mine\n_more_mine\n_inside\n_twice\n_pick\n_word\n_tell\n_which\n_eith*\n')
    with open(d + '/order.txt', 'w') as f:
        f.write('_plus\n_main\n_choose\n_nothing\n')
    compile(d, 'main.c', 'main.o', '-g')
    compile(d, 'lib.c', 'lib.o', '-g')
    compile(d, 'asm.s', 'asm.o')
    for n in ('bundle', 'loads', 'useasm'):
        compile(d, n + '.c', n + '.o')
    subprocess.run(['ar' if apple else 'llvm-ar', 'rcs', d + '/lib.a', d + '/lib.o'], check=True)
    later('one file from an archive, for the debugger', ['%main.o', '%lib.a', '-o', '@program'], check=traces)
    for t, o in (('', []), (', -dead_strip', ['-dead_strip']), (', -x -S', ['-x', '-S']), (', -order_file', ['-order_file', '%order.txt'])):
        later('all in one' + t, ['%main.o', '%lib.o', '-o', '@program', *o])
        later('shared library' + t, ['-dylib', '%lib.o', '-install_name', '\1rpath/libthing.dylib', '-o', '@libthing.dylib', *o],
              ['%main.o', '-L', '@', '-lthing', '-rpath', '\1loader_path', '-o', '@program', *o])
    later('library that shows some names', ['-dylib', '%lib.o', '-exported_symbols_list', '%shown.txt', '-dead_strip', '-install_name', '\1rpath/libthing.dylib', '-o', '@libthing.dylib'],
          ['%main.o', '@libthing.dylib', '-rpath', '\1loader_path', '-o', '@program'])
    later('library behind a library', ['-dylib', '%lib.o', '-install_name', '\1rpath/libthing.dylib', '-o', '@libthing.dylib'],
          ['-dylib', '%asm.o', '-reexport_library', '@libthing.dylib', '-rpath', '\1loader_path', '-install_name', '\1rpath/libouter.dylib', '-o', '@libouter.dylib'],
          ['%main.o', '@libouter.dylib', '-L', '@', '-rpath', '\1loader_path', '-o', '@program'])
    later('bundle', ['%loads.o', '-o', '@program'], ['-bundle', '-bundle_loader', '@program', '%bundle.o', '-o', '@program.bundle'])
    later('bundle, names looked up', ['%loads.o', '-o', '@program'], ['-bundle', '-undefined', 'dynamic_lookup', '%bundle.o', '-o', '@program.bundle'])
    later('assembler', ['%useasm.o', '%asm.o', '-o', '@program'])
    later('assembler, -dead_strip', ['%useasm.o', '%asm.o', '-dead_strip', '-o', '@program'])
    if apple:
        for m in (['-g'], ['-fvisibility=hidden']):
            compile(d, 'cpp.cpp', 'cpp%s.o' % len(m[0]), '-std=c++17', *m)
            for o in ([], ['-dead_strip']):
                later('C++ ' + ' '.join(m + o), ['%%cpp%d.o' % len(m[0]), '-lc++', '-o', '@program', *o])
        compile(d, 'cpplib.cpp', 'cpplib.o', '-std=c++17', '-DLIBRARY')
        compile(d, 'cpplib.cpp', 'cppuse.o', '-std=c++17')
        later('C++ exceptions between libraries', ['-dylib', '%cpplib.o', '-lc++', '-install_name', '\1rpath/libthing.dylib', '-o', '@libthing.dylib'],
              ['%cppuse.o', '@libthing.dylib', '-lc++', '-rpath', '\1loader_path', '-o', '@program'])
        if args.arch == 'arm64':
            compile(d, 'odd.s', 'odd.o')
            compile(d, 'useodd.cpp', 'useodd.o')
            later('exceptions, the long form', ['%useodd.o', '%odd.o', '-lc++', '-o', '@program'])
        for n in ('objc', 'category', 'usecategory', 'window'):
            compile(d, n + '.m', n + '.o')
            compile(d, n + '.m', n + 'arc.o', '-fobjc-arc', '-fno-objc-msgsend-selector-stubs')
        subprocess.run(['ar', 'rcs', d + '/libcategory.a', d + '/category.o'], check=True)
        for a in ('', 'arc'):
            for o in ([], ['-dead_strip']):
                t = ' '.join([' -fobjc-arc' if a else ''] + o)
                later('Objective-C' + t, ['%%objc%s.o' % a, '-framework', 'Foundation', '-lobjc', '-o', '@program', *o])
                later('window' + t, ['%%window%s.o' % a, '-framework', 'Cocoa', '-lobjc', '-o', '@program', *o])
        later('category from an archive', ['%usecategory.o', '-ObjC', '%libcategory.a', '-framework', 'Foundation', '-lobjc', '-o', '@program'])
    for j in jobs:
        title, good, said = j.result()
        if good:
            print('ok   ', title)
        else:
            wrong.append(title)
            print('WRONG', title, "\n--- the other's\n%s\n--- ours\n%s" % tuple(said))
print('%d of %d wrong' % (len(wrong), len(jobs)) if wrong else 'all %d the same' % len(jobs))
sys.exit(len(wrong) > 0)

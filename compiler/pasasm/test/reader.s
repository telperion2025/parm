; what the reader of text once got wrong: compare with
;   objects.py --as AS reader.s
.text
fmov s1,#0
fmov h1,#0.0
fmov d3,#1.0
msr ssbs,#1
mrs x0,pmselr_el0
mrs x1,ID_AA64ISAR2_EL1
msr oslar_el1,x2
mrs x3,s3_3_c4_c2_0
.balign 16,0xff,3
nop
.p2align 4,0x11
nop
.p2align 3,,2
.p2align 4,,15
.data
.long 1+1<<2, 1<<2+1, 3|1+1, 6&3==3, 8>>1*2, 1&&0||1, 5^1<<2, 7-2-1<<1
.balign 8,1
.fill 2,8,0x1122334455
.fill 3,2,7
.fill 0,1,1
.ascii "\x41\x4142\"\\\101z\t"
12: .quad 12b
.set v, 4
.long v
.set v, 5
.long v
.text
.globl _a
_a: nop
_b: nop
f=_a+4
g=_b
i=_a+0
j=f
.set k,j+8
.set l,k
Lx: nop
m=Lx
.set n,Lx+4
.data
.quad f
.text
.set times,0
.rept 4
times = times + 1
.long times
.endr
nop %% nop
.build_version macos, 12, 3, 1 sdk_version 13, 1
.reference _x
.no_dead_strip _y
.lazy_reference _z
.desc _w,0x10
_aa: nop
.desc _aa,0x20
.section __DATA,__bss
.zero 8
.section __DATA,__common
.zero 8
.section __DATA,__thread_bss
.zero 8
.section __DATA,__thread_data
.zero 8
.section __DATA,__thread_vars
.zero 8
.section __DATA,__thread_init
.zero 8
.section __TEXT,__cstring
.zero 8
.section __TEXT,__literal4
.zero 8
.section __TEXT,__literal8
.zero 8
.section __TEXT,__literal16
.zero 16
.section __TEXT,__ustring
.zero 8
.section __DATA,__la_symbol_ptr
.quad 0
.section __DATA,__nl_symbol_ptr
.quad 0
.section __DATA,__thread_ptr
.quad 0
.section __DATA,__mod_init_func,mod_init_funcs
.quad 0
.section __DATA,__q2
.quad 0
.section __LD,__compact_unwind
.quad 0
.section __DWARF,__debug_info
.quad 0
.section __DWARF,__apple_names
.quad 0
.section __TEXT,__eh_frame
.quad 0
.section __TEXT,__gcc_except_tab
.quad 0
.section __TEXT,__StaticInit
.quad 0
.section __DATA,__got
.quad 0
.section __DATA,__zz
.quad 0
.subsections_via_symbols

// numbers whose length depends on what lies between
        .data
_lengths:
Lb:     .uleb128 Le-Lb
        .uleb128 L3-L2, 5
        .sleb128 Lb-Le
L2:     .zero 126
Lq:     .uleb128 L4-Lq
L3:     .long Lq-Lb, Lz-L3
Lz:     .fill 20000,1,7
L4:     .sleb128 Le-L4, -1, 64, -64, -65
Le:     .uleb128 300, 127, 128

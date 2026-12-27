// other ways to write instructions than the one objdump has, and some that must
// be refused; one per line, for instructions.py AS spellings.s
mov v0.4s, v1.4s
mov v0.2d,v1.2d
mov v0.2s,v1.2s
mov v0.8h,v1.8h
mov v0.4h,v1.4h
mov v0.1d,v1.1d
mvn v0.4s,v1.4s
and v0.4s,v1.4s,v2.4s
orr v0.2d,v0.2d,v1.2d
bsl v0.4s,v1.4s,v2.4s
b 8
b.eq 8
cbz x0,8
tbz x0,#3,8
adr x0,#5
adr x0,5
adrp x0,#8192
adrp x0,8192
ldr x0,#8
ldr x0,8
prfm pldl1keep,#8
b #6
b #0x10000000
str q0,lab
str x0,lab
ldr h0,lab
ldr w3,lab
ldrsw x3,lab
fmov d0,#0x40
fmov d0,#0x0
fmov v0.2d,#0x40
fmov d0,1.5
mov w0,w31
mov x0,x31
udf #3
brk 3
add x0,x1,4
mov x0,4
ldr x0,[x1,8]
ldr x0,=1
ldr q0,=1
ldr d0,=1
ldr s0,=1
ldr w0,=1
ldrsw x0,=1
cmp x1,w2
adds x1,x2,w3
add x1,sp,w3
add sp,x1,w3,uxtx
add x1,x2,x3,uxtw
uxtb w1,x2
uxtw w1,w2
sxtb x1,x2
sxtb w1,x2
cmle v0.4s,v1.4s,#0
fcmle v0.4h,v1.4h,v2.4h
ldr d1,[x2],8
fmov s0,#0x1f0
fmov s0,#1e0
fmov s0,-2.0
fmov s0,2
mov b3,v4.b[1]
stlur w1,[x2]!
msr dit,#0x1
str q0,#8
ldr q0,#8
str b0,lab
str s0,lab
prfm pldl1keep,lab
mov v0.16b,v1.8b
ldr x0,[x1,x2]!
ldr x0,[x1,x2,uxtw]
ldr x0,[x1,w2,uxtw]
ldraa x0,[x1]!
ldr x0,[x1]!
msr allint,#1
cmlt v0.8h, v1.8h, v2.8h
cmls d0, d1, d2
cmlo v0.2d, v1.2d, v2.2d
fcmle v0.2d, v1.2d, v2.2d
fcmlt s0, s1, s2
facle v0.4s, v1.4s, v2.4s
faclt d0, d1, d2
fmov d0, #0.0
fmov h0, #0
stlur w1, [x2, #-256]
ldapur x1, [sp]
ldapursb x1, [x2, #255]
ldapursh w1, [x2]
ldapursw x1, [x2]
frint32z s0, s1
frint64x v0.2d, v1.2d
bti jc
sys #0, c7, c1, #0
sysl x1, #6, c3, c15, #7
tlbi rvae1, x3
rmif x1, #63, #15
setf8 w1
prfm pldslckeep, [x3]
and w0, w0, #~(0xfe<<24)
mrs x0, pmselr_el0
msr ssbs, #1

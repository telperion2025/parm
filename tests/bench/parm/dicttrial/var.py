import re,sys
src,out=sys.argv[1:3]
S=open(src).read()
S=S.split('.section .debug_frame')[0]
S=re.sub(r'(?m)^(\s*(\.cfi|//|#).*|\.?Lc\d+:)\n','',S)
def rep(s,a,b,n=1):
    # a is a template: L1.. match labels, spaces flexible
    lines=[l.strip() for l in a.strip().split('\n')]
    pat=r''
    seen=set()
    for l in lines:
        e=re.escape(l)
        def f(m):
            k=m[1]
            if k in seen: return r'(?P=%s)'%k
            seen.add(k); return r'(?P<%s>\.?Lj\d+)'%k
        e=re.sub(r'@(L\w)@',f,e)
        pat+=r'[ \t]*'+e.replace(r'\ ',r'[ \t]+')+r'\n'
    def g(m):
        r=re.sub(r'@(L\w)@',lambda q:m[q[1]] if q[1] in m.groupdict() else '%sJx%s'%(pre,q[1]),b.strip('\n'))
        return '\n'.join(('' if l.strip().endswith(':') else '\t')+l.strip() for l in r.split('\n'))+'\n'
    r,c=re.subn(pat,g,s)
    assert c==n,(c,a)
    return r
pre='.L' if '.Lj' in S else 'L'
def proc(key):
    m=[x for x in re.finditer(r'(?m)^(_?P\$BENCH\S*):\n',S) if re.search(key,x[1])]
    assert len(m)==1,(key,[x[1] for x in m])
    a=m[0].end(); b=S.index('\tret\n',a)+5
    return a,b
def edit(key,f):
    global S
    a,b=proc(key); S=S[:a]+f(S[a:b])+S[b:]
FBI=r'LP\$4.*_FINDBUCKETINDEX\$h'; FH=r'LP\$4.*_FINDBUCKETINDEXFORHASH\$h'; TG=r'SSING\$4.*_TRYGETVALUE\$'; DI=r'_DICT\$LONG'
def ch(*prs):
    def f(s):
        for p in prs: s=rep(s,*p)
        return s
    return f
def k():
    edit(FBI,ch(('stp x21,x21,[sp, #-16]!\nsub sp,sp,#16','stp x21,x22,[sp, #-16]!'),
      ('str w2,[sp]','mov w22,w2'),('mov x0,sp\nldr w2,[sp]','mov w2,w22') ,('ldr w1,[sp]','mov w1,w22'),
      ('ldr w2,[sp]','mov w2,w22'),('add sp,sp,#16\nldr x21,[sp], #16','ldp x21,x22,[sp], #16')))
    edit(FH,ch(('stp x25,x25,[sp, #-16]!\nsub sp,sp,#16','stp x25,x26,[sp, #-16]!'),('str w2,[sp]','mov w26,w2'),
      ('mov x0,sp\nldr w2,[x2]\nldr w0,[sp]\ncmp w2,w0','ldr w2,[x2]\ncmp w2,w26'),('ldr w1,[sp]','mov w1,w26'),
      ('add sp,sp,#16\nldr x25,[sp], #16','ldp x25,x26,[sp], #16')))
def h():
    edit(FBI,ch(('eor w1,w0,w0,lsr #16\nstr w1,[x21]','eor w0,w0,w0,lsr #16'),('ubfiz x0,x0,#0,#32\nstr w0,[x21]',''),('ldr w0,[x21]\norr','orr') if 0 else ('ldr w0,[x21]\norr w0,w0,#2147483648','orr w0,w0,#2147483648')))
def t():
    edit(FBI,ch(('blr x4\nldp x21,x22,[sp], #16\nldp x19,x20,[sp], #16\nldp x29,x30,[sp], #16\nret','ldp x21,x22,[sp], #16\nldp x19,x20,[sp], #16\nldp x29,x30,[sp], #16\nbr x4\nret')))
def m():
    mul='movz %s,#12\n'
    edit(FBI,ch(('mul w0,w2,w0\nadd w0,w1,w0','madd w0,w2,w0,w1')))
    edit(FH,ch(('@La@:\nmovz x0,#12\nmul x0,x21,x0\nadd x1,x20,x0\nldr w0,[x1]','@La@:\nadd x1,x21,x21,lsl #1\nadd x1,x20,x1,lsl #2\nldr w0,[x1]'),
      ('mvn x0,x21\nmov x21,x0','mvn x21,x21'),('@Lb@:\nldr w0,[x1]\ncmp w0,w22','@Lb@:\ncmp w0,w22'),
      ('add x2,x1,#4\nldr w2,[x2]','ldr w2,[x1, #4]'),
      ('b.eq @La@\nb @Lb@','b.eq @La@') if 0 else ('ubfiz x0,x25,#0,#32\nadd w0,w22,w0','add w0,w22,w25')))
    edit(TG,ch(('mov x1,x0\ncmp x1,#0\ncset w0,ge\ncbz w0,@La@','mov x1,x0\ntbnz x0,#63,@La@\nmovz w0,#1'),
      ('movz x3,#12\nmul x1,x1,x3\nadd x2,x2,#8\nldr w1,[x2, x1]','add x1,x1,x1,lsl #1\nadd x2,x2,x1,lsl #2\nldr w1,[x2, #8]'),
      ('@La@:\nstr wzr,[x20]','@La@:\nstr wzr,[x20]\nmovz w0,#0'),
      ('ldr x1,[x19, #88]\nmov x3,sp\nmov w2,w0','ldr x1,[x19, #88]\nmov x3,sp\nmov w2,w0')))
def x():
    c='movz w%d,#26125\nmovk w%d,#25,lsl #16\nmul w0,w%d,w%d\nmovz w1,#62303\nmovk w1,#15470,lsl #16\nadd w0,w0,w1\nstr w0,[sp]'
    r='movz w0,#26125\nmovk w0,#25,lsl #16\nmovz w1,#62303\nmovk w1,#15470,lsl #16\nmadd w25,w25,w0,w1\nmov w0,w25'
    edit(DI,ch(('stp x23,x24,[sp, #-16]!','stp x23,x24,[sp, #-16]!\nstp x25,x26,[sp, #-16]!'),
      ('add sp,sp,#16\nldp x23,x24,[sp], #16','add sp,sp,#16\nldp x25,x26,[sp], #16\nldp x23,x24,[sp], #16'),
      ('movz w0,#7\nstr w0,[sp]','movz w25,#7'),('movz w0,#9\nstr w0,[sp]','movz w25,#9'),
      ('ldr w1,[sp]\n'+c%(0,0,1,0),r),('ldr w0,[sp]\n'+c%(1,1,0,1),r)))
def i():
    a,b=proc(DI); body=S[a:b]
    call=re.search(r'\tbl\t_?P\$BENCH\S*TRYGETVALUE\S*\n',body)[0]
    pr='mov w2,%s\nldr x1,[x20, #88]\nadd x3,sp,#8\nmov x0,x20\nldr x4,[x20]\nldr x4,[x4, #344]\nblr x4\ntbnz x0,#63,@La@\nldr x2,[x20, #88]\nadd x1,x0,x0,lsl #1\nadd x2,x2,x1,lsl #2\n'
    cl=re.sub(r'\s+',' ',call.strip())
    edit(DI,ch(('add x2,sp,#4\nmov w1,w22\nmov x0,x20\n'+cl+'\nuxtb w0,w0\ncbz w0,@La@\nldr w0,[sp, #4]',pr%'w22'+'ldr w0,[x2, #8]'),
      ('lsr w1,w0,#12\nadd x2,sp,#4\nmov x0,x20\n'+cl+'\nuxtb w0,w0\ncbz w0,@La@\nldr w0,[sp, #4]','lsr w1,w0,#12\n'+pr%'w1'+'ldr w0,[x2, #8]')))
def s():
    # frameless path for plain keys
    def f(s):
        return '''	ldrb	w9,[x0, #44]
	cbz	w9,%(p)sJslow
	cbz	x1,%(p)sJslow
	ldur	x9,[x1, #-8]
	ldr	w10,[x3]
	mov	w11,w10
%(p)sJl:
	and	x12,x9,x11
	add	x13,x12,x12,lsl #1
	add	x13,x1,x13,lsl #2
	ldr	w14,[x13]
	tbz	w14,#31,%(p)sJe
	add	w11,w11,#1
	cmp	w14,w10
	b.ne	%(p)sJl
	ldr	w14,[x13, #4]
	cmp	w14,w2
	b.ne	%(p)sJl
	mov	x0,x12
	ret
%(p)sJe:
	mvn	x0,x12
	ret
%(p)sJslow:
'''%{'p':pre}+s
    edit(FH,f)
def f():
    # one stack pointer change per prologue/epilogue, same frame layout
    global S
    ws=r'[ \t]+'
    out=[];pos=0;cnt=0
    for m in re.finditer(r'(?m)^\tstp\s+x29,x30,\[sp, #-16\]!\n\tmov\s+x29,sp\n((?:\tst[pr]\s+\S+,\[sp, #-16\]!\n)*)((?:\tsub\s+sp,sp,#\d+\n)?)',S):
        if m.start()<pos: continue
        end=S.find('\n_P$' if pre=='L' else '\nP$',m.end()); end=len(S) if end<0 else end
        saves=[x.split() for x in m[1].strip().split('\n')] if m[1] else []
        loc=int(re.search(r'#(\d+)',m[2])[1]) if m[2] else 0
        T=16+16*len(saves)+loc
        body=S[m.end():end]
        if T==16 or T-16>504: continue
        # epilogues
        def ep(e):
            if e[1]:
                if not e[1].strip().startswith('mov') and int(re.search(r'#(\d+)',e[1])[1])!=loc: raise ValueError
            r='' ; off=loc
            n=[x.split() for x in e[2].strip().split('\n')] if e[2] else []
            if e[1].strip().startswith('mov') and n: raise ValueError
            for o in n:
                r+='\t%s %s,[sp, #%d]\n'%(o[0],re.match(r'(.*),\[',o[1])[1],off); off+=16
            if not e[1].strip().startswith('mov') and off!=T-16: raise ValueError
            if len(n)!=len(saves): 
                if saves: raise ValueError
            return r+'\tldp x29,x30,[sp, #%d]\n\tadd sp,sp,#%d\n'%(T-16,T)
        try:
            b2=re.sub(r'((?:\t(?:add\s+sp,sp,#\d+|mov\s+sp,x29)\n)?)((?:\tld[pr]\s+\S+,\[sp\], #16\n)*?)\tldp\s+x29,x30,\[sp\], #16\n',ep,body)
        except ValueError: continue
        h='\tsub sp,sp,#%d\n\tstp x29,x30,[sp, #%d]\n\tadd x29,sp,#%d\n'%(T,T-16,T-16)
        off=T-32
        for o in saves:
            h+='\t%s %s,[sp, #%d]\n'%(o[0],re.match(r'(.*),\[',o[1])[1],off); off-=16
        out.append(S[pos:m.start()]+h+b2); pos=end; cnt+=1
    S=''.join(out)+S[pos:]
    print(cnt,'procedures changed')
def l():
    # tight search loop, but with the normal stack frame
    def g(s):
        x=re.search(r'\t(mov\s+x19,x0)\n',s)
        e=re.search(r'(\S+):\n\tmov\s+x0,x21\n',s)[1]
        c="""	ldrb	w9,[x0, #44]
	cbz	w9,%(p)sJslw
	cbz	x1,%(p)sJslw
	ldur	x9,[x1, #-8]
	ldr	w10,[x3]
	mov	w11,w10
%(p)sJll:
	and	x21,x9,x11
	add	x13,x21,x21,lsl #1
	add	x13,x1,x13,lsl #2
	ldr	w14,[x13]
	tbz	w14,#31,%(p)sJle
	add	w11,w11,#1
	cmp	w14,w10
	b.ne	%(p)sJll
	ldr	w14,[x13, #4]
	cmp	w14,w2
	b.ne	%(p)sJll
	b	%(e)s
%(p)sJle:
	mvn	x21,x21
	b	%(e)s
%(p)sJslw:
"""%{'p':pre,'e':e}
        return s[:x.start()]+c+s[x.start():]
    edit(FH,g)
F=dict(f=f,l=l,k=k,h=h,t=t,m=m,x=x,i=i,s=s)
for c in sys.argv[3]:
    if c!='-': F[c]()
if pre=='L': S=S  # darwin
open(out,'w').write(S)

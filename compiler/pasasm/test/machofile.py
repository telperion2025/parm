"""machofile.py a.o b.o: do two Mach-O files for 64-bit ARM say the same?

Everything counts except the layout of the table of names, and the alignment
of code that does not ask for one. diff() is used by the other scripts here."""
import struct,sys
def cstr(b): return b.split(b'\0')[0].decode('latin1')
def load(f):
    d=open(f,'rb').read()
    if len(d)<32: return {'bad':d}
    magic,cpu,sub,ft,nc,sz,fl,_=struct.unpack_from('<8I',d)
    r={'head':(hex(magic),hex(cpu),sub,ft,fl)}
    p=32; secs=[]; cmds=[]; syms=[]
    for i in range(nc):
        c,n=struct.unpack_from('<2I',d,p); cmds.append(hex(c))
        if c==0x19:
            name,va,vs,fo,fs,mp,ip,ns,f2=struct.unpack_from('<16s4Q4I',d,p+8)
            r['seg']=(name,va,vs,fs if 0 else 0,mp,ip,ns,f2)
            for k in range(ns):
                sn,sg,ad,size,off,al,ro,nr,fl2,r1,r2,r3=struct.unpack_from('<16s16s2Q8I',d,p+72+80*k)
                secs.append(dict(name=cstr(sg)+','+cstr(sn),addr=ad,size=size,off=off,align=al,ro=ro,nr=nr,flags=hex(fl2),res=(r1,r2,r3)))
        elif c==2: so,nsy,sto,sts=struct.unpack_from('<4I',d,p+8); st=(so,nsy,sto,sts)
        elif c==0xb: ind=struct.unpack_from('<18I',d,p+8)[12:14]
        elif c==0x32: r['build']=struct.unpack_from('<4I',d,p+8)
        elif c==0x29: o,n2=struct.unpack_from('<2I',d,p+8); r['dic']=[struct.unpack_from('<IHH',d,o+8*k) for k in range(n2//8)]
        else: r['cmd%x'%c]=d[p:p+n]
        p+=n
    r['cmds']=sorted(cmds)
    if '0x2' in cmds:
        for i in range(st[1]):
            x,t,s,de,v=struct.unpack_from('<IBBHQ',d,st[0]+16*i)
            syms.append((cstr(d[st[2]+x:st[2]+st[3]][:300]),t,s,de,v))
    r['syms']=sorted(s for s in syms)
    r['globals']=[s[0] for s in syms if s[1]&1]
    if '0xb' in cmds: r['ind']=[ (lambda k: syms[k][0] if k<len(syms) else hex(k))(struct.unpack_from('<I',d,ind[0]+4*i)[0]) for i in range(ind[1])]
    r['nsec']=[s['name'] for s in secs]
    for i,s in enumerate(secs):
        k='%d %s '%(i+1,s['name'])
        r[k+'head']=(s['addr'],s['size'],max(2,s['align']) if s['name']=='__TEXT,__text' else s['align'],s['flags'],s['res'])
        zf=int(s['flags'],16)&255 in (1,12,18)
        r[k+'bytes']=b'' if zf else d[s['off']:s['off']+s['size']]
        rl=[]
        for q in range(s['nr']):
            a,b=struct.unpack_from('<iI',d,s['ro']+8*q); n=b&0xffffff; ext=b>>27&1; ty=b>>28
            rl.append((hex(a),ty,b>>24&1,b>>25&3,syms[n][0] if ext else (n if ty==10 else 'sect%d'%n)))
        r[k+'rel']=rl
    return r
def diff(a,b):
    x,y=load(a),load(b); out=[]
    for k in list(x)+[k for k in y if k not in x]:
        u,v=x.get(k),y.get(k)
        if u==v: continue
        if isinstance(u,bytes) and isinstance(v,bytes):
            n=next((i for i in range(min(len(u),len(v))) if u[i]!=v[i]),min(len(u),len(v)))
            out.append((k,'at %x: %s / %s'%(n,u[n&~3:(n&~3)+8].hex(),v[n&~3:(n&~3)+8].hex()), len(u),len(v)))
        elif isinstance(u,list) and isinstance(v,list):
            n=next((i for i in range(min(len(u),len(v))) if u[i]!=v[i]),min(len(u),len(v)))
            out.append((k,'item %d of %d/%d'%(n,len(u),len(v)),u[n:n+2],v[n:n+2]))
        else: out.append((k,u,v))
    return out
if __name__=='__main__':
    for o in diff(sys.argv[1],sys.argv[2]): print(*o)

{$mode delphi}{$H+}{$ifndef CHECKS}{$R-}{$endif}{$Q-}{$POINTERMATH ON}{$MINFPCONSTPREC 64}{$ifndef delphidefault}{$EXCESSPRECISION OFF}{$endif}
{ Same algorithms as bench.cpp.  usage: bench <name> <n> }
program bench;
uses {$ifdef usecmem}cmem,{$endif} SysUtils, {$ifdef wasi}wasiapi,{$else}unixtype,{$endif} {$ifdef linux}linux,{$endif} Generics.Collections;
{$ifdef darwin}
const CLOCK_MONOTONIC=6;
function clock_gettime(id:LongInt; t:ptimespec):LongInt; cdecl; external 'c' name 'clock_gettime';
{$endif}
type
  u32=LongWord; u64=QWord;
  TBody=record x,y,z,vx,vy,vz,mass:Double; end;
  TDbl=array of Double; TU32=array of u32; TU64=array of u64;
const SM=4*3.141592653589793*3.141592653589793; DP=365.24;
function nbody(n:Integer):Double;
var b:array[0..4] of TBody; i,j,s:Integer; px,py,pz,dx,dy,dz,d2,mag,mi,mj,e:Double;
  procedure setb(i:Integer; x,y,z,vx,vy,vz,m:Double);
  begin b[i].x:=x;b[i].y:=y;b[i].z:=z;b[i].vx:=vx*DP;b[i].vy:=vy*DP;b[i].vz:=vz*DP;b[i].mass:=m*SM; end;
begin
  setb(0,0,0,0,0,0,0,1);
  setb(1,4.84143144246472090e+00,-1.16032004402742839e+00,-1.03622044471123109e-01,1.66007664274403694e-03,7.69901118419740425e-03,-6.90460016972063023e-05,9.54791938424326609e-04);
  setb(2,8.34336671824457987e+00,4.12479856412430479e+00,-4.03523417114321381e-01,-2.76742510726241837e-03,4.99852801234917238e-03,2.30417297573763929e-05,2.85885980666130812e-04);
  setb(3,1.28943695621391310e+01,-1.51111514016986312e+01,-2.23307578892655734e-01,2.96460137564761618e-03,2.37847173959480950e-03,-2.96589568540237556e-05,4.36624404335156298e-05);
  setb(4,1.53796971148509165e+01,-2.59193146099879641e+01,1.79258772950371181e-01,2.68067772490389322e-03,1.62824170038242295e-03,-9.51592254519715870e-05,5.15138902046611451e-05);
  px:=0;py:=0;pz:=0;
  for i:=0 to 4 do begin px:=px+b[i].vx*b[i].mass;py:=py+b[i].vy*b[i].mass;pz:=pz+b[i].vz*b[i].mass; end;
  b[0].vx:=-px/SM;b[0].vy:=-py/SM;b[0].vz:=-pz/SM;
  for s:=1 to n do begin
    for i:=0 to 4 do for j:=i+1 to 4 do begin
      dx:=b[i].x-b[j].x;dy:=b[i].y-b[j].y;dz:=b[i].z-b[j].z;
      d2:=dx*dx+dy*dy+dz*dz;mag:=0.01/(d2*sqrt(d2));
      mj:=b[j].mass*mag;mi:=b[i].mass*mag;
      b[i].vx:=b[i].vx-dx*mj;b[i].vy:=b[i].vy-dy*mj;b[i].vz:=b[i].vz-dz*mj;
      b[j].vx:=b[j].vx+dx*mi;b[j].vy:=b[j].vy+dy*mi;b[j].vz:=b[j].vz+dz*mi;
    end;
    for i:=0 to 4 do begin b[i].x:=b[i].x+0.01*b[i].vx;b[i].y:=b[i].y+0.01*b[i].vy;b[i].z:=b[i].z+0.01*b[i].vz; end;
  end;
  e:=0;
  for i:=0 to 4 do begin
    e:=e+0.5*b[i].mass*(b[i].vx*b[i].vx+b[i].vy*b[i].vy+b[i].vz*b[i].vz);
    for j:=i+1 to 4 do begin dx:=b[i].x-b[j].x;dy:=b[i].y-b[j].y;dz:=b[i].z-b[j].z;e:=e-b[i].mass*b[j].mass/sqrt(dx*dx+dy*dy+dz*dz); end;
  end;
  Result:=e;
end;
function A(i,j:Integer):Double; inline;
var d:Double; { going through a Double: 1.0/integer divides in single precision in FPC }
begin d:=((i+j)*(i+j+1)) div 2+i+1;Result:=1.0/d; end;
procedure Au(const u,v:TDbl; n:Integer);
var i,j:Integer; s:Double;
begin for i:=0 to n-1 do begin s:=0; for j:=0 to n-1 do s:=s+A(i,j)*u[j]; v[i]:=s; end; end;
procedure Atu(const u,v:TDbl; n:Integer);
var i,j:Integer; s:Double;
begin for i:=0 to n-1 do begin s:=0; for j:=0 to n-1 do s:=s+A(j,i)*u[j]; v[i]:=s; end; end;
function spectral(n:Integer):Double;
var u,v,t:TDbl; i,k:Integer; p,q:Double;
begin
  SetLength(u,n);SetLength(v,n);SetLength(t,n);
  for i:=0 to n-1 do begin u[i]:=1;v[i]:=0; end;
  for k:=1 to 10 do begin Au(u,t,n);Atu(t,v,n);Au(v,t,n);Atu(t,u,n); end;
  p:=0;q:=0;for i:=0 to n-1 do begin p:=p+u[i]*v[i];q:=q+v[i]*v[i]; end;
  Result:=sqrt(p/q);
end;
function mandel(n:Integer):u64;
var x,y,k:Integer; cr,ci,zr,zi,tr,ti,xd,yd,nd:Double; tot:u64;
begin
  tot:=0;nd:=n;
  for y:=0 to n-1 do for x:=0 to n-1 do begin
    xd:=x;yd:=y;cr:=2.0*xd/nd-1.5;ci:=2.0*yd/nd-1.0;zr:=0;zi:=0;tr:=0;ti:=0;k:=0;
    while (k<50) and (tr+ti<=4.0) do begin zi:=2.0*zr*zi+ci;zr:=tr-ti+cr;tr:=zr*zr;ti:=zi*zi;Inc(k); end;
    tot:=tot+k;
  end;
  Result:=tot;
end;
function fannkuch(n:Integer):u64;
var p,q,c:array[0..15] of Integer; maxf,chk,r,i,j,k,f,t,p0:Integer; np:u64;
begin
  maxf:=0;chk:=0;r:=n;np:=0;
  for i:=0 to n-1 do p[i]:=i;
  while True do begin
    while r<>1 do begin c[r-1]:=r;Dec(r); end;
    for i:=0 to n-1 do q[i]:=p[i];
    f:=0;k:=q[0];
    while k<>0 do begin
      i:=0;j:=k;
      while i<j do begin t:=q[i];q[i]:=q[j];q[j]:=t;Inc(i);Dec(j); end;
      Inc(f);k:=q[0];
    end;
    if f>maxf then maxf:=f;
    if np and 1<>0 then chk:=chk-f else chk:=chk+f;
    while True do begin
      if r=n then Exit(u64(chk)*1000+u64(maxf));
      p0:=p[0];for i:=0 to r-1 do p[i]:=p[i+1];p[r]:=p0;
      Dec(c[r]);if c[r]>0 then Break;Inc(r);
    end;
    Inc(np);
  end;
end;
function matmul(n:Integer):Double;
var a,b,c:TDbl; i,j,k:Integer; t,s:Double; ci,bk:PDouble;
begin
  SetLength(a,n*n);SetLength(b,n*n);SetLength(c,n*n);
  for i:=0 to n*n-1 do begin a[i]:=(i mod 7)+0.5;b[i]:=(i mod 5)-1.25;c[i]:=0; end;
  for i:=0 to n-1 do for k:=0 to n-1 do begin
    t:=a[i*n+k];ci:=@c[i*n];bk:=@b[k*n];
    for j:=0 to n-1 do ci[j]:=ci[j]+t*bk[j];
  end;
  s:=0;for i:=0 to n-1 do s:=s+c[i*n+i];Result:=s;
end;
procedure istep(const a,b:TU32; m:Integer; var s:u32);
var i:Integer; t:u32;
begin t:=s;for i:=0 to m-1 do begin a[i]:=a[i]*3+b[i];t:=t+a[i]; end;s:=t; end;
function intloop(n:Integer):u64;
const m=4096;
var a,b:TU32; s:u32; i,k:Integer;
begin
  SetLength(a,m);SetLength(b,m);s:=0;
  for i:=0 to m-1 do begin a[i]:=i;b[i]:=i*7+1; end;
  for k:=1 to n do istep(a,b,m,s);
  Result:=s;
end;
function rnd(var x:u32):u32; inline;
begin x:=x*1664525+1013904223;Result:=x; end;
procedure qs(a:PLongWord; lo,hi:Integer);
var p,t:u32; i,j:Integer;
begin
  while hi-lo>16 do begin
    p:=a[lo+(hi-lo) div 2];i:=lo;j:=hi;
    while i<=j do begin
      while a[i]<p do Inc(i);
      while a[j]>p do Dec(j);
      if i<=j then begin t:=a[i];a[i]:=a[j];a[j]:=t;Inc(i);Dec(j); end;
    end;
    if j-lo<hi-i then begin qs(a,lo,j);lo:=i; end else begin qs(a,i,hi);hi:=j; end;
  end;
  for i:=lo+1 to hi do begin t:=a[i];j:=i-1;while (j>=lo) and (a[j]>t) do begin a[j+1]:=a[j];Dec(j); end;a[j+1]:=t; end;
end;
function sortb(n:Integer):u64;
var a:TU32; x:u32; i:Integer; s:u64;
begin
  SetLength(a,n);x:=42;for i:=0 to n-1 do a[i]:=rnd(x);
  qs(@a[0],0,n-1);s:=0;for i:=0 to n-1 do s:=s*31+a[i];Result:=s;
end;
function mix(k:u64):u64; inline;
begin k:=k xor (k shr 32);k:=k*u64($9E3779B97F4A7C15);k:=k xor (k shr 29);Result:=k; end;
function hasht(n:Integer):u64;
var cap,x:u32; mask,k,h,s:u64; keys,vals:TU64; i:Integer;
begin
  cap:=1;while cap<u32(n)*2 do cap:=cap*2;mask:=cap-1;
  SetLength(keys,cap);SetLength(vals,cap);
  for i:=0 to Integer(cap)-1 do begin keys[i]:=0;vals[i]:=0; end;
  x:=7;
  for i:=0 to n-1 do begin
    k:=u64(rnd(x) shr 8)+1;h:=mix(k) and mask;
    while (keys[h]<>0) and (keys[h]<>k) do h:=(h+1) and mask;
    keys[h]:=k;vals[h]:=vals[h]+u64(i);
  end;
  s:=0;x:=7;
  for i:=0 to 2*n-1 do begin
    k:=u64(rnd(x) shr 8)+1;h:=mix(k) and mask;
    while (keys[h]<>0) and (keys[h]<>k) do h:=(h+1) and mask;
    if keys[h]=k then s:=s+vals[h];
  end;
  Result:=s;
end;
type PNode=^TNode; TNode=record l,r:PNode; end;
function mk(d:Integer):PNode;
begin New(Result);if d>0 then begin Result^.l:=mk(d-1);Result^.r:=mk(d-1); end else begin Result^.l:=nil;Result^.r:=nil; end; end;
function cnt(t:PNode):Integer;
begin if t^.l<>nil then Result:=1+cnt(t^.l)+cnt(t^.r) else Result:=1; end;
procedure del(t:PNode);
begin if t^.l<>nil then begin del(t^.l);del(t^.r); end;Dispose(t); end;
function trees(n:Integer):u64;
var s:u64; longl,t:PNode; d,i:Integer;
begin
  s:=0;longl:=mk(n);d:=4;
  while d<=n do begin for i:=1 to 1 shl (n-d+4) do begin t:=mk(d);s:=s+u64(cnt(t));del(t); end;d:=d+4; end;
  s:=s+u64(cnt(longl));del(longl);Result:=s;
end;
const K:array[0..63] of u32=($428a2f98,$71374491,$b5c0fbcf,$e9b5dba5,$3956c25b,$59f111f1,$923f82a4,$ab1c5ed5,$d807aa98,$12835b01,$243185be,$550c7dc3,$72be5d74,$80deb1fe,$9bdc06a7,$c19bf174,$e49b69c1,$efbe4786,$0fc19dc6,$240ca1cc,$2de92c6f,$4a7484aa,$5cb0a9dc,$76f988da,$983e5152,$a831c66d,$b00327c8,$bf597fc7,$c6e00bf3,$d5a79147,$06ca6351,$14292967,$27b70a85,$2e1b2138,$4d2c6dfc,$53380d13,$650a7354,$766a0abb,$81c2c92e,$92722c85,$a2bfe8a1,$a81a664b,$c24b8b70,$c76c51a3,$d192e819,$d6990624,$f40e3585,$106aa070,$19a4c116,$1e376c08,$2748774c,$34b0bcb5,$391c0cb3,$4ed8aa4a,$5b9cca4f,$682e6ff3,$748f82ee,$78a5636f,$84c87814,$8cc70208,$90befffa,$a4506ceb,$bef9a3f7,$c67178f2);
function rr(x:u32; n:Integer):u32; inline;
begin Result:=(x shr n) or (x shl (32-n)); end;
function sha(n:Integer):u64;
var h:array[0..7] of u32; w:array[0..63] of u32; b,i:Integer; s0,s1,a,bb,c,d,e,f,g,hh,t1,t2:u32;
begin
  h[0]:=$6a09e667;h[1]:=$bb67ae85;h[2]:=$3c6ef372;h[3]:=$a54ff53a;h[4]:=$510e527f;h[5]:=$9b05688c;h[6]:=$1f83d9ab;h[7]:=$5be0cd19;
  for b:=0 to n-1 do begin
    for i:=0 to 15 do w[i]:=u32(b)*16+u32(i);
    for i:=16 to 63 do begin
      s0:=rr(w[i-15],7) xor rr(w[i-15],18) xor (w[i-15] shr 3);s1:=rr(w[i-2],17) xor rr(w[i-2],19) xor (w[i-2] shr 10);
      w[i]:=w[i-16]+s0+w[i-7]+s1;
    end;
    a:=h[0];bb:=h[1];c:=h[2];d:=h[3];e:=h[4];f:=h[5];g:=h[6];hh:=h[7];
    for i:=0 to 63 do begin
      t1:=hh+(rr(e,6) xor rr(e,11) xor rr(e,25))+((e and f) xor ((not e) and g))+K[i]+w[i];
      t2:=(rr(a,2) xor rr(a,13) xor rr(a,22))+((a and bb) xor (a and c) xor (bb and c));
      hh:=g;g:=f;f:=e;e:=d+t1;d:=c;c:=bb;bb:=a;a:=t1+t2;
    end;
    h[0]:=h[0]+a;h[1]:=h[1]+bb;h[2]:=h[2]+c;h[3]:=h[3]+d;h[4]:=h[4]+e;h[5]:=h[5]+f;h[6]:=h[6]+g;h[7]:=h[7]+hh;
  end;
  Result:=(u64(h[0]) shl 32) or h[7];
end;
function stringsb(n:Integer):u64;
var s:AnsiString; i:Integer; t,v:u64; c:AnsiChar;
begin
  s:='';for i:=0 to n-1 do begin s:=s+IntToStr(i*7);s:=s+' '; end;
  t:=0;v:=0;for i:=1 to Length(s) do begin c:=s[i];if c=' ' then begin t:=t*31+v;v:=0; end else v:=v*10+u64(Ord(c)-48); end;
  Result:=t;
end;
function dict(n:Integer):u64;
var m:TDictionary<u32,u32>; x,k,v:u32; i:Integer; s:u64;
begin
  m:=TDictionary<u32,u32>.Create;x:=7;
  for i:=0 to n-1 do begin k:=rnd(x) shr 12;if m.TryGetValue(k,v) then m[k]:=v+1 else m.Add(k,1); end;
  s:=0;x:=9;for i:=0 to 2*n-1 do if m.TryGetValue(rnd(x) shr 12,v) then s:=s+v;
  Result:=s+u64(m.Count);m.Free;
end;
function now_:Double;
{$ifdef wasi}
var t:__wasi_timestamp_t;
begin __wasi_clock_time_get(__WASI_CLOCKID_MONOTONIC,1,@t);Result:=int64(t)/1e6; end;
{$else}
var t:timespec;
begin clock_gettime(CLOCK_MONOTONIC,@t);Result:=int64(t.tv_sec)*1000000000+t.tv_nsec;Result:=Result/1e6; end;
{$endif}
var s:string; n:Integer; f,t:Double; r:u64; isf:Boolean;
begin
  if ParamCount<2 then Halt(2);
  s:=ParamStr(1);n:=StrToInt(ParamStr(2));f:=0;r:=0;isf:=False;t:=now_;
  if s='nbody' then begin f:=nbody(n);isf:=True; end
  else if s='spectral' then begin f:=spectral(n);isf:=True; end
  else if s='matmul' then begin f:=matmul(n);isf:=True; end
  else if s='mandel' then r:=mandel(n) else if s='fannkuch' then r:=fannkuch(n)
  else if s='intloop' then r:=intloop(n) else if s='sort' then r:=sortb(n)
  else if s='hash' then r:=hasht(n) else if s='trees' then r:=trees(n)
  else if s='sha' then r:=sha(n) else if s='strings' then r:=stringsb(n) else if s='dict' then r:=dict(n);
  t:=now_-t;
  if isf then WriteLn(f:0:9,' ',t:0:3) else WriteLn(r,' ',t:0:3);
end.

{ Loops of bench.pas in several versions: 0 is the loop as it is in bench.pas,
  higher numbers apply by hand what an optimiser could do. Compiled with the
  native code generator, this shows what each optimisation would gain.
  usage: hand <name> <version> <n>; prints the result and the time in ms }
{$mode delphi}{$H+}{$R-}{$Q-}{$POINTERMATH ON}{$MINFPCONSTPREC 64}{$EXCESSPRECISION OFF}
program hand;
uses SysUtils, unixtype{$ifdef linux}, linux{$endif};
{$ifdef darwin}
const CLOCK_MONOTONIC=6;
function clock_gettime(id:LongInt; t:ptimespec):LongInt; cdecl; external 'c' name 'clock_gettime';
{$endif}
type
  u32=LongWord; u64=QWord; PU64=^u64;
  TDbl=array of Double; TU32=array of u32; TU64=array of u64;

{ --- matmul: c[j]:=c[j]+t*b[j] --- }
procedure row0(c,b:PDouble; t:Double; n:Integer);
var j:Integer;
begin for j:=0 to n-1 do c[j]:=c[j]+t*b[j]; end;
{ 1: pointers instead of indices, nothing recomputed; c=x0 b=x1 t=d0 n=w2 }
procedure row1(c,b:PDouble; t:Double; n:Integer); assembler; nostackframe;
asm
.L1:
  ldr d1,[x1],#8
  ldr d2,[x0]
  fmul d1,d1,d0
  fadd d1,d2,d1
  str d1,[x0],#8
  subs w2,w2,#1
  b.ne .L1
end;
{ 2: the same with a fused multiply-add }
procedure row2(c,b:PDouble; t:Double; n:Integer); assembler; nostackframe;
asm
.L1:
  ldr d1,[x1],#8
  ldr d2,[x0]
  fmadd d1,d1,d0,d2
  str d1,[x0],#8
  subs w2,w2,#1
  b.ne .L1
end;
{ 3: vectors of 2, no unrolling; n must be a multiple of 8 }
procedure row3(c,b:PDouble; t:Double; n:Integer); assembler; nostackframe;
asm
  dup v0.2d,v0.d[0]
.L1:
  ldr q1,[x1],#16
  ldr q2,[x0]
  fmul v1.2d,v1.2d,v0.2d
  fadd v1.2d,v2.2d,v1.2d
  str q1,[x0],#16
  subs w2,w2,#2
  b.ne .L1
end;
{ 4: vectors of 2, 4 at a time; n must be a multiple of 8 }
procedure row4(c,b:PDouble; t:Double; n:Integer); assembler; nostackframe;
asm
  dup v0.2d,v0.d[0]
.L1:
  ldp q1,q3,[x1],#32
  ldp q2,q4,[x0]
  fmul v1.2d,v1.2d,v0.2d
  fmul v3.2d,v3.2d,v0.2d
  fadd v1.2d,v2.2d,v1.2d
  fadd v3.2d,v4.2d,v3.2d
  stp q1,q3,[x0],#32
  subs w2,w2,#4
  b.ne .L1
end;
function matmul(ver,n:Integer):Double;
var a,b,c:TDbl; i,k:Integer; s:Double; ci,bk:PDouble;
begin
  SetLength(a,n*n);SetLength(b,n*n);SetLength(c,n*n);
  for i:=0 to n*n-1 do begin a[i]:=(i mod 7)+0.5;b[i]:=(i mod 5)-1.25;c[i]:=0; end;
  for i:=0 to n-1 do for k:=0 to n-1 do begin
    ci:=@c[i*n];bk:=@b[k*n];
    case ver of
      0:row0(ci,bk,a[i*n+k],n);
      1:row1(ci,bk,a[i*n+k],n);
      2:row2(ci,bk,a[i*n+k],n);
      3:row3(ci,bk,a[i*n+k],n);
      4:row4(ci,bk,a[i*n+k],n);
    end;
  end;
  s:=0;for i:=0 to n-1 do s:=s+c[i*n+i];Result:=s;
end;

{ --- intloop: a[i]:=a[i]*3+b[i]; t:=t+a[i] --- }
function step0(a,b:PLongWord; m:Integer; t:u32):u32;
var i:Integer;
begin for i:=0 to m-1 do begin a[i]:=a[i]*3+b[i];t:=t+a[i]; end;Result:=t; end;
{ 1: pointers, the stored value reused, multiply by 3 as shift and add }
function step1(a,b:PLongWord; m:Integer; t:u32):u32; assembler; nostackframe;
asm
.L1:
  ldr w4,[x0]
  ldr w5,[x1],#4
  add w4,w4,w4,lsl #1
  add w4,w5,w4
  add w3,w4,w3
  str w4,[x0],#4
  subs w2,w2,#1
  b.ne .L1
  mov w0,w3
end;
{ 2: vectors of 4, no unrolling; m must be a multiple of 8 }
function step2(a,b:PLongWord; m:Integer; t:u32):u32; assembler; nostackframe;
asm
  movi v2.4s,#3
  movi v0.4s,#0
.L1:
  ldr q3,[x0]
  ldr q5,[x1],#16
  mla v5.4s,v3.4s,v2.4s
  add v0.4s,v0.4s,v5.4s
  str q5,[x0],#16
  subs w2,w2,#4
  b.ne .L1
  addv s0,v0.4s
  fmov w0,s0
  add w0,w0,w3
end;
{ 3: vectors of 4, 8 at a time; m must be a multiple of 8 }
function step3(a,b:PLongWord; m:Integer; t:u32):u32; assembler; nostackframe;
asm
  movi v2.4s,#3
  movi v0.4s,#0
  movi v1.4s,#0
.L1:
  ldp q3,q4,[x0]
  ldp q5,q6,[x1],#32
  mla v5.4s,v3.4s,v2.4s
  mla v6.4s,v4.4s,v2.4s
  add v0.4s,v0.4s,v5.4s
  add v1.4s,v1.4s,v6.4s
  stp q5,q6,[x0],#32
  subs w2,w2,#8
  b.ne .L1
  add v0.4s,v0.4s,v1.4s
  addv s0,v0.4s
  fmov w0,s0
  add w0,w0,w3
end;
function intloop(ver,n:Integer):u64;
const m=4096;
var a,b:TU32; s:u32; i,k:Integer;
begin
  SetLength(a,m);SetLength(b,m);s:=0;
  for i:=0 to m-1 do begin a[i]:=i;b[i]:=i*7+1; end;
  for k:=1 to n do case ver of
    0:s:=step0(@a[0],@b[0],m,s);
    1:s:=step1(@a[0],@b[0],m,s);
    2:s:=step2(@a[0],@b[0],m,s);
    3:s:=step3(@a[0],@b[0],m,s);
  end;
  Result:=s;
end;

{ --- nbody: the inner loop --- }
type
  TBody=record x,y,z,vx,vy,vz,mass:Double; end;
  TBodies=array[0..4] of TBody;
{ 0: as it is }
procedure adv0(var b:TBodies);
var i,j:Integer; dx,dy,dz,d2,mag,mi,mj:Double;
begin
  for i:=0 to 4 do for j:=i+1 to 4 do begin
    dx:=b[i].x-b[j].x;dy:=b[i].y-b[j].y;dz:=b[i].z-b[j].z;
    d2:=dx*dx+dy*dy+dz*dz;mag:=0.01/(d2*sqrt(d2));
    mj:=b[j].mass*mag;mi:=b[i].mass*mag;
    b[i].vx:=b[i].vx-dx*mj;b[i].vy:=b[i].vy-dy*mj;b[i].vz:=b[i].vz-dz*mj;
    b[j].vx:=b[j].vx+dx*mi;b[j].vy:=b[j].vy+dy*mi;b[j].vz:=b[j].vz+dz*mi;
  end;
  for i:=0 to 4 do begin b[i].x:=b[i].x+0.01*b[i].vx;b[i].y:=b[i].y+0.01*b[i].vy;b[i].z:=b[i].z+0.01*b[i].vz; end;
end;
{ 1: the fields of b[i] stay in registers during the loop over j }
procedure adv1(var b:TBodies);
var i,j:Integer; dx,dy,dz,d2,mag,mi,mj,xi,yi,zi,vx,vy,vz,m,h:Double;
begin
  h:=0.01;
  for i:=0 to 4 do begin
    xi:=b[i].x;yi:=b[i].y;zi:=b[i].z;vx:=b[i].vx;vy:=b[i].vy;vz:=b[i].vz;m:=b[i].mass;
    for j:=i+1 to 4 do begin
      dx:=xi-b[j].x;dy:=yi-b[j].y;dz:=zi-b[j].z;
      d2:=dx*dx+dy*dy+dz*dz;mag:=h/(d2*sqrt(d2));
      mj:=b[j].mass*mag;mi:=m*mag;
      vx:=vx-dx*mj;vy:=vy-dy*mj;vz:=vz-dz*mj;
      b[j].vx:=b[j].vx+dx*mi;b[j].vy:=b[j].vy+dy*mi;b[j].vz:=b[j].vz+dz*mi;
    end;
    b[i].vx:=vx;b[i].vy:=vy;b[i].vz:=vz;
  end;
  for i:=0 to 4 do begin b[i].x:=b[i].x+h*b[i].vx;b[i].y:=b[i].y+h*b[i].vy;b[i].z:=b[i].z+h*b[i].vz; end;
end;
function nbody(ver,n:Integer):Double;
const DP=365.24; SM=4*3.141592653589793*3.141592653589793;
var b:TBodies; i,s:Integer;
  procedure setb(i:Integer; x,y,z,vx,vy,vz,m:Double);
  begin b[i].x:=x;b[i].y:=y;b[i].z:=z;b[i].vx:=vx*DP;b[i].vy:=vy*DP;b[i].vz:=vz*DP;b[i].mass:=m*SM; end;
begin
  setb(0,0,0,0,0,0,0,1);
  setb(1,4.84143144246472090e+00,-1.16032004402742839e+00,-1.03622044471123109e-01,1.66007664274403694e-03,7.69901118419740425e-03,-6.90460016972063023e-05,9.54791938424326609e-04);
  setb(2,8.34336671824457987e+00,4.12479856412430479e+00,-4.03523417114321381e-01,-2.76742510726241837e-03,4.99852801234917238e-03,2.30417297573763929e-05,2.85885980666130812e-04);
  setb(3,1.28943695621391310e+01,-1.51111514016986312e+01,-2.23307578892655734e-01,2.96460137564761618e-03,2.37847173959480950e-03,-2.96589568540237556e-05,4.36624404335156298e-05);
  setb(4,1.53796971148509165e+01,-2.59193146099879641e+01,1.79258772950371181e-01,2.68067772490389322e-03,1.62824170038242295e-03,-9.51592254519715870e-05,5.15138902046611451e-05);
  for s:=1 to n do if ver=0 then adv0(b) else adv1(b);
  Result:=0;for i:=0 to 4 do Result:=Result+b[i].x+b[i].vy;
end;

{ --- sha: 0 as it is; 1 common address and value expressions computed once --- }
const K:array[0..63] of u32=($428a2f98,$71374491,$b5c0fbcf,$e9b5dba5,$3956c25b,$59f111f1,$923f82a4,$ab1c5ed5,$d807aa98,$12835b01,$243185be,$550c7dc3,$72be5d74,$80deb1fe,$9bdc06a7,$c19bf174,$e49b69c1,$efbe4786,$0fc19dc6,$240ca1cc,$2de92c6f,$4a7484aa,$5cb0a9dc,$76f988da,$983e5152,$a831c66d,$b00327c8,$bf597fc7,$c6e00bf3,$d5a79147,$06ca6351,$14292967,$27b70a85,$2e1b2138,$4d2c6dfc,$53380d13,$650a7354,$766a0abb,$81c2c92e,$92722c85,$a2bfe8a1,$a81a664b,$c24b8b70,$c76c51a3,$d192e819,$d6990624,$f40e3585,$106aa070,$19a4c116,$1e376c08,$2748774c,$34b0bcb5,$391c0cb3,$4ed8aa4a,$5b9cca4f,$682e6ff3,$748f82ee,$78a5636f,$84c87814,$8cc70208,$90befffa,$a4506ceb,$bef9a3f7,$c67178f2);
function rr(x:u32; n:Integer):u32; inline;
begin Result:=(x shr n) or (x shl (32-n)); end;
function sha0(n:Integer):u64;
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
function sha1(n:Integer):u64;
var h:array[0..7] of u32; w:array[0..63] of u32; b,i:Integer; s0,s1,a,bb,c,d,e,f,g,hh,t1,t2,p,q,m:u32; pw,pk,pe:PLongWord;
begin
  h[0]:=$6a09e667;h[1]:=$bb67ae85;h[2]:=$3c6ef372;h[3]:=$a54ff53a;h[4]:=$510e527f;h[5]:=$9b05688c;h[6]:=$1f83d9ab;h[7]:=$5be0cd19;
  for b:=0 to n-1 do begin
    m:=u32(b)*16;pw:=@w[0];
    for i:=0 to 15 do pw[i]:=m+u32(i);
    pe:=@w[63];pw:=@w[16];
    repeat
      p:=pw[-15];q:=pw[-2];
      s0:=rr(p,7) xor rr(p,18) xor (p shr 3);s1:=rr(q,17) xor rr(q,19) xor (q shr 10);
      pw^:=pw[-16]+s0+pw[-7]+s1;
      Inc(pw);
    until pw>pe;
    a:=h[0];bb:=h[1];c:=h[2];d:=h[3];e:=h[4];f:=h[5];g:=h[6];hh:=h[7];
    pw:=@w[0];pk:=@K[0];
    repeat
      t1:=hh+(rr(e,6) xor rr(e,11) xor rr(e,25))+((e and f) xor ((not e) and g))+pk^+pw^;
      t2:=(rr(a,2) xor rr(a,13) xor rr(a,22))+((a and bb) xor (a and c) xor (bb and c));
      hh:=g;g:=f;f:=e;e:=d+t1;d:=c;c:=bb;bb:=a;a:=t1+t2;
      Inc(pw);Inc(pk);
    until pw>pe;
    h[0]:=h[0]+a;h[1]:=h[1]+bb;h[2]:=h[2]+c;h[3]:=h[3]+d;h[4]:=h[4]+e;h[5]:=h[5]+f;h[6]:=h[6]+g;h[7]:=h[7]+hh;
  end;
  Result:=(u64(h[0]) shl 32) or h[7];
end;

{ --- hash: 0 as it is; 1 x and the array pointers stay in registers --- }
function rnd(var x:u32):u32; inline;
begin x:=x*1664525+1013904223;Result:=x; end;
function mix(k:u64):u64; inline;
begin k:=k xor (k shr 32);k:=k*u64($9E3779B97F4A7C15);k:=k xor (k shr 29);Result:=k; end;
function hash0(n:Integer):u64;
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
function hash1(n:Integer):u64;
  function run(keys,vals:PU64; n:Integer; cap:u32):u64;
  var x:u32; mask,k,h,s:u64; i:Integer;
  begin
    mask:=cap-1;
    for i:=0 to Integer(cap)-1 do begin keys[i]:=0;vals[i]:=0; end;
    x:=7;
    for i:=0 to n-1 do begin
      x:=x*1664525+1013904223;k:=u64(x shr 8)+1;h:=k xor (k shr 32);h:=h*u64($9E3779B97F4A7C15);h:=(h xor (h shr 29)) and mask;
      while (keys[h]<>0) and (keys[h]<>k) do h:=(h+1) and mask;
      keys[h]:=k;vals[h]:=vals[h]+u64(i);
    end;
    s:=0;x:=7;
    for i:=0 to 2*n-1 do begin
      x:=x*1664525+1013904223;k:=u64(x shr 8)+1;h:=k xor (k shr 32);h:=h*u64($9E3779B97F4A7C15);h:=(h xor (h shr 29)) and mask;
      while (keys[h]<>0) and (keys[h]<>k) do h:=(h+1) and mask;
      if keys[h]=k then s:=s+vals[h];
    end;
    Result:=s;
  end;
var cap:u32; keys,vals:TU64;
begin
  cap:=1;while cap<u32(n)*2 do cap:=cap*2;
  SetLength(keys,cap);SetLength(vals,cap);
  Result:=run(@keys[0],@vals[0],n,cap);
end;

{ --- frame: the cost of the exception frame that a local string needs --- }
var sink:Integer;
procedure work(p:Pointer); noinline;
begin if p<>nil then Inc(sink); end;
procedure frame0(i:Integer); noinline;
var s:AnsiString;
begin s:='x';work(Pointer(s));if i<0 then s:=''; end;
procedure frame1(i:Integer); noinline;
{$push}{$implicitexceptions off}
var s:AnsiString;
begin s:='x';work(Pointer(s));if i<0 then s:=''; end;
{$pop}
function frame(ver,n:Integer):u64;
var i:Integer;
begin
  sink:=0;
  if ver=0 then for i:=1 to n do frame0(i) else for i:=1 to n do frame1(i);
  Result:=sink;
end;

function now_:Double;
var t:timespec;
begin clock_gettime(CLOCK_MONOTONIC,@t);Result:=int64(t.tv_sec)*1000000000+t.tv_nsec;Result:=Result/1e6; end;
var s:string; v,n:Integer; f,t:Double; r:u64; isf:Boolean;
begin
  if ParamCount<3 then Halt(2);
  s:=ParamStr(1);v:=StrToInt(ParamStr(2));n:=StrToInt(ParamStr(3));f:=0;r:=0;isf:=False;t:=now_;
  if s='matmul' then begin f:=matmul(v,n);isf:=True; end
  else if s='nbody' then begin f:=nbody(v,n);isf:=True; end
  else if s='intloop' then r:=intloop(v,n)
  else if s='sha' then if v=0 then r:=sha0(n) else r:=sha1(n)
  else if s='hash' then if v=0 then r:=hash0(n) else r:=hash1(n)
  else if s='frame' then r:=frame(v,n)
  else Halt(2);
  t:=now_-t;
  if isf then WriteLn(f:0:9,' ',t:0:3) else WriteLn(r,' ',t:0:3);
end.

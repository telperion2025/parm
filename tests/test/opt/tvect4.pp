{ %OPT=-O3 }
{ vectorised loops: limits written with if (NaN and signed zeros keep the
  result of the plain comparison), scalars whose last value is used or not used
  after the loop, products at the limits of a 16 bit multiplication, constants }
program tvect4;
{$mode objfpc}

uses
  math;

const
  N=67;

type
  tsingles=array[0..N-1] of single;
  tdoubles=array[0..N-1] of double;
  tints=array[0..N-1] of longint;

var
  a,b,c,d: tsingles;
  da,db,dc: tdoubles;
  m,l,r: tints;
  nr: longint;

function bits(x: single): longword;
begin
  bits:=longword(x);
end;

function dbits(x: double): qword;
begin
  dbits:=qword(x);
end;

procedure check(ok: boolean; i: longint);
begin
  if not ok then
    begin
      writeln('test ',nr,' wrong at ',i);
      halt(nr);
    end;
end;

{ the same selections, never vectorised }
{$push}{$optimization off}
function pick(kind: longint; x,y: single): single;
begin
  pick:=y;
  case kind of
    0: if x<y then pick:=x;
    1: if x>y then pick:=x;
    2: if x<=y then pick:=x;
    3: if x>=y then pick:=x;
  end;
end;

function dpick(kind: longint; x,y: double): double;
begin
  dpick:=y;
  case kind of
    0: if x<y then dpick:=x;
    1: if x>y then dpick:=x;
    2: if x<=y then dpick:=x;
    3: if x>=y then dpick:=x;
  end;
end;

function mul(x,y: longint): longint;
var
  p: int64;
begin
  p:=int64(x)*y;
  mul:=longint(longword(p and $ffffffff));
end;
{$pop}

procedure fill(withnan: boolean);
var
  i: longint;
  z: single;
begin
  z:=0;
  for i:=0 to N-1 do
    begin
      case i mod 6 of
        0: begin a[i]:=z; b[i]:=-z; end;
        1: begin a[i]:=-z; b[i]:=z; end;
        2: begin a[i]:=i; b[i]:=40; end;
        3: begin a[i]:=-i; b[i]:=-20.5; end;
        4: begin a[i]:=1; b[i]:=1; if withnan then longword(a[i]):=$7fc00000; end;
        5: begin a[i]:=2; b[i]:=3; if withnan then longword(b[i]):=$7fc00000; end;
      end;
      da[i]:=a[i]; db[i]:=b[i];
      m[i]:=longint(longword(i)*2654435761); l[i]:=longint(longword(i+7)*40503*65521);
    end;
end;

procedure limits(withnan: boolean);
var
  i: longint;
  x: single;
  y: double;
begin
  fill(withnan);
  nr:=1;
  for i:=0 to N-1 do if a[i]<b[i] then c[i]:=a[i] else c[i]:=b[i];
  for i:=0 to N-1 do check(bits(c[i])=bits(pick(0,a[i],b[i])),i);
  nr:=2;
  for i:=0 to N-1 do if a[i]>b[i] then c[i]:=a[i] else c[i]:=b[i];
  for i:=0 to N-1 do check(bits(c[i])=bits(pick(1,a[i],b[i])),i);
  nr:=3;
  for i:=0 to N-1 do if a[i]<=b[i] then c[i]:=a[i] else c[i]:=b[i];
  for i:=0 to N-1 do check(bits(c[i])=bits(pick(2,a[i],b[i])),i);
  nr:=4;
  for i:=0 to N-1 do if a[i]>=b[i] then c[i]:=a[i] else c[i]:=b[i];
  for i:=0 to N-1 do check(bits(c[i])=bits(pick(3,a[i],b[i])),i);
  nr:=5;
  for i:=0 to N-1 do begin x:=b[i]; if a[i]<x then x:=a[i]; c[i]:=x; end;
  for i:=0 to N-1 do check(bits(c[i])=bits(pick(0,a[i],b[i])),i);
  nr:=6;
  for i:=0 to N-1 do begin x:=b[i]; if x<a[i] then x:=a[i]; c[i]:=x; end;
  for i:=0 to N-1 do check(bits(c[i])=bits(pick(1,a[i],b[i])),i);
  nr:=7;
  for i:=0 to N-1 do begin x:=a[i]; if x<0 then x:=0; if x>30 then x:=30; c[i]:=x; end;
  for i:=0 to N-1 do check(bits(c[i])=bits(pick(0,30,pick(1,0,a[i]))),i);
  nr:=8;
  for i:=0 to N-1 do if da[i]<db[i] then dc[i]:=da[i] else dc[i]:=db[i];
  for i:=0 to N-1 do check(dbits(dc[i])=dbits(dpick(0,da[i],db[i])),i);
  nr:=9;
  for i:=0 to N-1 do if da[i]>db[i] then dc[i]:=da[i] else dc[i]:=db[i];
  for i:=0 to N-1 do check(dbits(dc[i])=dbits(dpick(1,da[i],db[i])),i);
  nr:=10;
  for i:=0 to N-1 do begin y:=db[i]; if da[i]>=y then y:=da[i]; dc[i]:=y; end;
  for i:=0 to N-1 do check(dbits(dc[i])=dbits(dpick(3,da[i],db[i])),i);
end;

{ single comparisons, not in a loop: the branch that is taken decides the sign
  of zero }
function ge(x,y: single): single; noinline;
begin
  if x>=y then ge:=x else ge:=y;
end;

function le(x,y: single): single; noinline;
begin
  if x<=y then le:=y else le:=x;
end;

function dge(x,y: double): double; noinline;
begin
  if x>=y then dge:=x else dge:=y;
end;

procedure zeros;
var
  z: single;
  dz: double;
begin
  nr:=11;
  z:=0; dz:=0;
  check(bits(ge(z,-z))=0,0);
  check(bits(ge(-z,z))=$80000000,1);
  check(bits(le(z,-z))=$80000000,2);
  check(bits(le(-z,z))=0,3);
  check(dbits(dge(dz,-dz))=0,4);
  check(dbits(dge(-dz,dz))=qword(1) shl 63,5);
end;

{ last: value used after the loop; lost: not used }
function lastvalue(cnt: longint; out total: single): single; noinline;
var
  i: longint;
  x: single;
begin
  x:=-1;
  total:=0;
  for i:=0 to cnt-1 do begin x:=b[i]+1; c[i]:=x*2; end;
  lastvalue:=x;
  for i:=0 to cnt-1 do begin x:=b[i]-1; d[i]:=x*2; end;
  if cnt>3 then
    begin
      x:=5;
      total:=x;
    end
  else
    total:=x;
end;

{ the value of one pass of the outer loop is used in the next one }
function carried(passes,cnt: longint): single; noinline;
var
  i,j: longint;
  x,s: single;
begin
  x:=3; s:=0;
  for j:=1 to passes do
    begin
      s:=s+x;
      for i:=0 to cnt-1 do begin x:=b[i]+j; c[i]:=x; end;
    end;
  carried:=s;
end;

{ a nested procedure sees the last value }
function nested(cnt: longint): single; noinline;
var
  x: single;

  function get: single;
  begin
    get:=x;
  end;

var
  i: longint;
begin
  x:=7;
  for i:=0 to cnt-1 do begin x:=b[i]+1; c[i]:=x; end;
  nested:=get;
end;

{ used in the finally part only }
function infinally(cnt: longint): single; noinline;
var
  i: longint;
  x: single;
begin
  x:=7;
  infinally:=0;
  try
    for i:=0 to cnt-1 do begin x:=b[i]+1; c[i]:=x; end;
  finally
    infinally:=x;
  end;
end;

procedure lasts;
var
  i,k: longint;
  t,e: single;
begin
  for i:=0 to N-1 do b[i]:=i*3;
  for k:=0 to N do
    begin
      nr:=12;
      e:=-1;
      if k>0 then e:=(k-1)*3+1;
      check(lastvalue(k,t)=e,k);
      if k>3 then e:=5 else if k>0 then e:=(k-1)*3-1;
      check(t=e,k);
      for i:=0 to k-1 do check((c[i]=(i*3+1)*2) and (d[i]=(i*3-1)*2),i);
      nr:=13;
      e:=9;
      if k>0 then e:=3+((k-1)*3+1)+((k-1)*3+2);
      check(carried(3,k)=e,k);
      nr:=14;
      e:=7;
      if k>0 then e:=(k-1)*3+1;
      check(nested(k)=e,k);
      nr:=15;
      check(infinally(k)=e,k);
    end;
end;

procedure products;
var
  i: longint;
begin
  fill(false);
  m[3]:=-1; l[3]:=-1; m[4]:=32767; l[4]:=32767; m[5]:=32768; l[5]:=32768;
  m[6]:=65535; l[6]:=65535;
  nr:=16;
  for i:=0 to N-1 do r[i]:=(m[i] and 32767)*(l[i] and 32767);
  for i:=0 to N-1 do check(r[i]=mul(m[i] and 32767,l[i] and 32767),i);
  nr:=17;
  for i:=0 to N-1 do r[i]:=(m[i] and 32768)*(l[i] and 32767);
  for i:=0 to N-1 do check(r[i]=mul(m[i] and 32768,l[i] and 32767),i);
  nr:=18;
  for i:=0 to N-1 do r[i]:=(m[i] and 65535)*(l[i] and 32767);
  for i:=0 to N-1 do check(r[i]=mul(m[i] and 65535,l[i] and 32767),i);
  nr:=19;
  for i:=0 to N-1 do r[i]:=((m[i] shr 8) and 255)*((l[i] and 255)+(m[i] and 255));
  for i:=0 to N-1 do check(r[i]=mul((m[i] shr 8) and 255,(l[i] and 255)+(m[i] and 255)),i);
  nr:=20;
  for i:=0 to N-1 do r[i]:=((m[i] and 255)*(l[i] and 255))*(l[i] and 255);
  for i:=0 to N-1 do check(r[i]=mul((m[i] and 255)*(l[i] and 255),l[i] and 255),i);
  nr:=21;
  for i:=0 to N-1 do r[i]:=m[i]*(l[i] and 255);
  for i:=0 to N-1 do check(r[i]=mul(m[i],l[i] and 255),i);
  nr:=22;
  for i:=0 to N-1 do r[i]:=((m[i] and 32767)+(l[i] and 1))*(l[i] and 255);
  for i:=0 to N-1 do check(r[i]=mul((m[i] and 32767)+(l[i] and 1),l[i] and 255),i);
end;

procedure constants;
var
  i: longint;
begin
  nr:=23;
  for i:=0 to N-1 do begin r[i]:=i*3-7; c[i]:=i+0.5; dc[i]:=i*0.25; end;
  for i:=0 to N-1 do check((r[i]=mul(i,3)-7) and (c[i]-0.5=i) and (dc[i]*4=i),i);
end;

begin
  limits(false);
{$if defined(cpux86_64) or defined(cpuaarch64)}
  { comparisons with a NaN may raise an exception }
  SetExceptionMask([exInvalidOp,exDenormalized,exZeroDivide,exOverflow,exUnderflow,exPrecision]);
  limits(true);
{$endif}
  zeros;
  lasts;
  products;
  constants;
  writeln('ok');
end.

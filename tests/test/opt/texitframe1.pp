{ %OPT=-O3 }

{ routines that are left before they call anything }
{$mode objfpc}

type
  pnode = ^tnode;
  tnode = record
    l,r: pnode;
    v: longint;
  end;

var
  calls: longint;
  errors: longint;
  global: longint;

procedure check(cond: boolean; nr: longint);
begin
  if not cond then
    begin
      writeln('error ',nr);
      inc(errors);
    end;
end;

function touch(x: longint): longint; noinline;
begin
  inc(calls);
  touch:=x*3+1;
end;

function touchd(x: double): double; noinline;
begin
  inc(calls);
  touchd:=x*2;
end;

{ the exit is at the target of the jump }
function sum(p: pnode): longint;
begin
  if p=nil then
    exit(0);
  sum:=sum(p^.l)+p^.v;
  sum:=sum-sum(p^.r)*2;
end;

{ two exits, with different results }
function twoexits(a,b: longint): longint; noinline;
begin
  if a<0 then
    exit(b-a);
  if b=7 then
    exit(a*2);
  twoexits:=touch(a)+touch(b)*a-b;
end;

{ the exit is behind the jump }
function behind(p: pnode; x: int64): int64; noinline;
begin
  if p<>nil then
    begin
      behind:=touch(p^.v)+x;
      behind:=behind*touch(3)+p^.v;
    end
  else
    behind:=x*5;
end;

{ something is stored before the routine is left }
procedure stores(var a: longint; b: longint); noinline;
begin
  inc(a,b);
  global:=a;
  if b>100 then
    exit;
  inc(a,touch(b));
  inc(global,touch(a)+b);
end;

{ floating point values that have to survive the calls }
function floats(a,b,c: double): double; noinline;
var
  d: double;
begin
  d:=a*b+c;
  if d>1000 then
    exit(d-c);
  floats:=touchd(a)+d;
  floats:=floats*touchd(b)-c+d;
end;

function singles(a,b: single; n: longint): single; noinline;
begin
  if (n and 4)<>0 then
    exit(a-b);
  singles:=touchd(a)+b;
  singles:=singles+touchd(b)*a+n;
end;

{ parameters on the stack }
function many(a,b,c,d,e,f,g,h,i,j: int64): int64; noinline;
begin
  if a=b then
    exit(c+h);
  if i=j then
    exit(d*2);
  many:=touch(a)+touch(b)*c+d+e+f+g+h+i*3+j*5;
end;

{ a loop starts before the exit }
function chain(p: pnode; limit: longint): longint; noinline;
begin
  chain:=0;
  while assigned(p) do
    begin
      chain:=chain+touch(p^.v);
      if chain>limit then
        break;
      p:=p^.r;
    end;
end;

{ all registers in use after the exit }
function busy(a,b,c,d,e,f,g,h: int64): int64; noinline;
var
  r,s,t: int64;
begin
  r:=a+b;
  s:=c-d;
  t:=e*f;
  if (r=0) or (t=5) then
    exit(s+t+g-h);
  busy:=touch(r)+touch(s)+touch(t)+a+2*b+3*c+4*d+5*e+6*f+7*g+8*h+r+s+t;
end;

{ the last call is a jump }
procedure last(x: longint); noinline;
begin
  if x<=0 then
    begin
      check(x=-4,90);
      exit;
    end;
  global:=touch(x);
  last(-4);
end;

{ stack space for local variables }
function locals(n: longint): longint; noinline;
var
  a: array[0..19] of longint;
  i: longint;
begin
  if n>=20 then
    exit(-n);
  for i:=0 to 19 do
    a[i]:=touch(i)-n;
  locals:=a[n]+a[19];
end;

type
  tsmall = record
    a,b,c,d,e: longint;
  end;

{ the result is stored by the routine }
function rec(x: longint): tsmall; noinline;
begin
  rec.a:=x;
  rec.b:=x+1;
  if x=3 then
    exit;
  rec.c:=touch(x);
  rec.d:=touch(x+1);
  rec.e:=rec.c-rec.d;
end;

var
  n1,n2,n3: tnode;
  a,i: longint;
  keep1,keep2,keep3: int64;
  keepd: double;
  r: tsmall;

begin
  n3.l:=nil; n3.r:=nil; n3.v:=5;
  n2.l:=nil; n2.r:=@n3; n2.v:=11;
  n1.l:=@n3; n1.r:=@n2; n1.v:=100;
  for i:=1 to 3 do
    begin
      { registers of the caller have to be kept }
      keep1:=i*1000;
      keep2:=i*77777;
      keep3:=-i;
      keepd:=i*1.5;

      check(sum(nil)=0,1);
      check(sum(@n1)=5+100-2*(11-2*5),2);

      check(twoexits(-3,i)=i+3,3);
      check(twoexits(i,7)=2*i,4);
      check(twoexits(i,8)=(i*3+1)+25*i-8,5);

      check(behind(nil,i)=5*i,6);
      check(behind(@n2,i)=(34+i)*10+11,7);

      a:=i;
      stores(a,200);
      check((a=i+200) and (global=i+200),8);
      a:=i;
      stores(a,2);
      check(a=i+2+7,9);
      check(global=i+2+(3*(i+9)+1)+2,10);

      check(floats(100,20,i)=2000,11);
      check(floats(2,3,i)=(4+(6+i))*6-i+(6+i),12);
      check(singles(5,3,4)=2,13);
      check(singles(5,3,i and 3)=10+3+30+(i and 3),14);

      check(many(i,i,3,4,5,6,7,8,9,10)=11,15);
      check(many(1,2,3,i,5,6,7,8,9,9)=2*i,16);
      check(many(1,2,3,4,5,6,7,8,9,10)=4+21+4+5+6+7+8+27+50,17);

      check(chain(nil,0)=0,18);
      check(chain(@n1,1000)=301+34+16,19);
      check(chain(@n1,310)=335,20);

      check(busy(i,-i,5,3,2,3,4,1)=2+6+4-1,21);
      check(busy(1,1,5,3,1,5,4,1)=2+5+4-1,22);
      check(busy(1,2,3,4,5,6,7,8)=10+(-2)+91+1+4+9+16+25+36+49+64+3-1+30,23);

      calls:=0;
      last(-4);
      check(calls=0,24);
      last(i);
      check((calls=1) and (global=3*i+1),25);

      check(locals(20)=-20,26);
      check(locals(4)=(13-4)+(58-4),27);

      r:=rec(3);
      check((r.a=3) and (r.b=4),28);
      r:=rec(i+3);
      check((r.a=i+3) and (r.b=i+4) and (r.c=3*(i+3)+1) and (r.d=3*(i+4)+1) and (r.e=-3),29);

      check((keep1=i*1000) and (keep2=i*77777) and (keep3=-i) and (keepd=i*1.5),30);
    end;
  if errors<>0 then
    halt(1);
  writeln('ok');
end.

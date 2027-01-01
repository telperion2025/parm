{ %OPT=-O3 }
{ variables that are only passed as var or out parameters, and could be in registers otherwise }
{$mode objfpc}
{$pointermath on}
uses
  math;

type
  tbase = class
    procedure change(var a: longint);virtual;
  end;
  tkeeper = class(tbase)
    procedure change(var a: longint);override;
  end;

var
  kept: plongint;
  errors: longint;

procedure check(ok: boolean; nr: longint);
  begin
    if not ok then
      begin
        writeln('Error ',nr);
        inc(errors);
      end;
  end;

procedure tbase.change(var a: longint);
  begin
    inc(a);
  end;

procedure tkeeper.change(var a: longint);
  begin
    kept:=@a;
    inc(a,2);
  end;

procedure keep(var a: longint);noinline;
  begin
    kept:=@a;
    inc(a,2);
  end;

procedure pass(var a: longint);noinline;
  begin
    keep(a);
  end;

procedure twice(var a,b: longint);noinline;
  begin
    a:=a+1;
    b:=b*2+a;
  end;

procedure maybeset(x: longint; out a: longint);noinline;
  begin
    if x and 1=0 then
      a:=x*10;
  end;

function next(var p: pbyte): longint;noinline;
  begin
    result:=p^;
    inc(p);
  end;

function countdown(var a: longint): boolean;noinline;
  begin
    dec(a);
    result:=a>0;
  end;

procedure angles(p: psingle; n: longint);noinline;
  var
    i: longint;
    s,c: single;
  begin
    for i:=0 to n-1 do
      begin
        sincos(p[i],s,c);
        p[i]:=s*s+c*c+s*c-c*s;
      end;
  end;

function sum(p: pbyte; n: longint): longint;noinline;
  var
    i: longint;
  begin
    result:=0;
    for i:=1 to n do
      begin
        result:=result*3+next(p)+p^;
        inc(p);
        result:=result xor p^;
      end;
  end;

{ the address is stored by the called routine }
function address(x: longint; o: tbase): longint;noinline;
  var
    a,i: longint;
  begin
    a:=x;
    for i:=1 to 3 do
      begin
        a:=a*2+i;
        keep(a);
        inc(kept^);
        a:=a*2+a;
        o.change(a);
        inc(kept^);
        a:=a+a*i;
      end;
    result:=a;
  end;

{ the same variable twice }
function same(x: longint): longint;noinline;
  var
    a: longint;
  begin
    a:=x;
    a:=a*3+a;
    twice(a,a);
    result:=a*a+a;
  end;

function different(x,y: longint): longint;noinline;
  var
    i: longint;
  begin
    for i:=1 to 4 do
      begin
        x:=x+y*i;
        twice(x,y);
        y:=y-x+(x and y);
      end;
    result:=x*7+y;
  end;

{ "out" in name only }
function unchanged: longint;noinline;
  var
    i,a: longint;
  begin
    a:=5;
    result:=0;
    for i:=1 to 6 do
      begin
        maybeset(i,a);
        result:=result*3+a*i+(a shr 1);
      end;
  end;

function loop(x: longint): longint;noinline;
  begin
    result:=0;
    while countdown(x) do
      result:=result*2+x*x+(x and 1);
  end;

var
  s: array[0..19] of single;
  b: array[0..40] of byte;
  i,n: longint;
  base: tbase;
begin
  for i:=0 to high(s) do
    s[i]:=i/3;
  angles(@s,length(s));
  for i:=0 to high(s) do
    check(abs(s[i]-1)<1e-5,1);
  for i:=0 to high(b) do
    b[i]:=i*7;
  n:=sum(@b,3);
  check(n=143,2);
  base:=tkeeper.create;
  n:=address(1,base);
  check(n=19524,3);
  base.free;
  check(same(2)=27*27+27,4);
  check(different(3,4)=2620,5);
  check(unchanged=10311,6);
  check(loop(5)=178,7);
  i:=4;
  pass(i);
  check((i=6) and (kept=@i),8);
  if errors<>0 then
    halt(1);
  writeln('ok');
end.

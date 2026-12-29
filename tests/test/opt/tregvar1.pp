{ %OPT=-O3 }
{ variables whose address is only taken by routines that have been inlined, or
  in order to access them as another type, are kept in registers; calls at the
  end of a routine become jumps }
program tregvar1;

{$mode objfpc}
{$inline on}
{$q-}{$r-}

type
  tcalc = class
    f: longint;
    function add(a: longint; b: int64): int64; virtual;
    function start(const a: longword; out b: longword): int64;
  end;

var
  sum: qword;
  errors: longint;

procedure mix(x: qword); noinline;
  begin
    sum:=sum*1000003+x;
  end;

procedure check(a,b: int64; nr: longint);
  begin
    if a<>b then
      begin
        writeln('error ',nr,': ',a,' instead of ',b);
        inc(errors);
      end;
  end;

function rnd(var x: longword): longword; inline;
  begin
    x:=x*1664525+1013904223;
    result:=x shr 12;
  end;

procedure swap(var a,b: int64); inline;
  var
    t: int64;
  begin
    t:=a;
    a:=b;
    b:=t;
  end;

function hash(const key: longint): longword; inline;
  begin
    result:=plongword(@key)^*31+pword(@key)^;
  end;

function bits(const d: double): int64; inline;
  begin
    result:=pint64(@d)^ shr 48;
  end;

function tcalc.add(a: longint; b: int64): int64;
  begin
    f:=f+a;
    result:=b*f;
  end;

{ the address of b is needed, the call of add is the last one }
function tcalc.start(const a: longword; out b: longword): int64;
  begin
    b:=a xor longword(f);
    f:=f+1;
    result:=add(longint(b),a);
  end;

{ read as another type in a loop after the only assignment }
function inloop(p: longint; q: qword): longword; noinline;
  var
    v: qword;
    i: longint;
  begin
    v:=q;
    result:=0;
    for i:=1 to 5 do
      begin
        plongint(@v)^:=i;
        result:=result*3+longword((v+(pint64(@q)^ and p)) shr 5);
      end;
  end;

{ the part that is written is in memory }
function part(x: int64): int64; noinline;
  begin
    pword(@x)^:=$1234;
    result:=x+1;
  end;

function loops(n: longint): qword; noinline;
  var
    x: longword;
    a,b: int64;
    i: longint;
  begin
    x:=7;
    a:=1;
    b:=2;
    result:=0;
    for i:=1 to n do
      begin
        a:=a+rnd(x);
        swap(a,b);
        if odd(i) then
          result:=result+hash(longint(x))
        else
          result:=result xor qword(b);
      end;
    result:=result+qword(a);
  end;

{ the variable is changed by a nested routine and through an absolute one }
function nested(a: longint): longint; noinline;
  var
    x: longint;
    y: longword;
    z: longword absolute y;

  procedure change;
    begin
      x:=x*2;
    end;

  begin
    x:=a;
    y:=5;
    plongint(@x)^:=x+1;
    change;
    z:=z+longword(x);
    result:=longint(y)+x;
  end;

{ calls at the end, one behind the other or in different branches }
function last2(a: longint; b: int64): int64; noinline;
  begin
    result:=a-b;
  end;

function last1(c: tcalc; a: longint; b: int64): int64; noinline;
  begin
    mix(a);
    if a>10 then
      result:=last2(a,b)
    else if a>5 then
      result:=c.add(a,b)
    else
      result:=last2(longint(b),a);
  end;

{ the address of a local variable is passed, so its frame has to stay }
function deref(p: plongint): longint; noinline;
  begin
    mix(1);
    result:=p^;
  end;

function local(a: longint): longint; noinline;
  var
    x: longint;
  begin
    x:=a*3;
    result:=deref(@x);
  end;

{ many parameters, some of them on the stack }
function many2(a,b,c,d,e,f,g,h,i,j: int64): int64; noinline;
  begin
    result:=a+2*b+3*c+4*d+5*e+6*f+7*g+8*h+9*i+10*j;
  end;

function many1(a,b,c,d,e,f,g,h,i,j: int64): int64; noinline;
  begin
    result:=many2(j,i,h,g,f,e,d,c,b,a);
  end;

var
  c: tcalc;
  w: longword;
begin
  check(inloop(4317,63648),15972,1);
  check(part($123456789abc),$123456781235,2);
  check(loops(9),loops(9),3);
  check(nested(4),25,4);
  c:=tcalc.create;
  c.f:=3;
  check(c.start(100,w),10700,5);
  check(w,103,6);
  check(last1(c,20,5),15,7);
  check(last1(c,7,2),228,8);
  check(last1(c,2,100),98,9);
  check(local(14),42,10);
  check(many1(1,2,3,4,5,6,7,8,9,10),220,11);
  check(bits(1.5),$3ff8,12);
  c.free;
  if errors<>0 then
    halt(1);
  writeln('ok');
end.

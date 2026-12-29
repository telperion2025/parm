{ %OPT=-O3 }
{ an index that is calculated with 32 bit wraps around, the address of the
  element must not be calculated with 64 bit }
{$mode objfpc}{$q-}{$r-}{$pointermath on}
type
  plint=^longint;
  psng=^single;
  tarr=array[-4..59] of longint;
  tarr3=array[3..66] of single;
var
  a: tarr;
  b: tarr3;
  i: longint;

procedure check(got,expected: int64; nr: longint);
  begin
    if got<>expected then
      begin
        writeln('error ',nr,': ',got,' instead of ',expected);
        halt(nr);
      end;
  end;

function f1(p: plint; i: longword): longint; noinline;
  begin
    f1:=p[longword(i+1)]*1000+p[longword(i+3)];
  end;

function f2(var p: tarr; i: longword): longint; noinline;
  begin
    f2:=p[longword(i+1)]*1000+p[longword(i+3)];
  end;

function f3(var p: tarr; i: longint): longint; noinline;
  begin
    f3:=p[longint(i+2147483641)];
  end;

function f4(var p: tarr3; i: longint): single; noinline;
  var
    t: single;
  begin
    p[longint(i+2147483641)]:=p[longint(i+2147483641)]+1;
    t:=p[int64(longint(i-2147483645))];
    p[int64(longint(i-2147483645))]:=p[longint(i-2147483641)];
    f4:=t;
  end;

function f5(p: plint; i: longword; n: longint): longint; noinline;
  var
    j: longint;
  begin
    f5:=0;
    for j:=1 to n do
      begin
        f5:=f5*3+p[longword(i+4294967294)]+p[longword(i+5)];
        i:=longword(i+1);
      end;
  end;

function f6(p: plint; b: byte; w: word): longint; noinline;
  begin
    f6:=p[byte(b+3)]*1000+p[word(w-65530)];
  end;

{ the second sign extension must not be moved over the use of i0 }
function f7(p: psng; i0,i1: longint; i2: shortint): single; noinline;
  var
    r: single;
  begin
    r:=3;
    p[longint(i1+2147483644)]:=p[longint(i0+1)];
    r:=r+p[shortint(i2+3)];
    f7:=r;
  end;

function f8(p: plint; i0,i1: longint; b: byte): longint; noinline;
  begin
    p[longint(i1+1)]:=p[longint(i0+1)];
    f8:=p[byte(b+3)];
  end;

begin
  for i:=low(a) to high(a) do
    a[i]:=(i+4)*3;
  for i:=low(b) to high(b) do
    b[i]:=i;
  check(f1(@a[-4],$ffffffff),0*1000+2*3,1);
  check(f2(a,$ffffffff),4*3*1000+6*3,2);
  check(f3(a,-2147483640),5*3,3);
  check(trunc(f4(b,-2147483637)),14,4);
  check(f5(@a[-4],2,2),(0+21)*3+3+24,5);
  check(f6(@a[-4],254,65532),1*3*1000+2*3,6);
  for i:=low(b) to high(b) do
    b[i]:=i-3;
  check(trunc(f7(@b[3],22,-2147483630,18)),24,7);
  check(f8(@a[-4],22,30,18),21*3,8);
  check(a[27],23*3,9);
  writeln('ok');
end.

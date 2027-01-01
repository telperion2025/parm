{ %OPT=-O3 }
{ Multiplications by constants that are done with shifts and additions, and an
  unsigned factor that must not become a signed one }
program tmulconst1;

{$mode objfpc}
{$q-}{$r-}

var
  failed : boolean;

procedure check(a,b : int64;nr : longint);
  begin
    if a<>b then
      begin
        writeln(nr,': ',a,' instead of ',b);
        failed:=true;
      end;
  end;

{ the compiler does not know the constant }
function mul(a,b : int64) : int64;noinline;
  begin
    result:=a*b;
  end;

procedure test64(x,y : int64);noinline;
  begin
    check(x*3,mul(x,3),1);
    check(x*7,mul(x,7),2);
    check(x*33,mul(x,33),3);
    check(x*40,mul(x,40),4);
    check(x*96,mul(x,96),5);
    check(x*31+y,mul(x,31)+y,6);
    check(y-x*127,y-mul(x,127),7);
    check(x*high(int64),mul(x,high(int64)),8);
    check(x*-31+y,mul(x,-31)+y,9);
    check(y+x*$100000001,y+mul(x,$100000001),10);
  end;

procedure test32(x,y : longint);noinline;
  begin
    check(longint(x*3),longint(mul(x,3)),21);
    check(longint(x*31+y),longint(mul(x,31)+y),22);
    check(longint(y-x*15),longint(y-mul(x,15)),23);
    check(int64(x)*9,mul(x,9),24);
    check(int64(x)*31+y,mul(x,31)+y,25);
  end;

procedure testu32(x,y : dword);noinline;
  begin
    check(dword(x*3),dword(mul(x,3)),31);
    check(dword(x*31+y),dword(mul(x,31)+y),32);
    check(dword(x*$80000001),dword(mul(x,$80000001)),33);
    check(int64(x)*9,mul(x,9),34);
    check(int64(x)*31,mul(x,31),35);
  end;

{ the constant 7 replaces i, and then the product was calculated with the signed sum }
function unsignedfactor(x : dword) : qword;noinline;
  var
    i : longint;
  begin
    i:=7;
    result:=qword(dword(i+x)*7);
  end;

{ the function changes the variable that has been multiplied before the call }
var
  g : int64;

function change(x : int64) : int64;noinline;
  begin
    g:=g+x;
    result:=x;
  end;

procedure withcall;noinline;
  begin
    g:=5;
    g:=g*7+change(100);
    { either operand can be calculated first }
    if g<>(5+100)*7+100 then
      check(g,135,41);
    g:=5;
    g:=g*31-change(100);
    if g<>(5+100)*31-100 then
      check(g,55,42);
  end;

const
  values : array[0..7] of int64 = (0,1,-1,77,-1000,$7fffffff,-$80000000,$123456789abcdef);
var
  i,j : longint;
begin
  for i:=low(values) to high(values) do
    for j:=low(values) to high(values) do
      begin
        test64(values[i],values[j]);
        test32(longint(values[i]),longint(values[j]));
        testu32(dword(values[i]),dword(values[j]));
      end;
  withcall;
{$ifdef cpu64}
  { 32-bit calculation on other processors }
  if unsignedfactor($80000000)<>qword($80000007)*7 then
    begin
      writeln('unsigned factor');
      failed:=true;
    end;
{$endif cpu64}
  if failed then
    halt(1);
  writeln('ok');
end.

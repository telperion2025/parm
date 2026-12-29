{ %OPT=-O3 }
{ order of long sums, and errors that were found while testing it }
program tsumorder1;

{$mode objfpc}
{$q-}{$r-}
{$inline on}

var
  errors: longint;
  bytes: array[0..63] of byte;
  ints: array[0..63] of longint;
  wide: array[0..63] of int64;

procedure check(a,b: int64; nr: longint);
  begin
    if a<>b then
      begin
        writeln('error ',nr,': ',a,' instead of ',b);
        inc(errors);
      end;
  end;

function rr(x: longword; n: longint): longword; inline;
  begin
    result:=(x shr n) or (x shl (32-n));
  end;

function sum1(a,b,c,d,e: longword): longword; noinline;
  begin
    result:=a+(rr(b,6) xor rr(b,11) xor rr(b,25))+c+d*e+5+(d shr 3);
  end;

function sum2(a,b,c,d,e: int64): int64; noinline;
  begin
    result:=a*b+c*d+e+7+(a and b)+(c or d)-e*3;
  end;

function sum3(p: plongint; a,b: longint): longint; noinline;
  begin
    result:=((p[0] xor p[1])*a+b)+(p[2]+(b shl 3))+((a-b)+1);
  end;

{ an operand is used by the first instruction and changed by the second one }
procedure shifted; noinline;
  var
    l: array[1..33] of smallint;
    n,i: longint;
    s: longword;
  begin
    s:=0;
    for i:=1 to 33 do
      l[i]:=smallint(i*7919);
    n:=4;
    for i:=n to 7 do
      s:=longword(longword(i)+longword(l[i]*bytes[i])+longword(bytes[i] shr 5));
    check(s,longword(7+smallint(7*7919)*bytes[7]+bytes[7] shr 5),4);
  end;

{ the second test of the same bit is removed, but not the second jump }
function twice(x: longword): longint; noinline;
  begin
    result:=0;
    if (x and 131072)<>0 then
      if (x and 131072)<>0 then
        inc(result,15);
  end;

{ the constants are wider than the operation }
function two(x: longint): int64; inline;
  begin
    result:=x;
  end;

procedure constants; noinline;
  var
    i: longint;
    x: smallint;
    l: longint;
  begin
    for i:=1 to 60 do
      begin
        ints[i]:=longint((not(ints[i+1]+i)) and (not two(2)));
        x:=smallint((not rr(longword(123456789),29)) xor longword(wide[i]));
        wide[i]:=x;
      end;
    for i:=1 to 60 do
      begin
        l:=not((i+1)*3+i);
        l:=l and -3;
        check(ints[i],l,5);
        check(wide[i],smallint((not longint(987654312)) xor (i*1000)),6);
      end;
  end;

const
  p: array[0..2] of longint = (100,23,-7);
var
  i: longint;
begin
  for i:=0 to 63 do
    begin
      bytes[i]:=byte(i*104729+7);
      ints[i]:=i*3;
      wide[i]:=i*1000;
    end;
  check(sum1(1,$80000000,3,17,5),longword(1+(longword(1) shl 25+longword(1) shl 20+longword(1) shl 6)+3+85+5+2),1);
  check(sum2(3,5,7,11,13),15+77+13+7+1+15-39,2);
  check(sum3(@p,3,4),(100 xor 23)*3+4+(-7+32)+(3-4)+1,3);
  shifted;
  check(twice(0),0,7);
  check(twice($ffffffff),15,8);
  constants;
  if errors<>0 then
    halt(1);
  writeln('ok');
end.

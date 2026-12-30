{ %opt=-O3 }
{ a value that is extended, shifted and stored again in the same variable: the
  shift must not be done with the size of the variable if that changes the result }

{$mode objfpc}
{$r-,q-}

procedure check(value,expected: int64; nr: longint);
  begin
    if value<>expected then
      begin
        writeln(nr,': ',value,' instead of ',expected);
        halt(1);
      end;
  end;

type
  tarr = array[0..7] of shortint;

procedure arrays(var a: tarr; var b: array of smallint; p: plongint);
  var
    i: longint;
  begin
    for i:=0 to 7 do
      a[i]:=longword(a[i]) shr 6;
    for i:=0 to high(b) do
      b[i]:=qword(b[i]) shr 6;
    for i:=0 to 1 do
      p[i]:=qword(p[i]) shr 8;
  end;

procedure variables(var s: shortint; var m: smallint; var b: byte; var w: word; var d: longword; n,n64: longint);
  begin
    s:=longint(s) shr n;
    m:=longint(m) shr 3;
    b:=b shr 3;
    w:=longword(w) shl 3;
    d:=qword(d) shl n64;
  end;

var
  a: tarr;
  b: array[0..8] of smallint;
  l: array[0..1] of longint;
  i: longint;
  s: shortint;
  m: smallint;
  bb: byte;
  w: word;
  d: longword;
begin
  for i:=0 to 7 do
    a[i]:=-100+i*30;
  for i:=0 to 8 do
    b[i]:=-20000+i*5000;
  l[0]:=-1000000;
  l[1]:=1000000;
  arrays(a,b,@l[0]);
  check(a[0],-2,1);
  check(a[7],1,2);
  check(b[0],-313,3);
  check(b[8],312,4);
  check(l[0],-3907,5);
  check(l[1],3906,6);
  s:=-5; m:=-20000; bb:=200; w:=50000; d:=12345;
  variables(s,m,bb,w,d,9,40);
  check(s,-1,7);
  check(m,-2500,8);
  check(bb,25,9);
  check(w,word(400000),10);
  check(d,0,11);
  writeln('ok');
end.

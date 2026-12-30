{ %opt=-O3 }
{ shr with 64 bit, followed by shr of the lower 32 bits: these can only be
  combined, if the first one cleared the upper 32 bits of the result }

{$mode objfpc}
{$r-,q-}

function f1(b: int64): longword; noinline;
  begin
    result:=longword(b shr 24) shr 14;
  end;

function f2(b: qword): qword; noinline;
  begin
    result:=longword(b shr 31) shr 1;
  end;

function f3(b: qword): qword; noinline;
  begin
    result:=longword(b shr 32) shr 7;
  end;

function f4(b: longword): longword; noinline;
  begin
    result:=word(b shr 5) shr 3;
  end;

begin
  if f1(-12345678901)<>262143 then
    halt(1);
  if f2(qword($ffffffffffffffff))<>$7fffffff then
    halt(2);
  if f3(qword($ffffffffffffffff))<>$1ffffff then
    halt(3);
  if f4($ffffffff)<>$1fff then
    halt(4);
  writeln('ok');
end.

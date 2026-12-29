{ %OPT=-O3 }
{ the upper bits of a value that has been extended to 64 bit are moved into the
  lower half by a shift, and an extended value may be used twice }
program tshrconv1;

{$mode objfpc}
{$q-}{$r-}

function shift1(a: smallint; v: int64): longword; noinline;
  var
    z: int64;
  begin
    z:=v xor v;
    result:=longword((a xor z) shr 6);
  end;

function shift2(a: longint; v: int64): longword; noinline;
  var
    z: int64;
  begin
    z:=v xor v;
    result:=longword((a or z) shr 4);
  end;

function shift3(a: longword; v: int64): longword; noinline;
  var
    z: int64;
  begin
    z:=v xor v;
    result:=longword((a xor z) shr 40)+longword((a xor z) shr 6);
  end;

{ sxtw x0,w1; cmp x0,x0 }
function loops(a: longint): longint; noinline;
  var
    i: longint;
  begin
    result:=0;
    i:=0;
    repeat
      inc(i);
      result:=result+3;
    until (i>4) or (int64(a)=int64(a));
  end;

begin
  if shift1(-1000,5)<>$fffffff0 then
    halt(1);
  if shift2(-1000,5)<>$ffffffc1 then
    halt(2);
  if shift3($80000000,5)<>$02000000 then
    halt(3);
  if loops(433)<>3 then
    halt(4);
  if loops(-433)<>3 then
    halt(5);
  writeln('ok');
end.

{ %OPT=-O3 }
{ sign extension followed by and with a mask that is wider than the original
  value; not of an expression that is always zero }
program tsxtand1;

{$mode objfpc}
{$q-}{$r-}

function maskbyte(l: shortint): longint; noinline;
  begin
    result:=l and 65535;
  end;

function maskword(l: smallint; m: longword): int64; noinline;
  begin
    result:=(l and $fffff) xor int64(m);
  end;

function maskword2(a,b: smallint): int64; noinline;
  begin
    result:=(a xor b) and $fffeffff;
  end;

function maskexact(l: shortint): longint; noinline;
  begin
    result:=l and $ff;
  end;

function notzero(a: pbyte; i: longint): longword; noinline;
  begin
    result:=longword((not(a[0] xor a[0])) xor (i*a[0]));
  end;

const
  b: byte = 17;
begin
  if maskbyte(-77)<>65459 then
    halt(1);
  if maskword(-3,0)<>$ffffd then
    halt(2);
  if maskword2(-3,5)<>4294901752 then
    halt(3);
  if maskexact(-77)<>179 then
    halt(4);
  if notzero(@b,100)<>1627 then
    halt(5);
  writeln('ok');
end.

{ %OPT=-O2 }
{ AArch64: a shift must not be merged into bic and orn if it is the operand
  that is not inverted }

function shlorn(a,b : longint) : longint;
  begin
    shlorn:=(a shl 5) or not b;
  end;

function shlbic(a,b : longint) : longint;
  begin
    shlbic:=(a shl 5) and not b;
  end;

function shleon(a,b : longint) : longint;
  begin
    shleon:=(a shl 5) xor not b;
  end;

function ornshr(a,b : longint) : longint;
  begin
    ornshr:=not b or (a shr 5);
  end;

function ornnotshl(a,b : longint) : longint;
  begin
    ornnotshl:=b or not(a shl 5);
  end;

begin
  if shlorn(3,5)<>-6 then
    halt(1);
  if shlbic(3,5)<>96 then
    halt(2);
  if shleon(3,5)<>-102 then
    halt(3);
  if ornshr(300,5)<>-5 then
    halt(4);
  if ornnotshl(3,5)<>-97 then
    halt(5);
end.

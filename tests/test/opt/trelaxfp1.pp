{ %OPT=-O3 -OoRELAXFP }
{ guarded divisions must not cause floating point exceptions, even if the code
  generator executes them speculatively }
{$mode objfpc}
{$MINFPCONSTPREC 32}
const
  n = 1024;
type
  tarr = array[0..n-1] of single;

procedure safediv(const a,b: tarr; var c: tarr);
  var
    i: longint;
  begin
    for i:=0 to n-1 do
      if b[i]<>0 then
        c[i]:=(a[i]*3+1)/b[i]+a[i]
      else
        c[i]:=0;
  end;

var
  a,b,c: tarr;
  i: longint;
begin
  for i:=0 to n-1 do
    begin
      a[i]:=1;
      b[i]:=(i and 1)*2;
    end;
  safediv(a,b,c);
  for i:=0 to n-1 do
    if c[i]<>(i and 1)*3 then
      halt(1);
end.

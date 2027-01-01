{ %OPT=-O3 }
{ Vectorised loops in a routine with a label }
program tvectgoto1;

{$mode objfpc}
{$goto on}

function sum(a : plongint;h,n : longint) : longint;noinline;
  label
    again;
  var
    i : longint;
  begin
    result:=0;
  again:
    for i:=0 to h do
      inc(result,a[i]);
    if n>0 then
      begin
        dec(n);
        goto again;
      end;
  end;

var
  x : array[0..99] of longint;
  i : longint;
begin
  for i:=0 to 99 do
    x[i]:=i+1;
  for i:=-1 to 99 do
    if sum(@x,i,2)<>3*((i+1)*(i+2) div 2) then
      halt(1);
end.

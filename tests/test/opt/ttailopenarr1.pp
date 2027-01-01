{ %OPT=-O3 }
{ A tail call with an open array that is passed by value: the called routine
  works on its own copy }
program ttailopenarr1;

{$mode objfpc}

var
  g : array[0..3] of longint = (1,2,3,4);

function test(a : array of longint;n : longint) : longint;
  begin
    inc(a[0],n);
    if n<=0 then
      result:=a[0]+a[3]*100
    else
      result:=test(g,n-1);
  end;

begin
  if test(g,3)<>401 then
    halt(1);
  if g[0]<>1 then
    halt(2);
end.

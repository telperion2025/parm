{ %OPT=-O2 }
{ the first load must not be removed, its value is stored after the other move }
{$mode objfpc}{$pointermath on}
type
  plw=^longword;
var
  a: array[0..3] of longword=(1,2,3,4);

function f(p: plw; n: longint): longword; noinline;
  var
    t: longword;
    j: longint;
  begin
    t:=1;
    for j:=0 to n do
      begin
        t:=p[2];
        p[2]:=p[2];
        p[2]:=t;
      end;
    f:=p[2];
  end;

begin
  if (f(@a,2)<>3) or (a[2]<>3) then
    begin
      writeln('error');
      halt(1);
    end;
  writeln('ok');
end.

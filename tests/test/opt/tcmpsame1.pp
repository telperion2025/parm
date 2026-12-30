{ %opt=-O3 }
{ comparing a register with itself does not give it a new value }

{$mode objfpc}

uses
  math;

function test(n: longint; var u: longint): longint;
  var
    i: longint;
  begin
    result:=0;
    for i:=1 to n do
      begin
        u:=u+max(longint(i),longint(i));
        if i>3 then
          inc(result);
      end;
  end;

var
  u: longint;
begin
  u:=0;
  if test(10,u)<>7 then
    halt(1);
  if u<>55 then
    halt(2);
  writeln('ok');
end.

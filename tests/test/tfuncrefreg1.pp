{ %OPT=-O2 }
{ The method of a class instance in a global variable is assigned to a function
  reference; the main program must not keep that variable in a register only }
program tfuncrefreg1;

{$mode delphi}
{$modeswitch functionreferences}

type
  TFunc = reference to function : longint;
  TTest = class
    x : longint;
    function get : longint;
  end;

function TTest.get : longint;
  begin
    result:=x;
  end;

var
  f : TFunc;
  obj : TTest;
begin
  obj:=TTest.Create;
  obj.x:=7;
  f:=obj.get;
  if f()<>7 then
    halt(1);
  obj.Free;
end.

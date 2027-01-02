{ %OPT=-gl }
{ the address of a raise has to give the line of the raise itself }
{$mode objfpc}
uses
  SysUtils;

procedure test;
begin
  WriteLn('before');
  raise Exception.Create('line 10');
end;

var
  s: string;
begin
  try
    test;
  except
    s := BackTraceStrFunc(ExceptAddr);
    WriteLn(s);
    if (Pos('line ', s) > 0) and (Pos('line 10 ', s) = 0) then
      Halt(1);
  end;
end.

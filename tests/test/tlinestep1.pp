{ %opt=-O- -gw3 }
{ %target=linux }
{ The line numbers of a routine without loops must not go back to its start in
  the middle of a statement: that makes a debugger jump back while stepping }
program tlinestep1;
{$mode objfpc}{$H+}

uses
  lnfodwrf;

type
  tzoo = class
    ffood: array of longint;
    fname: ansistring;
    procedure setup(count: longint);
    procedure next;
  end;

procedure tzoo.setup(count: longint);
begin
  ffood:=nil;
  setlength(ffood,count);
  ffood[count-1]:=count;
  setlength(fname,count);
end;

procedure tzoo.next;
begin
end;

var
  func, source: shortstring;
  addr, last: codeptruint;
  line, highest, beginline, lines: longint;
begin
  addr:=codeptruint(codepointer(@tzoo.setup));
  last:=codeptruint(codepointer(@tzoo.next));
  if last<=addr then
    begin
      writeln('routines are in another order');
      halt(2);
    end;
  beginline:=0;
  highest:=0;
  lines:=0;
  while addr<last do
    begin
      line:=0;
      if GetLineInfo(addr,func,source,line) and (line>0) then
        begin
          if beginline=0 then
            beginline:=line;
          if line>highest then
            begin
              highest:=line;
              inc(lines);
            end;
          if (line=beginline) and (highest>beginline) then
            begin
              writeln('back to line ',line,' after line ',highest);
              halt(1);
            end;
        end;
      inc(addr,4);
    end;
  if lines<5 then
    begin
      writeln('only ',lines,' lines found');
      halt(3);
    end;
  writeln('ok');
end.

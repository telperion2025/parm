{ %OPT=-O4 }
{ the constants in a-b-c cancel out, and constants are inserted in several loops one after the
  other: both damaged the tree of the procedure }
{$mode objfpc}

procedure check(value,expected : double;nr : longint);
  begin
    if abs(value-expected)>1e-9 then
      begin
        writeln('test ',nr,': ',value,' instead of ',expected);
        halt(nr);
      end;
  end;

procedure cancel(v : double;n : longint);
  var
    k : longint;
    a,b,c : double;
  begin
    a:=0.5; b:=-0.7; c:=v;
    for k:=1 to n do
      a:=a*0.5+(c-b-0.7)*0.125;
    check(a,0.375,1);
  end;

procedure severalloops(v : double;n : longint);
  var
    k : longint;
    a,b,c,d : double;
    m : array[0..3] of double;
  begin
    m[0]:=0.5; m[1]:=0.25;
    a:=0.5; b:=-0.75; c:=0.25;
    d:=v;
    for k:=1 to n do
      begin
        m[0]:=m[0]*0.5+((d+v)/(abs(a-a)+1))*0.125;
        m[1]:=m[1]*0.5+((d+v)/(abs(b-b)+1))*0.125;
      end;
    for k:=1 to n do
      d:=d*0.5+m[0]*c+m[1]*c;
    check(d,0.6015625,2);
  end;

begin
  cancel(1,1);
  severalloops(1,2);
  writeln('ok');
end.

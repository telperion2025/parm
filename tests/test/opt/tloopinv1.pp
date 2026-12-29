{ %OPT=-O3 }
{ factors that change in the loop must not be handled as if they were constant }
{$mode objfpc}
{$pointermath on}

var
  g : longint;
  h : array[0..1] of longint;
  pg,ph : plongint;

procedure check(value,expected,nr : longint);
  begin
    if value<>expected then
      begin
        writeln('test ',nr,': ',value,' instead of ',expected);
        halt(nr);
      end;
  end;

procedure change; noinline;
  begin
    inc(g);
    inc(h[0]);
  end;

procedure globals(n : longint);
  var
    i,s : longint;
  begin
    g:=0;
    h[0]:=5;
    s:=0;
    for i:=1 to n do
      begin
        s:=s+i*g;
        change;
      end;
    check(s,8,1);
    s:=0;
    for i:=1 to n do
      begin
        s:=s+i*h[0];
        change;
      end;
    check(s,8*7-0,2);
    s:=0;
    for i:=1 to n do
      begin
        s:=s+i*g;
        inc(pg^);
      end;
    check(s,6*6+8,3);
    s:=0;
    for i:=1 to n do
      begin
        s:=s+i*h[0];
        ph^:=ph^+1;
      end;
    check(s,6*11+8,4);
  end;

procedure locals(n : longint);
  var
    i,s,l : longint;
    a : array[0..1] of longint;
    b : array of longint;

  procedure nested;
    begin
      inc(l);
      inc(a[0]);
    end;

  begin
    l:=3;
    a[0]:=7;
    setlength(b,1);
    b[0]:=1;
    s:=0;
    for i:=1 to n do
      begin
        s:=s+i*l;
        nested;
      end;
    check(s,6*3+8,5);
    s:=0;
    for i:=1 to n do
      begin
        s:=s+i*a[0];
        nested;
      end;
    check(s,6*10+8,6);
    s:=0;
    for i:=1 to n do
      begin
        s:=s+i*b[0];
        inc(b[0]);
      end;
    check(s,6+8,7);
  end;

procedure elements(n : longint);
  var
    i,s : longint;
    v : array[0..1] of longint;
  begin
    v[0]:=5;
    v[1]:=1;
    s:=0;
    for i:=1 to n do
      begin
        s:=s+i*v[0];
        v[0]:=v[0]+v[1];
      end;
    check(s,38,8);
  end;

{ the first index of the inner loop is calculated from a negative number }
procedure negative(n : longint);
  var
    i,k,s : longint;
    v : array[0..2] of array[0..2] of longint;
  begin
    fillchar(v,sizeof(v),1);
    for s:=1 to n do
      for i:=-1 to 0 do
        begin
          for k:=i+1 to 1 do
            dec(v[2][k+1],v[k][2]);
          v[0]:=v[2];
        end;
    check(v[0][0],16843009,9);
    check(v[2][1],67372036,10);
    check(v[2][2],-84215045,11);
  end;

begin
  pg:=@g;
  ph:=@h[0];
  globals(3);
  locals(3);
  elements(3);
  negative(3);
  writeln('ok');
end.

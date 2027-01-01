{ %OPT=-O3 }
{ vectorised loops whose arrays overlap or don't: fields of one record,
  variables with absolute, and parameters that refer to the same variable }
program tvect5;
{$mode objfpc}{$inline on}

const
  N=40;

type
  tints=array[0..N] of longint;
  trec=record
    a,b: tints;
    x: longint;
    c: tints;
  end;
  tflat=array[0..3*N+3] of longint;
  pint=^longint;

var
  g,h: trec;

procedure check(ok: boolean; nr,i: longint);
begin
  if not ok then
    begin
      writeln('test ',nr,' wrong at ',i);
      halt(nr);
    end;
end;

procedure fill(var r: trec);
var
  i: longint;
begin
  for i:=0 to N do
    begin
      r.a[i]:=i*3+1;
      r.b[i]:=100-i;
      r.c[i]:=i*i;
    end;
  r.x:=5;
end;

procedure fields(var r: trec; cnt: longint); noinline;
var
  i: longint;
begin
  for i:=0 to cnt-1 do
    begin
      r.a[i]:=r.b[i]+r.c[i];
      r.c[i]:=r.b[i]-1;
    end;
end;

{ r.b and v can be the same }
procedure params(var r: trec; var v: tints; cnt: longint); noinline;
var
  i: longint;
begin
  for i:=1 to cnt-1 do
    v[i]:=r.b[i-1]+1;
end;

{ flat is the same as the record }
procedure overlay(var r: trec; cnt: longint); noinline;
var
  flat: tflat absolute r;
  i: longint;
begin
  for i:=0 to cnt-1 do
    flat[i+4]:=r.a[i]+1;
end;

procedure localoverlay(cnt: longint); noinline;
var
  l: trec;
  flat: tflat absolute l;
  i: longint;
begin
  fill(l);
  for i:=0 to cnt-1 do
    flat[i+4]:=l.a[i]+1;
  for i:=0 to N do
    if (i>=4) and (i<cnt+4) then
      check(l.a[i]=(i mod 4)*3+1+i div 4,4,i)
    else if i<4 then
      check(l.a[i]=i*3+1,4,i);
end;

{ the pointer points to the local variable }
procedure pointers(cnt: longint); noinline;
var
  l: tints;
  p: pint;
  i: longint;
begin
  for i:=0 to N do
    l[i]:=i;
  p:=@l[1];
  for i:=0 to cnt-1 do
    p[i]:=l[i]+2;
  for i:=0 to cnt do
    check(l[i]=i*2,5,i);
end;

{ d and s are the same variable after inlining }
procedure shift(var d: tints; const s: tints; cnt: longint); inline;
var
  i: longint;
begin
  for i:=1 to cnt do
    d[i]:=s[i-1]+3;
end;

procedure inlined(cnt: longint); noinline;
var
  l: trec;
  i: longint;
begin
  fill(l);
  shift(l.a,l.a,cnt);
  shift(l.b,l.c,cnt);
  for i:=1 to cnt do
    begin
      check(l.a[i]=1+i*3,6,i);
      check(l.b[i]=(i-1)*(i-1)+3,7,i);
    end;
end;

{ masks of comparisons, also with a few elements only }
procedure masks(cnt: longint); noinline;
var
  m: tints;
  i,v,any: longint;
begin
  any:=0;
  for i:=0 to cnt-1 do
    begin
      v:=0;
      if g.a[i]>g.b[i] then
        v:=-1;
      m[i]:=v;
      any:=any or v;
    end;
  v:=0;
  for i:=0 to cnt-1 do
    begin
      check(m[i]=-ord(g.a[i]>g.b[i]),8,i);
      v:=v or m[i];
    end;
  check(any=v,9,0);
end;

var
  i,cnt: longint;
begin
  for cnt:=0 to N-4 do
    begin
      fill(g);
      fields(g,cnt);
      for i:=0 to cnt-1 do
        check((g.a[i]=100-i+i*i) and (g.c[i]=99-i) and (g.b[i]=100-i),1,i);
      check((g.x=5) and (g.a[cnt]=cnt*3+1) and (g.c[cnt]=cnt*cnt),1,cnt);
      fill(g);
      params(g,g.b,cnt);
      for i:=0 to cnt-1 do
        check(g.b[i]=100+i,2,i);
      fill(h);
      overlay(h,cnt);
      for i:=4 to cnt+3 do
        check(h.a[i]=(i mod 4)*3+1+i div 4,3,i);
      localoverlay(cnt);
      pointers(cnt);
      inlined(cnt);
      fill(g);
      masks(cnt);
    end;
  writeln('ok');
end.

{ %OPT=-O3 }
{ loops over arrays in records and arrays of arrays, whose elements are
  accessed with a pointer instead of a multiplication }
program tinduct1;
{$mode objfpc}

type
  tkind=(ka,kb,kc,kd,ke);
  titem=record
    c,dx,dy: double;
  end;
  tdata=record
    nr: byte;
    g: array[tkind] of titem;
    rows: array[1..3] of array[-2..12] of titem;
  end;
  pdata=^tdata;

var
  x,y: tdata;

procedure kinds(const t: tdata; out d: array of double; f: longint); noinline;
var
  k: tkind;
begin
  for k:=low(tkind) to high(tkind) do
    d[ord(k)]:=t.g[k].c+t.g[k].dy*f;
end;

procedure back(var t: tdata; n: longint); noinline;
var
  i,j: longint;
begin
  for j:=1 to 3 do
    for i:=n downto 1 do
      begin
        if i=5 then
          continue;
        t.rows[j][i].c:=t.rows[j][i-1].c+t.rows[j][i+1].dx;
      end;
end;

{ p changes in the loop, so its elements must not be accessed with one pointer }
procedure moving(p,q: pdata; n: longint); noinline;
var
  i: longint;
begin
  for i:=0 to n do
    begin
      p^.rows[1][i].dx:=i+100;
      if i=3 then
        p:=q;
    end;
end;

{ the index of the row changes in the loop }
procedure rows(var t: tdata; n: longint); noinline;
var
  i,r: longint;
begin
  r:=1;
  for i:=0 to n do
    begin
      t.rows[r][i].dy:=i*r+1000;
      r:=r mod 3+1;
    end;
end;

procedure check(ok: boolean; nr: longint);
begin
  if not ok then
    begin
      writeln('wrong: ',nr);
      halt(nr);
    end;
end;

var
  d: array[0..4] of double;
  k: tkind;
  i,j: longint;
  e: array[-2..12] of double;
begin
  for k:=low(tkind) to high(tkind) do
    begin
      x.g[k].c:=ord(k)*10;
      x.g[k].dx:=-1;
      x.g[k].dy:=ord(k)+1;
    end;
  kinds(x,d,3);
  for i:=0 to 4 do
    check(d[i]=i*10+(i+1)*3,1);
  for j:=1 to 3 do
    for i:=-2 to 12 do
      begin
        x.rows[j][i].c:=j*100+i;
        x.rows[j][i].dx:=j*i;
        x.rows[j][i].dy:=-7;
      end;
  y:=x;
  back(x,10);
  for j:=1 to 3 do
    begin
      for i:=-2 to 12 do
        e[i]:=j*100+i;
      for i:=10 downto 1 do
        if i<>5 then
          e[i]:=e[i-1]+j*(i+1);
      for i:=-2 to 12 do
        check((x.rows[j][i].c=e[i]) and (x.rows[j][i].dx=j*i) and (x.rows[j][i].dy=-7),2);
    end;
  x:=y;
  moving(@x,@y,8);
  for i:=-2 to 12 do
    begin
      check((x.rows[1][i].dx=i+100)=(i in [0..3]),3);
      check((y.rows[1][i].dx=i+100)=(i in [4..8]),4);
    end;
  rows(x,9);
  for j:=1 to 3 do
    for i:=-2 to 12 do
      if (i>=0) and (i<=9) and (i mod 3+1=j) then
        check(x.rows[j][i].dy=i*j+1000,5)
      else
        check(x.rows[j][i].dy=-7,6);
  writeln('ok');
end.

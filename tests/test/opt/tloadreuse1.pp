{ %OPT=-O3 }
{ a value that has been loaded for a condition is used again after it, unless it
  may have been changed }
{$mode objfpc}{$q-}{$r-}{$pointermath on}
type
  plw=^longword;
  pnode=^tnode;
  tnode=record
    next: pnode;
    key,count: longint;
  end;

procedure error(nr: longint);
  begin
    writeln('error ',nr);
    halt(nr);
  end;

procedure insertionsort(a: plw; lo,hi: longint); noinline;
  var
    i,j: longint;
    t: longword;
  begin
    for i:=lo+1 to hi do
      begin
        t:=a[i];
        j:=i-1;
        while (j>=lo) and (a[j]>t) do
          begin
            a[j+1]:=a[j];
            dec(j);
          end;
        a[j+1]:=t;
      end;
  end;

{ q may be the same as p }
function changed(p,q: plw; i: longint): longword; noinline;
  begin
    result:=0;
    if p[i]>5 then
      begin
        q[i]:=3;
        result:=p[i];
      end
    else if p[i]<4 then
      begin
        inc(q[i]);
        result:=p[i]*100;
      end;
  end;

function find(p: pnode; key: longint): longint; noinline;
  begin
    result:=0;
    while assigned(p) and (p^.key<=key) do
      begin
        inc(p^.count);
        result:=result*10+p^.key+p^.count;
        p:=p^.next;
      end;
  end;

{ the index changes after the condition }
function skip(p: plw; i: longint): longword; noinline;
  begin
    if p[i]>10 then
      begin
        inc(i);
        result:=p[i];
      end
    else
      result:=p[i];
  end;

var
  a: array[0..40] of longword;
  n: array[0..3] of tnode;
  i: longint;
  s: longword;
begin
  s:=17;
  for i:=0 to 40 do
    begin
      s:=s*1103515245+12345;
      a[i]:=(s shr 16) and 63;
    end;
  insertionsort(@a,0,40);
  for i:=1 to 40 do
    if a[i-1]>a[i] then
      error(1);
  a[0]:=7;
  if changed(@a,@a,0)<>3 then
    error(2);
  if changed(@a,@a,0)<>400 then
    error(3);
  a[0]:=7;
  if changed(plw(@a[1])-1,@a[10],0)<>7 then
    error(4);
  for i:=0 to 3 do
    begin
      n[i].next:=nil;
      if i<3 then
        n[i].next:=@n[i+1];
      n[i].key:=i+1;
      n[i].count:=0;
    end;
  if find(@n,3)<>234 then
    error(5);
  if find(@n,3)<>345 then
    error(6);
  a[0]:=11;
  a[1]:=55;
  a[2]:=4;
  if (skip(@a,0)<>55) or (skip(@a,2)<>4) then
    error(7);
  writeln('ok');
end.

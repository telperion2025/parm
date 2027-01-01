{ %OPT=-O3 }
{ Loops that search for an item: the next index is calculated in advance }
program tsearchloop1;

{$mode objfpc}
{$pointermath on}

procedure sort(a : plongint;lo,hi : longint);
  var
    i,j,p,t : longint;
  begin
    i:=lo;
    j:=hi;
    p:=a[lo+(hi-lo) div 2];
    while i<=j do
      begin
        while a[i]<p do
          inc(i);
        while a[j]>p do
          dec(j);
        if i<=j then
          begin
            t:=a[i];
            a[i]:=a[j];
            a[j]:=t;
            inc(i);
            dec(j);
          end;
      end;
    if lo<j then
      sort(a,lo,j);
    if i<hi then
      sort(a,i,hi);
  end;

function len(p : pchar) : longint;
  var
    q : pchar;
  begin
    q:=p;
    while q^<>#0 do
      inc(q);
    result:=q-p;
  end;

function find(a : plongint;x : longint) : longint;
  begin
    result:=-2;
    repeat
      inc(result,2);
    until a[result]>=x;
  end;

var
  a : array[0..999] of longint;
  i : longint;
begin
  for i:=0 to high(a) do
    a[i]:=random(500);
  sort(@a[0],0,high(a));
  for i:=1 to high(a) do
    if a[i-1]>a[i] then
      halt(1);
  if (len('')<>0) or (len('a')<>1) or (len('0123456789')<>10) then
    halt(2);
  for i:=0 to high(a) do
    a[i]:=i;
  if (find(@a[0],0)<>0) or (find(@a[0],1)<>2) or (find(@a[0],500)<>500) then
    halt(3);
  writeln('ok');
end.

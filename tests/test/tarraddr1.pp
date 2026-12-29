{ %OPT=-O3 }
{ array and record address calculations that go outside the declared bounds, or
  that don't start from a valid address, but that existing code relies on }
{$mode objfpc}
{$r-,q-}
type
  prec = ^trec;
  trec = record
    a: longint;
    b: array[0..7] of byte;
    c: double;
  end;
  pvararray = ^tvararray;
  tvararray = array[0..0] of longint;
  tlowarray = array[5..9] of trec;
  tbigarray = array[0..99] of longint;
  pbigarray = ^tbigarray;
  tneg = array[-3..3] of longint;

procedure error(l: longint);
begin
  writeln('error ',l);
  halt(1);
end;

function fieldofs(p: prec): ptruint; noinline;
begin
  result:=ptruint(@p^.c);
end;

function elementofs(i: longint): ptruint; noinline;
begin
  result:=ptruint(@prec(nil)^.b[i]);
end;

function arrayofs(i: longint): ptruint; noinline;
begin
  result:=ptruint(@pbigarray(nil)^[i]);
end;

function sumvar(p: pvararray; n: longint): longint; noinline;
var
  i: longint;
begin
  result:=0;
  for i:=0 to n-1 do
    inc(result,p^[i]);
end;

{ 1-based access through a pointer that points before the block }
function sumonebased(p: plongint; n: longint): longint; noinline;
var
  i: longint;
begin
  dec(p);
  result:=0;
  for i:=1 to n do
    inc(result,p[i]);
end;

{ negative index in a loop that counts down }
function sumback(p: plongint; n: longint): longint; noinline;
var
  i: longint;
begin
  result:=0;
  for i:=0 downto -n+1 do
    inc(result,p[i]);
end;

{ a[i].c and a[j].a may only be reordered if they're different }
procedure update(var a: tlowarray; i,j: longint); noinline;
var
  k: longint;
begin
  for k:=1 to 3 do
    begin
      a[i].a:=a[j].a+k;
      a[j].a:=a[i].a*2;
      a[i].c:=a[j].c+a[i].a;
    end;
end;

var
  block: plongint;
  low5: tlowarray;
  neg: tneg;
  dyn: array of longint;
  i,s: longint;
begin
  if fieldofs(nil)<>ptruint(@prec(nil)^.c) then
    error(1);
  if (elementofs(3)<>ptruint(@prec(nil)^.b)+3) or (elementofs(0)<>4) then
    error(2);
  if (arrayofs(0)<>0) or (arrayofs(7)<>28) then
    error(3);
  getmem(block,100*sizeof(longint));
  for i:=0 to 99 do
    block[i]:=i;
  if sumvar(pvararray(block),100)<>4950 then
    error(4);
  if sumonebased(block,100)<>4950 then
    error(5);
  if sumback(block+99,100)<>4950 then
    error(6);
  freemem(block);
  fillchar(low5,sizeof(low5),0);
  update(low5,6,6);
  { ((((0+1)*2+2)*2)+3)*2=22 }
  if (low5[6].a<>22) or (low5[6].c<>2+8+22) then
    error(7);
  fillchar(low5,sizeof(low5),0);
  update(low5,5,9);
  if (low5[5].a<>11) or (low5[9].a<>22) or (low5[5].c<>11) then
    error(8);
  for i:=-3 to 3 do
    neg[i]:=i*i;
  s:=0;
  for i:=low(neg) to high(neg) do
    inc(s,neg[i]);
  if s<>28 then
    error(9);
  setlength(dyn,10);
  if ptruint(@dyn[10])-ptruint(@dyn[0])<>40 then
    error(10);
  writeln('ok');
end.

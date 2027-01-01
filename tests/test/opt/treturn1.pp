{ %OPT=-O3 }
{ Functions that return at several places, also by calling another function }
program treturn1;

{$mode objfpc}
{$q-}{$r-}

type
  pnode = ^tnode;
  tnode = record
    l,r : pnode;
    v : longint;
  end;
  tcolor = (red,green,blue);

var
  calls : longint;

procedure check(ok : boolean;nr : longint);
  begin
    if not ok then
      begin
        writeln('error ',nr);
        halt(1);
      end;
  end;

function other(x : int64) : int64;noinline;
  begin
    inc(calls);
    result:=x*2+1;
  end;

function flag(x : longint) : boolean;noinline;
  begin
    if x=3 then
      exit(true);
    if x>10 then
      exit(other(x)>30);
    if odd(x) then
      exit(x<7);
    result:=false;
  end;

function small(x : longint) : shortint;noinline;
  begin
    if x<0 then
      exit(shortint(x));
    if x>100 then
      exit(shortint(other(x)));
    exit(x);
  end;

function unsignedsmall(x : longint) : word;noinline;
  begin
    case x of
      0: exit(65535);
      1: exit(word(other(-3)));
      2: unsignedsmall:=word(x-5);
      else
        unsignedsmall:=x;
    end;
  end;

function color(x : longint) : tcolor;noinline;
  begin
    while x>0 do
      begin
        if x=5 then
          exit(blue);
        dec(x,3);
      end;
    if x=0 then
      exit(red);
    exit(green);
  end;

{ the result is also used otherwise }
function keep(x : longint) : int64;noinline;
  begin
    result:=5;
    if x=1 then
      exit(other(result));
    if x=2 then
      exit;
    result:=result+x;
  end;

{ something is done after the exit }
function withfinally(x : longint) : int64;noinline;
  begin
    try
      if x=1 then
        exit(other(1));
      exit(7);
    finally
      other(0);
    end;
  end;

function withstring(x : longint) : int64;noinline;
  var
    s : ansistring;
  begin
    str(x,s);
    if x=1 then
      exit(other(length(s)));
    exit(length(s+'ab'));
  end;

function count(n : pnode) : longint;noinline;
  begin
    if n=nil then
      exit(0);
    if n^.v<0 then
      exit(1000);
    if n^.l=nil then
      result:=1+count(n^.r)
    else
      result:=1+count(n^.l)+count(n^.r);
  end;

{ a loop that is left at two places, and a product }
function power(x,n : int64) : int64;noinline;
  begin
    if n=0 then
      exit(1);
    if n=1 then
      exit(x);
    result:=x*power(x,n-1);
  end;

function find(n : pnode;v : longint) : pnode;noinline;
  begin
    if n=nil then
      exit(nil);
    if n^.v=v then
      exit(n);
    if v<n^.v then
      exit(find(n^.l,v));
    exit(find(n^.r,v));
  end;

var
  nodes : array[0..14] of tnode;
  i : longint;

function build(lo,hi : longint) : pnode;
  var
    m : longint;
  begin
    if lo>hi then
      exit(nil);
    m:=(lo+hi) div 2;
    result:=@nodes[m];
    result^.v:=m;
    result^.l:=build(lo,m-1);
    result^.r:=build(m+1,hi);
  end;

var
  root : pnode;
begin
  check(flag(3) and flag(5) and flag(20) and not flag(11) and not flag(7) and not flag(4),1);
  check((small(-5)=-5) and (small(50)=50) and (small(130)=5),2);
  check((unsignedsmall(0)=65535) and (unsignedsmall(1)=65531) and (unsignedsmall(2)=65533) and (unsignedsmall(9)=9),3);
  check((color(5)=blue) and (color(6)=red) and (color(7)=green) and (color(8)=blue),4);
  check((keep(1)=11) and (keep(2)=5) and (keep(3)=8),5);
  calls:=0;
  check((withfinally(1)=3) and (withfinally(2)=7) and (calls=3),6);
  check((withstring(1)=3) and (withstring(12)=4),7);
  root:=build(0,14);
  check(count(root)=15,8);
  check((power(3,0)=1) and (power(3,1)=3) and (power(3,13)=1594323),9);
  for i:=0 to 14 do
    check(find(root,i)=@nodes[i],10);
  check((find(root,-1)=nil) and (find(root,15)=nil),11);
  nodes[13].v:=-1;
  check(count(root)=1000+12,12);
  writeln('ok');
end.

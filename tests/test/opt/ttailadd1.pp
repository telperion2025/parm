{ %OPT=-O3 }
{ functions that add something to (or multiply) the result of the recursive
  call are changed into loops }
{$mode objfpc}{$q-}{$r-}
type
  pnode=^tnode;
  tnode=record
    l,r: pnode;
    v: longint;
  end;

procedure check(got,expected: int64; nr: longint);
  begin
    if got<>expected then
      begin
        writeln('error ',nr,': ',got,' instead of ',expected);
        halt(nr);
      end;
  end;

var
  order: ansistring;
  global: longint;

function mk(d: longint): pnode;
  begin
    new(result);
    result^.v:=d;
    if d>0 then
      begin
        result^.l:=mk(d-1);
        result^.r:=mk(d-1);
      end
    else
      begin
        result^.l:=nil;
        result^.r:=nil;
      end;
  end;

function cnt(t: pnode): longint;
  begin
    if t^.l<>nil then
      result:=1+cnt(t^.l)+cnt(t^.r)
    else
      result:=1;
  end;

function cntexit(t: pnode): longint;
  begin
    if t=nil then
      exit(0);
    if t^.v=2 then
      exit(cntexit(t^.l)+cntexit(t^.r)+1000);
    cntexit:=cntexit(t^.l)+cntexit(t^.r)+t^.v;
  end;

function fact(n: longint): int64;
  begin
    if n<=1 then
      result:=1
    else
      result:=n*fact(n-1);
  end;

{ additions and multiplications can't be mixed }
function mixed(n: longint): int64;
  begin
    if n<=0 then
      result:=1
    else if odd(n) then
      result:=n*mixed(n-1)
    else
      result:=mixed(n-1)+n;
  end;

function mixed2(n: longint): int64;
  begin
    if n<=0 then
      result:=1
    else
      result:=2*mixed2(n-1)+n;
  end;

function subtract(n: longint): longint;
  begin
    if n=0 then
      result:=1000
    else
      result:=subtract(n-1)-n;
  end;

{ the call is subtracted }
function subtract2(n: longint): longint;
  begin
    if n=0 then
      result:=1000
    else
      result:=n-subtract2(n-1);
  end;

{ small results wrap around }
function bytesum(n: longint): byte;
  begin
    if n=0 then
      result:=200
    else
      result:=byte(bytesum(n-1)+n);
  end;

function shortsum(n: longint): shortint;
  begin
    if n=0 then
      result:=100
    else
      result:=shortint(shortsum(n-1)+n);
  end;

{ the result of the call is cut off before the addition }
function cut(n: longint): int64;
  begin
    if n=0 then
      result:=$7fffffff
    else
      result:=int64(longint(cut(n-1)+1))+int64(100000000000);
  end;

{ the call changes the variable that is added }
function sideeffect(n: longint): longint;
  begin
    inc(global);
    if n=0 then
      result:=0
    else
      result:=sideeffect(n-1)+global;
  end;

{ order of the calls }
function visit(t: pnode): longint;
  begin
    order:=order+chr(ord('0')+t^.v);
    if t^.l=nil then
      exit(t^.v);
    result:=visit(t^.l)+t^.v+visit(t^.r);
  end;

{ the address of a variable is used by the call }
function chain(p: plongint; n: longint): longint;
  var
    x: longint;
  begin
    x:=n*3;
    if n=0 then
      result:=p^
    else
      result:=x+chain(@x,n-1);
  end;

{ parameters are exchanged }
function gcdsteps(a,b: longint): longint;
  begin
    if b=0 then
      result:=a*100
    else
      result:=1+gcdsteps(b,a mod b);
  end;

{$push}{$q+}
function checked(n: longint): longint;
  begin
    if n=0 then
      result:=5
    else
      result:=n+checked(n-1);
  end;
{$pop}

{ without the optimization the stack isn't large enough }
function deep(n: longint): int64;
  begin
    if n=0 then
      result:=0
    else
      result:=deep(n-1)+n;
  end;

var
  t: pnode;
  a,b: int64;
  i: longint;
begin
  t:=mk(4);
  check(cnt(t),31,1);
  a:=0;
  for i:=0 to 4 do
    if i=2 then
      inc(a,1000 shl (4-i))
    else
      inc(a,int64(i) shl (4-i));
  check(cntexit(t),a,2);
  check(fact(15),1307674368000,3);
  a:=1;
  b:=1;
  for i:=1 to 9 do
    begin
      if odd(i) then
        a:=a*i
      else
        a:=a+i;
      b:=2*b+i;
    end;
  check(mixed(9),a,4);
  check(mixed2(9),b,5);
  check(subtract(10),1000-55,6);
  check(subtract2(4),4-(3-(2-(1-1000))),7);
  check(bytesum(20),(200+210) and 255,8);
  check(shortsum(20),shortint(100+210),9);
  check(cut(1),-int64($80000000)+100000000000,10);
  a:=100000000000-int64($80000000);
  a:=int64(longint(a+1))+100000000000;
  check(cut(2),a,11);
  a:=sideeffect(3);
  { the variable may be read before or after the call }
  if (a<>12) and (a<>9) and (a<>6) then
    check(a,12,12);
  check(global,4,13);
  t:=mk(2);
  check(visit(t),2+1+1,14);
  if order<>'2100100' then
    check(0,1,15);
  check(chain(nil,3),9+6+3+3,16);
  check(gcdsteps(1071,462),2103,17);
  check(checked(10),60,18);
  writeln('ok');
end.

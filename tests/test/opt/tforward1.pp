{ %OPT=-O3 }
{ values that are kept in registers instead of reading them again }
{$mode objfpc}
{$inline on}
{$pointermath on}

type
  pitem = ^titem;
  titem = record
    x,y: longint;
    dx: single;
    b: byte;
    next: pitem;
    a: array[0..3] of longint;
    case boolean of
      false: (s: single);
      true: (l: longword);
  end;

var
  errors: longint;

procedure check(ok: boolean; nr: longint);
  begin
    if not ok then
      begin
        writeln('Error ',nr);
        inc(errors);
      end;
  end;

procedure bounce(var place,speed: longint);inline;
  begin
    place:=place+speed;
    if place>30 then
      begin
        place:=30;
        speed:=-speed;
      end
    else if place<-30 then
      begin
        place:=-30;
        speed:=-speed;
      end;
  end;

procedure move(p: pitem; n: longint);noinline;
  var
    i: longint;
  begin
    for i:=1 to n do
      begin
        bounce(p^.x,p^.y);
        bounce(p^.a[0],p^.a[1]);
        p^.a[2]:=p^.x+p^.a[0];
        inc(p);
      end;
  end;

{ p and q might be the same }
function alias(p,q: pitem): longint;noinline;
  begin
    p^.x:=1;
    q^.x:=2;
    result:=p^.x*10;
    p^.y:=result;
    q^.a[1]:=7;
    result:=result+p^.y;
  end;

{ the same bytes as another type }
function bytes(p: pitem): longword;noinline;
  begin
    p^.l:=$3f800000;
    p^.s:=p^.s+1;
    result:=p^.l;
    p^.b:=200;
    p^.b:=p^.b+100;
    result:=result+p^.b;
  end;

{ the pointer changes }
function list(p: pitem): longint;noinline;
  begin
    result:=0;
    while assigned(p) do
      begin
        result:=result*3+p^.x;
        if p^.x>2 then
          p:=p^.next;
        if assigned(p) then
          begin
            result:=result+p^.x;
            p:=p^.next;
          end;
      end;
  end;

{ the index changes }
function index(p: pitem; i: longint): longint;noinline;
  begin
    p^.a[i]:=5;
    i:=i xor 1;
    result:=p^.a[i];
    p^.a[2]:=9;
    result:=result*10+p^.a[i];
    p^.a[i]:=result;
    result:=result+p^.a[i]+p^.a[3];
  end;

procedure change(p: pitem);noinline;
  begin
    inc(p^.x);
  end;

function calls(p: pitem): longint;noinline;
  begin
    p^.x:=3;
    change(p);
    result:=p^.x;
    inc(p^.x,2);
    result:=result*10+p^.x;
  end;

{ only one way to get here sets the value }
function branches(p: pitem; k: longint): longint;noinline;
  begin
    result:=p^.y;
    if k>1 then
      begin
        p^.x:=k;
        if k=3 then
          exit(p^.x+p^.y);
      end
    else if k=1 then
      change(p)
    else
      p^.y:=8;
    result:=result*100+p^.x*10+p^.y;
  end;

{ must not be read before the test }
function safe(p: pitem): longint;noinline;
  begin
    result:=-1;
    if assigned(p) and (p^.x=4) then
      result:=p^.x+p^.y*p^.y;
  end;

{ constants in a loop with calls, and zeros }
function constants(p: pitem; n: longint): single;noinline;
  var
    i: longint;
  begin
    result:=0;
    for i:=n-1 downto 0 do
      begin
        p[i].dx:=0;
        p[i].s:=p[i].x*single(0.1)+single(0.7);
        if odd(i) then
          change(@p[i]);
        result:=result*single(0.3)+p[i].s*single(0.1)+p[i].dx;
      end;
  end;

var
  v: array[0..3] of titem;
  i: longint;
begin
  fillchar(v,sizeof(v),0);
  for i:=0 to 3 do
    begin
      v[i].x:=i*20-28;
      v[i].y:=i*5-7;
      v[i].a[0]:=29-i;
      v[i].a[1]:=i;
    end;
  move(@v,4);
  check((v[0].x=-30) and (v[0].y=7) and (v[0].a[2]=-1),1);
  check((v[1].x=-10) and (v[1].y=-2) and (v[1].a[2]=19),2);
  check((v[2].x=15) and (v[2].y=3) and (v[2].a[2]=44),3);
  check((v[3].x=30) and (v[3].y=-8) and (v[3].a[2]=59) and (v[3].a[1]=3),4);

  check(alias(@v[0],@v[0])=40,5);
  check(alias(@v[0],@v[1])=20,6);
  check(bytes(@v[0])=$40000000+44,7);

  for i:=0 to 3 do
    begin
      v[i].x:=i+1;
      v[i].next:=nil;
      if i<3 then
        v[i].next:=@v[i+1];
    end;
  check(list(@v[0])=((1+1)*3+2+2)*3+3+4,8);

  v[0].a[0]:=1;
  v[0].a[1]:=2;
  v[0].a[3]:=4;
  check(index(@v[0],0)=48,9);
  check(calls(@v[0])=46,10);

  v[0].x:=5;
  v[0].y:=6;
  check(branches(@v[0],0)=658,11);
  check(branches(@v[0],1)=868,12);
  check(branches(@v[0],2)=828,13);
  check(branches(@v[0],3)=11,14);
  check(safe(nil)=-1,15);
  v[0].x:=4;
  check(safe(@v[0])=68,16);

  for i:=0 to 3 do
    v[i].x:=i;
  check(abs(constants(@v,4)-0.1048)<1e-5,17);
  check((v[1].x=2) and (v[2].x=2) and (v[3].x=4) and (v[3].dx=0),18);
  if errors<>0 then
    halt(1);
  writeln('ok');
end.

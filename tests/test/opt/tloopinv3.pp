{ %OPT=-O3 }
{ elements of arrays around the loop variable are accessed by a pointer, and the
  addresses of arrays are loaded before a loop }
program tloopinv3;

{$mode objfpc}
{$q-}{$r-}
{$inline on}

const
  k: array[0..15] of longword = ($428a2f98,$71374491,$b5c0fbcf,$e9b5dba5,
    $3956c25b,$59f111f1,$923f82a4,$ab1c5ed5,$d807aa98,$12835b01,$243185be,
    $550c7dc3,$72be5d74,$80deb1fe,$9bdc06a7,$c19bf174);

var
  errors: longint;
  ga: array[-5..300] of longint;
  gm: array[0..4,1..40] of int64;

procedure check(a,b: int64; nr: longint);
  begin
    if a<>b then
      begin
        writeln('error ',nr,': ',a,' instead of ',b);
        inc(errors);
      end;
  end;

procedure init;
  var
    i,j: longint;
  begin
    for i:=low(ga) to high(ga) do
      ga[i]:=i*i-7*i;
    for i:=0 to 4 do
      for j:=1 to 40 do
        gm[i,j]:=i*1000+j*j;
  end;

function value(i: longint): longint; noinline;
  begin
    result:=i*i-7*i;
  end;

{ message schedule of SHA-256 }
function rr(x: longword; n: longint): longword; inline;
  begin
    result:=(x shr n) or (x shl (32-n));
  end;

function schedule(seed: longword): longword; noinline;
  var
    w: array[0..63] of longword;
    i: longint;
    s0,s1: longword;
  begin
    for i:=0 to 15 do
      w[i]:=seed*16+longword(i);
    for i:=16 to 63 do
      begin
        s0:=rr(w[i-15],7) xor rr(w[i-15],18) xor (w[i-15] shr 3);
        s1:=rr(w[i-2],17) xor rr(w[i-2],19) xor (w[i-2] shr 10);
        w[i]:=w[i-16]+s0+w[i-7]+s1;
      end;
    result:=0;
    for i:=0 to 63 do
      result:=rr(result,5)+w[i];
    for i:=0 to 15 do
      result:=result xor (k[i]+w[i+3]);
  end;

function schedule2(seed: longword): longword; noinline;
  var
    w: array[0..63] of longword;
    i: longint;
    a,b,s0,s1: longword;
    r: longword;

  function rotate(x: longword; n: longint): longword;
    begin
      while n>0 do
        begin
          x:=(x shr 1) or ((x and 1) shl 31);
          dec(n);
        end;
      result:=x;
    end;

  begin
    i:=0;
    while i<16 do
      begin
        w[i]:=seed*16+longword(i);
        inc(i);
      end;
    while i<64 do
      begin
        a:=w[i-15];
        b:=w[i-2];
        s0:=rotate(a,7) xor rotate(a,18) xor (a shr 3);
        s1:=rotate(b,17) xor rotate(b,19) xor (b shr 10);
        w[i]:=w[i-16]+s0+w[i-7]+s1;
        inc(i);
      end;
    r:=0;
    i:=0;
    while i<64 do
      begin
        r:=rotate(r,5)+w[i];
        inc(i);
      end;
    i:=0;
    while i<16 do
      begin
        r:=r xor (k[i]+w[i+3]);
        inc(i);
      end;
    result:=r;
  end;

{ the loop doesn't start or end at the bounds of the array }
procedure upwards(from,upto: longint); noinline;
  var
    i: longint;
    s,t: int64;
  begin
    s:=0;
    for i:=from to upto do
      s:=s+ga[i-2]*3+ga[i-1]*2-ga[i]+ga[i+3]*5;
    t:=0;
    i:=from;
    while i<=upto do
      begin
        t:=t+value(i-2)*3+value(i-1)*2-value(i)+value(i+3)*5;
        inc(i);
      end;
    check(s,t,1);
  end;

procedure downwards(from,upto: longint); noinline;
  var
    i: longint;
    s,t: int64;
  begin
    s:=0;
    for i:=from downto upto do
      begin
        if ga[i-1] and 3=2 then
          continue;
        s:=s*3+ga[i-1]*2-ga[i+1];
      end;
    t:=0;
    i:=from;
    while i>=upto do
      begin
        if value(i-1) and 3<>2 then
          t:=t*3+value(i-1)*2-value(i+1);
        dec(i);
      end;
    check(s,t,2);
  end;

{ far away }
procedure faraway; noinline;
  var
    i: longint;
    s,t: int64;
  begin
    s:=0;
    for i:=100 to 280 do
      s:=s+ga[i-100]*3+ga[i-90]*2-ga[i]+ga[i+20]*5;
    t:=0;
    for i:=100 to 280 do
      t:=t+value(i-100)*3+value(i-90)*2-value(i)+value(i+20)*5;
    check(s,t,3);
  end;

{ elements that are changed are read in the next iterations }
procedure changed; noinline;
  var
    a: array[3..50] of int64;
    b: array[0..60] of int64;
    i: longint;
    j: longword;
  begin
    for i:=3 to 50 do
      begin
        a[i]:=i;
        b[i]:=i;
      end;
    for j:=5 to 49 do
      begin
        a[j]:=a[j-1]*3-a[j-2]+a[j+1];
        inc(a[j+1],2);
      end;
    i:=5;
    while i<50 do
      begin
        b[i]:=b[i-1]*3-b[i-2]+b[i+1];
        b[i+1]:=b[i+1]+2;
        inc(i);
      end;
    for i:=3 to 50 do
      check(a[i],b[i],4);
  end;

{ a line of a matrix, the line is not changed in the loop }
procedure matrix(line: longint); noinline;
  var
    i: longint;
    s: int64;
  begin
    for i:=2 to 39 do
      gm[line,i]:=gm[line,i-1]+gm[line+1,i+1]-gm[line+1,i-1];
    s:=line*1000+1;
    for i:=2 to 39 do
      begin
        s:=s+(i+1)*(i+1)-(i-1)*(i-1);
        check(gm[line,i],s,5);
      end;
  end;

{ functions with calculations, the parameters are evaluated once }
var
  calls: longint;

function next: longint; noinline;
  begin
    inc(calls);
    result:=calls;
  end;

function narrow(x: byte): longint; inline;
  begin
    result:=x*300;
  end;

function square(x: longint): longint; inline;
  begin
    result:=x*x;
  end;

function common(a,b,c: longword): longword; inline;
  begin
    result:=(a and b) xor (a and c) xor (b and c);
  end;

function common2(a,b,c: longword): longword; inline;
  begin
    result:=(b and a) or (c and b) or (a and c);
  end;

procedure functions; noinline;
  var
    i: longint;
    a,b,c: longword;
  begin
    calls:=0;
    check(square(next),1,6);
    check(calls,1,7);
    check(narrow(next+510),0,8);
    check(calls,2,9);
    for i:=250 to 260 do
      check(narrow(byte(i+1)),((i+1) mod 256)*300,10);
    a:=$12345678;
    b:=$ff00ff0f;
    c:=$0ff0f0f0;
    check(common(a,b,c),$1f30f678,11);
    check(common2(a,b,c),$1f30f678,12);
    check(square(ga[7]+3),9,13);
  end;

var
  i: longint;
begin
  init;
  for i:=0 to 5 do
    check(schedule(i*77777),schedule2(i*77777),14);
  upwards(-3,297);
  upwards(4,4);
  upwards(4,3);
  downwards(299,-4);
  downwards(5,5);
  downwards(4,5);
  faraway;
  changed;
  matrix(0);
  matrix(3);
  functions;
  if errors<>0 then
    halt(1);
  writeln('ok');
end.

{ %OPT=-O3 }
{ addresses of arrays and strings and large constants are loaded before a loop,
  but only if the variable isn't changed in it }
program tloopinv2;

{$mode objfpc}{$h+}
{$q-}{$r-}
{$inline on}

type
  tlongarray = array of longint;
  tqwordarray = array of qword;

var
  errors: longint;

procedure check(a,b: qword; nr: longint);
  begin
    if a<>b then
      begin
        writeln('error ',nr,': ',a,' instead of ',b);
        inc(errors);
      end;
  end;

function rnd(var x: longword): longword; inline;
  begin
    x:=x*1664525+1013904223;
    result:=x shr 8;
  end;

function mix(k: qword): qword; inline;
  begin
    k:=k xor (k shr 32);
    k:=k*qword($9E3779B97F4A7C15);
    result:=k xor (k shr 29);
  end;

{ nothing is changed }
function lookup(n: longint): qword; noinline;
  var
    keys, values: tqwordarray;
    x: longword;
    k, h: qword;
    i: longint;
  begin
    setlength(keys,64);
    setlength(values,64);
    x:=7;
    for i:=0 to n-1 do
      begin
        k:=qword(rnd(x))+1;
        h:=mix(k) and 63;
        while (keys[h]<>0) and (keys[h]<>k) do
          h:=(h+1) and 63;
        keys[h]:=k;
        values[h]:=values[h]+qword(i);
      end;
    result:=0;
    x:=7;
    for i:=0 to n-1 do
      begin
        k:=qword(rnd(x))+1;
        h:=0;
        while (h<64) and (keys[h]<>k) do
          inc(h);
        if keys[h]=k then
          result:=result+values[h]*(k xor $12345678);
      end;
    for i:=0 to n-1 do
      begin
        k:=qword(rnd(x));
        result:=result xor k;
      end;
  end;

{ the array is another one in each iteration }
function swapped(n: longint): longint; noinline;
  var
    a, b, c: tlongarray;
    i, j: longint;
  begin
    setlength(a,4);
    setlength(b,4);
    for i:=0 to 3 do
      begin
        a[i]:=i;
        b[i]:=10*i;
      end;
    result:=0;
    for i:=1 to n do
      begin
        c:=a;
        a:=b;
        b:=c;
        for j:=0 to 3 do
          result:=result*3+a[j];
        a[i and 3]:=i;
      end;
  end;

{ the array moves in memory while it grows }
function growing(n: longint): longint; noinline;
  var
    a: tlongarray;
    i, j: longint;
  begin
    a:=nil;
    result:=0;
    i:=0;
    while i<n do
      begin
        setlength(a,length(a)+100);
        for j:=i to high(a) do
          a[j]:=j;
        for j:=0 to high(a) do
          inc(result,a[j]);
        inc(i,100);
      end;
  end;

{ changed by a nested routine }
function nested(n: longint): longint; noinline;
  var
    a: tlongarray;
    i: longint;

  procedure change;
    begin
      a:=copy(a);
      a[1]:=a[1]+5;
    end;

  begin
    setlength(a,2);
    result:=0;
    for i:=1 to n do
      begin
        if odd(i) then
          change;
        result:=result+a[1];
      end;
  end;

{ strings are changed after they have been made unique }
function strings(const s: ansistring; n: longint): longint; noinline;
  var
    t: ansistring;
    i, j: longint;
  begin
    t:=s;
    result:=0;
    for i:=1 to n do
      begin
        for j:=1 to length(s) do
          if s[j]<>t[j] then
            inc(result,j);
        t[i]:='x';
      end;
    for j:=1 to length(t) do
      result:=result*3+ord(t[j])-ord(s[j]);
  end;

{ parameters, and a loop that isn't executed }
function sum(a: tlongarray; const b: tlongarray; n: longint): longint; noinline;
  var
    i: longint;
  begin
    result:=0;
    i:=0;
    while i<n do
      begin
        a[i]:=(a[i] xor $1234567)+b[i]*$1010203;
        result:=(result and $7f00ff13)+a[i];
        inc(i);
      end;
  end;

var
  a: tlongarray;
begin
  check(lookup(30),qword(135045952468),1);
  check(swapped(7),397967629,2);
  check(growing(300),69700,3);
  check(nested(5),45,4);
  check(strings('abcdef',3),10854,5);
  check(sum(nil,nil,0),0,6);
  setlength(a,3);
  a[1]:=5;
  a[2]:=-7;
  check(longword(sum(a,a,3)),4275454105,7);
  if errors<>0 then
    halt(1);
  writeln('ok');
end.

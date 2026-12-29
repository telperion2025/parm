{ %OPT=-O3 }
{ floating point constants are loaded before a loop }
{$mode objfpc}
const
  nzero: double = -0.0;

procedure error(nr: longint);
  begin
    writeln('error ',nr);
    halt(nr);
  end;

function harmonic(n: longint): double; noinline;
  var
    i,j: longint;
  begin
    result:=0;
    for j:=1 to 2 do
      for i:=1 to n do
        result:=result+1.0/i+0.375*2.7;
  end;

{ single and double constants with the same value }
function mixed(n: longint; s: single; d: double): double; noinline;
  var
    i: longint;
  begin
    for i:=1 to n do
      begin
        s:=s*1.5+0.25;
        d:=d*1.5+0.25;
        if s>100.0 then
          s:=s-100.0;
        if d>=100.0 then
          d:=d-100.0;
      end;
    result:=s*1000+d;
  end;

{ more constants than registers that are used for them }
function many(n: longint): double; noinline;
  var
    i: longint;
  begin
    result:=0;
    for i:=1 to n do
      result:=((((((((((result*0.5+1.1)*0.51+1.2)*0.52+1.3)*0.53+1.4)*0.54+1.5)*0.55+1.6)
        *0.56+1.7)*0.57+1.8)*0.58+1.9)*0.59+2.1)*0.6+2.2;
  end;

{ the sign of 0 }
function zero(n: longint; d: double): double; noinline;
  var
    i: longint;
  begin
    result:=0;
    for i:=1 to n do
      begin
        if d=0.0 then
          result:=result+1.0/(d+nzero);
        d:=d*-1.0;
      end;
  end;

{ the body is never executed }
function never(n: longint; d: double): double; noinline;
  begin
    while n>0 do
      begin
        d:=d/3.7;
        dec(n);
      end;
    result:=d;
  end;

var
  r,x: double;
  i: longint;
begin
  x:=0;
  for i:=1 to 4 do
    x:=x+1/i;
  if abs(harmonic(4)-(2*x+8*0.375*2.7))>1e-6 then
    error(1);
  if mixed(3,4,8)<>(((4*1.5+0.25)*1.5+0.25)*1.5+0.25)*1000+((8*1.5+0.25)*1.5+0.25)*1.5+0.25 then
    error(2);
  r:=many(1);
  if abs(r-((((((((((1.1)*0.51+1.2)*0.52+1.3)*0.53+1.4)*0.54+1.5)*0.55+1.6)
        *0.56+1.7)*0.57+1.8)*0.58+1.9)*0.59+2.1)*0.6-2.2)>1e-6 then
    error(3);
  if never(0,5)<>5 then
    error(4);
  if zero(0,1)<>0 then
    error(5);
  if zero(3,1)<>0 then
    error(6);
  writeln('ok');
end.

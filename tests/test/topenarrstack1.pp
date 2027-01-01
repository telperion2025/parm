{ Open arrays that are passed by value, more often than they would fit on the stack or heap }
program topenarrstack1;
{$mode objfpc}
type t3=record a,b,c:byte end;
function sum(a:array of longint;n:longint):longint;
var i:longint;
begin result:=0; for i:=0 to high(a) do begin inc(result,a[i]); a[i]:=0; end; if n>0 then result:=result+sum(a,n-1)+sum([n],0); end;
function s3(a:array of t3;b:array of ansistring;const c:array of double):longint;
var i:longint; l:array[0..5] of longint;
begin for i:=0 to 5 do l[i]:=i; result:=0; for i:=0 to high(a) do begin inc(result,a[i].c); a[i].c:=99 end; b[0]:=b[0]+'x'; inc(result,length(b[0])+round(c[1])); for i:=0 to 5 do if l[i]<>i then halt(9); end;
var x:array[0..9] of longint; y:array[0..2] of t3; z:array[0..1] of ansistring; d:array[0..1] of double=(1,2); i:longint; h:ptruint; e:array of longint;
begin
  for i:=0 to 9 do x[i]:=i+1; for i:=0 to 2 do y[i].c:=i+1; z[0]:='ab'; z[1]:='c';
  h:=getfpcheapstatus.currheapused;
  for i:=1 to 200000 do begin if sum(x,2)<>55+2+1 then halt(1); if s3(y,z,d)<>6+3+2 then halt(2); if sum(e,0)<>0 then halt(3); end;
  if getfpcheapstatus.currheapused<>h then halt(4);
  for i:=0 to 9 do if x[i]<>i+1 then halt(5);
end.

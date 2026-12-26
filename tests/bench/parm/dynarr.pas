{$mode objfpc}{$MINFPCONSTPREC 64}{$EXCESSPRECISION OFF}
{ usage: dynarr. Times loops over dynamic arrays; compile with -Cr for range checks }
uses unixtype{$ifdef linux},linux{$endif};
{$ifdef darwin}
const CLOCK_MONOTONIC=6;
function clock_gettime(id:longint; t:ptimespec):longint; cdecl; external 'c' name 'clock_gettime';
{$endif}
type TA=array of double; TI=array of longint;
function now_:double; var ts:timespec; begin clock_gettime(CLOCK_MONOTONIC,@ts);Result:=int64(ts.tv_sec)*1000000000+ts.tv_nsec;Result:=Result/1e6; end;
function sum(const a:TA):double; noinline; var i:longint; begin result:=0; for i:=0 to high(a) do result:=result+a[i]; end;
procedure add1(const a:TA; x:TA; n:longint); noinline; var i:longint; begin for i:=0 to n-1 do x[i]:=a[i]+1.0; end;
function gather(const a:TA; const ix:TI):double; noinline; var i:longint; begin result:=0; for i:=0 to high(ix) do result:=result+a[ix[i]]; end;
var a,x:TA; ix:TI; i:longint; t,s:double;
begin
 setlength(a,1000);setlength(x,1000);setlength(ix,1000); for i:=0 to 999 do begin a[i]:=i and 7; ix[i]:=(i*37) mod 1000 end; s:=0;
 t:=now_; for i:=1 to 300000 do s:=s+sum(a); writeln('sum    ',now_-t:0:0);
 t:=now_; for i:=1 to 300000 do add1(a,x,1000); writeln('add1   ',now_-t:0:0);
 t:=now_; for i:=1 to 300000 do s:=s+gather(a,ix); writeln('gather ',now_-t:0:0);
 writeln(s+x[999]:0:1);
end.

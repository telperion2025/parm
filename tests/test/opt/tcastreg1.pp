{ %OPT=-O2 }
{ Assignments to typecasts of variables that are kept in registers }
program tcastreg1;

{$mode objfpc}{$packenum 1}
type e=(a,b,c,d); r2=packed record x,y:smallint end; r4=packed record lo,hi:longint end;
  tp=^longint; ar=array[0..3] of byte;
var res:int64;
procedure chk(v,w:int64;n:longint); begin if v<>w then begin writeln('Error ',n,': ',v,' instead of ',w); halt(1); end; inc(res); end;
procedure p(k:longint);
var m:e; s1:shortint; u1:byte; s2:smallint; u2:word; s4:longint; u4:dword; s8:int64; u8:qword; ch:char; bo:boolean; pp:tp; ci:currency; co:comp; si:single; do_:double; wb:wordbool;lb:longbool;o:tobject; wc:widechar; pu:ptruint;
begin
  m:=a; byte(m):=2+k; chk(ord(m),2+k,1); inc(byte(m)); chk(ord(m),3+k,2);
  s1:=0; byte(s1):=200+k; chk(s1,-56+k,3); inc(byte(s1),k+1); chk(s1,-55+2*k,4);
  u1:=0; shortint(u1):=-1-k; chk(u1,255-k,5);
  s2:=1; word(s2):=65535-k; chk(s2,-1-k,6); u2:=1; smallint(u2):=-2-k; chk(u2,65534-k,7);
  s4:=1; dword(s4):=$fffffff0+k; chk(s4,-16+k,8); u4:=1; longint(u4):=-16+k; chk(u4,$fffffff0+k,9);
  s8:=1; qword(s8):=5+k; chk(s8,5+k,10); u8:=1; int64(u8):=7+k; chk(u8,7+k,11);
  ch:=#0; byte(ch):=65+k; chk(ord(ch),65+k,12); bo:=false; byte(bo):=1; chk(ord(bo),1,13);
  pp:=nil; ptruint(pp):=1000+k; chk(ptruint(pp),1000+k,14); pointer(pp):=pointer(ptruint(2000+k)); chk(ptruint(pp),2000+k,15);
  ci:=1; int64(ci):=10000*(3+k); chk(trunc(ci),3+k,16);
  si:=1; longint(si):=$40000000; chk(trunc(si),2,17); do_:=1; int64(do_):=$4008000000000000; chk(trunc(do_),3,18);
  wb:=false; word(wb):=1; chk(ord(wb)and 1,1,19); lb:=false; longint(lb):=2+k; chk(longint(lb),2+k,20);
  o:=nil; pointer(o):=pointer(ptruint(64+k)); chk(ptruint(pointer(o)),64+k,21); ptruint(o):=5+k; chk(ptruint(o),5+k,22);
  wc:=#0; word(wc):=300+k; chk(ord(wc),300+k,23); wc:=#0; smallint(wc):=300+k; chk(ord(wc),300+k,24);
  s4:=0; r2(s4).x:=3+k; r2(s4).y:=-4-k; chk(r2(s4).x,3+k,25); chk(r2(s4).y,-4-k,26); inc(r2(s4).y); chk(r2(s4).y,-3-k,27);
  s8:=0; r4(s8).lo:=3+k; r4(s8).hi:=-4-k; chk(r4(s8).lo,3+k,28); chk(r4(s8).hi,-4-k,29);
  ar(s4)[1]:=77+k; chk(ar(s4)[1],77+k,30); u4:=$12345678; chk(lo(u4),$5678,31);
  pu:=0; pointer(pu):=pointer(ptruint(9+k)); chk(pu,9+k,32); tp(pu):=tp(ptruint(19+k)); chk(pu,19+k,33);
end;
begin p(0); p(1); if res<>66 then halt(2); end.

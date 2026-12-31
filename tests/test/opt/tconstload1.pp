{ %OPT=-O3 }
{ constants of which only the upper half is different from 0, stored in smaller
  variables }
program tconstload1;

{$mode objfpc}{$q-}{$r-}

var
  s : array[0..9] of shortint;
  w : array[0..9] of word;
  l : array[0..9] of longint;

function rotate(x : qword;n : longint) : qword;inline;
  begin
    result:=(x shl n) or (x shr (64-n));
  end;


function add200(a : smallint) : byte;inline;
  begin
    result:=a+200;
  end;


procedure p(i : longint);
  begin
    s[i]:=1;
    w[i]:=1;
    l[i]:=1;
    s[i]:=shortint(int64(rotate(qword(add200(0)),53)));
    w[i]:=word(int64(rotate(qword(add200(0)),53)));
    l[i]:=longint(int64(rotate(qword(add200(0)),53)));
    s[i+1]:=shortint(int64(rotate(qword(add200(0)),53)) or 5);
    w[i+1]:=word(int64(rotate(qword(add200(0)),53)) or $1234);
    l[i+1]:=longint(int64(rotate(qword(add200(0)),53)) or $12345678);
  end;


begin
  p(4);
  if (s[4]<>0) or (w[4]<>0) or (l[4]<>0) then
    halt(1);
  if (s[5]<>5) or (w[5]<>$1234) or (l[5]<>$12345678) then
    halt(2);
  writeln('ok');
end.

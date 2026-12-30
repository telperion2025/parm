{ (x and constant) compared with 0, if the result can be negative }
{$mode objfpc}

function gt(x: int64): boolean; noinline;
begin
  gt:=(x and (-5))>0;
end;

function le(x: int64): boolean; noinline;
begin
  le:=(x and (-5))<=0;
end;

function constleft(x: int64): boolean; noinline;
begin
  constleft:=0>(x and 5);
end;

function constleft2(x: int64): boolean; noinline;
begin
  constleft2:=0>=(x and 5);
end;

function gt32(x: longint): boolean; noinline;
begin
  gt32:=(x and longint($80000001))>0;
end;

function le32(x: longint): boolean; noinline;
begin
  le32:=(x and longint($80000001))<=0;
end;

function gt16(x: smallint): boolean; noinline;
begin
  gt16:=smallint(x and smallint($8001))>0;
end;

function gtu(x: longword): boolean; noinline;
begin
  gtu:=(x and $80000001)>0;
end;

function gtu64(x: qword): boolean; noinline;
begin
  gtu64:=(x and qword($8000000000000001))>0;
end;

function gtpos(x: int64): boolean; noinline;
begin
  gtpos:=(x and 6)>0;
end;

function lepos(x: longint): boolean; noinline;
begin
  lepos:=(x and 6)<=0;
end;

procedure check(cond: boolean; nr: longint);
begin
  if not cond then
    begin
      writeln('error ',nr);
      halt(nr);
    end;
end;

begin
  check(not gt(-6) and gt(6) and not gt(0) and not gt(4),1);
  check(le(-6) and not le(6) and le(0) and le(4),2);
  check(not constleft(5) and not constleft(-1) and not constleft(2),3);
  check(not constleft2(5) and not constleft2(-1) and constleft2(2),4);
  check(not gt32(-1) and not gt32(low(longint)) and gt32(3) and not gt32(2),5);
  check(le32(-1) and le32(low(longint)) and not le32(3) and le32(2),6);
  check(not gt16(-1) and not gt16(low(smallint)) and gt16(3) and not gt16(2),7);
  check(gtu($80000000) and gtu(1) and not gtu(2),8);
  check(gtu64(qword($8000000000000000)) and gtu64(1) and not gtu64(2),9);
  check(gtpos(-1) and gtpos(2) and not gtpos(-8),10);
  check(not lepos(-1) and not lepos(2) and lepos(-8),11);
  writeln('ok');
end.

{ str() to an ansistring writes the digits directly into the new string; check
  that against the shortstring version, and check short appends }
{$mode objfpc}{$H+}
{$q-,r-}

procedure error(l: longint);
begin
  writeln('error ',l);
  halt(1);
end;

procedure checksigned(v: int64);
var
  ss: shortstring;
  a,b: ansistring;
  len: longint;
begin
  str(v,ss);
  str(v,a);
  b:=ss;
  if (a<>ss) or (length(a)<>length(ss)) or
     (pansichar(a)[length(a)]<>#0) or
     (stringcodepage(a)<>stringcodepage(b)) then
    error(1);
  for len:=-1 to 24 do
    begin
      str(v:len,ss);
      str(v:len,a);
      if a<>ss then
        error(2);
    end;
end;

procedure checkunsigned(v: qword);
var
  ss: shortstring;
  a: ansistring;
  len: longint;
begin
  str(v,ss);
  str(v,a);
  if (a<>ss) or (pansichar(a)[length(a)]<>#0) then
    error(3);
  for len:=-1 to 24 do
    begin
      str(v:len,ss);
      str(v:len,a);
      if a<>ss then
        error(4);
    end;
end;

procedure checknumbers;
var
  p: qword;
  i,j: longint;
  a: ansistring;
begin
  p:=1;
  for i:=0 to 19 do
    begin
      for j:=-2 to 2 do
        begin
          checksigned(int64(p)+j);
          checksigned(-int64(p)+j);
          checkunsigned(p+qword(j));
          checkunsigned(p*7+qword(j));
        end;
      p:=p*10;
    end;
  for i:=0 to 63 do
    begin
      checksigned(int64(1) shl i);
      checkunsigned(qword(1) shl i-1);
    end;
  for i:=-1100 to 1100 do
    checksigned(i);
  checksigned(low(int64));
  checksigned(high(int64));
  checkunsigned(high(qword));
  str(low(int64),a);
  if a<>'-9223372036854775808' then
    error(5);
  str(high(qword),a);
  if a<>'18446744073709551615' then
    error(6);
  str(low(longint),a);
  if a<>'-2147483648' then
    error(7);
end;

procedure checkappend;
var
  s,t,old: ansistring;
  expected: array[0..9999] of ansichar;
  i,len,total: longint;
begin
  { appended pieces of 1 to 40 characters }
  s:='';
  total:=0;
  for len:=1 to 40 do
    begin
      setlength(t,len);
      for i:=1 to len do
        begin
          t[i]:=ansichar(33+(i*7+len) mod 90);
          expected[total]:=t[i];
          inc(total);
        end;
      s:=s+t;
      if (length(s)<>total) or (pansichar(s)[total]<>#0) then
        error(10);
      for i:=1 to total do
        if s[i]<>expected[i-1] then
          error(11);
    end;
  { a second reference must not change }
  old:=s;
  s:=s+'x';
  if (length(old)<>total) or (length(s)<>total+1) or (pansichar(old)[total]<>#0) then
    error(12);
  { append a string to itself }
  s:='ab';
  for i:=1 to 10 do
    s:=s+s;
  if length(s)<>2048 then
    error(13);
  for i:=1 to 1024 do
    if (s[i*2-1]<>'a') or (s[i*2]<>'b') then
      error(14);
  { append to an empty string, and an empty string }
  s:='';
  t:='';
  s:=s+t;
  if s<>'' then
    error(15);
  s:=s+'q';
  s:=s+t;
  if s<>'q' then
    error(16);
end;

begin
  checknumbers;
  checkappend;
  writeln('ok');
end.

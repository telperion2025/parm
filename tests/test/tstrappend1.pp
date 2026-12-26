{ appending short strings in place }
program tstrappend1;
{$mode objfpc}{$H+}

type
  TCP1252 = type AnsiString(1252);

procedure check(ok: boolean; nr: longint);
begin
  if not ok then
    begin
      writeln('failed: ', nr);
      halt(1);
    end;
end;

var
  s, t, keep, piece: string;
  c, d: TCP1252;
  r: rawbytestring;
  i, j, len: longint;
begin
  { all lengths, at all distances from the end of the memory block }
  for len:=0 to 40 do
    begin
      setlength(piece, len);
      for i:=1 to len do
        piece[i]:=chr(ord('a')+(i+len) mod 26);
      s:='x';
      for i:=1 to 300 do
        begin
          s:=s+piece;
          check(length(s)=1+i*len, 1);
          check(pchar(s)[length(s)]=#0, 2);
        end;
      for i:=0 to 299 do
        for j:=1 to len do
          check(s[1+i*len+j]=piece[j], 3);
    end;
  { a string that is used elsewhere, and a constant, stay as they are }
  s:='abc';
  s:=s+'d';
  check(s='abcd', 4);
  keep:=s;
  s:=s+'e';
  check((s='abcde') and (keep='abcd'), 5);
  { to itself }
  uniquestring(s);
  for i:=1 to 6 do
    begin
      t:=s;
      uniquestring(t);
      s:=s+s;
      check(s=t+t, 6);
    end;
  { code pages }
  c:='a';
  d:='b';
  for i:=1 to 100 do
    c:=c+d;
  check((length(c)=101) and (stringcodepage(c)=1252), 7);
  r:='';
  for i:=1 to 100 do
    r:=r+d;
  check((length(r)=100) and (stringcodepage(r)=1252), 8);
  writeln('ok');
end.

{ Pos for ansi and unicode strings against a simple search }
program tpos1;
{$mode objfpc}{$H+}

procedure error(const what: string; const sub, s: string; offset: longint);
begin
  writeln('failed: ', what, ' "', sub, '" in "', s, '" from ', offset);
  halt(1);
end;

function simple(const sub, s: string; offset: longint): longint;
var
  i: longint;
begin
  result:=0;
  if (sub='') or (offset<1) then
    exit;
  for i:=offset to length(s)-length(sub)+1 do
    if copy(s,i,length(sub))=sub then
      exit(i);
end;

function make(len, letters: longint): string;
var
  i: longint;
begin
  setlength(result,len);
  for i:=1 to len do
    result[i]:=chr(ord('a')+random(letters));
end;

var
  s, sub: string;
  us, usub: unicodestring;
  round, letters, r, i, j: longint;
begin
  for round:=1 to 20000 do
    begin
      letters:=1+random(4);
      s:=make(random(120),letters);
      if random(3)>0 then
        sub:=copy(s,1+random(length(s)+1),random(25))
      else
        sub:=make(random(6),letters+1);
      us:=unicodestring(s);
      usub:=unicodestring(sub);
      { not only below 256 }
      for i:=1 to length(us) do
        us[i]:=widechar(ord(us[i])*257);
      for i:=1 to length(usub) do
        usub[i]:=widechar(ord(usub[i])*257);
      for i:=-1 to 3 do
        begin
          j:=i;
          if i=3 then
            j:=random(length(s)+3);
          r:=simple(sub,s,j);
          if pos(sub,s,j)<>r then
            error('string',sub,s,j);
          if pos(usub,us,j)<>r then
            error('unicodestring',sub,s,j);
        end;
    end;
  writeln('ok');
end.

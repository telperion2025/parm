{ %OPT=-O2 }
{ ARM/AArch64: if the extension before a store is removed, the source register
  has to stay allocated until the store }
{$mode objfpc}

type
  trec = record
    k : word;
    f : array of word;
  end;

var
  hw : array[0..99] of word;
  r : trec;
  q : array[0..99] of qword;

procedure test(p : pqword;a,n : longint);
  var
    i : longint;
  begin
    for i:=3 to a+n-1 do
      hw[i]:=word(longint(p[i])*(r.f[i] and r.f[i+2]));
  end;

var
  i : longint;
begin
  setlength(r.f,100);
  for i:=0 to 99 do
    begin
      q[i]:=i*3;
      r.f[i]:=i*5;
    end;
  test(@q,10,60);
  for i:=3 to 69 do
    if hw[i]<>word(i*3*((i*5) and (i*5+10))) then
      halt(1);
end.

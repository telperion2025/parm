{ A range error must be raised before the array is accessed }
program tdynrange2;

{$mode objfpc}
{$r+}

uses
  sysutils;

var
  a : array of longint;
  s : ansistring;
  i,n,z : longint;
begin
  n:=0;
  i:=10;
  try
    a[i]:=1;
  except
    on ERangeError do
      inc(n);
  end;
  setlength(a,3);
  i:=-1;
  try
    a[i]:=1;
  except
    on ERangeError do
      inc(n);
  end;
  s:='abc';
  i:=4;
  try
    s[i]:='x';
  except
    on ERangeError do
      inc(n);
  end;
  z:=0;
  try
    i:=i div z;
  except
    on EDivByZero do
      inc(n);
  end;
  try
    i:=i mod z;
  except
    on EDivByZero do
      inc(n);
  end;
  if n<>5 then
    halt(1);
end.

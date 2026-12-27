{ range checks on dynamic arrays with different index types, on both sides of
  the valid range and for empty arrays }
{$mode objfpc}
{$r+}
uses
  sysutils;

var
  a: array of longint;

function getlong(i: longint): longint;
  begin
    result:=a[i];
  end;

function getint64(i: int64): longint;
  begin
    result:=a[i];
  end;

function getqword(i: qword): longint;
  begin
    result:=a[i];
  end;

function getbyte(i: byte): longint;
  begin
    result:=a[i];
  end;

function getshort(i: shortint): longint;
  begin
    result:=a[i];
  end;

function getfirst: longint;
  begin
    result:=a[0];
  end;

type
  tkind = (klong,kint64,kqword,kbyte,kshort,kfirst);

procedure check(kind: tkind; index: int64; valid: boolean; error: longint);
  var
    res: longint;
    raised: boolean;
  begin
    raised:=false;
    res:=0;
    try
      case kind of
        klong: res:=getlong(longint(index));
        kint64: res:=getint64(index);
{$push}{$r-}
        kqword: res:=getqword(qword(index));
{$pop}
        kbyte: res:=getbyte(byte(index));
        kshort: res:=getshort(shortint(index));
        kfirst: res:=getfirst;
      end;
    except
      on ERangeError do
        raised:=true;
    end;
    if raised=valid then
      halt(error);
    if valid and
       (res<>index+1) then
      halt(error+50);
  end;

var
  kind: tkind;
  i: longint;
begin
  for kind:=low(tkind) to high(tkind) do
    check(kind,0,false,1+ord(kind));
  setlength(a,3);
  for i:=0 to 2 do
    a[i]:=i+1;
  for kind:=low(tkind) to high(tkind) do
    check(kind,0,true,10+ord(kind));
  for kind:=low(tkind) to kshort do
    begin
      check(kind,2,true,20+ord(kind));
      check(kind,3,false,30+ord(kind));
    end;
  check(klong,-1,false,40);
  check(klong,low(longint),false,41);
  check(kint64,-1,false,42);
  check(kint64,low(int64),false,43);
  check(kint64,int64(1) shl 32,false,44);
  check(kqword,-1,false,45);
  check(kshort,-1,false,46);
end.

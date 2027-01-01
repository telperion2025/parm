{ %skiptarget=go32v2,msdos,win16,embedded,wasip1,wasip2 }
{ Small blocks that are reserved before the first thread starts, and released by
  the thread or by the main program afterwards }
program theapthread1;

{$mode objfpc}

uses
{$ifdef unix}
  cthreads,
{$endif unix}
  sysutils,classes;

const
  n = 5000;

type
  tworker = class(tthread)
    procedure execute;override;
  end;

var
  before,inthread : array[0..n-1] of pbyte;
  error : boolean;

function size(i : longint) : longint;
  begin
    result:=1+(i*7) mod 700;
  end;

function reserve(i : longint) : pbyte;
  begin
    getmem(result,size(i));
    fillchar(result^,size(i),byte(i));
  end;

procedure release(var p : pbyte;i : longint);
  var
    j : longint;
  begin
    for j:=0 to size(i)-1 do
      if p[j]<>byte(i) then
        error:=true;
    freemem(p);
    p:=nil;
  end;

procedure tworker.execute;
  var
    i : longint;
  begin
    for i:=0 to n-1 do
      begin
        inthread[i]:=reserve(i);
        if odd(i) then
          release(before[i],i);
      end;
  end;

var
  worker : tworker;
  used : ptruint;
  i,round : longint;
begin
  used:=getheapstatus.totalallocated;
  for round:=1 to 3 do
    begin
      for i:=0 to n-1 do
        before[i]:=reserve(i);
      worker:=tworker.create(false);
      for i:=0 to n-1 do
        if not odd(i) then
          release(before[i],i);
      worker.waitfor;
      worker.free;
      for i:=0 to n-1 do
        release(inthread[i],i);
    end;
  if error then
    halt(1);
  if getheapstatus.totalallocated>used+100000 then
    halt(2);
  writeln('ok');
end.

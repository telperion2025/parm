{ %opt=-O2 }
{ the frame returned by get_frame has to stay valid while a routine called in
  tail position runs }
{$mode objfpc}
{$ifndef cpupowerpc}

type
  tarr=array of longint;

var
  own, parent: pointer;

{$push}{$optimization noautoinline}
function clobber(p: pointer; n: longint): longint; [noinline];
var
  a: array[0..63] of longint;
  i: longint;
begin
  for i:=0 to 63 do
    a[i]:=n+i;
  result:=0;
  for i:=0 to 63 do
    result:=result xor a[(i*7) and 63];
  { the callee's frame may not be the one that was passed }
  if get_frame=p then
    halt(1);
  if get_caller_frame(p)<>parent then
    halt(2);
end;

function middle(n: longint): longint;
begin
  middle:=clobber(get_frame,n);
end;

procedure outer; [noinline];
begin
  parent:=get_frame;
  middle(5);
  middle(6);
end;
{$pop}

begin
  outer;
end.
{$else}
begin
end.
{$endif}

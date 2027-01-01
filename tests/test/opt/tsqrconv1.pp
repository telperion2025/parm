{ %OPT=-O3 }
{ A single that is converted to double and multiplied with itself: the product
  must not be calculated as single }
program tsqrconv1;

{$mode objfpc}

function inlined(x,y : double) : double;inline;
  begin
    result:=x*y;
  end;

function called(x,y : double) : double;noinline;
  begin
    result:=x*y;
  end;

procedure test(p : single);
  var
    c : single;
  begin
    c:=0.3;
    if inlined(c,c)<>called(c,c) then
      halt(1);
    if inlined(p,p)<>called(p,p) then
      halt(2);
  end;

begin
  test(0.7);
  writeln('ok');
end.

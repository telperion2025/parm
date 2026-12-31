{ %OPT=-O3 }
{ functions of values that turn out to be constant after inlining or constant
  propagation keep the type double or single }
program tconstfn1;

{$mode objfpc}

function half(x : double) : double;inline;
  begin
    half:=x*0.5;
  end;


function halfs(x : single) : single;inline;
  begin
    halfs:=x*0.5;
  end;


procedure check(a,b,eps : double;code : longint);
  begin
    if not(abs(a-b)<eps) then
      begin
        writeln('error ',code,': ',a,' ',b);
        halt(code);
      end;
  end;


var
  g : double = 1.5;
  gs : single = 1.5;

procedure p;
  var
    b : double;
    s : single;
  begin
    b:=-0.2;
    check(sqr((b+0.25)*0.5)*g,0.0009375,1e-15,1);
    check(sqrt((b+0.65)*0.5+g-g),0.474341649025257,1e-14,2);
    check(sqrt((b+0.65)*0.5)*g,0.711512473537885,1e-14,3);
    check(abs((b-0.25)*0.5)*g,0.3375,1e-15,4);
    check(sqr(half(0.1))*g,0.00375,1e-15,5);
    check(ln(half(4))*g,1.03972077083992,1e-13,6);
    check(arctan(half(2))*g,1.17809724509617,1e-13,7);
    check(sin(half(2))*g,1.26220647721184,1e-13,8);
    check(cos(half(2))*g,0.810453458802210,1e-13,9);
    check(exp(half(2))*g,4.07742274268857,1e-13,10);
    s:=-0.25;
    check(sqr((s+0.75)*0.5)*gs,0.09375,1e-7,11);
    check(sqrt((s+0.75)*0.5)*gs,0.75,1e-7,12);
    check(abs((s-0.75)*0.5)*gs,0.75,1e-7,13);
    check(sqr(halfs(0.5))*gs,0.09375,1e-7,14);
  end;

begin
  p;
  writeln('ok');
end.

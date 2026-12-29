{ %OPT=-O4 }
{ the compiler did not terminate when it simplified a-const1+const2 in an unrolled
  loop, and mixed single and double registers in multiply-add instructions }
{$mode objfpc}

procedure check(value,expected : double;nr : longint);
  begin
    if abs(value-expected)>1e-5 then
      begin
        writeln('test ',nr,': ',value,' instead of ',expected);
        halt(nr);
      end;
  end;

procedure constants(v : double);
  var
    k : longint;
    r : array[0..3] of double;
  begin
    for k:=-1 to -1 do r[k+1]:=(v-0.125)+0.5;
    for k:=-1 to -1 do r[k+2]:=(v+0.125)+0.5;
    for k:=-1 to -1 do r[k+3]:=(v+0.125)-0.5;
    for k:=-1 to -1 do r[k+4]:=(v-0.125)-0.5;
    check(r[0],4.375,1);
    check(r[1],4.625,2);
    check(r[2],3.625,3);
    check(r[3],3.375,4);
  end;

procedure muladd(n,a,b : longint;x : double);
  var
    s : longint;
  begin
    for s:=1 to n do
      x:=x*0.5+((0.125*(a and 15))-(b and 15))*0.25;
    check(x,-1.0234375,5);
  end;

{ 32*32 to 64 bit multiplications with -1 }
procedure multiply(x : longint);
  var
    k : longint;
    q : int64;
  begin
    k:=-1;
    q:=int64(k)*x;
    if q<>2147483648 then
      halt(6);
  end;

begin
  constants(4);
  muladd(3,3,5,8);
  multiply(low(longint));
  writeln('ok');
end.

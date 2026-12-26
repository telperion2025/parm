{ operations with a constant zero must follow IEEE 754 when fast math is off }
{$mode objfpc}
uses
  math;

procedure check(d: double; negative: boolean; nr: longint);
begin
  if (d<>0) or (tdoublerec(d).sign<>negative) then
    halt(nr);
end;

procedure checks(d: single; negative: boolean; nr: longint);
begin
  if (d<>0) or (tsinglerec(d).sign<>negative) then
    halt(nr);
end;

procedure checknan(d: double; nr: longint);
begin
  if not isnan(d) then
    halt(nr);
end;

procedure test(p, n, m, i, q: double; sp, sn: single);
begin
  check(0-p,false,1);
  check(0-n,false,2);
  check(0+p,false,3);
  check(0+n,false,4);
  check(p+0,false,5);
  check(n+0,false,6);
  check(p-0,false,7);
  check(n-0,true,8);
  check(0*m,true,9);
  check(m*0,true,10);
  check(0/m,true,11);
  check(-p,true,12);
  check(-n,false,13);
  checks(0-sp,false,14);
  checks(sn+0,false,15);
  checks(sn-0,true,16);
  checknan(0*i,17);
  checknan(i*0,18);
  checknan(0*q,19);
  checknan(0/p,20);
end;

begin
  setexceptionmask([exInvalidOp,exDenormalized,exZeroDivide,exOverflow,exUnderflow,exPrecision]);
  test(0.0,-0.0,-1.0,infinity,nan,0.0,-0.0);
end.

{ (v < constant) and/or (v > constant), with the constants on either side }
{$mode objfpc}

const
  c1 = -20;
  c2 = 30;

var
  errors: longint;

procedure t1(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<x1);
  b:=(v<x2);
  r:=(v<c1) and (v<c2);
  if r<>(a and b) then
    begin
      writeln('error 1 ',v);
      inc(errors);
    end;
end;

procedure t2(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<x1);
  b:=(x2<v);
  r:=(v<c1) and (c2<v);
  if r<>(a and b) then
    begin
      writeln('error 2 ',v);
      inc(errors);
    end;
end;

procedure t3(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<v);
  b:=(v<x2);
  r:=(c1<v) and (v<c2);
  if r<>(a and b) then
    begin
      writeln('error 3 ',v);
      inc(errors);
    end;
end;

procedure t4(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<v);
  b:=(x2<v);
  r:=(c1<v) and (c2<v);
  if r<>(a and b) then
    begin
      writeln('error 4 ',v);
      inc(errors);
    end;
end;

procedure t5(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<x1);
  b:=(v<=x2);
  r:=(v<c1) and (v<=c2);
  if r<>(a and b) then
    begin
      writeln('error 5 ',v);
      inc(errors);
    end;
end;

procedure t6(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<x1);
  b:=(x2<=v);
  r:=(v<c1) and (c2<=v);
  if r<>(a and b) then
    begin
      writeln('error 6 ',v);
      inc(errors);
    end;
end;

procedure t7(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<v);
  b:=(v<=x2);
  r:=(c1<v) and (v<=c2);
  if r<>(a and b) then
    begin
      writeln('error 7 ',v);
      inc(errors);
    end;
end;

procedure t8(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<v);
  b:=(x2<=v);
  r:=(c1<v) and (c2<=v);
  if r<>(a and b) then
    begin
      writeln('error 8 ',v);
      inc(errors);
    end;
end;

procedure t9(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<x1);
  b:=(v>x2);
  r:=(v<c1) and (v>c2);
  if r<>(a and b) then
    begin
      writeln('error 9 ',v);
      inc(errors);
    end;
end;

procedure t10(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<x1);
  b:=(x2>v);
  r:=(v<c1) and (c2>v);
  if r<>(a and b) then
    begin
      writeln('error 10 ',v);
      inc(errors);
    end;
end;

procedure t11(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<v);
  b:=(v>x2);
  r:=(c1<v) and (v>c2);
  if r<>(a and b) then
    begin
      writeln('error 11 ',v);
      inc(errors);
    end;
end;

procedure t12(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<v);
  b:=(x2>v);
  r:=(c1<v) and (c2>v);
  if r<>(a and b) then
    begin
      writeln('error 12 ',v);
      inc(errors);
    end;
end;

procedure t13(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<x1);
  b:=(v>=x2);
  r:=(v<c1) and (v>=c2);
  if r<>(a and b) then
    begin
      writeln('error 13 ',v);
      inc(errors);
    end;
end;

procedure t14(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<x1);
  b:=(x2>=v);
  r:=(v<c1) and (c2>=v);
  if r<>(a and b) then
    begin
      writeln('error 14 ',v);
      inc(errors);
    end;
end;

procedure t15(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<v);
  b:=(v>=x2);
  r:=(c1<v) and (v>=c2);
  if r<>(a and b) then
    begin
      writeln('error 15 ',v);
      inc(errors);
    end;
end;

procedure t16(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<v);
  b:=(x2>=v);
  r:=(c1<v) and (c2>=v);
  if r<>(a and b) then
    begin
      writeln('error 16 ',v);
      inc(errors);
    end;
end;

procedure t17(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<=x1);
  b:=(v<x2);
  r:=(v<=c1) and (v<c2);
  if r<>(a and b) then
    begin
      writeln('error 17 ',v);
      inc(errors);
    end;
end;

procedure t18(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<=x1);
  b:=(x2<v);
  r:=(v<=c1) and (c2<v);
  if r<>(a and b) then
    begin
      writeln('error 18 ',v);
      inc(errors);
    end;
end;

procedure t19(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<=v);
  b:=(v<x2);
  r:=(c1<=v) and (v<c2);
  if r<>(a and b) then
    begin
      writeln('error 19 ',v);
      inc(errors);
    end;
end;

procedure t20(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<=v);
  b:=(x2<v);
  r:=(c1<=v) and (c2<v);
  if r<>(a and b) then
    begin
      writeln('error 20 ',v);
      inc(errors);
    end;
end;

procedure t21(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<=x1);
  b:=(v<=x2);
  r:=(v<=c1) and (v<=c2);
  if r<>(a and b) then
    begin
      writeln('error 21 ',v);
      inc(errors);
    end;
end;

procedure t22(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<=x1);
  b:=(x2<=v);
  r:=(v<=c1) and (c2<=v);
  if r<>(a and b) then
    begin
      writeln('error 22 ',v);
      inc(errors);
    end;
end;

procedure t23(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<=v);
  b:=(v<=x2);
  r:=(c1<=v) and (v<=c2);
  if r<>(a and b) then
    begin
      writeln('error 23 ',v);
      inc(errors);
    end;
end;

procedure t24(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<=v);
  b:=(x2<=v);
  r:=(c1<=v) and (c2<=v);
  if r<>(a and b) then
    begin
      writeln('error 24 ',v);
      inc(errors);
    end;
end;

procedure t25(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<=x1);
  b:=(v>x2);
  r:=(v<=c1) and (v>c2);
  if r<>(a and b) then
    begin
      writeln('error 25 ',v);
      inc(errors);
    end;
end;

procedure t26(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<=x1);
  b:=(x2>v);
  r:=(v<=c1) and (c2>v);
  if r<>(a and b) then
    begin
      writeln('error 26 ',v);
      inc(errors);
    end;
end;

procedure t27(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<=v);
  b:=(v>x2);
  r:=(c1<=v) and (v>c2);
  if r<>(a and b) then
    begin
      writeln('error 27 ',v);
      inc(errors);
    end;
end;

procedure t28(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<=v);
  b:=(x2>v);
  r:=(c1<=v) and (c2>v);
  if r<>(a and b) then
    begin
      writeln('error 28 ',v);
      inc(errors);
    end;
end;

procedure t29(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<=x1);
  b:=(v>=x2);
  r:=(v<=c1) and (v>=c2);
  if r<>(a and b) then
    begin
      writeln('error 29 ',v);
      inc(errors);
    end;
end;

procedure t30(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<=x1);
  b:=(x2>=v);
  r:=(v<=c1) and (c2>=v);
  if r<>(a and b) then
    begin
      writeln('error 30 ',v);
      inc(errors);
    end;
end;

procedure t31(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<=v);
  b:=(v>=x2);
  r:=(c1<=v) and (v>=c2);
  if r<>(a and b) then
    begin
      writeln('error 31 ',v);
      inc(errors);
    end;
end;

procedure t32(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<=v);
  b:=(x2>=v);
  r:=(c1<=v) and (c2>=v);
  if r<>(a and b) then
    begin
      writeln('error 32 ',v);
      inc(errors);
    end;
end;

procedure t33(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>x1);
  b:=(v<x2);
  r:=(v>c1) and (v<c2);
  if r<>(a and b) then
    begin
      writeln('error 33 ',v);
      inc(errors);
    end;
end;

procedure t34(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>x1);
  b:=(x2<v);
  r:=(v>c1) and (c2<v);
  if r<>(a and b) then
    begin
      writeln('error 34 ',v);
      inc(errors);
    end;
end;

procedure t35(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>v);
  b:=(v<x2);
  r:=(c1>v) and (v<c2);
  if r<>(a and b) then
    begin
      writeln('error 35 ',v);
      inc(errors);
    end;
end;

procedure t36(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>v);
  b:=(x2<v);
  r:=(c1>v) and (c2<v);
  if r<>(a and b) then
    begin
      writeln('error 36 ',v);
      inc(errors);
    end;
end;

procedure t37(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>x1);
  b:=(v<=x2);
  r:=(v>c1) and (v<=c2);
  if r<>(a and b) then
    begin
      writeln('error 37 ',v);
      inc(errors);
    end;
end;

procedure t38(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>x1);
  b:=(x2<=v);
  r:=(v>c1) and (c2<=v);
  if r<>(a and b) then
    begin
      writeln('error 38 ',v);
      inc(errors);
    end;
end;

procedure t39(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>v);
  b:=(v<=x2);
  r:=(c1>v) and (v<=c2);
  if r<>(a and b) then
    begin
      writeln('error 39 ',v);
      inc(errors);
    end;
end;

procedure t40(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>v);
  b:=(x2<=v);
  r:=(c1>v) and (c2<=v);
  if r<>(a and b) then
    begin
      writeln('error 40 ',v);
      inc(errors);
    end;
end;

procedure t41(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>x1);
  b:=(v>x2);
  r:=(v>c1) and (v>c2);
  if r<>(a and b) then
    begin
      writeln('error 41 ',v);
      inc(errors);
    end;
end;

procedure t42(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>x1);
  b:=(x2>v);
  r:=(v>c1) and (c2>v);
  if r<>(a and b) then
    begin
      writeln('error 42 ',v);
      inc(errors);
    end;
end;

procedure t43(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>v);
  b:=(v>x2);
  r:=(c1>v) and (v>c2);
  if r<>(a and b) then
    begin
      writeln('error 43 ',v);
      inc(errors);
    end;
end;

procedure t44(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>v);
  b:=(x2>v);
  r:=(c1>v) and (c2>v);
  if r<>(a and b) then
    begin
      writeln('error 44 ',v);
      inc(errors);
    end;
end;

procedure t45(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>x1);
  b:=(v>=x2);
  r:=(v>c1) and (v>=c2);
  if r<>(a and b) then
    begin
      writeln('error 45 ',v);
      inc(errors);
    end;
end;

procedure t46(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>x1);
  b:=(x2>=v);
  r:=(v>c1) and (c2>=v);
  if r<>(a and b) then
    begin
      writeln('error 46 ',v);
      inc(errors);
    end;
end;

procedure t47(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>v);
  b:=(v>=x2);
  r:=(c1>v) and (v>=c2);
  if r<>(a and b) then
    begin
      writeln('error 47 ',v);
      inc(errors);
    end;
end;

procedure t48(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>v);
  b:=(x2>=v);
  r:=(c1>v) and (c2>=v);
  if r<>(a and b) then
    begin
      writeln('error 48 ',v);
      inc(errors);
    end;
end;

procedure t49(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>=x1);
  b:=(v<x2);
  r:=(v>=c1) and (v<c2);
  if r<>(a and b) then
    begin
      writeln('error 49 ',v);
      inc(errors);
    end;
end;

procedure t50(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>=x1);
  b:=(x2<v);
  r:=(v>=c1) and (c2<v);
  if r<>(a and b) then
    begin
      writeln('error 50 ',v);
      inc(errors);
    end;
end;

procedure t51(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>=v);
  b:=(v<x2);
  r:=(c1>=v) and (v<c2);
  if r<>(a and b) then
    begin
      writeln('error 51 ',v);
      inc(errors);
    end;
end;

procedure t52(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>=v);
  b:=(x2<v);
  r:=(c1>=v) and (c2<v);
  if r<>(a and b) then
    begin
      writeln('error 52 ',v);
      inc(errors);
    end;
end;

procedure t53(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>=x1);
  b:=(v<=x2);
  r:=(v>=c1) and (v<=c2);
  if r<>(a and b) then
    begin
      writeln('error 53 ',v);
      inc(errors);
    end;
end;

procedure t54(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>=x1);
  b:=(x2<=v);
  r:=(v>=c1) and (c2<=v);
  if r<>(a and b) then
    begin
      writeln('error 54 ',v);
      inc(errors);
    end;
end;

procedure t55(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>=v);
  b:=(v<=x2);
  r:=(c1>=v) and (v<=c2);
  if r<>(a and b) then
    begin
      writeln('error 55 ',v);
      inc(errors);
    end;
end;

procedure t56(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>=v);
  b:=(x2<=v);
  r:=(c1>=v) and (c2<=v);
  if r<>(a and b) then
    begin
      writeln('error 56 ',v);
      inc(errors);
    end;
end;

procedure t57(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>=x1);
  b:=(v>x2);
  r:=(v>=c1) and (v>c2);
  if r<>(a and b) then
    begin
      writeln('error 57 ',v);
      inc(errors);
    end;
end;

procedure t58(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>=x1);
  b:=(x2>v);
  r:=(v>=c1) and (c2>v);
  if r<>(a and b) then
    begin
      writeln('error 58 ',v);
      inc(errors);
    end;
end;

procedure t59(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>=v);
  b:=(v>x2);
  r:=(c1>=v) and (v>c2);
  if r<>(a and b) then
    begin
      writeln('error 59 ',v);
      inc(errors);
    end;
end;

procedure t60(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>=v);
  b:=(x2>v);
  r:=(c1>=v) and (c2>v);
  if r<>(a and b) then
    begin
      writeln('error 60 ',v);
      inc(errors);
    end;
end;

procedure t61(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>=x1);
  b:=(v>=x2);
  r:=(v>=c1) and (v>=c2);
  if r<>(a and b) then
    begin
      writeln('error 61 ',v);
      inc(errors);
    end;
end;

procedure t62(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>=x1);
  b:=(x2>=v);
  r:=(v>=c1) and (c2>=v);
  if r<>(a and b) then
    begin
      writeln('error 62 ',v);
      inc(errors);
    end;
end;

procedure t63(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>=v);
  b:=(v>=x2);
  r:=(c1>=v) and (v>=c2);
  if r<>(a and b) then
    begin
      writeln('error 63 ',v);
      inc(errors);
    end;
end;

procedure t64(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>=v);
  b:=(x2>=v);
  r:=(c1>=v) and (c2>=v);
  if r<>(a and b) then
    begin
      writeln('error 64 ',v);
      inc(errors);
    end;
end;

procedure t65(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<x1);
  b:=(v<x2);
  r:=(v<c1) or (v<c2);
  if r<>(a or b) then
    begin
      writeln('error 65 ',v);
      inc(errors);
    end;
end;

procedure t66(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<x1);
  b:=(x2<v);
  r:=(v<c1) or (c2<v);
  if r<>(a or b) then
    begin
      writeln('error 66 ',v);
      inc(errors);
    end;
end;

procedure t67(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<v);
  b:=(v<x2);
  r:=(c1<v) or (v<c2);
  if r<>(a or b) then
    begin
      writeln('error 67 ',v);
      inc(errors);
    end;
end;

procedure t68(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<v);
  b:=(x2<v);
  r:=(c1<v) or (c2<v);
  if r<>(a or b) then
    begin
      writeln('error 68 ',v);
      inc(errors);
    end;
end;

procedure t69(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<x1);
  b:=(v<=x2);
  r:=(v<c1) or (v<=c2);
  if r<>(a or b) then
    begin
      writeln('error 69 ',v);
      inc(errors);
    end;
end;

procedure t70(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<x1);
  b:=(x2<=v);
  r:=(v<c1) or (c2<=v);
  if r<>(a or b) then
    begin
      writeln('error 70 ',v);
      inc(errors);
    end;
end;

procedure t71(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<v);
  b:=(v<=x2);
  r:=(c1<v) or (v<=c2);
  if r<>(a or b) then
    begin
      writeln('error 71 ',v);
      inc(errors);
    end;
end;

procedure t72(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<v);
  b:=(x2<=v);
  r:=(c1<v) or (c2<=v);
  if r<>(a or b) then
    begin
      writeln('error 72 ',v);
      inc(errors);
    end;
end;

procedure t73(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<x1);
  b:=(v>x2);
  r:=(v<c1) or (v>c2);
  if r<>(a or b) then
    begin
      writeln('error 73 ',v);
      inc(errors);
    end;
end;

procedure t74(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<x1);
  b:=(x2>v);
  r:=(v<c1) or (c2>v);
  if r<>(a or b) then
    begin
      writeln('error 74 ',v);
      inc(errors);
    end;
end;

procedure t75(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<v);
  b:=(v>x2);
  r:=(c1<v) or (v>c2);
  if r<>(a or b) then
    begin
      writeln('error 75 ',v);
      inc(errors);
    end;
end;

procedure t76(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<v);
  b:=(x2>v);
  r:=(c1<v) or (c2>v);
  if r<>(a or b) then
    begin
      writeln('error 76 ',v);
      inc(errors);
    end;
end;

procedure t77(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<x1);
  b:=(v>=x2);
  r:=(v<c1) or (v>=c2);
  if r<>(a or b) then
    begin
      writeln('error 77 ',v);
      inc(errors);
    end;
end;

procedure t78(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<x1);
  b:=(x2>=v);
  r:=(v<c1) or (c2>=v);
  if r<>(a or b) then
    begin
      writeln('error 78 ',v);
      inc(errors);
    end;
end;

procedure t79(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<v);
  b:=(v>=x2);
  r:=(c1<v) or (v>=c2);
  if r<>(a or b) then
    begin
      writeln('error 79 ',v);
      inc(errors);
    end;
end;

procedure t80(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<v);
  b:=(x2>=v);
  r:=(c1<v) or (c2>=v);
  if r<>(a or b) then
    begin
      writeln('error 80 ',v);
      inc(errors);
    end;
end;

procedure t81(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<=x1);
  b:=(v<x2);
  r:=(v<=c1) or (v<c2);
  if r<>(a or b) then
    begin
      writeln('error 81 ',v);
      inc(errors);
    end;
end;

procedure t82(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<=x1);
  b:=(x2<v);
  r:=(v<=c1) or (c2<v);
  if r<>(a or b) then
    begin
      writeln('error 82 ',v);
      inc(errors);
    end;
end;

procedure t83(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<=v);
  b:=(v<x2);
  r:=(c1<=v) or (v<c2);
  if r<>(a or b) then
    begin
      writeln('error 83 ',v);
      inc(errors);
    end;
end;

procedure t84(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<=v);
  b:=(x2<v);
  r:=(c1<=v) or (c2<v);
  if r<>(a or b) then
    begin
      writeln('error 84 ',v);
      inc(errors);
    end;
end;

procedure t85(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<=x1);
  b:=(v<=x2);
  r:=(v<=c1) or (v<=c2);
  if r<>(a or b) then
    begin
      writeln('error 85 ',v);
      inc(errors);
    end;
end;

procedure t86(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<=x1);
  b:=(x2<=v);
  r:=(v<=c1) or (c2<=v);
  if r<>(a or b) then
    begin
      writeln('error 86 ',v);
      inc(errors);
    end;
end;

procedure t87(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<=v);
  b:=(v<=x2);
  r:=(c1<=v) or (v<=c2);
  if r<>(a or b) then
    begin
      writeln('error 87 ',v);
      inc(errors);
    end;
end;

procedure t88(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<=v);
  b:=(x2<=v);
  r:=(c1<=v) or (c2<=v);
  if r<>(a or b) then
    begin
      writeln('error 88 ',v);
      inc(errors);
    end;
end;

procedure t89(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<=x1);
  b:=(v>x2);
  r:=(v<=c1) or (v>c2);
  if r<>(a or b) then
    begin
      writeln('error 89 ',v);
      inc(errors);
    end;
end;

procedure t90(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<=x1);
  b:=(x2>v);
  r:=(v<=c1) or (c2>v);
  if r<>(a or b) then
    begin
      writeln('error 90 ',v);
      inc(errors);
    end;
end;

procedure t91(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<=v);
  b:=(v>x2);
  r:=(c1<=v) or (v>c2);
  if r<>(a or b) then
    begin
      writeln('error 91 ',v);
      inc(errors);
    end;
end;

procedure t92(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<=v);
  b:=(x2>v);
  r:=(c1<=v) or (c2>v);
  if r<>(a or b) then
    begin
      writeln('error 92 ',v);
      inc(errors);
    end;
end;

procedure t93(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<=x1);
  b:=(v>=x2);
  r:=(v<=c1) or (v>=c2);
  if r<>(a or b) then
    begin
      writeln('error 93 ',v);
      inc(errors);
    end;
end;

procedure t94(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<=x1);
  b:=(x2>=v);
  r:=(v<=c1) or (c2>=v);
  if r<>(a or b) then
    begin
      writeln('error 94 ',v);
      inc(errors);
    end;
end;

procedure t95(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<=v);
  b:=(v>=x2);
  r:=(c1<=v) or (v>=c2);
  if r<>(a or b) then
    begin
      writeln('error 95 ',v);
      inc(errors);
    end;
end;

procedure t96(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<=v);
  b:=(x2>=v);
  r:=(c1<=v) or (c2>=v);
  if r<>(a or b) then
    begin
      writeln('error 96 ',v);
      inc(errors);
    end;
end;

procedure t97(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>x1);
  b:=(v<x2);
  r:=(v>c1) or (v<c2);
  if r<>(a or b) then
    begin
      writeln('error 97 ',v);
      inc(errors);
    end;
end;

procedure t98(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>x1);
  b:=(x2<v);
  r:=(v>c1) or (c2<v);
  if r<>(a or b) then
    begin
      writeln('error 98 ',v);
      inc(errors);
    end;
end;

procedure t99(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>v);
  b:=(v<x2);
  r:=(c1>v) or (v<c2);
  if r<>(a or b) then
    begin
      writeln('error 99 ',v);
      inc(errors);
    end;
end;

procedure t100(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>v);
  b:=(x2<v);
  r:=(c1>v) or (c2<v);
  if r<>(a or b) then
    begin
      writeln('error 100 ',v);
      inc(errors);
    end;
end;

procedure t101(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>x1);
  b:=(v<=x2);
  r:=(v>c1) or (v<=c2);
  if r<>(a or b) then
    begin
      writeln('error 101 ',v);
      inc(errors);
    end;
end;

procedure t102(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>x1);
  b:=(x2<=v);
  r:=(v>c1) or (c2<=v);
  if r<>(a or b) then
    begin
      writeln('error 102 ',v);
      inc(errors);
    end;
end;

procedure t103(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>v);
  b:=(v<=x2);
  r:=(c1>v) or (v<=c2);
  if r<>(a or b) then
    begin
      writeln('error 103 ',v);
      inc(errors);
    end;
end;

procedure t104(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>v);
  b:=(x2<=v);
  r:=(c1>v) or (c2<=v);
  if r<>(a or b) then
    begin
      writeln('error 104 ',v);
      inc(errors);
    end;
end;

procedure t105(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>x1);
  b:=(v>x2);
  r:=(v>c1) or (v>c2);
  if r<>(a or b) then
    begin
      writeln('error 105 ',v);
      inc(errors);
    end;
end;

procedure t106(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>x1);
  b:=(x2>v);
  r:=(v>c1) or (c2>v);
  if r<>(a or b) then
    begin
      writeln('error 106 ',v);
      inc(errors);
    end;
end;

procedure t107(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>v);
  b:=(v>x2);
  r:=(c1>v) or (v>c2);
  if r<>(a or b) then
    begin
      writeln('error 107 ',v);
      inc(errors);
    end;
end;

procedure t108(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>v);
  b:=(x2>v);
  r:=(c1>v) or (c2>v);
  if r<>(a or b) then
    begin
      writeln('error 108 ',v);
      inc(errors);
    end;
end;

procedure t109(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>x1);
  b:=(v>=x2);
  r:=(v>c1) or (v>=c2);
  if r<>(a or b) then
    begin
      writeln('error 109 ',v);
      inc(errors);
    end;
end;

procedure t110(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>x1);
  b:=(x2>=v);
  r:=(v>c1) or (c2>=v);
  if r<>(a or b) then
    begin
      writeln('error 110 ',v);
      inc(errors);
    end;
end;

procedure t111(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>v);
  b:=(v>=x2);
  r:=(c1>v) or (v>=c2);
  if r<>(a or b) then
    begin
      writeln('error 111 ',v);
      inc(errors);
    end;
end;

procedure t112(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>v);
  b:=(x2>=v);
  r:=(c1>v) or (c2>=v);
  if r<>(a or b) then
    begin
      writeln('error 112 ',v);
      inc(errors);
    end;
end;

procedure t113(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>=x1);
  b:=(v<x2);
  r:=(v>=c1) or (v<c2);
  if r<>(a or b) then
    begin
      writeln('error 113 ',v);
      inc(errors);
    end;
end;

procedure t114(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>=x1);
  b:=(x2<v);
  r:=(v>=c1) or (c2<v);
  if r<>(a or b) then
    begin
      writeln('error 114 ',v);
      inc(errors);
    end;
end;

procedure t115(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>=v);
  b:=(v<x2);
  r:=(c1>=v) or (v<c2);
  if r<>(a or b) then
    begin
      writeln('error 115 ',v);
      inc(errors);
    end;
end;

procedure t116(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>=v);
  b:=(x2<v);
  r:=(c1>=v) or (c2<v);
  if r<>(a or b) then
    begin
      writeln('error 116 ',v);
      inc(errors);
    end;
end;

procedure t117(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>=x1);
  b:=(v<=x2);
  r:=(v>=c1) or (v<=c2);
  if r<>(a or b) then
    begin
      writeln('error 117 ',v);
      inc(errors);
    end;
end;

procedure t118(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>=x1);
  b:=(x2<=v);
  r:=(v>=c1) or (c2<=v);
  if r<>(a or b) then
    begin
      writeln('error 118 ',v);
      inc(errors);
    end;
end;

procedure t119(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>=v);
  b:=(v<=x2);
  r:=(c1>=v) or (v<=c2);
  if r<>(a or b) then
    begin
      writeln('error 119 ',v);
      inc(errors);
    end;
end;

procedure t120(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>=v);
  b:=(x2<=v);
  r:=(c1>=v) or (c2<=v);
  if r<>(a or b) then
    begin
      writeln('error 120 ',v);
      inc(errors);
    end;
end;

procedure t121(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>=x1);
  b:=(v>x2);
  r:=(v>=c1) or (v>c2);
  if r<>(a or b) then
    begin
      writeln('error 121 ',v);
      inc(errors);
    end;
end;

procedure t122(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>=x1);
  b:=(x2>v);
  r:=(v>=c1) or (c2>v);
  if r<>(a or b) then
    begin
      writeln('error 122 ',v);
      inc(errors);
    end;
end;

procedure t123(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>=v);
  b:=(v>x2);
  r:=(c1>=v) or (v>c2);
  if r<>(a or b) then
    begin
      writeln('error 123 ',v);
      inc(errors);
    end;
end;

procedure t124(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>=v);
  b:=(x2>v);
  r:=(c1>=v) or (c2>v);
  if r<>(a or b) then
    begin
      writeln('error 124 ',v);
      inc(errors);
    end;
end;

procedure t125(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>=x1);
  b:=(v>=x2);
  r:=(v>=c1) or (v>=c2);
  if r<>(a or b) then
    begin
      writeln('error 125 ',v);
      inc(errors);
    end;
end;

procedure t126(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>=x1);
  b:=(x2>=v);
  r:=(v>=c1) or (c2>=v);
  if r<>(a or b) then
    begin
      writeln('error 126 ',v);
      inc(errors);
    end;
end;

procedure t127(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>=v);
  b:=(v>=x2);
  r:=(c1>=v) or (v>=c2);
  if r<>(a or b) then
    begin
      writeln('error 127 ',v);
      inc(errors);
    end;
end;

procedure t128(v,x1,x2: longint); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>=v);
  b:=(x2>=v);
  r:=(c1>=v) or (c2>=v);
  if r<>(a or b) then
    begin
      writeln('error 128 ',v);
      inc(errors);
    end;
end;

procedure t129(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<x1);
  b:=(v<x2);
  r:=(v<c1) and (v<c2);
  if r<>(a and b) then
    begin
      writeln('error 129 ',v);
      inc(errors);
    end;
end;

procedure t130(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<x1);
  b:=(x2<v);
  r:=(v<c1) and (c2<v);
  if r<>(a and b) then
    begin
      writeln('error 130 ',v);
      inc(errors);
    end;
end;

procedure t131(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<v);
  b:=(v<x2);
  r:=(c1<v) and (v<c2);
  if r<>(a and b) then
    begin
      writeln('error 131 ',v);
      inc(errors);
    end;
end;

procedure t132(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<v);
  b:=(x2<v);
  r:=(c1<v) and (c2<v);
  if r<>(a and b) then
    begin
      writeln('error 132 ',v);
      inc(errors);
    end;
end;

procedure t133(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<x1);
  b:=(v<=x2);
  r:=(v<c1) and (v<=c2);
  if r<>(a and b) then
    begin
      writeln('error 133 ',v);
      inc(errors);
    end;
end;

procedure t134(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<x1);
  b:=(x2<=v);
  r:=(v<c1) and (c2<=v);
  if r<>(a and b) then
    begin
      writeln('error 134 ',v);
      inc(errors);
    end;
end;

procedure t135(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<v);
  b:=(v<=x2);
  r:=(c1<v) and (v<=c2);
  if r<>(a and b) then
    begin
      writeln('error 135 ',v);
      inc(errors);
    end;
end;

procedure t136(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<v);
  b:=(x2<=v);
  r:=(c1<v) and (c2<=v);
  if r<>(a and b) then
    begin
      writeln('error 136 ',v);
      inc(errors);
    end;
end;

procedure t137(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<x1);
  b:=(v>x2);
  r:=(v<c1) and (v>c2);
  if r<>(a and b) then
    begin
      writeln('error 137 ',v);
      inc(errors);
    end;
end;

procedure t138(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<x1);
  b:=(x2>v);
  r:=(v<c1) and (c2>v);
  if r<>(a and b) then
    begin
      writeln('error 138 ',v);
      inc(errors);
    end;
end;

procedure t139(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<v);
  b:=(v>x2);
  r:=(c1<v) and (v>c2);
  if r<>(a and b) then
    begin
      writeln('error 139 ',v);
      inc(errors);
    end;
end;

procedure t140(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<v);
  b:=(x2>v);
  r:=(c1<v) and (c2>v);
  if r<>(a and b) then
    begin
      writeln('error 140 ',v);
      inc(errors);
    end;
end;

procedure t141(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<x1);
  b:=(v>=x2);
  r:=(v<c1) and (v>=c2);
  if r<>(a and b) then
    begin
      writeln('error 141 ',v);
      inc(errors);
    end;
end;

procedure t142(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<x1);
  b:=(x2>=v);
  r:=(v<c1) and (c2>=v);
  if r<>(a and b) then
    begin
      writeln('error 142 ',v);
      inc(errors);
    end;
end;

procedure t143(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<v);
  b:=(v>=x2);
  r:=(c1<v) and (v>=c2);
  if r<>(a and b) then
    begin
      writeln('error 143 ',v);
      inc(errors);
    end;
end;

procedure t144(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<v);
  b:=(x2>=v);
  r:=(c1<v) and (c2>=v);
  if r<>(a and b) then
    begin
      writeln('error 144 ',v);
      inc(errors);
    end;
end;

procedure t145(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<=x1);
  b:=(v<x2);
  r:=(v<=c1) and (v<c2);
  if r<>(a and b) then
    begin
      writeln('error 145 ',v);
      inc(errors);
    end;
end;

procedure t146(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<=x1);
  b:=(x2<v);
  r:=(v<=c1) and (c2<v);
  if r<>(a and b) then
    begin
      writeln('error 146 ',v);
      inc(errors);
    end;
end;

procedure t147(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<=v);
  b:=(v<x2);
  r:=(c1<=v) and (v<c2);
  if r<>(a and b) then
    begin
      writeln('error 147 ',v);
      inc(errors);
    end;
end;

procedure t148(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<=v);
  b:=(x2<v);
  r:=(c1<=v) and (c2<v);
  if r<>(a and b) then
    begin
      writeln('error 148 ',v);
      inc(errors);
    end;
end;

procedure t149(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<=x1);
  b:=(v<=x2);
  r:=(v<=c1) and (v<=c2);
  if r<>(a and b) then
    begin
      writeln('error 149 ',v);
      inc(errors);
    end;
end;

procedure t150(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<=x1);
  b:=(x2<=v);
  r:=(v<=c1) and (c2<=v);
  if r<>(a and b) then
    begin
      writeln('error 150 ',v);
      inc(errors);
    end;
end;

procedure t151(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<=v);
  b:=(v<=x2);
  r:=(c1<=v) and (v<=c2);
  if r<>(a and b) then
    begin
      writeln('error 151 ',v);
      inc(errors);
    end;
end;

procedure t152(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<=v);
  b:=(x2<=v);
  r:=(c1<=v) and (c2<=v);
  if r<>(a and b) then
    begin
      writeln('error 152 ',v);
      inc(errors);
    end;
end;

procedure t153(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<=x1);
  b:=(v>x2);
  r:=(v<=c1) and (v>c2);
  if r<>(a and b) then
    begin
      writeln('error 153 ',v);
      inc(errors);
    end;
end;

procedure t154(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<=x1);
  b:=(x2>v);
  r:=(v<=c1) and (c2>v);
  if r<>(a and b) then
    begin
      writeln('error 154 ',v);
      inc(errors);
    end;
end;

procedure t155(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<=v);
  b:=(v>x2);
  r:=(c1<=v) and (v>c2);
  if r<>(a and b) then
    begin
      writeln('error 155 ',v);
      inc(errors);
    end;
end;

procedure t156(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<=v);
  b:=(x2>v);
  r:=(c1<=v) and (c2>v);
  if r<>(a and b) then
    begin
      writeln('error 156 ',v);
      inc(errors);
    end;
end;

procedure t157(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<=x1);
  b:=(v>=x2);
  r:=(v<=c1) and (v>=c2);
  if r<>(a and b) then
    begin
      writeln('error 157 ',v);
      inc(errors);
    end;
end;

procedure t158(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<=x1);
  b:=(x2>=v);
  r:=(v<=c1) and (c2>=v);
  if r<>(a and b) then
    begin
      writeln('error 158 ',v);
      inc(errors);
    end;
end;

procedure t159(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<=v);
  b:=(v>=x2);
  r:=(c1<=v) and (v>=c2);
  if r<>(a and b) then
    begin
      writeln('error 159 ',v);
      inc(errors);
    end;
end;

procedure t160(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<=v);
  b:=(x2>=v);
  r:=(c1<=v) and (c2>=v);
  if r<>(a and b) then
    begin
      writeln('error 160 ',v);
      inc(errors);
    end;
end;

procedure t161(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>x1);
  b:=(v<x2);
  r:=(v>c1) and (v<c2);
  if r<>(a and b) then
    begin
      writeln('error 161 ',v);
      inc(errors);
    end;
end;

procedure t162(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>x1);
  b:=(x2<v);
  r:=(v>c1) and (c2<v);
  if r<>(a and b) then
    begin
      writeln('error 162 ',v);
      inc(errors);
    end;
end;

procedure t163(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>v);
  b:=(v<x2);
  r:=(c1>v) and (v<c2);
  if r<>(a and b) then
    begin
      writeln('error 163 ',v);
      inc(errors);
    end;
end;

procedure t164(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>v);
  b:=(x2<v);
  r:=(c1>v) and (c2<v);
  if r<>(a and b) then
    begin
      writeln('error 164 ',v);
      inc(errors);
    end;
end;

procedure t165(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>x1);
  b:=(v<=x2);
  r:=(v>c1) and (v<=c2);
  if r<>(a and b) then
    begin
      writeln('error 165 ',v);
      inc(errors);
    end;
end;

procedure t166(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>x1);
  b:=(x2<=v);
  r:=(v>c1) and (c2<=v);
  if r<>(a and b) then
    begin
      writeln('error 166 ',v);
      inc(errors);
    end;
end;

procedure t167(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>v);
  b:=(v<=x2);
  r:=(c1>v) and (v<=c2);
  if r<>(a and b) then
    begin
      writeln('error 167 ',v);
      inc(errors);
    end;
end;

procedure t168(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>v);
  b:=(x2<=v);
  r:=(c1>v) and (c2<=v);
  if r<>(a and b) then
    begin
      writeln('error 168 ',v);
      inc(errors);
    end;
end;

procedure t169(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>x1);
  b:=(v>x2);
  r:=(v>c1) and (v>c2);
  if r<>(a and b) then
    begin
      writeln('error 169 ',v);
      inc(errors);
    end;
end;

procedure t170(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>x1);
  b:=(x2>v);
  r:=(v>c1) and (c2>v);
  if r<>(a and b) then
    begin
      writeln('error 170 ',v);
      inc(errors);
    end;
end;

procedure t171(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>v);
  b:=(v>x2);
  r:=(c1>v) and (v>c2);
  if r<>(a and b) then
    begin
      writeln('error 171 ',v);
      inc(errors);
    end;
end;

procedure t172(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>v);
  b:=(x2>v);
  r:=(c1>v) and (c2>v);
  if r<>(a and b) then
    begin
      writeln('error 172 ',v);
      inc(errors);
    end;
end;

procedure t173(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>x1);
  b:=(v>=x2);
  r:=(v>c1) and (v>=c2);
  if r<>(a and b) then
    begin
      writeln('error 173 ',v);
      inc(errors);
    end;
end;

procedure t174(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>x1);
  b:=(x2>=v);
  r:=(v>c1) and (c2>=v);
  if r<>(a and b) then
    begin
      writeln('error 174 ',v);
      inc(errors);
    end;
end;

procedure t175(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>v);
  b:=(v>=x2);
  r:=(c1>v) and (v>=c2);
  if r<>(a and b) then
    begin
      writeln('error 175 ',v);
      inc(errors);
    end;
end;

procedure t176(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>v);
  b:=(x2>=v);
  r:=(c1>v) and (c2>=v);
  if r<>(a and b) then
    begin
      writeln('error 176 ',v);
      inc(errors);
    end;
end;

procedure t177(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>=x1);
  b:=(v<x2);
  r:=(v>=c1) and (v<c2);
  if r<>(a and b) then
    begin
      writeln('error 177 ',v);
      inc(errors);
    end;
end;

procedure t178(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>=x1);
  b:=(x2<v);
  r:=(v>=c1) and (c2<v);
  if r<>(a and b) then
    begin
      writeln('error 178 ',v);
      inc(errors);
    end;
end;

procedure t179(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>=v);
  b:=(v<x2);
  r:=(c1>=v) and (v<c2);
  if r<>(a and b) then
    begin
      writeln('error 179 ',v);
      inc(errors);
    end;
end;

procedure t180(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>=v);
  b:=(x2<v);
  r:=(c1>=v) and (c2<v);
  if r<>(a and b) then
    begin
      writeln('error 180 ',v);
      inc(errors);
    end;
end;

procedure t181(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>=x1);
  b:=(v<=x2);
  r:=(v>=c1) and (v<=c2);
  if r<>(a and b) then
    begin
      writeln('error 181 ',v);
      inc(errors);
    end;
end;

procedure t182(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>=x1);
  b:=(x2<=v);
  r:=(v>=c1) and (c2<=v);
  if r<>(a and b) then
    begin
      writeln('error 182 ',v);
      inc(errors);
    end;
end;

procedure t183(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>=v);
  b:=(v<=x2);
  r:=(c1>=v) and (v<=c2);
  if r<>(a and b) then
    begin
      writeln('error 183 ',v);
      inc(errors);
    end;
end;

procedure t184(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>=v);
  b:=(x2<=v);
  r:=(c1>=v) and (c2<=v);
  if r<>(a and b) then
    begin
      writeln('error 184 ',v);
      inc(errors);
    end;
end;

procedure t185(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>=x1);
  b:=(v>x2);
  r:=(v>=c1) and (v>c2);
  if r<>(a and b) then
    begin
      writeln('error 185 ',v);
      inc(errors);
    end;
end;

procedure t186(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>=x1);
  b:=(x2>v);
  r:=(v>=c1) and (c2>v);
  if r<>(a and b) then
    begin
      writeln('error 186 ',v);
      inc(errors);
    end;
end;

procedure t187(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>=v);
  b:=(v>x2);
  r:=(c1>=v) and (v>c2);
  if r<>(a and b) then
    begin
      writeln('error 187 ',v);
      inc(errors);
    end;
end;

procedure t188(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>=v);
  b:=(x2>v);
  r:=(c1>=v) and (c2>v);
  if r<>(a and b) then
    begin
      writeln('error 188 ',v);
      inc(errors);
    end;
end;

procedure t189(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>=x1);
  b:=(v>=x2);
  r:=(v>=c1) and (v>=c2);
  if r<>(a and b) then
    begin
      writeln('error 189 ',v);
      inc(errors);
    end;
end;

procedure t190(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>=x1);
  b:=(x2>=v);
  r:=(v>=c1) and (c2>=v);
  if r<>(a and b) then
    begin
      writeln('error 190 ',v);
      inc(errors);
    end;
end;

procedure t191(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>=v);
  b:=(v>=x2);
  r:=(c1>=v) and (v>=c2);
  if r<>(a and b) then
    begin
      writeln('error 191 ',v);
      inc(errors);
    end;
end;

procedure t192(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>=v);
  b:=(x2>=v);
  r:=(c1>=v) and (c2>=v);
  if r<>(a and b) then
    begin
      writeln('error 192 ',v);
      inc(errors);
    end;
end;

procedure t193(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<x1);
  b:=(v<x2);
  r:=(v<c1) or (v<c2);
  if r<>(a or b) then
    begin
      writeln('error 193 ',v);
      inc(errors);
    end;
end;

procedure t194(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<x1);
  b:=(x2<v);
  r:=(v<c1) or (c2<v);
  if r<>(a or b) then
    begin
      writeln('error 194 ',v);
      inc(errors);
    end;
end;

procedure t195(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<v);
  b:=(v<x2);
  r:=(c1<v) or (v<c2);
  if r<>(a or b) then
    begin
      writeln('error 195 ',v);
      inc(errors);
    end;
end;

procedure t196(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<v);
  b:=(x2<v);
  r:=(c1<v) or (c2<v);
  if r<>(a or b) then
    begin
      writeln('error 196 ',v);
      inc(errors);
    end;
end;

procedure t197(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<x1);
  b:=(v<=x2);
  r:=(v<c1) or (v<=c2);
  if r<>(a or b) then
    begin
      writeln('error 197 ',v);
      inc(errors);
    end;
end;

procedure t198(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<x1);
  b:=(x2<=v);
  r:=(v<c1) or (c2<=v);
  if r<>(a or b) then
    begin
      writeln('error 198 ',v);
      inc(errors);
    end;
end;

procedure t199(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<v);
  b:=(v<=x2);
  r:=(c1<v) or (v<=c2);
  if r<>(a or b) then
    begin
      writeln('error 199 ',v);
      inc(errors);
    end;
end;

procedure t200(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<v);
  b:=(x2<=v);
  r:=(c1<v) or (c2<=v);
  if r<>(a or b) then
    begin
      writeln('error 200 ',v);
      inc(errors);
    end;
end;

procedure t201(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<x1);
  b:=(v>x2);
  r:=(v<c1) or (v>c2);
  if r<>(a or b) then
    begin
      writeln('error 201 ',v);
      inc(errors);
    end;
end;

procedure t202(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<x1);
  b:=(x2>v);
  r:=(v<c1) or (c2>v);
  if r<>(a or b) then
    begin
      writeln('error 202 ',v);
      inc(errors);
    end;
end;

procedure t203(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<v);
  b:=(v>x2);
  r:=(c1<v) or (v>c2);
  if r<>(a or b) then
    begin
      writeln('error 203 ',v);
      inc(errors);
    end;
end;

procedure t204(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<v);
  b:=(x2>v);
  r:=(c1<v) or (c2>v);
  if r<>(a or b) then
    begin
      writeln('error 204 ',v);
      inc(errors);
    end;
end;

procedure t205(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<x1);
  b:=(v>=x2);
  r:=(v<c1) or (v>=c2);
  if r<>(a or b) then
    begin
      writeln('error 205 ',v);
      inc(errors);
    end;
end;

procedure t206(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<x1);
  b:=(x2>=v);
  r:=(v<c1) or (c2>=v);
  if r<>(a or b) then
    begin
      writeln('error 206 ',v);
      inc(errors);
    end;
end;

procedure t207(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<v);
  b:=(v>=x2);
  r:=(c1<v) or (v>=c2);
  if r<>(a or b) then
    begin
      writeln('error 207 ',v);
      inc(errors);
    end;
end;

procedure t208(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<v);
  b:=(x2>=v);
  r:=(c1<v) or (c2>=v);
  if r<>(a or b) then
    begin
      writeln('error 208 ',v);
      inc(errors);
    end;
end;

procedure t209(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<=x1);
  b:=(v<x2);
  r:=(v<=c1) or (v<c2);
  if r<>(a or b) then
    begin
      writeln('error 209 ',v);
      inc(errors);
    end;
end;

procedure t210(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<=x1);
  b:=(x2<v);
  r:=(v<=c1) or (c2<v);
  if r<>(a or b) then
    begin
      writeln('error 210 ',v);
      inc(errors);
    end;
end;

procedure t211(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<=v);
  b:=(v<x2);
  r:=(c1<=v) or (v<c2);
  if r<>(a or b) then
    begin
      writeln('error 211 ',v);
      inc(errors);
    end;
end;

procedure t212(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<=v);
  b:=(x2<v);
  r:=(c1<=v) or (c2<v);
  if r<>(a or b) then
    begin
      writeln('error 212 ',v);
      inc(errors);
    end;
end;

procedure t213(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<=x1);
  b:=(v<=x2);
  r:=(v<=c1) or (v<=c2);
  if r<>(a or b) then
    begin
      writeln('error 213 ',v);
      inc(errors);
    end;
end;

procedure t214(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<=x1);
  b:=(x2<=v);
  r:=(v<=c1) or (c2<=v);
  if r<>(a or b) then
    begin
      writeln('error 214 ',v);
      inc(errors);
    end;
end;

procedure t215(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<=v);
  b:=(v<=x2);
  r:=(c1<=v) or (v<=c2);
  if r<>(a or b) then
    begin
      writeln('error 215 ',v);
      inc(errors);
    end;
end;

procedure t216(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<=v);
  b:=(x2<=v);
  r:=(c1<=v) or (c2<=v);
  if r<>(a or b) then
    begin
      writeln('error 216 ',v);
      inc(errors);
    end;
end;

procedure t217(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<=x1);
  b:=(v>x2);
  r:=(v<=c1) or (v>c2);
  if r<>(a or b) then
    begin
      writeln('error 217 ',v);
      inc(errors);
    end;
end;

procedure t218(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<=x1);
  b:=(x2>v);
  r:=(v<=c1) or (c2>v);
  if r<>(a or b) then
    begin
      writeln('error 218 ',v);
      inc(errors);
    end;
end;

procedure t219(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<=v);
  b:=(v>x2);
  r:=(c1<=v) or (v>c2);
  if r<>(a or b) then
    begin
      writeln('error 219 ',v);
      inc(errors);
    end;
end;

procedure t220(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<=v);
  b:=(x2>v);
  r:=(c1<=v) or (c2>v);
  if r<>(a or b) then
    begin
      writeln('error 220 ',v);
      inc(errors);
    end;
end;

procedure t221(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<=x1);
  b:=(v>=x2);
  r:=(v<=c1) or (v>=c2);
  if r<>(a or b) then
    begin
      writeln('error 221 ',v);
      inc(errors);
    end;
end;

procedure t222(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v<=x1);
  b:=(x2>=v);
  r:=(v<=c1) or (c2>=v);
  if r<>(a or b) then
    begin
      writeln('error 222 ',v);
      inc(errors);
    end;
end;

procedure t223(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<=v);
  b:=(v>=x2);
  r:=(c1<=v) or (v>=c2);
  if r<>(a or b) then
    begin
      writeln('error 223 ',v);
      inc(errors);
    end;
end;

procedure t224(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1<=v);
  b:=(x2>=v);
  r:=(c1<=v) or (c2>=v);
  if r<>(a or b) then
    begin
      writeln('error 224 ',v);
      inc(errors);
    end;
end;

procedure t225(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>x1);
  b:=(v<x2);
  r:=(v>c1) or (v<c2);
  if r<>(a or b) then
    begin
      writeln('error 225 ',v);
      inc(errors);
    end;
end;

procedure t226(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>x1);
  b:=(x2<v);
  r:=(v>c1) or (c2<v);
  if r<>(a or b) then
    begin
      writeln('error 226 ',v);
      inc(errors);
    end;
end;

procedure t227(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>v);
  b:=(v<x2);
  r:=(c1>v) or (v<c2);
  if r<>(a or b) then
    begin
      writeln('error 227 ',v);
      inc(errors);
    end;
end;

procedure t228(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>v);
  b:=(x2<v);
  r:=(c1>v) or (c2<v);
  if r<>(a or b) then
    begin
      writeln('error 228 ',v);
      inc(errors);
    end;
end;

procedure t229(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>x1);
  b:=(v<=x2);
  r:=(v>c1) or (v<=c2);
  if r<>(a or b) then
    begin
      writeln('error 229 ',v);
      inc(errors);
    end;
end;

procedure t230(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>x1);
  b:=(x2<=v);
  r:=(v>c1) or (c2<=v);
  if r<>(a or b) then
    begin
      writeln('error 230 ',v);
      inc(errors);
    end;
end;

procedure t231(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>v);
  b:=(v<=x2);
  r:=(c1>v) or (v<=c2);
  if r<>(a or b) then
    begin
      writeln('error 231 ',v);
      inc(errors);
    end;
end;

procedure t232(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>v);
  b:=(x2<=v);
  r:=(c1>v) or (c2<=v);
  if r<>(a or b) then
    begin
      writeln('error 232 ',v);
      inc(errors);
    end;
end;

procedure t233(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>x1);
  b:=(v>x2);
  r:=(v>c1) or (v>c2);
  if r<>(a or b) then
    begin
      writeln('error 233 ',v);
      inc(errors);
    end;
end;

procedure t234(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>x1);
  b:=(x2>v);
  r:=(v>c1) or (c2>v);
  if r<>(a or b) then
    begin
      writeln('error 234 ',v);
      inc(errors);
    end;
end;

procedure t235(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>v);
  b:=(v>x2);
  r:=(c1>v) or (v>c2);
  if r<>(a or b) then
    begin
      writeln('error 235 ',v);
      inc(errors);
    end;
end;

procedure t236(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>v);
  b:=(x2>v);
  r:=(c1>v) or (c2>v);
  if r<>(a or b) then
    begin
      writeln('error 236 ',v);
      inc(errors);
    end;
end;

procedure t237(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>x1);
  b:=(v>=x2);
  r:=(v>c1) or (v>=c2);
  if r<>(a or b) then
    begin
      writeln('error 237 ',v);
      inc(errors);
    end;
end;

procedure t238(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>x1);
  b:=(x2>=v);
  r:=(v>c1) or (c2>=v);
  if r<>(a or b) then
    begin
      writeln('error 238 ',v);
      inc(errors);
    end;
end;

procedure t239(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>v);
  b:=(v>=x2);
  r:=(c1>v) or (v>=c2);
  if r<>(a or b) then
    begin
      writeln('error 239 ',v);
      inc(errors);
    end;
end;

procedure t240(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>v);
  b:=(x2>=v);
  r:=(c1>v) or (c2>=v);
  if r<>(a or b) then
    begin
      writeln('error 240 ',v);
      inc(errors);
    end;
end;

procedure t241(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>=x1);
  b:=(v<x2);
  r:=(v>=c1) or (v<c2);
  if r<>(a or b) then
    begin
      writeln('error 241 ',v);
      inc(errors);
    end;
end;

procedure t242(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>=x1);
  b:=(x2<v);
  r:=(v>=c1) or (c2<v);
  if r<>(a or b) then
    begin
      writeln('error 242 ',v);
      inc(errors);
    end;
end;

procedure t243(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>=v);
  b:=(v<x2);
  r:=(c1>=v) or (v<c2);
  if r<>(a or b) then
    begin
      writeln('error 243 ',v);
      inc(errors);
    end;
end;

procedure t244(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>=v);
  b:=(x2<v);
  r:=(c1>=v) or (c2<v);
  if r<>(a or b) then
    begin
      writeln('error 244 ',v);
      inc(errors);
    end;
end;

procedure t245(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>=x1);
  b:=(v<=x2);
  r:=(v>=c1) or (v<=c2);
  if r<>(a or b) then
    begin
      writeln('error 245 ',v);
      inc(errors);
    end;
end;

procedure t246(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>=x1);
  b:=(x2<=v);
  r:=(v>=c1) or (c2<=v);
  if r<>(a or b) then
    begin
      writeln('error 246 ',v);
      inc(errors);
    end;
end;

procedure t247(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>=v);
  b:=(v<=x2);
  r:=(c1>=v) or (v<=c2);
  if r<>(a or b) then
    begin
      writeln('error 247 ',v);
      inc(errors);
    end;
end;

procedure t248(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>=v);
  b:=(x2<=v);
  r:=(c1>=v) or (c2<=v);
  if r<>(a or b) then
    begin
      writeln('error 248 ',v);
      inc(errors);
    end;
end;

procedure t249(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>=x1);
  b:=(v>x2);
  r:=(v>=c1) or (v>c2);
  if r<>(a or b) then
    begin
      writeln('error 249 ',v);
      inc(errors);
    end;
end;

procedure t250(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>=x1);
  b:=(x2>v);
  r:=(v>=c1) or (c2>v);
  if r<>(a or b) then
    begin
      writeln('error 250 ',v);
      inc(errors);
    end;
end;

procedure t251(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>=v);
  b:=(v>x2);
  r:=(c1>=v) or (v>c2);
  if r<>(a or b) then
    begin
      writeln('error 251 ',v);
      inc(errors);
    end;
end;

procedure t252(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>=v);
  b:=(x2>v);
  r:=(c1>=v) or (c2>v);
  if r<>(a or b) then
    begin
      writeln('error 252 ',v);
      inc(errors);
    end;
end;

procedure t253(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>=x1);
  b:=(v>=x2);
  r:=(v>=c1) or (v>=c2);
  if r<>(a or b) then
    begin
      writeln('error 253 ',v);
      inc(errors);
    end;
end;

procedure t254(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(v>=x1);
  b:=(x2>=v);
  r:=(v>=c1) or (c2>=v);
  if r<>(a or b) then
    begin
      writeln('error 254 ',v);
      inc(errors);
    end;
end;

procedure t255(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>=v);
  b:=(v>=x2);
  r:=(c1>=v) or (v>=c2);
  if r<>(a or b) then
    begin
      writeln('error 255 ',v);
      inc(errors);
    end;
end;

procedure t256(v,x1,x2: int64); noinline;
var
  a,b,r: boolean;
begin
  a:=(x1>=v);
  b:=(x2>=v);
  r:=(c1>=v) or (c2>=v);
  if r<>(a or b) then
    begin
      writeln('error 256 ',v);
      inc(errors);
    end;
end;

const
  values: array[0..12] of longint =
    (-1000000,-21,-20,-19,-1,0,1,29,30,31,1000000,low(longint),high(longint));
var
  i: longint;
begin
  for i:=low(values) to high(values) do
    begin
      t1(values[i],c1,c2);
      t2(values[i],c1,c2);
      t3(values[i],c1,c2);
      t4(values[i],c1,c2);
      t5(values[i],c1,c2);
      t6(values[i],c1,c2);
      t7(values[i],c1,c2);
      t8(values[i],c1,c2);
      t9(values[i],c1,c2);
      t10(values[i],c1,c2);
      t11(values[i],c1,c2);
      t12(values[i],c1,c2);
      t13(values[i],c1,c2);
      t14(values[i],c1,c2);
      t15(values[i],c1,c2);
      t16(values[i],c1,c2);
      t17(values[i],c1,c2);
      t18(values[i],c1,c2);
      t19(values[i],c1,c2);
      t20(values[i],c1,c2);
      t21(values[i],c1,c2);
      t22(values[i],c1,c2);
      t23(values[i],c1,c2);
      t24(values[i],c1,c2);
      t25(values[i],c1,c2);
      t26(values[i],c1,c2);
      t27(values[i],c1,c2);
      t28(values[i],c1,c2);
      t29(values[i],c1,c2);
      t30(values[i],c1,c2);
      t31(values[i],c1,c2);
      t32(values[i],c1,c2);
      t33(values[i],c1,c2);
      t34(values[i],c1,c2);
      t35(values[i],c1,c2);
      t36(values[i],c1,c2);
      t37(values[i],c1,c2);
      t38(values[i],c1,c2);
      t39(values[i],c1,c2);
      t40(values[i],c1,c2);
      t41(values[i],c1,c2);
      t42(values[i],c1,c2);
      t43(values[i],c1,c2);
      t44(values[i],c1,c2);
      t45(values[i],c1,c2);
      t46(values[i],c1,c2);
      t47(values[i],c1,c2);
      t48(values[i],c1,c2);
      t49(values[i],c1,c2);
      t50(values[i],c1,c2);
      t51(values[i],c1,c2);
      t52(values[i],c1,c2);
      t53(values[i],c1,c2);
      t54(values[i],c1,c2);
      t55(values[i],c1,c2);
      t56(values[i],c1,c2);
      t57(values[i],c1,c2);
      t58(values[i],c1,c2);
      t59(values[i],c1,c2);
      t60(values[i],c1,c2);
      t61(values[i],c1,c2);
      t62(values[i],c1,c2);
      t63(values[i],c1,c2);
      t64(values[i],c1,c2);
      t65(values[i],c1,c2);
      t66(values[i],c1,c2);
      t67(values[i],c1,c2);
      t68(values[i],c1,c2);
      t69(values[i],c1,c2);
      t70(values[i],c1,c2);
      t71(values[i],c1,c2);
      t72(values[i],c1,c2);
      t73(values[i],c1,c2);
      t74(values[i],c1,c2);
      t75(values[i],c1,c2);
      t76(values[i],c1,c2);
      t77(values[i],c1,c2);
      t78(values[i],c1,c2);
      t79(values[i],c1,c2);
      t80(values[i],c1,c2);
      t81(values[i],c1,c2);
      t82(values[i],c1,c2);
      t83(values[i],c1,c2);
      t84(values[i],c1,c2);
      t85(values[i],c1,c2);
      t86(values[i],c1,c2);
      t87(values[i],c1,c2);
      t88(values[i],c1,c2);
      t89(values[i],c1,c2);
      t90(values[i],c1,c2);
      t91(values[i],c1,c2);
      t92(values[i],c1,c2);
      t93(values[i],c1,c2);
      t94(values[i],c1,c2);
      t95(values[i],c1,c2);
      t96(values[i],c1,c2);
      t97(values[i],c1,c2);
      t98(values[i],c1,c2);
      t99(values[i],c1,c2);
      t100(values[i],c1,c2);
      t101(values[i],c1,c2);
      t102(values[i],c1,c2);
      t103(values[i],c1,c2);
      t104(values[i],c1,c2);
      t105(values[i],c1,c2);
      t106(values[i],c1,c2);
      t107(values[i],c1,c2);
      t108(values[i],c1,c2);
      t109(values[i],c1,c2);
      t110(values[i],c1,c2);
      t111(values[i],c1,c2);
      t112(values[i],c1,c2);
      t113(values[i],c1,c2);
      t114(values[i],c1,c2);
      t115(values[i],c1,c2);
      t116(values[i],c1,c2);
      t117(values[i],c1,c2);
      t118(values[i],c1,c2);
      t119(values[i],c1,c2);
      t120(values[i],c1,c2);
      t121(values[i],c1,c2);
      t122(values[i],c1,c2);
      t123(values[i],c1,c2);
      t124(values[i],c1,c2);
      t125(values[i],c1,c2);
      t126(values[i],c1,c2);
      t127(values[i],c1,c2);
      t128(values[i],c1,c2);
      t129(values[i],c1,c2);
      t130(values[i],c1,c2);
      t131(values[i],c1,c2);
      t132(values[i],c1,c2);
      t133(values[i],c1,c2);
      t134(values[i],c1,c2);
      t135(values[i],c1,c2);
      t136(values[i],c1,c2);
      t137(values[i],c1,c2);
      t138(values[i],c1,c2);
      t139(values[i],c1,c2);
      t140(values[i],c1,c2);
      t141(values[i],c1,c2);
      t142(values[i],c1,c2);
      t143(values[i],c1,c2);
      t144(values[i],c1,c2);
      t145(values[i],c1,c2);
      t146(values[i],c1,c2);
      t147(values[i],c1,c2);
      t148(values[i],c1,c2);
      t149(values[i],c1,c2);
      t150(values[i],c1,c2);
      t151(values[i],c1,c2);
      t152(values[i],c1,c2);
      t153(values[i],c1,c2);
      t154(values[i],c1,c2);
      t155(values[i],c1,c2);
      t156(values[i],c1,c2);
      t157(values[i],c1,c2);
      t158(values[i],c1,c2);
      t159(values[i],c1,c2);
      t160(values[i],c1,c2);
      t161(values[i],c1,c2);
      t162(values[i],c1,c2);
      t163(values[i],c1,c2);
      t164(values[i],c1,c2);
      t165(values[i],c1,c2);
      t166(values[i],c1,c2);
      t167(values[i],c1,c2);
      t168(values[i],c1,c2);
      t169(values[i],c1,c2);
      t170(values[i],c1,c2);
      t171(values[i],c1,c2);
      t172(values[i],c1,c2);
      t173(values[i],c1,c2);
      t174(values[i],c1,c2);
      t175(values[i],c1,c2);
      t176(values[i],c1,c2);
      t177(values[i],c1,c2);
      t178(values[i],c1,c2);
      t179(values[i],c1,c2);
      t180(values[i],c1,c2);
      t181(values[i],c1,c2);
      t182(values[i],c1,c2);
      t183(values[i],c1,c2);
      t184(values[i],c1,c2);
      t185(values[i],c1,c2);
      t186(values[i],c1,c2);
      t187(values[i],c1,c2);
      t188(values[i],c1,c2);
      t189(values[i],c1,c2);
      t190(values[i],c1,c2);
      t191(values[i],c1,c2);
      t192(values[i],c1,c2);
      t193(values[i],c1,c2);
      t194(values[i],c1,c2);
      t195(values[i],c1,c2);
      t196(values[i],c1,c2);
      t197(values[i],c1,c2);
      t198(values[i],c1,c2);
      t199(values[i],c1,c2);
      t200(values[i],c1,c2);
      t201(values[i],c1,c2);
      t202(values[i],c1,c2);
      t203(values[i],c1,c2);
      t204(values[i],c1,c2);
      t205(values[i],c1,c2);
      t206(values[i],c1,c2);
      t207(values[i],c1,c2);
      t208(values[i],c1,c2);
      t209(values[i],c1,c2);
      t210(values[i],c1,c2);
      t211(values[i],c1,c2);
      t212(values[i],c1,c2);
      t213(values[i],c1,c2);
      t214(values[i],c1,c2);
      t215(values[i],c1,c2);
      t216(values[i],c1,c2);
      t217(values[i],c1,c2);
      t218(values[i],c1,c2);
      t219(values[i],c1,c2);
      t220(values[i],c1,c2);
      t221(values[i],c1,c2);
      t222(values[i],c1,c2);
      t223(values[i],c1,c2);
      t224(values[i],c1,c2);
      t225(values[i],c1,c2);
      t226(values[i],c1,c2);
      t227(values[i],c1,c2);
      t228(values[i],c1,c2);
      t229(values[i],c1,c2);
      t230(values[i],c1,c2);
      t231(values[i],c1,c2);
      t232(values[i],c1,c2);
      t233(values[i],c1,c2);
      t234(values[i],c1,c2);
      t235(values[i],c1,c2);
      t236(values[i],c1,c2);
      t237(values[i],c1,c2);
      t238(values[i],c1,c2);
      t239(values[i],c1,c2);
      t240(values[i],c1,c2);
      t241(values[i],c1,c2);
      t242(values[i],c1,c2);
      t243(values[i],c1,c2);
      t244(values[i],c1,c2);
      t245(values[i],c1,c2);
      t246(values[i],c1,c2);
      t247(values[i],c1,c2);
      t248(values[i],c1,c2);
      t249(values[i],c1,c2);
      t250(values[i],c1,c2);
      t251(values[i],c1,c2);
      t252(values[i],c1,c2);
      t253(values[i],c1,c2);
      t254(values[i],c1,c2);
      t255(values[i],c1,c2);
      t256(values[i],c1,c2);
    end;
  if errors<>0 then
    halt(1);
  writeln('ok');
end.

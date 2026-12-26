{ catching exceptions raised by memory faults: the innermost try block around the
  faulting code has to handle them, and unwinding must not corrupt the callers }
{ %target=linux,darwin,freebsd,win32,win64 }
{$mode objfpc}{$H+}

uses sysutils;
var
  failures,order: longint;
  gp: plongint;
  s: string;

procedure check(cond: boolean; const msg: string);
begin
  if not cond then begin writeln('FAIL ',msg); inc(failures); end;
end;

procedure foo; noinline;
begin
  inc(order);
end;

procedure afterinner(p: plongint);
var r: string;
begin
  r:='none';
  try
    try
      foo;
    except
      r:='inner';
    end;
    p^:=1;
  except
    if r='none' then r:='outer';
  end;
  check(r='outer','afterinner: '+r);
end;

procedure beforeinner(p: plongint);
var r: string;
begin
  r:='none';
  try
    p^:=1;
    try
      foo;
    except
      r:='inner';
    end;
  except
    if r='none' then r:='outer';
  end;
  check(r='outer','beforeinner: '+r);
end;

procedure aftertry(p: plongint);
begin
  try
    foo;
  finally
    s:=s+'f';
  end;
  p^:=1;
end;

procedure beforetry(p: plongint);
begin
  p^:=1;
  try
    foo;
  finally
    s:=s+'f';
  end;
end;

procedure pressure(p: plongint; a,b,c,d,e,f,g,h: int64); noinline;
var v: array[0..31] of int64; i: longint;
  q,r,t,u,w,x,y,z: int64;
begin
  foo;
  q:=a*b; r:=c*d; t:=e*f; u:=g*h; w:=a+d; x:=b+e; y:=c+f; z:=d+g;
  for i:=0 to 31 do
    begin
      q:=q+r*a; r:=r xor t+b; t:=t*c+u; u:=u-w*d; w:=w+x*e; x:=x xor y+f; y:=y*z+g; z:=z-q*h;
      v[i]:=q+r+t+u+w+x+y+z;
    end;
  p^:=v[3]+q+r+t+u+w+x+y+z+a+b+c+d+e+f+g+h;
end;

function leaf(p: plongint): longint; noinline;
begin
  result:=p^;
end;

procedure handled(p: plongint);
begin
  try
    foo;
    raise exception.create('x');
  except
    on e:exception do
      begin
        s:=s+'h';
        p^:=1;
      end;
  end;
end;

procedure infinally(p: plongint);
begin
  try
    foo;
  finally
    s:=s+'1';
    p^:=1;
    s:=s+'2';
  end;
end;

type tp=procedure(p: plongint);

procedure run(proc: tp; const name,expect: string);
var r: string;
begin
  s:=''; r:='not raised';
  try
    proc(nil);
  except
    on e: EAccessViolation do r:='ok';
    on e: exception do r:=e.classname;
  end;
  check(r='ok',name+' '+r);
  check(s=expect,name+': '+s);
end;

procedure prun(p: plongint);
begin
  pressure(p,1,2,3,4,5,6,7,8);
end;
procedure lrun(p: plongint);
begin
  order:=leaf(p);
end;

begin
  afterinner(nil);
  beforeinner(nil);
  run(@aftertry,'aftertry','f');
  run(@beforetry,'beforetry','');
  run(@prun,'pressure','');
  run(@lrun,'leaf','');
  run(@handled,'handled','h');
  run(@infinally,'infinally','1');
  if raiselist<>nil then begin writeln('FAIL: entry left'); inc(failures); end;
  if failures<>0 then halt(1);
  writeln('ok');
end.

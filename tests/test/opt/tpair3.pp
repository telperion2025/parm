{ %OPT=-O3 }
{ %CPU=aarch64,x86_64 }
{ square roots and divisions of two unrolled iterations that are calculated
  together: variables with several values per iteration, values that are needed
  after the loop, and pairs of variables that don't change }
program tpair3;

{$mode objfpc}
{$macro on}

type
  tbody = record
    x,y,z,vx,vy,vz,mass : double;
  end;
  tbodies = array[0..4] of tbody;

procedure init(out b : tbodies);
  var
    i : longint;
  begin
    for i:=0 to 4 do
      begin
        b[i].x:=i*1.5-2;
        b[i].y:=2-i*i*0.25;
        b[i].z:=i*0.25+1;
        b[i].vx:=0.125*i;
        b[i].vy:=-0.5+i*0.25;
        b[i].vz:=0.0625*(i+1);
        b[i].mass:=1+i*0.5;
      end;
  end;

{$define procname:=fast}
{$i tpair3.inc}
{$push}
{$optimization off}
{$define procname:=slow}
{$i tpair3.inc}
{$pop}

procedure check(a,b : double;code : longint);
  begin
    { the results are the same to the last bit }
    if a<>b then
      begin
        writeln('error ',code,': ',a,' ',b);
        halt(code);
      end;
  end;


var
  a,b : tbodies;
  la,lb : double;
  n,i : longint;
begin
  for n:=0 to 20 do
    begin
      init(a);
      init(b);
      la:=fast(a,n*7);
      lb:=slow(b,n*7);
      check(la,lb,1);
      for i:=0 to 4 do
        begin
          check(a[i].x,b[i].x,2);
          check(a[i].y,b[i].y,3);
          check(a[i].z,b[i].z,4);
          check(a[i].vx,b[i].vx,5);
          check(a[i].vy,b[i].vy,6);
          check(a[i].vz,b[i].vz,7);
        end;
    end;
  writeln('ok');
end.

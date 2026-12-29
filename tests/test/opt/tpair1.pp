{ %OPT=-O3 }
{ two variables that are calculated together in one vector register have to get the
  same values as if they are calculated one after the other }
{$mode objfpc}
{$macro on}
{$r-,q-}

type
  tresults = record
    count : longint;
    all : array[0..399] of double;
  end;
  tbody = record
    x,y,z,vx,vy,vz,mass : double;
  end;

procedure add(var r : tresults;d : double);
  begin
    r.all[r.count]:=d;
    inc(r.count);
  end;

{$optimization novectorize}
{$define DO_BODIES:=single_bodies}
{$define DO_OPERATIONS:=single_operations}
{$define DO_DEPENDENT:=single_dependent}
{$define DO_CONDITIONS:=single_conditions}
{$define DO_MANY:=single_many}
{$i tpair1.inc}

{$optimization vectorize}
{$define DO_BODIES:=pairs_bodies}
{$define DO_OPERATIONS:=pairs_operations}
{$define DO_DEPENDENT:=pairs_dependent}
{$define DO_CONDITIONS:=pairs_conditions}
{$define DO_MANY:=pairs_many}
{$i tpair1.inc}

var
  r1,r2 : tresults;
  n,i : longint;

procedure compare(nr : longint);
  begin
    if r1.count<>r2.count then
      halt(100);
    for i:=0 to r1.count-1 do
      if pqword(@r1.all[i])^<>pqword(@r2.all[i])^ then
        begin
          writeln('test ',nr,', n=',n,': ',r1.all[i],' and ',r2.all[i]);
          halt(nr);
        end;
    r1.count:=0;
    r2.count:=0;
  end;

begin
  r1.count:=0;
  r2.count:=0;
  for n:=0 to 40 do
    begin
      single_bodies(n,r1); pairs_bodies(n,r2); compare(1);
      single_operations(n,r1,0.3,-0.6); pairs_operations(n,r2,0.3,-0.6); compare(2);
      single_dependent(n,r1); pairs_dependent(n,r2); compare(3);
      single_conditions(n,r1); pairs_conditions(n,r2); compare(4);
      single_many(n,r1); pairs_many(n,r2); compare(5);
    end;
  writeln('ok');
end.

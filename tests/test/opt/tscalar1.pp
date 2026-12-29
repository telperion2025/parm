{ %OPT=-O3 }
{ parts of local arrays and records that are kept in registers during loops have to
  get the same values as in memory }
{$mode objfpc}
{$macro on}
{$r-,q-}
{$pointermath on}

type
  tresults = array[0..7] of qword;

{$optimization noscalarreplace}
{$define RUNNAME:=run_memory}
{$i tscalar1.inc}

{$optimization scalarreplace}
{$define RUNNAME:=run_registers}
{$i tscalar1.inc}

var
  r1,r2 : tresults;
  n,i : longint;
begin
  for n:=0 to 40 do
    begin
      run_memory(n,r1);
      run_registers(n,r2);
      for i:=0 to high(r1) do
        if r1[i]<>r2[i] then
          begin
            writeln('n=',n,': loop ',i,' differs');
            halt(1);
          end;
    end;
  writeln('ok');
end.

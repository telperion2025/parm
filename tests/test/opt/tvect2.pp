{ %CPU=aarch64,x86_64 }
{ %OPT=-O3 }
{ loops that are executed with vector instructions have to give the same results
  as if they are executed item by item, floating point version }
{$mode objfpc}
{$macro on}
{$r-,q-}
{$pointermath on}

uses
  math;

const
  maxitems = 300;

type
  tresults = array[0..5] of qword;

{$optimization novectorize}
{$define ITEM:=single}
{$define RUNNAME:=scalar_single}
{$i tvect2.inc}
{$define ITEM:=double}
{$define RUNNAME:=scalar_double}
{$i tvect2.inc}

{$optimization vectorize}
{$define ITEM:=single}
{$define RUNNAME:=vector_single}
{$i tvect2.inc}
{$define ITEM:=double}
{$define RUNNAME:=vector_double}
{$i tvect2.inc}

var
  errors : longint;

procedure compare(const name : string;const v,s : tresults);
  var
    i : longint;
  begin
    for i:=low(v) to high(v) do
      if v[i]<>s[i] then
        begin
          writeln('difference in loop ',i,' for ',name);
          inc(errors);
        end;
  end;

var
  v,s : tresults;
begin
  SetExceptionMask([exInvalidOp,exDenormalized,exZeroDivide,exOverflow,exUnderflow,exPrecision]);
  vector_single(v);
  scalar_single(s);
  compare('single',v,s);
  vector_double(v);
  scalar_double(s);
  compare('double',v,s);
  if errors<>0 then
    halt(1);
end.

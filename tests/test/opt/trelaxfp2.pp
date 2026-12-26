{ %CPU=x86_64 }
{ %OPT=-O2 -CE }
{ -CE must keep trapping floating point exceptions enabled, even though LLVM
  targets otherwise assume from -O2 that there are none }
{$mode objfpc}
uses
  math;
var
  a: double;
begin
  a:=1;
  if ([exZeroDivide,exInvalidOp]*GetExceptionMask)<>[] then
    halt(1);
  if a<0 then
    halt(2);
end.

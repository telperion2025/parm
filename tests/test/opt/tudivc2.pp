{ %cpu=x86_64 }
{ %opt=-O3 -CpCOREAVX2 }
{ the same with the BMI2 instruction mulx }

{$mode objfpc}

uses
  cpu;

{$i tudivc1.inc}

begin
  if BMI2Support then
    testall;
end.

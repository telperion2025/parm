{
    Calculates with the graphics chip: the unit metal without the renderer.
    This file is in the public domain.

    Every element of an array is squared by a small program in Metal's language,
    which is compiled when the program runs. Array and result are in memory that
    the processor and the graphics chip share, so nothing has to be copied.
}
program metalcompute;

{$mode objfpc}{$H+}
{$modeswitch objectivec1}
{$modeswitch cblocks}
{$pointermath on}

uses
  cthreads, SysUtils, Math, CocoaAll, metal;

const
  Number = 1000000;
  Source : PAnsiChar =
    'kernel void square(device float *data [[buffer(0)]], uint i [[thread_position_in_grid]])'#10+
    '{ data[i] = data[i]*data[i]; }';

var
  Calls : LongInt = 0;

procedure Finished(Commands : MTLCommandBufferProtocol);cdecl;
begin
  { called by another thread }
  InterlockedIncrement(Calls);
end;

var
  Device : MTLDeviceProtocol;
  Lib : MTLLibraryProtocol;
  Pipeline : MTLComputePipelineStateProtocol;
  Queue : MTLCommandQueueProtocol;
  Buffer : MTLBufferProtocol;
  Commands : MTLCommandBufferProtocol;
  Encoder : MTLComputeCommandEncoderProtocol;
  Pool : NSAutoreleasePool;
  Error : NSError;
  Data : PSingle;
  I,Wrong : Integer;
begin
  { Apple's libraries calculate with infinities and other special numbers }
  SetExceptionMask([exInvalidOp,exDenormalized,exZeroDivide,exOverflow,exUnderflow,exPrecision]);
  Pool:=NSAutoreleasePool.alloc.init;
  Device:=MTLCreateSystemDefaultDevice;
  if Device=nil then
    begin
      WriteLn('Metal can''t use a graphics chip here');
      Halt(1);
    end;
  Error:=nil;
  Lib:=Device.newLibraryWithSource_options_error(NSString.stringWithUTF8String(Source),nil,@Error);
  if Lib=nil then
    begin
      WriteLn(Error.localizedDescription.UTF8String);
      Halt(1);
    end;
  Pipeline:=Device.newComputePipelineStateWithFunction_error(
    Lib.newFunctionWithName(NSString.stringWithUTF8String('square')),@Error);
  Queue:=Device.newCommandQueue;
  Buffer:=Device.newBufferWithLength_options(Number*SizeOf(Single),MTLResourceStorageModeShared);
  Data:=Buffer.contents;
  for I:=0 to Number-1 do
    Data[I]:=I*0.5;

  Commands:=Queue.commandBuffer;
  Commands.addCompletedHandler(@Finished);
  Encoder:=Commands.computeCommandEncoder;
  Encoder.setComputePipelineState(Pipeline);
  Encoder.setBuffer_offset_atIndex(Buffer,0,0);
  Encoder.dispatchThreads_threadsPerThreadgroup(MTLSizeMake(Number,1,1),
    MTLSizeMake(Pipeline.maxTotalThreadsPerThreadgroup,1,1));
  Encoder.endEncoding;
  Commands.commit;
  Commands.waitUntilCompleted;

  Wrong:=0;
  for I:=0 to Number-1 do
    if Data[I]<>Single(I*0.5)*Single(I*0.5) then
      Inc(Wrong);
  WriteLn(Device.name.UTF8String,': ',Number,' squares, ',Wrong,' wrong, ',
    (Commands.GPUEndTime-Commands.GPUStartTime)*1000:0:3,' ms, handler called ',Calls,' times');
  Buffer.release;
  Queue.release;
  Pipeline.release;
  Lib.release;
  Device.release;
  Pool.release;
  if (Wrong<>0) or (Calls<>1) then
    Halt(1);
end.

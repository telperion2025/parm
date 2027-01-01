{

    This file is part of the Free Pascal run time library.
    Copyright (c) 2014 by Jonas Maebe, member of
    the Free Pascal development team.

    Processor dependent implementation for the system unit for
    AArch64

    See the file COPYING.FPC, included in this distribution,
    for details about the copyright.

    This program is distributed in the hope that it will be useful,
    but WITHOUT ANY WARRANTY; without even the implied warranty of
    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.

 **********************************************************************}

{$IFNDEF LINUX}
    {$DEFINE USE_DCBZ}
{$ENDIF LINUX}

{****************************************************************************
                           AArch64 specific stuff
****************************************************************************}
const
  fpu_ioe = 1 shl 8;
  fpu_dze = 1 shl 9;
  fpu_ofe = 1 shl 10;
  fpu_ufe = 1 shl 11;
  fpu_ixe = 1 shl 12;
  fpu_ide = 1 shl 15;
  fpu_exception_mask = fpu_ioe or fpu_dze or fpu_ofe or fpu_ufe or fpu_ixe or fpu_ide;
  fpu_exception_mask_to_status_mask_shift = 8;

function getfpcr: qword; nostackframe; assembler;
  asm
    mrs x0,fpcr
  end;


procedure setfpcr(val: qword); nostackframe; assembler;
  asm
    msr fpcr,x0
  end;


function getfpsr: qword; nostackframe; assembler;
  asm
    mrs x0,fpsr
  end;


{ the exception enable bits of fpcr are RAZ on most implementations, so the
  thread's softfloat state (softfloat_exception_mask, softfloat_rounding_mode)
  is the authoritative one; the native control word combines both }
function fpcr_exception_bits(const mask: TFPUExceptionMask): qword;
  begin
    result:=0;
    if not(exInvalidOp in mask) then
      result:=result or fpu_ioe;
    if not(exZeroDivide in mask) then
      result:=result or fpu_dze;
    if not(exOverflow in mask) then
      result:=result or fpu_ofe;
    if not(exUnderflow in mask) then
      result:=result or fpu_ufe;
    if not(exPrecision in mask) then
      result:=result or fpu_ixe;
    if not(exDenormalized in mask) then
      result:=result or fpu_ide;
  end;


{ sets the fpcr and the softfloat state of the current thread to cw }
procedure setfpustate(cw: qword);
  const
    bits2rm: array[0..3] of TFPURoundingMode = (rmNearest,rmUp,rmDown,rmTruncate);
  var
    mask: TFPUExceptionMask;
  begin
    setfpcr(cw);
    mask:=[];
    if (cw and fpu_ioe)=0 then
      include(mask,exInvalidOp);
    if (cw and fpu_dze)=0 then
      include(mask,exZeroDivide);
    if (cw and fpu_ofe)=0 then
      include(mask,exOverflow);
    if (cw and fpu_ufe)=0 then
      include(mask,exUnderflow);
    if (cw and fpu_ixe)=0 then
      include(mask,exPrecision);
    if (cw and fpu_ide)=0 then
      include(mask,exDenormalized);
    softfloat_exception_mask:=mask;
    softfloat_rounding_mode:=bits2rm[(cw shr 22) and 3];
  end;


function GetNativeFPUControlWord: TNativeFPUControlWord;
  begin
    result:=(getfpcr and not(qword(fpu_exception_mask))) or fpcr_exception_bits(softfloat_exception_mask);
  end;


{ like on x86, the last control word set becomes the default for new threads }
procedure SetNativeFPUControlWord(const cw: TNativeFPUControlWord);
  begin
    setfpustate(cw);
    DefaultFPUControlWord:=cw;
  end;


procedure setfpsr(val: qword); nostackframe; assembler;
  asm
    msr fpsr, x0
  end;


const
  FPSR_IOC = 1;
  FPSR_DZC = 1 shl 1;
  FPSR_OFC = 1 shl 2;
  FPSR_UFC = 1 shl 3;
  FPSR_IXC = 1 shl 4;
  FPSR_IDC = 1 shl 7;
  FPSR_EXCEPTIONS = FPSR_IOC or FPSR_DZC or FPSR_OFC or FPSR_UFC or FPSR_IXC or FPSR_IDC;


procedure RaisePendingExceptions;
  var
    fpsr : qword;
    f: TFPUException;
  begin
    fpsr:=getfpsr;
    if (fpsr and FPSR_DZC) <> 0 then
      float_raise(exZeroDivide);
    if (fpsr and FPSR_OFC) <> 0 then
      float_raise(exOverflow);
    if (fpsr and FPSR_UFC) <> 0 then
      float_raise(exUnderflow);
    if (fpsr and FPSR_IOC) <> 0 then
      float_raise(exInvalidOp);
    if (fpsr and FPSR_IXC) <> 0 then
      float_raise(exPrecision);
    if (fpsr and FPSR_IDC) <> 0 then
      float_raise(exDenormalized);
    { now the soft float exceptions }
    for f in softfloat_exception_flags do
      float_raise(f);
  end;


{ as so far no AArch64 flavour which supports hard floating point exceptions, we use solely
  the softfloat_exception_mask for masking as the masking flags are RAZ and WI if floating point
  exceptions are not supported }
procedure fpc_throwfpuexception;[public,alias:'FPC_THROWFPUEXCEPTION'];
  var
    fpsr : qword;
  begin
    { at this point, we know already, that an exception will be risen }
    fpsr:=getfpsr;

    { check, if the exception is masked }
    if ((fpsr and FPSR_DZC) <> 0) and (exZeroDivide in softfloat_exception_mask) then
      fpsr:=fpsr and not(FPSR_DZC);
    if ((fpsr and FPSR_OFC) <> 0) and (exOverflow in softfloat_exception_mask) then
      fpsr:=fpsr and not(FPSR_OFC);
    if ((fpsr and FPSR_UFC) <> 0) and (exUnderflow in softfloat_exception_mask) then
      fpsr:=fpsr and not(FPSR_UFC);
    if ((fpsr and FPSR_IOC) <> 0) and (exInvalidOp in softfloat_exception_mask) then
      fpsr:=fpsr and not(FPSR_IOC);
    if ((fpsr and FPSR_IXC) <> 0) and (exPrecision in softfloat_exception_mask) then
      fpsr:=fpsr and not(FPSR_IXC);
    if ((fpsr and FPSR_IDC) <> 0) and (exDenormalized in softfloat_exception_mask) then
      fpsr:=fpsr and not(FPSR_IDC);
    setfpsr(fpsr);
    if (fpsr and FPSR_EXCEPTIONS)<>0 then
      RaisePendingExceptions;
  end;


{$define FPC_SYSTEM_HAS_FPC_CPUINIT}
procedure fpc_cpuinit;
  begin
{$ifdef FPC_HAS_FEATURE_DYNLIBS}
    { don't let libraries influence the FPU cw set by the host program }
    if IsLibrary then
      DefaultFPUControlWord:=getfpcr
    else
{$endif}
      { round to nearest (0), enable invalid operation, overflow and division
        by zero exceptions }
      DefaultFPUControlWord:=(getfpcr and $ff3fffff and not(qword(fpu_exception_mask))) or
        fpu_dze or fpu_ofe or fpu_ioe;
{$ifdef cpullvm}
    if maskfpuexceptions then
      DefaultFPUControlWord:=DefaultFPUControlWord and not(qword(fpu_exception_mask));
{$endif cpullvm}
    SysInitFPU;
  end;


{ initializes the FPU of the current thread with the default control word }
{$define FPC_SYSTEM_HAS_SYSINITFPU}
procedure SysInitFPU;
  begin
    setfpustate(DefaultFPUControlWord);
    SysResetFPU;
  end;


{$define FPC_SYSTEM_HAS_SYSRESETFPU}
Procedure SysResetFPU;{$ifdef SYSTEMINLINE}inline;{$endif}
begin
  softfloat_exception_flags:=[];
  { clear all "exception happened" flags we care about}
  setfpsr(getfpsr and not(fpu_exception_mask shr fpu_exception_mask_to_status_mask_shift));
end;


{****************************************************************************
                                Move / Fill
****************************************************************************}


{****************************************************************************
                                 String
****************************************************************************}

{$define FPC_SYSTEM_HAS_GET_CALLER_ADDR}
function get_caller_addr(framebp:pointer;addr:pointer=nil):pointer;assembler; nostackframe;
  asm
    cbz x0, .Lcaller_addr_invalid
{$ifdef cpullvm}
    movn w1, #0
    cmp x0, x1
    csel x0, xzr, x0, ls
    b.ls .Lcaller_addr_invalid
{$endif cpullvm}
    ldur x0, [x0, #8]
   .Lcaller_addr_invalid:
  end;

{$define FPC_SYSTEM_HAS_GET_CALLER_FRAME}
function get_caller_frame(framebp:pointer;addr:pointer=nil):pointer;assembler; nostackframe;
  asm
    cbz x0, .Lcaller_addr_invalid
    ldur x0, [x0]
   .Lcaller_addr_invalid:
  end;


{$define FPC_SYSTEM_HAS_SPTR}
Function Sptr : Pointer;assembler; nostackframe;
  asm
    mov x0, sp
  end;


{****************************************************************************
                                 Str()
****************************************************************************}

{ int_str: generic implementation is used for now }


{****************************************************************************
                             Multithreading
****************************************************************************}

{ perform a thread-safe inc/dec }

{****************************************************************************
                              Memory blocks
****************************************************************************}

{ These use the vector registers, which every AArch64 processor that runs a
  hosted system has. They only touch bytes that belong to the arguments, except
  for IndexByte and IndexWord, which read whole aligned blocks of 16 bytes and
  therefore never touch another memory page. }

{$ifndef FPC_SYSTEM_HAS_MOVE}
{$define FPC_SYSTEM_HAS_MOVE}
procedure Move(const source;var dest;count:SizeInt);[public, alias: 'FPC_MOVE']; assembler; nostackframe;
{ x0 = source, x1 = dest, x2 = count. Everything up to 128 bytes is loaded before the first store, so overlaps don't matter. }
asm
  cmp x2, #16
  b.gt .LMoveOver16
  cmp x2, #8
  b.lt .LMoveUnder8
  add x3, x0, x2
  add x4, x1, x2
  ldr x5, [x0]
  ldur x6, [x3, #-8]
  str x5, [x1]
  stur x6, [x4, #-8]
  ret
.LMoveUnder8:
  cmp x2, #4
  b.lt .LMoveUnder4
  add x3, x0, x2
  add x4, x1, x2
  ldr w5, [x0]
  ldur w6, [x3, #-4]
  str w5, [x1]
  stur w6, [x4, #-4]
  ret
.LMoveUnder4:
  cmp x2, #0
  b.le .LMoveNothing
  // first, middle and last byte
  lsr x3, x2, #1
  sub x4, x2, #1
  ldrb w5, [x0]
  ldrb w6, [x0, x3]
  ldrb w7, [x0, x4]
  strb w5, [x1]
  strb w6, [x1, x3]
  strb w7, [x1, x4]
.LMoveNothing:
  ret

.LMoveOver16:
  add x3, x0, x2
  add x4, x1, x2
  cmp x2, #32
  b.gt .LMoveOver32
  ldr q0, [x0]
  ldur q1, [x3, #-16]
  str q0, [x1]
  stur q1, [x4, #-16]
  ret
.LMoveOver32:
  cmp x2, #64
  b.gt .LMoveOver64
  ldp q0, q1, [x0]
  ldp q2, q3, [x3, #-32]
  stp q0, q1, [x1]
  stp q2, q3, [x4, #-32]
  ret
.LMoveOver64:
  // the last 64 bytes, or with a backward move the first
  cmp x2, #128
  b.gt .LMoveOver128
  ldp q0, q1, [x0]
  ldp q2, q3, [x0, #32]
  ldp q4, q5, [x3, #-64]
  ldp q6, q7, [x3, #-32]
  stp q0, q1, [x1]
  stp q2, q3, [x1, #32]
  stp q4, q5, [x4, #-64]
  stp q6, q7, [x4, #-32]
  ret

.LMoveOver128:
  sub x5, x1, x0
  cbz x5, .LMoveNothing
  cmp x5, x2
  b.lo .LMoveBackward
  // x6 = bytes up to the next multiple of 16 in dest, 1 to 16; these are stored separately
  and x6, x1, #15
  mov x7, #16
  sub x6, x7, x6
  ldr q16, [x0]
  ldp q4, q5, [x3, #-64]
  ldp q6, q7, [x3, #-32]
  add x0, x0, x6
  add x7, x1, x6
  sub x2, x2, x6
  sub x2, x2, #64
  ldp q0, q1, [x0]
  ldp q2, q3, [x0, #32]
  str q16, [x1]
.LMoveForwardLoop:
  subs x2, x2, #64
  stp q0, q1, [x7]
  stp q2, q3, [x7, #32]
  b.le .LMoveForwardDone
  ldp q0, q1, [x0, #64]
  ldp q2, q3, [x0, #96]
  add x0, x0, #64
  add x7, x7, #64
  b .LMoveForwardLoop
.LMoveForwardDone:
  stp q4, q5, [x4, #-64]
  stp q6, q7, [x4, #-32]
  ret

.LMoveBackward:
  and x6, x4, #15
  ldur q16, [x3, #-16]
  ldp q4, q5, [x0]
  ldp q6, q7, [x0, #32]
  sub x3, x3, x6
  sub x7, x4, x6
  sub x2, x2, x6
  sub x2, x2, #64
  ldp q0, q1, [x3, #-64]
  ldp q2, q3, [x3, #-32]
  stur q16, [x4, #-16]
.LMoveBackwardLoop:
  subs x2, x2, #64
  stp q0, q1, [x7, #-64]
  stp q2, q3, [x7, #-32]
  b.le .LMoveBackwardDone
  ldp q0, q1, [x3, #-128]
  ldp q2, q3, [x3, #-96]
  sub x3, x3, #64
  sub x7, x7, #64
  b .LMoveBackwardLoop
.LMoveBackwardDone:
  stp q4, q5, [x1]
  stp q6, q7, [x1, #32]
end;
{$endif FPC_SYSTEM_HAS_MOVE}


{$ifndef FPC_SYSTEM_HAS_FILLCHAR}
{$define FPC_SYSTEM_HAS_FILLCHAR}
Procedure FillChar(var x;count:SizeInt;value:byte); assembler; nostackframe;
{ x0 = x, x1 = count, w2 = value }
asm
  add x3, x0, x1
  dup v0.16b, w2
  cmp x1, #16
  b.lt .LFillUnder16
  str q0, [x0]
  stur q0, [x3, #-16]
  cmp x1, #32
  b.le .LFillDone
  stur q0, [x3, #-32]
  str q0, [x0, #16]
  cmp x1, #64
  b.le .LFillDone
  // the first 32 and the last 64 bytes separately, the rest at multiples of 32
  stp q0, q0, [x3, #-64]
  add x4, x0, #32
  and x4, x4, #-32
  sub x5, x3, #64
.LFillLoop:
  cmp x4, x5
  b.hs .LFillDone
  stp q0, q0, [x4]
  stp q0, q0, [x4, #32]
  add x4, x4, #64
  b .LFillLoop
.LFillUnder16:
  fmov x4, d0
  cmp x1, #8
  b.lt .LFillUnder8
  str x4, [x0]
  stur x4, [x3, #-8]
  ret
.LFillUnder8:
  cmp x1, #4
  b.lt .LFillUnder4
  str w4, [x0]
  stur w4, [x3, #-4]
  ret
.LFillUnder4:
  cmp x1, #0
  b.le .LFillDone
  lsr x5, x1, #1
  strb w4, [x0]
  strb w4, [x0, x5]
  sturb w4, [x3, #-1]
.LFillDone:
end;
{$endif FPC_SYSTEM_HAS_FILLCHAR}


{$ifndef FPC_SYSTEM_HAS_FILLWORD}
{$define FPC_SYSTEM_HAS_FILLWORD}
Procedure FillWord(var x;count:SizeInt;value:word); assembler; nostackframe;
{ x0 = x, x1 = count, w2 = value }
asm
  cmp x1, #0
  b.le .LFillWordDone
  lsl x1, x1, #1
  add x3, x0, x1
  cmp x1, #16
  b.lt .LFillWordSmall
  dup v0.8h, w2
  cmp x1, #64
  b.lt .LFillWordMedium
  // 64 bytes at a time, the last 64 bytes overlap
  sub x4, x3, #64
.LFillWordLoop:
  stp q0, q0, [x0]
  stp q0, q0, [x0, #32]
  add x0, x0, #64
  cmp x0, x4
  b.lo .LFillWordLoop
  stp q0, q0, [x4]
  stp q0, q0, [x4, #32]
  ret
.LFillWordMedium:
  str q0, [x0]
  stur q0, [x3, #-16]
  cmp x1, #32
  b.le .LFillWordDone
  str q0, [x0, #16]
  stur q0, [x3, #-32]
  ret
.LFillWordSmall:
  strh w2, [x0]
  add x0, x0, #2
  cmp x0, x3
  b.lo .LFillWordSmall
.LFillWordDone:
end;
{$endif FPC_SYSTEM_HAS_FILLWORD}


{$ifndef FPC_SYSTEM_HAS_FILLDWORD}
{$define FPC_SYSTEM_HAS_FILLDWORD}
Procedure FillDWord(var x;count:SizeInt;value:dword); assembler; nostackframe;
{ x0 = x, x1 = count, w2 = value }
asm
  cmp x1, #0
  b.le .LFillDWordDone
  lsl x1, x1, #2
  add x3, x0, x1
  cmp x1, #16
  b.lt .LFillDWordSmall
  dup v0.4s, w2
  cmp x1, #64
  b.lt .LFillDWordMedium
  // 64 bytes at a time, the last 64 bytes overlap
  sub x4, x3, #64
.LFillDWordLoop:
  stp q0, q0, [x0]
  stp q0, q0, [x0, #32]
  add x0, x0, #64
  cmp x0, x4
  b.lo .LFillDWordLoop
  stp q0, q0, [x4]
  stp q0, q0, [x4, #32]
  ret
.LFillDWordMedium:
  str q0, [x0]
  stur q0, [x3, #-16]
  cmp x1, #32
  b.le .LFillDWordDone
  str q0, [x0, #16]
  stur q0, [x3, #-32]
  ret
.LFillDWordSmall:
  // 1 to 3 values: the first, the last and the one in the middle
  lsr x4, x1, #3
  str w2, [x0]
  str w2, [x0, x4, lsl #2]
  stur w2, [x3, #-4]
.LFillDWordDone:
end;
{$endif FPC_SYSTEM_HAS_FILLDWORD}


{$ifndef FPC_SYSTEM_HAS_FILLQWORD}
{$define FPC_SYSTEM_HAS_FILLQWORD}
Procedure FillQWord(var x;count:SizeInt;value:qword); assembler; nostackframe;
{ x0 = x, x1 = count, x2 = value }
asm
  cmp x1, #0
  b.le .LFillQWordDone
  lsl x1, x1, #3
  add x3, x0, x1
  cmp x1, #16
  b.lt .LFillQWordSmall
  dup v0.2d, x2
  cmp x1, #64
  b.lt .LFillQWordMedium
  // 64 bytes at a time, the last 64 bytes overlap
  sub x4, x3, #64
.LFillQWordLoop:
  stp q0, q0, [x0]
  stp q0, q0, [x0, #32]
  add x0, x0, #64
  cmp x0, x4
  b.lo .LFillQWordLoop
  stp q0, q0, [x4]
  stp q0, q0, [x4, #32]
  ret
.LFillQWordMedium:
  str q0, [x0]
  stur q0, [x3, #-16]
  cmp x1, #32
  b.le .LFillQWordDone
  str q0, [x0, #16]
  stur q0, [x3, #-32]
  ret
.LFillQWordSmall:
  str x2, [x0]
.LFillQWordDone:
end;
{$endif FPC_SYSTEM_HAS_FILLQWORD}


{$ifndef FPC_SYSTEM_HAS_INDEXBYTE}
{$define FPC_SYSTEM_HAS_INDEXBYTE}
function IndexByte(Const buf;len:SizeInt;b:byte):SizeInt; assembler; nostackframe;
{ x0 = buf, x1 = len (no limit if negative, so it is compared as unsigned), w2 = b }
asm
  cbz x1, .LIndexByteNone
  dup v0.16b, w2
  and x3, x0, #-16
  ldr q1, [x3]
  cmeq v1.16b, v1.16b, v0.16b
  // 4 bits for each byte
  shrn v1.8b, v1.8h, #4
  fmov x4, d1
  // x5 = bytes in the block before buf
  and x5, x0, #15
  lsl x6, x5, #2
  lsr x4, x4, x6
  cbz x4, .LIndexByteAligned
  rbit x4, x4
  clz x4, x4
  lsr x0, x4, #2
  cmp x0, x1
  b.hs .LIndexByteNone
  ret
.LIndexByteAligned:
  // x5 = index of the next block
  mov x6, #16
  sub x5, x6, x5
.LIndexByteLoop:
  cmp x5, x1
  b.hs .LIndexByteNone
  add x3, x3, #16
  // from a multiple of 64, 64 bytes at a time
  tst x3, #63
  b.eq .LIndexByte64
  ldr q1, [x3]
  cmeq v1.16b, v1.16b, v0.16b
  shrn v2.8b, v1.8h, #4
  fmov x4, d2
  cbnz x4, .LIndexByteFound
  add x5, x5, #16
  b .LIndexByteLoop
.LIndexByte64:
  ldp q1, q2, [x3]
  ldp q3, q4, [x3, #32]
  cmeq v1.16b, v1.16b, v0.16b
  cmeq v2.16b, v2.16b, v0.16b
  cmeq v3.16b, v3.16b, v0.16b
  cmeq v4.16b, v4.16b, v0.16b
  orr v5.16b, v1.16b, v2.16b
  orr v6.16b, v3.16b, v4.16b
  orr v5.16b, v5.16b, v6.16b
  umaxp v5.16b, v5.16b, v5.16b
  fmov x4, d5
  cbnz x4, .LIndexByteIn64
  add x5, x5, #64
  add x3, x3, #64
  cmp x5, x1
  b.lo .LIndexByte64
.LIndexByteNone:
  mov x0, #-1
  ret
.LIndexByteIn64:
  // which of the four blocks
  shrn v1.8b, v1.8h, #4
  fmov x4, d1
  cbnz x4, .LIndexByteFound
  add x5, x5, #16
  shrn v2.8b, v2.8h, #4
  fmov x4, d2
  cbnz x4, .LIndexByteFound
  add x5, x5, #16
  shrn v3.8b, v3.8h, #4
  fmov x4, d3
  cbnz x4, .LIndexByteFound
  add x5, x5, #16
  shrn v4.8b, v4.8h, #4
  fmov x4, d4
.LIndexByteFound:
  rbit x4, x4
  clz x4, x4
  add x0, x5, x4, lsr #2
  cmp x0, x1
  b.hs .LIndexByteNone
end;
{$endif FPC_SYSTEM_HAS_INDEXBYTE}


{$ifndef FPC_SYSTEM_HAS_INDEXWORD}
{$define FPC_SYSTEM_HAS_INDEXWORD}
function IndexWord(Const buf;len:SizeInt;b:word):SizeInt; assembler; nostackframe;
{ x0 = buf, x1 = len in words (no limit if negative), w2 = b }
asm
  cbz x1, .LIndexWordNone
  tbnz x0, #0, .LIndexWordOdd
  dup v0.8h, w2
  and x3, x0, #-16
  ldr q1, [x3]
  cmeq v1.8h, v1.8h, v0.8h
  // 8 bits for each word
  xtn v1.8b, v1.8h
  fmov x4, d1
  and x5, x0, #15
  lsl x6, x5, #2
  lsr x4, x4, x6
  cbz x4, .LIndexWordAligned
  rbit x4, x4
  clz x4, x4
  lsr x0, x4, #3
  cmp x0, x1
  b.hs .LIndexWordNone
  ret
.LIndexWordAligned:
  // x5 = index of the next block
  mov x6, #16
  sub x5, x6, x5
  lsr x5, x5, #1
.LIndexWordLoop:
  cmp x5, x1
  b.hs .LIndexWordNone
  add x3, x3, #16
  tst x3, #63
  b.eq .LIndexWord64
  ldr q1, [x3]
  cmeq v1.8h, v1.8h, v0.8h
  xtn v2.8b, v1.8h
  fmov x4, d2
  cbnz x4, .LIndexWordFound
  add x5, x5, #8
  b .LIndexWordLoop
.LIndexWord64:
  ldp q1, q2, [x3]
  ldp q3, q4, [x3, #32]
  cmeq v1.8h, v1.8h, v0.8h
  cmeq v2.8h, v2.8h, v0.8h
  cmeq v3.8h, v3.8h, v0.8h
  cmeq v4.8h, v4.8h, v0.8h
  orr v5.16b, v1.16b, v2.16b
  orr v6.16b, v3.16b, v4.16b
  orr v5.16b, v5.16b, v6.16b
  umaxp v5.16b, v5.16b, v5.16b
  fmov x4, d5
  cbnz x4, .LIndexWordIn64
  add x5, x5, #32
  add x3, x3, #64
  cmp x5, x1
  b.lo .LIndexWord64
.LIndexWordNone:
  mov x0, #-1
  ret
.LIndexWordIn64:
  xtn v1.8b, v1.8h
  fmov x4, d1
  cbnz x4, .LIndexWordFound
  add x5, x5, #8
  xtn v2.8b, v2.8h
  fmov x4, d2
  cbnz x4, .LIndexWordFound
  add x5, x5, #8
  xtn v3.8b, v3.8h
  fmov x4, d3
  cbnz x4, .LIndexWordFound
  add x5, x5, #8
  xtn v4.8b, v4.8h
  fmov x4, d4
.LIndexWordFound:
  rbit x4, x4
  clz x4, x4
  add x0, x5, x4, lsr #3
  cmp x0, x1
  b.hs .LIndexWordNone
  ret
.LIndexWordOdd:
  // words at odd addresses
  mov x5, #0
  and w2, w2, #0xffff
.LIndexWordOddLoop:
  ldrh w4, [x0], #2
  cmp w4, w2
  b.eq .LIndexWordOddFound
  add x5, x5, #1
  cmp x5, x1
  b.lo .LIndexWordOddLoop
  mov x0, #-1
  ret
.LIndexWordOddFound:
  mov x0, x5
end;
{$endif FPC_SYSTEM_HAS_INDEXWORD}


{$ifndef FPC_SYSTEM_HAS_COMPAREBYTE}
{$define FPC_SYSTEM_HAS_COMPAREBYTE}
function CompareByte(Const buf1,buf2;len:SizeInt):SizeInt; assembler; nostackframe;
{ x0 = buf1, x1 = buf2, x2 = len }
asm
  cmp x2, #16
  b.lt .LCompareByteUnder16
  // x2 = start of the last 16 bytes, which can overlap the block before them
  sub x2, x2, #16
  cmp x2, #16
  b.ls .LCompareByteUpTo32
  mov x3, #0
.LCompareByteLoop:
  ldr q0, [x0, x3]
  ldr q1, [x1, x3]
  cmeq v2.16b, v0.16b, v1.16b
  uminp v2.16b, v2.16b, v2.16b
  fmov x4, d2
  cmn x4, #1
  b.ne .LCompareByteDiffer
  cmp x3, x2
  b.hs .LCompareByteEqual
  add x3, x3, #16
.LCompareByteNext:
  // 64 bytes at a time while there are that many
  sub x5, x2, x3
  cmp x5, #48
  b.ge .LCompareByte64
  cmp x3, x2
  csel x3, x3, x2, lo
  b .LCompareByteLoop
.LCompareByte64:
  add x6, x0, x3
  add x7, x1, x3
  ldp q0, q1, [x6]
  ldp q2, q3, [x6, #32]
  ldp q4, q5, [x7]
  ldp q6, q7, [x7, #32]
  eor v0.16b, v0.16b, v4.16b
  eor v1.16b, v1.16b, v5.16b
  eor v2.16b, v2.16b, v6.16b
  eor v3.16b, v3.16b, v7.16b
  orr v0.16b, v0.16b, v1.16b
  orr v2.16b, v2.16b, v3.16b
  orr v0.16b, v0.16b, v2.16b
  umaxp v0.16b, v0.16b, v0.16b
  fmov x4, d0
  // the other loop finds out where the difference is
  cbnz x4, .LCompareByteLoop
  add x3, x3, #64
  b .LCompareByteNext
.LCompareByteUpTo32:
  ldr q0, [x0]
  ldr q1, [x1]
  ldr q2, [x0, x2]
  ldr q3, [x1, x2]
  eor v4.16b, v0.16b, v1.16b
  eor v5.16b, v2.16b, v3.16b
  orr v5.16b, v4.16b, v5.16b
  umaxp v5.16b, v5.16b, v5.16b
  fmov x4, d5
  cbz x4, .LCompareByteEqual
  umaxp v4.16b, v4.16b, v4.16b
  fmov x4, d4
  cbnz x4, .LCompareByteDiffer
  // the difference is in the last 16 bytes
  mov v0.16b, v2.16b
  mov v1.16b, v3.16b
.LCompareByteDiffer:
  // compare the first 8 bytes that differ as one big-endian number
  fmov x4, d0
  fmov x5, d1
  cmp x4, x5
  b.ne .LCompareByteNumbers
  umov x4, v0.d[1]
  umov x5, v1.d[1]
.LCompareByteNumbers:
  rev x4, x4
  rev x5, x5
  cmp x4, x5
  cset x0, hi
  csinv x0, x0, xzr, hs
  ret
.LCompareByteUnder16:
  cmp x2, #8
  b.lt .LCompareByteUnder8
  ldr x4, [x0]
  ldr x5, [x1]
  cmp x4, x5
  b.ne .LCompareByteNumbers
  sub x2, x2, #8
  ldr x4, [x0, x2]
  ldr x5, [x1, x2]
  b .LCompareByteNumbers
.LCompareByteUnder8:
  cmp x2, #4
  b.lt .LCompareByteUnder4
  sub x2, x2, #4
  ldr w4, [x0]
  ldr w6, [x0, x2]
  ldr w5, [x1]
  ldr w7, [x1, x2]
  orr x4, x4, x6, lsl #32
  orr x5, x5, x7, lsl #32
  b .LCompareByteNumbers
.LCompareByteUnder4:
  tbnz x2, #63, .LCompareByteOneByOne
  cbz x2, .LCompareByteEqual
.LCompareByteOneByOne:
  // at most three bytes, or if len is negative until there is a difference
  ldrb w4, [x0], #1
  ldrb w5, [x1], #1
  subs x4, x4, x5
  b.ne .LCompareByteResult
  subs x2, x2, #1
  b.ne .LCompareByteOneByOne
.LCompareByteEqual:
  mov x0, #0
  ret
.LCompareByteResult:
  mov x0, x4
end;
{$endif FPC_SYSTEM_HAS_COMPAREBYTE}


{$ifndef FPC_SYSTEM_HAS_COMPAREWORD}
{$define FPC_SYSTEM_HAS_COMPAREWORD}
function CompareWord(Const buf1,buf2;len:SizeInt):SizeInt; assembler; nostackframe;
{ x0 = buf1, x1 = buf2, x2 = len in words }
asm
  cmp x2, #8
  b.lt .LCompareWordOneByOne
  // x2 = start of the last 8 words in bytes
  sub x2, x2, #8
  lsl x2, x2, #1
  mov x3, #0
.LCompareWordLoop:
  ldr q0, [x0, x3]
  ldr q1, [x1, x3]
  cmeq v2.8h, v0.8h, v1.8h
  uminp v3.16b, v2.16b, v2.16b
  fmov x4, d3
  cmn x4, #1
  b.ne .LCompareWordDiffer
  cmp x3, x2
  b.hs .LCompareWordEqual
  add x3, x3, #16
.LCompareWordNext:
  // 64 bytes at a time while there are that many
  sub x5, x2, x3
  cmp x5, #48
  b.ge .LCompareWord64
  cmp x3, x2
  csel x3, x3, x2, lo
  b .LCompareWordLoop
.LCompareWord64:
  add x6, x0, x3
  add x7, x1, x3
  ldp q0, q1, [x6]
  ldp q2, q3, [x6, #32]
  ldp q4, q5, [x7]
  ldp q6, q7, [x7, #32]
  eor v0.16b, v0.16b, v4.16b
  eor v1.16b, v1.16b, v5.16b
  eor v2.16b, v2.16b, v6.16b
  eor v3.16b, v3.16b, v7.16b
  orr v0.16b, v0.16b, v1.16b
  orr v2.16b, v2.16b, v3.16b
  orr v0.16b, v0.16b, v2.16b
  umaxp v0.16b, v0.16b, v0.16b
  fmov x4, d0
  // the other loop finds out where the difference is
  cbnz x4, .LCompareWordLoop
  add x3, x3, #64
  b .LCompareWordNext
.LCompareWordDiffer:
  xtn v2.8b, v2.8h
  fmov x4, d2
  mvn x4, x4
  rbit x4, x4
  clz x4, x4
  add x3, x3, x4, lsr #2
  ldrh w4, [x0, x3]
  ldrh w5, [x1, x3]
  b .LCompareWordResult
.LCompareWordOneByOne:
  // at most seven words, or if len is negative until there is a difference
  cbz x2, .LCompareWordEqual
.LCompareWordOneLoop:
  ldrh w4, [x0], #2
  ldrh w5, [x1], #2
  cmp w4, w5
  b.ne .LCompareWordResult
  subs x2, x2, #1
  b.ne .LCompareWordOneLoop
.LCompareWordEqual:
  mov x0, #0
  ret
.LCompareWordResult:
  cmp w4, w5
  cset x0, hi
  csinv x0, x0, xzr, hs
end;
{$endif FPC_SYSTEM_HAS_COMPAREWORD}


{ The first index below count at which first is found, with last distance elements after it, or -1. Used to
  look for a text by its first and its last character at the same time. }
function IndexBytePair(p: Pointer; count, distance: SizeInt; first, last: byte): SizeInt; assembler; nostackframe;
// x0 = p, x1 = count, x2 = distance, w3 = first, w4 = last; x5 = index, x6 = p+distance
asm
  add x6, x0, x2
  mov x5, #0
  subs x7, x1, #16
  b.lt .LIndexBytePairOneByOne
  dup v2.16b, w3
  dup v3.16b, w4
.LIndexBytePairLoop:
  ldr q0, [x0, x5]
  ldr q1, [x6, x5]
  cmeq v0.16b, v0.16b, v2.16b
  cmeq v1.16b, v1.16b, v3.16b
  and v1.16b, v1.16b, v0.16b
  shrn v1.8b, v1.8h, #4
  fmov x8, d1
  cbnz x8, .LIndexBytePairFound
  cmp x5, x7
  b.hs .LIndexBytePairNone
  // the last block can overlap the one before
  add x5, x5, #16
.LIndexBytePairNext:
  // 64 bytes at a time while there are that many
  sub x8, x7, x5
  cmp x8, #48
  b.ge .LIndexBytePair64
  cmp x5, x7
  csel x5, x5, x7, lo
  b .LIndexBytePairLoop
.LIndexBytePair64:
  add x8, x0, x5
  add x9, x6, x5
  ldp q4, q5, [x8]
  ldp q6, q7, [x8, #32]
  ldp q16, q17, [x9]
  ldp q18, q19, [x9, #32]
  cmeq v4.16b, v4.16b, v2.16b
  cmeq v5.16b, v5.16b, v2.16b
  cmeq v6.16b, v6.16b, v2.16b
  cmeq v7.16b, v7.16b, v2.16b
  cmeq v16.16b, v16.16b, v3.16b
  cmeq v17.16b, v17.16b, v3.16b
  cmeq v18.16b, v18.16b, v3.16b
  cmeq v19.16b, v19.16b, v3.16b
  and v4.16b, v4.16b, v16.16b
  and v5.16b, v5.16b, v17.16b
  and v6.16b, v6.16b, v18.16b
  and v7.16b, v7.16b, v19.16b
  orr v4.16b, v4.16b, v5.16b
  orr v6.16b, v6.16b, v7.16b
  orr v4.16b, v4.16b, v6.16b
  umaxp v4.16b, v4.16b, v4.16b
  fmov x8, d4
  // the other loop finds out where it is
  cbnz x8, .LIndexBytePairLoop
  add x5, x5, #64
  b .LIndexBytePairNext
.LIndexBytePairFound:
  rbit x8, x8
  clz x8, x8
  add x0, x5, x8, lsr #2
  ret
.LIndexBytePairOneByOne:
  cmp x5, x1
  b.ge .LIndexBytePairNone
  ldrb w7, [x0, x5]
  ldrb w8, [x6, x5]
  cmp w7, w3
  ccmp w8, w4, #0, eq
  b.eq .LIndexBytePairFoundOne
  add x5, x5, #1
  b .LIndexBytePairOneByOne
.LIndexBytePairFoundOne:
  mov x0, x5
  ret
.LIndexBytePairNone:
  mov x0, #-1
end;

function IndexWordPair(p: Pointer; count, distance: SizeInt; first, last: word): SizeInt; assembler; nostackframe;
// x0 = p, x1 = count, x2 = distance, w3 = first, w4 = last; x5 = index, x6 = p+distance
asm
  lsl x2, x2, #1
  add x6, x0, x2
  mov x5, #0
  subs x7, x1, #8
  b.lt .LIndexWordPairOneByOne
  dup v2.8h, w3
  dup v3.8h, w4
.LIndexWordPairLoop:
  add x8, x0, x5, lsl #1
  add x9, x6, x5, lsl #1
  ldr q0, [x8]
  ldr q1, [x9]
  cmeq v0.8h, v0.8h, v2.8h
  cmeq v1.8h, v1.8h, v3.8h
  and v1.16b, v1.16b, v0.16b
  xtn v1.8b, v1.8h
  fmov x8, d1
  cbnz x8, .LIndexWordPairFound
  cmp x5, x7
  b.hs .LIndexWordPairNone
  // the last block can overlap the one before
  add x5, x5, #8
.LIndexWordPairNext:
  // 64 bytes at a time while there are that many
  sub x8, x7, x5
  cmp x8, #24
  b.ge .LIndexWordPair64
  cmp x5, x7
  csel x5, x5, x7, lo
  b .LIndexWordPairLoop
.LIndexWordPair64:
  add x8, x0, x5, lsl #1
  add x9, x6, x5, lsl #1
  ldp q4, q5, [x8]
  ldp q6, q7, [x8, #32]
  ldp q16, q17, [x9]
  ldp q18, q19, [x9, #32]
  cmeq v4.8h, v4.8h, v2.8h
  cmeq v5.8h, v5.8h, v2.8h
  cmeq v6.8h, v6.8h, v2.8h
  cmeq v7.8h, v7.8h, v2.8h
  cmeq v16.8h, v16.8h, v3.8h
  cmeq v17.8h, v17.8h, v3.8h
  cmeq v18.8h, v18.8h, v3.8h
  cmeq v19.8h, v19.8h, v3.8h
  and v4.16b, v4.16b, v16.16b
  and v5.16b, v5.16b, v17.16b
  and v6.16b, v6.16b, v18.16b
  and v7.16b, v7.16b, v19.16b
  orr v4.16b, v4.16b, v5.16b
  orr v6.16b, v6.16b, v7.16b
  orr v4.16b, v4.16b, v6.16b
  umaxp v4.16b, v4.16b, v4.16b
  fmov x8, d4
  // the other loop finds out where it is
  cbnz x8, .LIndexWordPairLoop
  add x5, x5, #32
  b .LIndexWordPairNext
.LIndexWordPairFound:
  rbit x8, x8
  clz x8, x8
  add x0, x5, x8, lsr #3
  ret
.LIndexWordPairOneByOne:
  cmp x5, x1
  b.ge .LIndexWordPairNone
  ldrh w7, [x0, x5, lsl #1]
  ldrh w8, [x6, x5, lsl #1]
  cmp w7, w3
  ccmp w8, w4, #0, eq
  b.eq .LIndexWordPairFoundOne
  add x5, x5, #1
  b .LIndexWordPairOneByOne
.LIndexWordPairFoundOne:
  mov x0, x5
  ret
.LIndexWordPairNone:
  mov x0, #-1
end;


{$ifndef FPC_SYSTEM_HAS_MEMPOS_PBYTE}
{$define FPC_SYSTEM_HAS_MEMPOS_PBYTE}
function MemPos(needle:PByte;nNeedle:SizeUint;haystack:PByte;nHaystack:SizeUint):SizeInt;
var
  d,count : SizeInt;
begin
  result:=-1;
  if SizeUint(nNeedle-1)>=nHaystack then { (nNeedle = 0) or (nNeedle > nHaystack) }
    exit;
  if nNeedle=1 then
    exit(IndexByte(haystack^,nHaystack,needle^));
  count:=nHaystack-nNeedle+1;
  result:=0;
  while result<count do
    begin
      d:=IndexBytePair(haystack+result,count-result,nNeedle-1,needle[0],needle[nNeedle-1]);
      if d<0 then
        break;
      inc(result,d);
      if (nNeedle=2) or (CompareByte(haystack[result+1],needle[1],nNeedle-2)=0) then
        exit;
      inc(result);
    end;
  result:=-1;
end;
{$endif FPC_SYSTEM_HAS_MEMPOS_PBYTE}


{$define FPC_HAS_POS_UNICODESTR_UNICODESTR}
Function Pos (Const Substr : UnicodeString; Const Source : UnicodeString; Offset: Sizeint = 1) : SizeInt;
var
  nsub,count,d : SizeInt;
  sub,src : PWord;
begin
  result:=0;
  nsub:=Length(Substr);
  count:=Length(Source)-nsub+1;
  if (nsub=0) or (Offset<=0) or (Offset>count) then
    exit;
  sub:=PWord(Pointer(Substr));
  src:=PWord(Pointer(Source));
  dec(Offset);
  if nsub=1 then
    begin
      d:=IndexWord(src[Offset],count-Offset,sub^);
      if d>=0 then
        result:=Offset+d+1;
      exit;
    end;
  while Offset<count do
    begin
      d:=IndexWordPair(src+Offset,count-Offset,nsub-1,sub[0],sub[nsub-1]);
      if d<0 then
        exit;
      inc(Offset,d);
      if (nsub=2) or (CompareWord(src[Offset+1],sub[1],nsub-2)=0) then
        exit(Offset+1);
      inc(Offset);
    end;
end;




{$define FPC_SYSTEM_HAS_DECLOCKED_LONGINT}
function declocked(var l : longint) : boolean;assembler;nostackframe;
  { input:  address of l in x0                                      }
  { output: boolean indicating whether l is zero after decrementing }
  asm
  {$ifdef CPUAARCH64_HAS_LSE}
    mov    w1,#-1
    ldadd  w1,w2,[x0]
    adds   w2,w2,w1
    cset   w0,eq
  {$else CPUAARCH64_HAS_LSE}
  .LDecLockedLoop:
    ldxr   w1,[x0]
    subs   w1,w1,#1
    stxr   w2,w1,[x0]
    cbnz   w2,.LDecLockedLoop
    cset   w0, eq
  {$endif CPUAARCH64_HAS_LSE}
  end;

{$define FPC_SYSTEM_HAS_INCLOCKED_LONGINT}
procedure inclocked(var l : longint);assembler;nostackframe;
  asm
  {$ifdef CPUAARCH64_HAS_LSE}
    mov    w1,#1
    ldadd  w1,w2,[x0]
  {$else CPUAARCH64_HAS_LSE}
  .LIncLockedLoop:
    ldxr   w1,[x0]
    add    w1,w1,#1
    stxr   w2,w1,[x0]
    cbnz   w2,.LIncLockedLoop
  {$endif CPUAARCH64_HAS_LSE}
  end;


{$define FPC_SYSTEM_HAS_DECLOCKED_INT64}
function declocked(var l : int64) : boolean;assembler;nostackframe;
  { input:  address of l in x0                                      }
  { output: boolean indicating whether l is zero after decrementing }
  asm
  {$ifdef CPUAARCH64_HAS_LSE}
    mov    x1,#-1
    ldadd  x1,x2,[x0]
    adds   x2,x2,x1
    cset   w0,eq
   {$else CPUAARCH64_HAS_LSE}
  .LDecLockedLoop:
    ldxr   x1,[x0]
    subs   x1,x1,#1
    stxr   w2,x1,[x0]
    cbnz   w2,.LDecLockedLoop
    cset   w0, eq
  {$endif CPUAARCH64_HAS_LSE}
  end;


{$define FPC_SYSTEM_HAS_INCLOCKED_INT64}
procedure inclocked(var l : int64);assembler;nostackframe;
  asm
  {$ifdef CPUAARCH64_HAS_LSE}
    mov    x1,#1
    ldadd  x1,x2,[x0]
  {$else CPUAARCH64_HAS_LSE}
  .LIncLockedLoop:
    ldxr   x1,[x0]
    add    x1,x1,#1
    stxr   w2,x1,[x0]
    cbnz   w2,.LIncLockedLoop
  {$endif CPUAARCH64_HAS_LSE}
  end;


{$ifdef VER3_2}
function InterLockedDecrement (var Target: longint) : longint; assembler; nostackframe;
{$else VER3_2}
{$define FPC_SYSTEM_HAS_ATOMIC_DEC_32}
function fpc_atomic_dec_32 (var Target: longint) : longint; assembler; nostackframe;
{$endif VER3_2}
  { input:  address of target in x0 }
  { output: target-1 in x0          }
  { side-effect: target := target-1 }
  asm
  {$ifdef CPUAARCH64_HAS_LSE}
    mov    w1,#-1
    ldadd  w1,w2,[x0]
    add    w0,w2,w1
  {$else CPUAARCH64_HAS_LSE}
  .LInterDecLockedLoop:
    ldxr   w1,[x0]
    subs   w1,w1,#1
    stxr   w2,w1,[x0]
    cbnz   w2,.LInterDecLockedLoop
    mov    w0,w1
  {$endif CPUAARCH64_HAS_LSE}
  end;


{$ifdef VER3_2}
function InterLockedIncrement (var Target: longint) : longint; assembler; nostackframe;
{$else VER3_2}
{$define FPC_SYSTEM_HAS_ATOMIC_INC_32}
function fpc_atomic_inc_32 (var Target: longint) : longint; assembler; nostackframe;
{$endif VER3_2}
  { input:  address of target in x0 }
  { output: target+1 in x0          }
  { side-effect: target := target+1 }
  asm
  {$ifdef CPUAARCH64_HAS_LSE}
    mov    w1,#1
    ldadd  w1,w2,[x0]
    add    w0,w2,w1
  {$else CPUAARCH64_HAS_LSE}
  .LInterIncLockedLoop:
    ldxr   w1,[x0]
    add    w1,w1,#1
    stxr   w2,w1,[x0]
    cbnz   w2,.LInterIncLockedLoop
    mov    w0,w1
  {$endif CPUAARCH64_HAS_LSE}
  end;


{$ifdef VER3_2}
function InterLockedExchange (var Target: longint;Source : longint) : longint; assembler; nostackframe;
{$else VER3_2}
{$define FPC_SYSTEM_HAS_ATOMIC_XCHG_32}
function fpc_atomic_xchg_32 (var Target: longint;Source : longint) : longint; assembler; nostackframe;
{$endif VER3_2}
  { input:  address of target in x0, source in w1 }
  { output: target in x0                          }
  { side-effect: target := source                 }
  asm
  {$ifdef CPUAARCH64_HAS_LSE}
    swp    w1,w0,[x0]
  {$else CPUAARCH64_HAS_LSE}
  .LInterLockedXchgLoop:
    ldxr   w2,[x0]
    stxr   w3,w1,[x0]
    cbnz   w3,.LInterLockedXchgLoop
    mov    w0,w2
  {$endif CPUAARCH64_HAS_LSE}
  end;


{$ifdef VER3_2}
function InterLockedExchangeAdd (var Target: longint;Source : longint) : longint; assembler; nostackframe;
{$else VER3_2}
{$define FPC_SYSTEM_HAS_ATOMIC_ADD_32}
function fpc_atomic_add_32 (var Target: longint;Value : longint) : longint; assembler; nostackframe;
{$endif VER3_2}
  asm
  {$ifdef CPUAARCH64_HAS_LSE}
    ldadd    w1,w0,[x0]
  {$else CPUAARCH64_HAS_LSE}
  .LInterLockedXchgAddLoop:
    ldxr   w2,[x0]
    add    w4,w2,w1
    stxr   w3,w4,[x0]
    cbnz   w3,.LInterLockedXchgAddLoop
    mov    w0,w2
  {$endif CPUAARCH64_HAS_LSE}
  end;


{$ifdef VER3_2}
function InterlockedCompareExchange(var Target: longint; NewValue: longint; Comperand: longint): longint; assembler; nostackframe;
{$else VER3_2}
{$define FPC_SYSTEM_HAS_ATOMIC_CMP_XCHG_32}
function fpc_atomic_cmp_xchg_32(var Target: longint; NewValue: longint; Comparand: longint): longint; assembler; nostackframe;
{$endif VER3_2}
  { input:  address of target in x0, newvalue in w1, comparand in w2 }
  { output: value stored in target before entry of the function      }
  { side-effect: NewValue stored in target if (target = comparand)   }
  asm
  {$ifdef CPUAARCH64_HAS_LSE}
    cas    w2,w1,[x0]
    mov    w0,w2
  {$else CPUAARCH64_HAS_LSE}
  .LInterlockedCompareExchangeLoop:
    ldxr   w3,[x0]
    cmp    w3,w2
    csel   w4,w1,w3,eq
    stxr   w5,w4,[x0]
    cbnz   w5,.LInterlockedCompareExchangeLoop
    mov    w0,w3
  {$endif CPUAARCH64_HAS_LSE}
  end;


{$ifdef VER3_2}
function InterLockedDecrement64 (var Target: int64) : int64; assembler; nostackframe;
{$else VER3_2}
{$define FPC_SYSTEM_HAS_ATOMIC_DEC_64}
function fpc_atomic_dec_64 (var Target: int64) : int64; assembler; nostackframe;
{$endif VER3_2}
  asm
  {$ifdef CPUAARCH64_HAS_LSE}
    mov    x1,#-1
    ldadd  x1,x2,[x0]
    add    x0,x2,x1
  {$else CPUAARCH64_HAS_LSE}
  .LInterDecLockedLoop:
    ldxr   x1,[x0]
    sub    x1,x1,#1
    stxr   w2,x1,[x0]
    cbnz   w2,.LInterDecLockedLoop
    mov    x0,x1
  {$endif CPUAARCH64_HAS_LSE}
  end;


{$ifdef VER3_2}
function InterLockedIncrement64 (var Target: int64) : int64; assembler; nostackframe;
{$else VER3_2}
{$define FPC_SYSTEM_HAS_ATOMIC_INC_64}
function fpc_atomic_inc_64 (var Target: int64) : int64; assembler; nostackframe;
{$endif VER3_2}
  asm
  {$ifdef CPUAARCH64_HAS_LSE}
    mov    x1,#1
    ldadd  x1,x2,[x0]
    add    x0,x2,x1
  {$else CPUAARCH64_HAS_LSE}
  .LInterIncLockedLoop:
    ldxr   x1,[x0]
    add    x1,x1,#1
    stxr   w2,x1,[x0]
    cbnz   w2,.LInterIncLockedLoop
    mov    x0,x1
  {$endif CPUAARCH64_HAS_LSE}
  end;


{$ifdef VER3_2}
function InterLockedExchange64 (var Target: int64;Source : int64) : int64; assembler; nostackframe;
{$else VER3_2}
{$define FPC_SYSTEM_HAS_ATOMIC_XCHG_64}
function fpc_atomic_xchg_64 (var Target: int64;Source : int64) : int64; assembler; nostackframe;
{$endif VER3_2}
  asm
  {$ifdef CPUAARCH64_HAS_LSE}
    swp    x1,x0,[x0]
  {$else CPUAARCH64_HAS_LSE}
  .LInterLockedXchgLoop:
    ldxr   x2,[x0]
    stxr   w3,x1,[x0]
    cbnz   w3,.LInterLockedXchgLoop
    mov    x0,x2
  {$endif CPUAARCH64_HAS_LSE}
  end;


{$ifdef VER3_2}
function InterLockedExchangeAdd64 (var Target: int64;Source : int64) : int64; assembler; nostackframe;
{$else VER3_2}
{$define FPC_SYSTEM_HAS_ATOMIC_ADD_64}
function fpc_atomic_add_64 (var Target: int64;Value : int64) : int64; assembler; nostackframe;
{$endif VER3_2}
  asm
  {$ifdef CPUAARCH64_HAS_LSE}
    ldadd    x1,x0,[x0]
  {$else CPUAARCH64_HAS_LSE}
  .LInterLockedXchgAddLoop:
    ldxr   x2,[x0]
    add    x4,x2,x1
    stxr   w3,x4,[x0]
    cbnz   w3,.LInterLockedXchgAddLoop
    mov    x0,x2
  {$endif CPUAARCH64_HAS_LSE}
  end;


{$ifdef VER3_2}
function InterLockedCompareExchange64(var Target: int64; NewValue, Comperand : int64): int64; assembler; nostackframe;
{$else VER3_2}
{$define FPC_SYSTEM_HAS_ATOMIC_CMP_XCHG_64}
function fpc_atomic_cmp_xchg_64 (var Target: int64; NewValue, Comparand : int64) : int64; [public, alias: 'FPC_ATOMIC_CMP_XCHG_64']; assembler; nostackframe;
{$endif VER3_2}
  asm
  {$ifdef CPUAARCH64_HAS_LSE}
    cas    x2,x1,[x0]
    mov    x0,x2
  {$else CPUAARCH64_HAS_LSE}
  .LInterlockedCompareExchangeLoop:
    ldxr   x3,[x0]
    cmp    x3,x2
    csel   x4,x1,x3,eq
    stxr   w5,x4,[x0]
    cbnz   w5,.LInterlockedCompareExchangeLoop
    mov    x0,x3
  {$endif CPUAARCH64_HAS_LSE}
  end;


{$ifndef FPC_SYSTEM_HAS_MEM_BARRIER}
{$define FPC_SYSTEM_HAS_MEM_BARRIER}
procedure ReadBarrier;assembler;nostackframe;{$ifdef SYSTEMINLINE}inline;{$endif}
  asm
    // { dmb ishld }
    dmb #9
  end;

procedure ReadDependencyBarrier;{$ifdef SYSTEMINLINE}inline;{$endif}
begin
  { reads imply barrier on earlier reads depended on }
end;

procedure ReadWriteBarrier;assembler;nostackframe;{$ifdef SYSTEMINLINE}inline;{$endif}
asm
  // { dmb ish }
  dmb #11
end;

procedure WriteBarrier;assembler;nostackframe;{$ifdef SYSTEMINLINE}inline;{$endif}
asm
  // { dmb ishst }
  dmb #10
end;

{$endif}


{****************************************************************************
                          Math Routines
****************************************************************************}

{$define FPC_SYSTEM_HAS_SWAPENDIAN}

function SwapEndian(const AValue: SmallInt): SmallInt; assembler; nostackframe;
asm
  rev16 w0, w0
end;


function SwapEndian(const AValue: Word): Word; assembler; nostackframe;
asm
  rev16 w0, w0
end;


function SwapEndian(const AValue: LongInt): LongInt; assembler; nostackframe;
asm
  rev32 x0, x0
end;


function SwapEndian(const AValue: DWord): DWord; assembler; nostackframe;
asm
  rev32 x0, x0
end;


function SwapEndian(const AValue: Int64): Int64; assembler; nostackframe;
asm
  rev x0, x0
end;


function SwapEndian(const AValue: QWord): QWord; assembler; nostackframe;
asm
  rev x0, x0
end;

{$define FPC_SYSTEM_HAS_UMUL64X64_128}
function UMul64x64_128(a,b: uint64; out rHi: uint64): uint64; assembler; nostackframe;
asm
  umulh x3,x0,x1
  mul x0,x0,x1
  str x3,[x2]
end;

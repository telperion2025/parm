{
   This file is part of the Free Pascal run time library.
   (c) 2008 by Jonas Maebe
   member of the Free Pascal development team.

   See the file COPYING.FPC, included in this distribution,
   for details about the copyright.

   Signalhandler for Darwin/arm

   This program is distributed in the hope that it will be useful,
   but WITHOUT ANY WARRANTY;without even the implied warranty of
   MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.
}


{$ifdef FPC_USE_PSABIEH}
{ Returns the start of the function containing the code address, or nil if it's
  not in a function with unwind information. }
function _Unwind_FindEnclosingFunction(addr: pointer): pointer; cdecl; external;

type
  { layout of the start of unw_context_t for AArch64 }
  tunw_context = record
    { x0-x28, fp, lr, sp, pc; same as in the signal context }
    gpr: array[0..32] of cuint64;
    ra_sign_state: cuint64;
    { d0-d31 }
    fpr: array[0..31] of double;
    reserved: array[0..7] of cuint64;
  end;
  { unw_cursor_t, much larger than currently needed in case it grows }
  tunw_cursor = array[0..255] of cuint64;

const
  UNW_REG_IP = -1;
  UNW_REG_SP = -2;
  UNW_ARM64_D0 = 64;

function unw_init_local(out cursor: tunw_cursor; var context: tunw_context): cint; cdecl; external;
function unw_step(var cursor: tunw_cursor): cint; cdecl; external;
function unw_get_reg(var cursor: tunw_cursor; reg: cint; out value: cuint64): cint; cdecl; external;
function unw_get_fpreg(var cursor: tunw_cursor; reg: cint; out value: double): cint; cdecl; external;


{ After a signal, the program is continued in HandleErrorAddrFrame. For the
  unwinder, this has to look like the code that triggered the signal called this
  routine, because it uses the return address to find the exception handler. }
procedure PrepareSignalUnwind(var aContext: mcontext_t);
  var
    lContext: tunw_context;
    lCursor: tunw_cursor;
    lCaller: pointer;
    lValue: cuint64;
    i: longint;
  begin
    { If the function that triggered the signal saved the link register, then the
      link register contains the return address of the last call by that same
      function, or it has been reused for something else. }
    lCaller:=_Unwind_FindEnclosingFunction(pointer(aContext.__ss.__lr-1));
    if not assigned(lCaller) or
       (lCaller=_Unwind_FindEnclosingFunction(pointer(aContext.__ss.__pc))) then
      begin
        { the unwinder looks up the return address - 1 }
        aContext.__ss.__lr:=aContext.__ss.__pc+4;
        exit;
      end;
    { Otherwise the link register still contains the return address of the
      function. Such a function did not call anything yet, so it cannot catch
      exceptions. Therefore pretend that its caller called HandleErrorAddrFrame,
      by restoring the state of that caller. }
    fillchar(lContext,sizeof(lContext),0);
    move(aContext.__ss,lContext.gpr,sizeof(lContext.gpr));
    for i:=low(lContext.fpr) to high(lContext.fpr) do
      lContext.fpr[i]:=pdouble(@aContext.__ns.__r[i])^;
    if (unw_init_local(lCursor,lContext)<>0) or
       (unw_step(lCursor)<=0) or
       (unw_get_reg(lCursor,UNW_REG_IP,lValue)<>0) then
      exit;
    aContext.__ss.__lr:=lValue;
    if unw_get_reg(lCursor,UNW_REG_SP,lValue)=0 then
      aContext.__ss.__sp:=lValue;
    if unw_get_reg(lCursor,29,lValue)=0 then
      aContext.__ss.__fp:=lValue;
    { callee-saved registers }
    for i:=19 to 28 do
      if unw_get_reg(lCursor,i,lValue)=0 then
        aContext.__ss.__r[i]:=lValue;
    for i:=8 to 15 do
      unw_get_fpreg(lCursor,UNW_ARM64_D0+i,pdouble(@aContext.__ns.__r[i])^);
  end;

{$endif FPC_USE_PSABIEH}

procedure SignalToRunerror(Sig: cint; info : PSigInfo; SigContext:PSigContext); public name '_FPC_DEFAULTSIGHANDLER'; cdecl;
var
  fpuexceptionflags: cardinal;
  res : word;
begin
  res:=0;
  case sig of
    SIGFPE :
      begin
        Case Info^.si_code Of
          FPE_FLTDIV : Res:=208;  { floating point divide by zero }
          FPE_INTDIV : Res:=200;  { integer divide by zero }
          FPE_FLTOVF : Res:=205;  { floating point overflow }
          FPE_FLTUND : Res:=206;  { floating point underflow }
          FPE_FLTRES,             { floating point inexact result }
          FPE_FLTINV : Res:=207;  { invalid floating point operation }
          Else
            Res:=207; {coprocessor error}
          SigContext^.uc_mcontext^.__ns.__fpsr:=SigContext^.uc_mcontext^.__ns.__fpsr and not(fpu_exception_mask shr fpu_exception_mask_to_status_mask_shift);
        end;
      end;
    SIGBUS:
        res:=214;
    SIGILL:
      begin
        { right now, macOS generates SIGILL signals for fpu exceptions on AArch64.
          Additionally, fpsr is 0 in the context when this happens. Fortunately,
          the esr is valid, so we can decode that one. }
        if (Info^.si_code=ILL_ILLTRP) and
           { Trapped AArch64 floating point exception }
           ((SigContext^.uc_mcontext^.__es.__esr and __ESR_EC_Mask)=__ESR_EC_TrappedAArch64_FloatingPoint) then
          begin
            { the FPU status bits in the ESR are valid }
            if (SigContext^.uc_mcontext^.__es.__esr and __ESR_ISS_TFV)<>0 then
              begin
                fpuexceptionflags:=(SigContext^.uc_mcontext^.__es.__esr shl fpu_exception_mask_to_status_mask_shift) and fpu_exception_mask;
                if (fpuexceptionflags and fpu_dze)<>0 then
                  res:=208
                else if (fpuexceptionflags and fpu_ofe)<>0 then
                  res:=205
                else if (fpuexceptionflags and fpu_ufe)<>0 then
                  res:=206
                else if (fpuexceptionflags and fpu_ioe)<>0 then
                  res:=207
                else if (fpuexceptionflags and fpu_ixe)<>0 then
                  res:=207
                else if (fpuexceptionflags and fpu_ide)<>0 then
                  res:=216
                else
                  { unknown FPU exception }
                  res:=207
              end
            else
              { unknown FPU exception }
              res:=207;
          end
        else
          res:=216;
        { for safety, always clear in case we had a SIGILL to prevent potential
          infinite trap loops, even if it can cause us to miss some FPU
          exceptions in case we process an actual illegal instruction }
        SigContext^.uc_mcontext^.__ns.__fpsr:=SigContext^.uc_mcontext^.__ns.__fpsr and not(fpu_exception_mask shr fpu_exception_mask_to_status_mask_shift);
      end;
    SIGSEGV :
        res:=216;
    SIGINT:
        res:=217;
    SIGQUIT:
        res:=233;
  end;
  {$ifdef FPC_USE_SIGPROCMASK}
   reenable_signal(sig);
  {$endif }

  { return to trampoline }
  if res <> 0 then
    begin
      SigContext^.uc_mcontext^.__ss.__r[0] := res;
      SigContext^.uc_mcontext^.__ss.__r[1] := SigContext^.uc_mcontext^.__ss.__pc;
      SigContext^.uc_mcontext^.__ss.__r[2] := SigContext^.uc_mcontext^.__ss.__fp;
{$ifdef FPC_USE_PSABIEH}
      PrepareSignalUnwind(SigContext^.uc_mcontext^);
{$endif FPC_USE_PSABIEH}
      pointer(SigContext^.uc_mcontext^.__ss.__pc) := @HandleErrorAddrFrame;
    end;
end;


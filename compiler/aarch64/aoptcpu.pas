{
    Copyright (c) 1998-2002 by Jonas Maebe, member of the Free Pascal
    Development Team

    This unit implements the ARM64 optimizer object

    This program is free software; you can redistribute it and/or modify
    it under the terms of the GNU General Public License as published by
    the Free Software Foundation; either version 2 of the License, or
    (at your option) any later version.

    This program is distributed in the hope that it will be useful,
    but WITHOUT ANY WARRANTY; without even the implied warranty of
    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
    GNU General Public License for more details.

    You should have received a copy of the GNU General Public License
    along with this program; if not, write to the Free Software
    Foundation, Inc., 675 Mass Ave, Cambridge, MA 02139, USA.

 ****************************************************************************
}

Unit aoptcpu;

{$i fpcdefs.inc}

{$ifdef EXTDEBUG}
{$define DEBUG_AOPTCPU}
{$endif EXTDEBUG}

Interface

    uses
      globtype, globals,
      cutils,
      cgbase, cpubase, aasmtai, aasmcpu,
      aopt, aoptcpub, aoptarm, aoptobj;

    Type
      TCpuAsmOptimizer = class(TARMAsmOptimizer)
        { uses the same constructor as TAopObj }
        function PrePeepHoleOptsCpu(var p: tai): boolean; override;
        function PeepHoleOptPass1Cpu(var p: tai): boolean; override;
        function PeepHoleOptPass2Cpu(var p: tai): boolean; override;
        function PostPeepHoleOptsCpu(var p: tai): boolean; override;
        procedure PostPeepHoleOpts; override;
        function RegLoadedWithNewValue(reg: tregister; hp: tai): boolean;override;
        function InstructionLoadsFromReg(const reg: TRegister; const hp: tai): boolean;override;
        function LookForPostindexedPattern(var p : tai) : boolean;
        function ForwardStoreToLoad(var p : tai) : boolean;
      public
        { With these routines, there's optimisation code that's general for all ARM platforms }
        function OptPass1LDR(var p: tai): Boolean; override;
        function OptPass1STR(var p: tai): Boolean; override;
      private
        function RemoveSuperfluousFMov(const p: tai; movp: tai; const optimizer: string): boolean;
        function OptPass1Shift(var p: tai): boolean;
        function OptPass1Data(var p: tai): boolean;
        function OptPass1MUL(var p: tai): boolean;
        function OptPass1FData(var p: tai): Boolean;
        function OptPass1STP(var p: tai): boolean;
        function OptPass1Mov(var p: tai): boolean;
        function OptPass1MOVZ(var p: tai): boolean;
        function OptPass1FMov(var p: tai): Boolean;
        function OptPass1MOVI(var p: tai): Boolean;
        function OptPass1B(var p: tai): boolean;
        function OptPass1SXTW(var p: tai): Boolean;

        function OptPass2CSEL(var p: tai): Boolean;
        function OptPass2B(var p: tai): Boolean;
        function OptPass2LDRSTR(var p: tai): boolean;
        function OptPass2MOV(var p: tai): Boolean;
        function RemoveMovBySwappingRegs(var p: tai): Boolean;

        function PostPeepholeOptAND(var p: tai): Boolean;
        function FlagsUsedAfterJump(jump: tai): boolean;
        function MergeCompareAndJump(jump: tai): boolean;
        function PostPeepholeOptMOV(var p: tai): boolean;
        function PostPeepholeOptLDR(var p: tai): boolean;
        function PostPeepholeOptUBFIZ(var p: tai): boolean;
        function PostPeepholeOptCMP(var p: tai): boolean;
        function PostPeepholeOptTST(var p: tai): Boolean;
        function PostPeepholeOptCall(var p: tai): Boolean;
        procedure DelayFrame;
        procedure SimplifyJumps;
      protected
        { Like UpdateUsedRegs, but ignores deallocations }
        class procedure UpdateIntRegsNoDealloc(var AUsedRegs: TAllUsedRegs; p: Tai); static;

        { Attempts to allocate a volatile integer register for use between p and hp,
          using AUsedRegs for the current register usage information.  Returns NR_NO
          if no free register could be found }
        function GetIntRegisterBetween(RegSize: TSubRegister; var AUsedRegs: TAllUsedRegs; p, hp: tai; DontAlloc: Boolean = False): TRegister;
      End;

Implementation

  uses
    systems,
    aasmbase,
    symconst,
    aoptbase,
    aoptutils,
    cgutils,
    procinfo,
    paramgr,
    aasmdata,
    verbose;

{$ifdef DEBUG_AOPTCPU}
    const
      SPeepholeOptimization: shortstring = 'Peephole Optimization: ';
{$else DEBUG_AOPTCPU}
    { Empty strings help the optimizer to remove string concatenations that won't
      ever appear to the user on release builds. [Kit] }
    const
      SPeepholeOptimization = '';
{$endif DEBUG_AOPTCPU}

      MAX_CSEL_INSTRUCTIONS = 8;
      MAX_CSEL_REGISTERS = 30;

    type
      TCSELTrackingState = (tsInvalid, tsSimple, tsDetour, tsBranching,
        tsDouble, tsDoubleBranchSame, tsDoubleBranchDifferent, tsDoubleSecondBranching,
        tsProcessed);

      { For OptPass2Jcc }
      TCSELTracking = object
      private
        CSELScore, ConstCount: LongInt;

        RegWrites: array[0..MAX_CSEL_INSTRUCTIONS*2 - 1] of TRegister;

        ConstRegs: array[0..MAX_CSEL_REGISTERS - 1] of TRegister;
        ConstVals: array[0..MAX_CSEL_REGISTERS - 1] of TCGInt;
        ConstSizes: array[0..MAX_CSEL_REGISTERS - 1] of TSubRegister; { May not match ConstRegs if one is shared over multiple CSELs. }
        ConstMovs: array[0..MAX_CSEL_REGISTERS - 1] of tai; { Location of initialisation instruction }

        ConstWriteSizes: array[0..first_int_imreg - 1] of TSubRegister; { Largest size of register written. }

        fOptimizer: TCpuAsmOptimizer;

        fLabel: TAsmSymbol;

        fInsertionPoint,
        fCondition,
        fInitialJump,
        fFirstMovBlock,
        fFirstMovBlockStop,
        fSecondJump,
        fThirdJump,
        fSecondMovBlock,
        fSecondMovBlockStop,
        fMidLabel,
        fEndLabel,
        fAllocationRange: tai;

        fState: TCSELTrackingState;

        function TryCSELConst(p, start, stop: tai; var Count: LongInt): Boolean;
        function InitialiseBlock(BlockStart, OneBeforeBlock: tai; out BlockStop: tai; out EndJump: tai): Boolean;
        function AnalyseMOVBlock(BlockStart, BlockStop, SearchStart: tai): LongInt;
      public
        RegisterTracking: TAllUsedRegs;
        constructor Init(Optimizer: TCpuAsmOptimizer; var p_initialjump, p_initialmov: tai; var AFirstLabel: TAsmLabel);
        destructor Done;
        procedure Process(out new_p: tai);
        property State: TCSELTrackingState read fState;
      end;

      PCSELTracking = ^TCSELTracking;

  function CanBeCond(p : tai) : boolean;
    begin
      result:=(p.typ=ait_instruction) and (taicpu(p).condition=C_None);
    end;


  function TCpuAsmOptimizer.RegLoadedWithNewValue(reg: tregister; hp: tai): boolean;
    var
      p: taicpu absolute hp; { Implicit typecast }
      i: integer;
    begin
      Result := false;
      if not ((assigned(hp)) and (hp.typ = ait_instruction)) then
        exit;

      p := taicpu(hp);
      case p.opcode of
        { These operations do not write into a register at all

          LDR/STR with post/pre-indexed operations do not need special treatment
          because post-/preindexed does not mean that a register
          is loaded with a new value, it is only modified }
        A_STR, A_STP, A_CMP, A_CMN, A_TST, A_B, A_BL, A_MSR, A_FCMP:
          exit;
        else
          ;
      end;

      for i:=0 to p.ops-1 do
        begin
          case p.spilling_get_operation_type(i) of
            operand_read,
            operand_readwrite:
              if RegInOp(reg,p.oper[i]^) then
                { Depends on register's previous value }
                exit(false);

            operand_write:
              case p.oper[i]^.typ of
                top_reg,
                top_indexedreg:
                  if SuperRegistersEqual(p.oper[i]^.reg,reg) then
                    Result:=True;
                top_regset:
                  if RegInOp(reg,p.oper[i]^) then
                    Result:=True;
                top_ref:
                  { With a reference, if the register is pre- or post-indexed,
                    it's a modified value, not a new value }
                  if (taicpu(p).oper[i]^.ref^.addressmode in [AM_PREINDEXED,AM_POSTINDEXED]) and
                    (taicpu(p).oper[i]^.ref^.base=reg) then
                    begin
                      Result:=False;
                      Exit;
                    end;
                else
                  ;
              end;
          end;
        end;
    end;


  function TCpuAsmOptimizer.InstructionLoadsFromReg(const reg: TRegister; const hp: tai): boolean;
    var
      p: taicpu;
      i: longint;
    begin
      instructionLoadsFromReg := false;
      if not (assigned(hp) and (hp.typ = ait_instruction)) then
        exit;
      p:=taicpu(hp);

      i:=1;

      { Start on oper[0]? }
      if taicpu(hp).spilling_get_operation_type(0) in [operand_read, operand_readwrite] then
        i:=0;

      while(i<p.ops) do
        begin
          { reg can be the 32 bit view of a register the instruction reads as 64 bit and vice versa }
          Result := RegInOp(reg,p.oper[I]^);
          { Bailout if we found something }
          if Result then
            exit;
          Inc(I);
        end;
    end;

  {
    optimize
      ldr/str regX,[reg1]
      ...
      add/sub reg1,reg1,regY/const

      into

      ldr/str regX,[reg1], regY/const
  }
  function TCpuAsmOptimizer.LookForPostindexedPattern(var p: tai) : boolean;
    var
      hp1 : tai;
    begin
      Result:=false;
      if (taicpu(p).oper[1]^.typ = top_ref) and
        (taicpu(p).oper[1]^.ref^.addressmode=AM_OFFSET) and
        (taicpu(p).oper[1]^.ref^.index=NR_NO) and
        (taicpu(p).oper[1]^.ref^.offset=0) and
        { no page offsets }
        (taicpu(p).oper[1]^.ref^.refaddr=addr_no) and
        GetNextInstructionUsingReg(p, hp1, taicpu(p).oper[1]^.ref^.base) and
        { we cannot check NR_DEFAULTFLAGS for modification yet so don't allow a condition }
        MatchInstruction(hp1, [A_ADD, A_SUB], [PF_None]) and
        (taicpu(hp1).oper[0]^.reg=taicpu(p).oper[1]^.ref^.base) and
        (taicpu(hp1).oper[1]^.reg=taicpu(p).oper[1]^.ref^.base) and
        (
         { valid offset? }
         (taicpu(hp1).oper[2]^.typ=top_const) and
         (taicpu(hp1).oper[2]^.val>=-256) and
         (abs(taicpu(hp1).oper[2]^.val)<256)
        ) and
        { don't apply the optimization if the base register is loaded }
        (getsupreg(taicpu(p).oper[0]^.reg)<>getsupreg(taicpu(p).oper[1]^.ref^.base)) and
        not(RegModifiedBetween(taicpu(hp1).oper[0]^.reg,p,hp1)) and
        not(RegModifiedBetween(taicpu(hp1).oper[2]^.reg,p,hp1)) then
        begin
          if taicpu(p).opcode = A_LDR then
            DebugMsg(SPeepholeOptimization + 'LdrAdd/Sub2Ldr Postindex done', p)
          else
            DebugMsg(SPeepholeOptimization + 'StrAdd/Sub2Str Postindex done', p);

          taicpu(p).oper[1]^.ref^.addressmode:=AM_POSTINDEXED;
          if taicpu(hp1).opcode=A_ADD then
            taicpu(p).oper[1]^.ref^.offset:=taicpu(hp1).oper[2]^.val
          else
            taicpu(p).oper[1]^.ref^.offset:=-taicpu(hp1).oper[2]^.val;
          asml.Remove(hp1);
          hp1.Free;
          Result:=true;
        end;
    end;


  function TCpuAsmOptimizer.RemoveSuperfluousFMov(const p: tai; movp: tai; const optimizer: string):boolean;
    var
      alloc,
      dealloc : tai_regalloc;
      hp1 : tai;
    begin
      Result:=false;
      if ((MatchInstruction(movp, A_FMOV, [taicpu(p).condition], [taicpu(p).oppostfix]) and
           ((getregtype(taicpu(movp).oper[0]^.reg)=R_MMREGISTER) { or (taicpu(p).opcode in [A_LDUR])})
          ) { or
          (((taicpu(p).oppostfix in [PF_F64F32,PF_F64S16,PF_F64S32,PF_F64U16,PF_F64U32]) or (getsubreg(taicpu(p).oper[0]^.reg)=R_SUBFD)) and MatchInstruction(movp, A_VMOV, [taicpu(p).condition], [PF_F64])) or
          (((taicpu(p).oppostfix in [PF_F32F64,PF_F32S16,PF_F32S32,PF_F32U16,PF_F32U32]) or (getsubreg(taicpu(p).oper[0]^.reg)=R_SUBFS)) and MatchInstruction(movp, A_VMOV, [taicpu(p).condition], [PF_F32])) }
         ) and
         (taicpu(movp).ops=2) and
         MatchOperand(taicpu(movp).oper[1]^, taicpu(p).oper[0]^.reg) and
         { the destination register of the mov might not be used between p and movp }
         not(RegUsedBetween(taicpu(movp).oper[0]^.reg,p,movp)) and
         { Take care to only do this for instructions which REALLY load to the first register.
           Otherwise
             str reg0, [reg1]
             fmov reg2, reg0
           will be optimized to
             str reg2, [reg1]
         }
         (taicpu(p).spilling_get_operation_type(0)=operand_write) then
        begin
          dealloc:=FindRegDeAlloc(taicpu(p).oper[0]^.reg,tai(movp.Next));
          if assigned(dealloc) then
            begin
              DebugMsg(SPeepholeOptimization + optimizer+' removed superfluous vmov', movp);
              result:=true;

              { taicpu(p).oper[0]^.reg is not used anymore, try to find its allocation
                and remove it if possible }
              asml.Remove(dealloc);
              alloc:=FindRegAllocBackward(taicpu(p).oper[0]^.reg,tai(p.previous));
              if assigned(alloc) then
                begin
                  asml.Remove(alloc);
                  alloc.free;
                  dealloc.free;
                end
              else
                asml.InsertAfter(dealloc,p);

              { try to move the allocation of the target register }
              GetLastInstruction(movp,hp1);
              alloc:=FindRegAlloc(taicpu(movp).oper[0]^.reg,tai(hp1.Next));
              if assigned(alloc) then
                begin
                  asml.Remove(alloc);
                  asml.InsertBefore(alloc,p);
                  { adjust used regs }
                  IncludeRegInUsedRegs(taicpu(movp).oper[0]^.reg,UsedRegs);
                end;

              { change
                  vldr reg0,[reg1]
                  vmov reg2,reg0
                into
                  ldr reg2,[reg1]

                if reg2 is an int register
              if (taicpu(p).opcode=A_VLDR) and (getregtype(taicpu(movp).oper[0]^.reg)=R_INTREGISTER) then
                taicpu(p).opcode:=A_LDR;
              }

              { finally get rid of the mov }
              taicpu(p).loadreg(0,taicpu(movp).oper[0]^.reg);
              asml.remove(movp);
              movp.free;
            end;
        end;
    end;


  function TCpuAsmOptimizer.OptPass1LDR(var p: tai): Boolean;
    var
      hp1: tai;
    begin
      Result := False;
      if inherited OptPass1LDR(p) or
        LookForPostindexedPattern(p) then
        Exit(True)
      else if (taicpu(p).oppostfix in [PF_B,PF_SB,PF_H,PF_SH,PF_None]) and
        GetNextInstructionUsingReg(p, hp1, taicpu(p).oper[0]^.reg) and
        RemoveSuperfluousMove(p, hp1, 'Ldr<Postfix>Mov2Ldr<Postfix>') then
        Exit(true);
    end;


  { Returns the number of bytes accessed by the load/store instruction p or 0
    if it is not known }
  function MemAccessSize(p: taicpu): longint;
    begin
      Result := 0;
      case p.opcode of
        A_LDR, A_LDUR, A_STR, A_STUR:
          case p.oppostfix of
            PF_B, PF_SB:
              Result := 1;
            PF_H, PF_SH:
              Result := 2;
            PF_SW:
              Result := 4;
            PF_None:
              Result := tcgsize2size[reg_cgsize(p.oper[0]^.reg)];
            else
              ;
          end;
        A_LDP, A_STP:
          case p.oppostfix of
            PF_SW:
              Result := 8;
            PF_None:
              Result := 2 * tcgsize2size[reg_cgsize(p.oper[0]^.reg)];
            else
              ;
          end;
        else
          ;
      end;
    end;


  {
    optimize
      str   reg1,[ref]
      ...                       (no call, no jump, no label, no write to the
                                 stored memory, no change of reg1 and the
                                 registers used by ref)
      ldr   reg3,[ref]

    into

      str   reg1,[ref]
      ...
      mov   reg3,reg1           (or the corresponding sign/zero extension)

    If reg1 is the zero register, any load that reads only bytes written by
    the store is replaced by a move of zero.
  }
  function TCpuAsmOptimizer.ForwardStoreToLoad(var p: tai): boolean;
    const
      MaxScan = 16;
    var
      hp1: tai;
      StoreRef: treference;
      StoreSize, AccessSize, AccessOfs, i, Count: longint;
      SrcReg, DstReg: TRegister;
      HasRef, IsZero: boolean;
      NewOp: TAsmOp;
    begin
      Result := False;
      if not MatchInstruction(p, [A_STR, A_STUR], [C_None], [PF_None, PF_B, PF_H]) or
        (taicpu(p).ops <> 2) then
        Exit;

      SrcReg := taicpu(p).oper[0]^.reg;
      StoreRef := taicpu(p).oper[1]^.ref^;
      StoreSize := MemAccessSize(taicpu(p));
      if (getregtype(SrcReg) <> R_INTREGISTER) or
        (StoreRef.addressmode <> AM_OFFSET) or
        (StoreSize = 0) then
        Exit;
      IsZero := getsupreg(SrcReg) = RS_XZR;

      hp1 := p;
      for Count := 1 to MaxScan do
        begin
          if not GetNextInstruction(hp1, hp1) or
            (hp1.typ <> ait_instruction) or
            (taicpu(hp1).condition <> C_None) or
            is_calljmp(taicpu(hp1).opcode) or
            (taicpu(hp1).opcode in [A_SVC, A_HVC, A_SMC, A_BRK, A_HLT,
              A_DMB, A_DSB, A_ISB, A_MSR, A_DC, A_TLBI, A_HINT, A_WFE, A_WFI,
              A_SEV, A_CLREX, A_YIELD]) then
            Exit;

          { adr, adrp and add take a symbol as reference operand, but do not
            access memory }
          HasRef := False;
          if not (taicpu(hp1).opcode in [A_ADR, A_ADRP, A_ADD]) then
            for i := 0 to taicpu(hp1).ops - 1 do
              if taicpu(hp1).oper[i]^.typ = top_ref then
                HasRef := True;

          if HasRef then
            case taicpu(hp1).opcode of
              A_LDR, A_LDUR:
                if (taicpu(hp1).ops = 2) and
                  (getregtype(taicpu(hp1).oper[0]^.reg) = R_INTREGISTER) and
                  RefsAlmostEqual(taicpu(hp1).oper[1]^.ref^, StoreRef) then
                  begin
                    DstReg := taicpu(hp1).oper[0]^.reg;
                    AccessSize := MemAccessSize(taicpu(hp1));
                    AccessOfs := taicpu(hp1).oper[1]^.ref^.offset;
                    if (AccessSize > 0) and
                      (AccessOfs >= StoreRef.offset) and
                      (AccessOfs + AccessSize <= StoreRef.offset + StoreSize) then
                      begin
                        if IsZero then
                          begin
                            DebugMsg(SPeepholeOptimization + 'Forwarded stored zero to load (StrLdr2StrMov 1)', hp1);
                            taicpu(hp1).opcode := A_MOV;
                            taicpu(hp1).oppostfix := PF_None;
                            if getsubreg(DstReg) = R_SUBQ then
                              taicpu(hp1).loadreg(1, NR_XZR)
                            else
                              taicpu(hp1).loadreg(1, NR_WZR);
                            Result := True;
                            Exit;
                          end
                        else if (AccessOfs = StoreRef.offset) and
                          (AccessSize = StoreSize) then
                          begin
                            NewOp := LoadPostfixToMoveOp(taicpu(hp1).oppostfix);
                            if (NewOp = A_MOV) and (getsubreg(DstReg) <> getsubreg(SrcReg)) then
                              NewOp := A_NONE;
                            { the zero extensions write a 32 bit register }
                            if (NewOp in [A_UXTB, A_UXTH]) and (getsubreg(DstReg) <> R_SUBD) then
                              NewOp := A_NONE;
                            if NewOp <> A_NONE then
                              begin
                                { the extension instructions read the 32 bit register }
                                if NewOp <> A_MOV then
                                  setsubreg(SrcReg, R_SUBD);
                                DebugMsg(SPeepholeOptimization + 'Forwarded stored register to load (StrLdr2StrMov 2)', hp1);
                                taicpu(hp1).opcode := NewOp;
                                taicpu(hp1).oppostfix := PF_None;
                                taicpu(hp1).loadreg(1, SrcReg);
                                AllocRegBetween(SrcReg, p, hp1, UsedRegs);
                                Result := True;
                                Exit;
                              end;
                          end;
                      end;
                  end;
              A_LDP:
                ;
              A_STR, A_STUR, A_STP:
                begin
                  { only stores to locations not overlapping with the stored
                    data can be skipped }
                  AccessSize := MemAccessSize(taicpu(hp1));
                  if (AccessSize = 0) or
                    RefsMightOverlap(taicpu(hp1).oper[taicpu(hp1).ops - 1]^.ref^, StoreRef, AccessSize, StoreSize) then
                    Exit;
                end;
              else
                { any other instruction accessing memory }
                Exit;
            end;

          if ((StoreRef.base <> NR_NO) and RegModifiedByInstruction(StoreRef.base, hp1)) or
            ((StoreRef.index <> NR_NO) and RegModifiedByInstruction(StoreRef.index, hp1)) or
            (not IsZero and RegModifiedByInstruction(SrcReg, hp1)) then
            Exit;
        end;
    end;


  function TCpuAsmOptimizer.OptPass1STR(var p: tai): Boolean;
    begin
      Result := False;
      if inherited OptPass1STR(p) or
        LookForPostindexedPattern(p) or
        ForwardStoreToLoad(p) then
        Exit(True);

      if getsupreg(taicpu(p).oper[0]^.reg) = RS_WZR then
        Result := TryConstMerge(p, nil);
    end;


  function TCpuAsmOptimizer.OptPass1Shift(var p : tai): boolean;
    var
      hp1,hp2: tai;
      I2, I: Integer;
      shifterop: tshifterop;
    begin
      Result:=false;
      { This folds shifterops into following instructions
        <shiftop> r0, r1, #imm
        <op> r2, r3, r0

        to

        <op> r2, r3, r1, <shiftop> #imm
      }
      if MatchInstruction(p,[A_LSL, A_LSR, A_ASR, A_ROR],[PF_None]) and
         MatchOpType(taicpu(p),top_reg,top_reg,top_const) and
         GetNextInstructionUsingReg(p, hp1, taicpu(p).oper[0]^.reg) and
         MatchInstruction(hp1, [A_ADD, A_AND, A_BIC, A_CMP, A_CMN,
                                A_EON, A_EOR, A_NEG, A_ORN, A_ORR,
                                A_SUB, A_TST], [PF_None]) and
         { only the logical instructions can rotate an operand }
         ((taicpu(p).opcode<>A_ROR) or
          MatchInstruction(hp1, [A_AND, A_BIC, A_EON, A_EOR, A_ORN, A_ORR, A_TST], [PF_None])) and
         RegEndOfLife(taicpu(p).oper[0]^.reg, taicpu(hp1)) and
         (taicpu(hp1).ops >= 2) and
         { Currently we can't fold into another shifterop }
         (taicpu(hp1).oper[taicpu(hp1).ops-1]^.typ = top_reg) and
         { SP does not work completely with shifted registers, as I didn't find the exact rules,
           we do not operate on SP }
         (taicpu(hp1).oper[0]^.reg<>NR_SP) and
         (taicpu(hp1).oper[1]^.reg<>NR_SP) and
         (taicpu(hp1).oper[taicpu(hp1).ops-1]^.reg<>NR_SP) and
         { reg1 might not be modified in between }
         not(RegModifiedBetween(taicpu(p).oper[1]^.reg,p,hp1)) and
         (
           { Only ONE of the two src operands is allowed to match }
           MatchOperand(taicpu(p).oper[0]^, taicpu(hp1).oper[taicpu(hp1).ops-2]^) xor
           MatchOperand(taicpu(p).oper[0]^, taicpu(hp1).oper[taicpu(hp1).ops-1]^)
         ) and
         { for SUB, the last operand must match, there is no RSB on AArch64; BIC and
           ORN invert the last operand, so the operands cannot be swapped either }
         (not(taicpu(hp1).opcode in [A_SUB,A_BIC,A_ORN]) or
          MatchOperand(taicpu(p).oper[0]^, taicpu(hp1).oper[taicpu(hp1).ops-1]^)) then
        begin
          { for the two operand instructions, start also at the second operand as they are not always commutative
            (depends on the flags tested laster on) and thus the operands cannot swapped }
          I2:=1;
          for I:=I2 to taicpu(hp1).ops-1 do
            if MatchOperand(taicpu(p).oper[0]^, taicpu(hp1).oper[I]^.reg) then
              begin
                { If the parameter matched on the second op from the RIGHT
                  we have to switch the parameters, this will not happen for CMP
                  were we're only evaluating the most right parameter
                }
                shifterop_reset(shifterop);
                case taicpu(p).opcode of
                  A_LSL:
                    shifterop.shiftmode:=SM_LSL;
                  A_ROR:
                    shifterop.shiftmode:=SM_ROR;
                  A_LSR:
                    shifterop.shiftmode:=SM_LSR;
                  A_ASR:
                    shifterop.shiftmode:=SM_ASR;
                  else
                    InternalError(2019090401);
                end;
                shifterop.shiftimm:=taicpu(p).oper[2]^.val;

                if I <> taicpu(hp1).ops-1 then
                  begin
                    if taicpu(hp1).ops = 3 then
                      hp2:=taicpu.op_reg_reg_reg_shifterop(taicpu(hp1).opcode,
                           taicpu(hp1).oper[0]^.reg, taicpu(hp1).oper[2]^.reg,
                           taicpu(p).oper[1]^.reg, shifterop)
                    else
                      hp2:=taicpu.op_reg_reg_shifterop(taicpu(hp1).opcode,
                           taicpu(hp1).oper[0]^.reg, taicpu(p).oper[1]^.reg,
                           shifterop);
                  end
                else
                  if taicpu(hp1).ops = 3 then
                    hp2:=taicpu.op_reg_reg_reg_shifterop(taicpu(hp1).opcode,
                         taicpu(hp1).oper[0]^.reg, taicpu(hp1).oper[1]^.reg,
                         taicpu(p).oper[1]^.reg,shifterop)
                  else
                    hp2:=taicpu.op_reg_reg_shifterop(taicpu(hp1).opcode,
                         taicpu(hp1).oper[0]^.reg, taicpu(p).oper[1]^.reg,
                         shifterop);

                { Make sure the register used in the shifting is tracked all
                  the way through, otherwise it may become deallocated while
                  it's still live and cause incorrect optimisations later,
                  even if hp1 changes it }
                TransferUsedRegs(TmpUsedRegs);
                UpdateUsedRegs(TmpUsedRegs, tai(p.Next));
                AllocRegBetween(taicpu(p).oper[1]^.reg, p, hp1, TmpUsedRegs);

                taicpu(hp2).fileinfo:=taicpu(hp1).fileinfo;
                asml.insertbefore(hp2, hp1);

                RemoveInstruction(hp1);
                RemoveCurrentp(p);

                DebugMsg(SPeepholeOptimization + 'FoldShiftProcess done', hp2);
                Result:=true;
                break;
              end;
        end
      else if MatchInstruction(p,[A_LSL, A_LSR, A_ASR,A_ROR],[PF_None]) and
        GetNextInstructionUsingReg(p, hp1, taicpu(p).oper[0]^.reg) and
        RemoveSuperfluousMove(p, hp1, 'ShiftMov2Shift') then
        Result:=true;
    end;


  function TCpuAsmOptimizer.OptPass1Data(var p : tai): boolean;
    var
      hp1: tai;
    begin
      Result := GetNextInstructionUsingReg(p, hp1, taicpu(p).oper[0]^.reg) and
        RemoveSuperfluousMove(p, hp1, 'DataMov2Data');
    end;


  function TCpuAsmOptimizer.OptPass1MUL(var p: tai): boolean;
    var
      hp1, hp2: tai;
      addend: tregister;
      op: tasmop;
    begin
      Result:=OptPass1Data(p);
      if Result then
        exit;
      {
        change
          mul reg1,reg2,reg3
          add reg4,reg5,reg1
          dealloc reg1
        to
          madd reg4,reg2,reg3,reg5
        and the same with sub and msub
      }
      if MatchInstruction(p,A_MUL,[C_None],[PF_None]) and
        (taicpu(p).ops=3) and
        MatchOpType(taicpu(p),top_reg,top_reg,top_reg) and
        GetNextInstructionUsingReg(p,hp1,taicpu(p).oper[0]^.reg) and
        MatchInstruction(hp1,[A_ADD,A_SUB],[PF_None]) and
        (taicpu(hp1).condition=C_None) and
        (taicpu(hp1).ops=3) and
        MatchOpType(taicpu(hp1),top_reg,top_reg,top_reg) and
        (getsubreg(taicpu(hp1).oper[0]^.reg)=getsubreg(taicpu(p).oper[0]^.reg)) and
        (getsupreg(taicpu(hp1).oper[0]^.reg)<=RS_X30) and
        not(MatchOperand(taicpu(hp1).oper[1]^,taicpu(hp1).oper[2]^)) then
        begin
          op:=A_MADD;
          if MatchOperand(taicpu(hp1).oper[2]^,taicpu(p).oper[0]^) then
            begin
              addend:=taicpu(hp1).oper[1]^.reg;
              if taicpu(hp1).opcode=A_SUB then
                op:=A_MSUB;
            end
          else if (taicpu(hp1).opcode=A_ADD) and
            MatchOperand(taicpu(hp1).oper[1]^,taicpu(p).oper[0]^) then
            addend:=taicpu(hp1).oper[2]^.reg
          else
            exit;
          if (getsubreg(addend)<>getsubreg(taicpu(p).oper[0]^.reg)) or
            SuperRegistersEqual(addend,taicpu(p).oper[0]^.reg) or
            { number 31 is the zero register in madd, but may be the stack pointer here }
            (getsupreg(addend)>RS_X30) or
            RegModifiedBetween(taicpu(p).oper[1]^.reg,p,hp1) or
            RegModifiedBetween(taicpu(p).oper[2]^.reg,p,hp1) then
            exit;
          if not SuperRegistersEqual(taicpu(hp1).oper[0]^.reg,taicpu(p).oper[0]^.reg) then
            begin
              TransferUsedRegs(TmpUsedRegs);
              hp2:=p;
              repeat
                UpdateUsedRegs(TmpUsedRegs,tai(hp2.Next));
              until not GetNextInstruction(hp2,hp2) or (hp2=hp1);
              if (hp2<>hp1) or
                RegUsedAfterInstruction(taicpu(p).oper[0]^.reg,hp1,TmpUsedRegs) then
                exit;
            end;
          AllocRegBetween(taicpu(p).oper[1]^.reg,p,hp1,UsedRegs);
          AllocRegBetween(taicpu(p).oper[2]^.reg,p,hp1,UsedRegs);
          hp2:=taicpu.op_reg_reg_reg_reg(op,taicpu(hp1).oper[0]^.reg,
            taicpu(p).oper[1]^.reg,taicpu(p).oper[2]^.reg,addend);
          taicpu(hp2).fileinfo:=taicpu(hp1).fileinfo;
          asml.insertbefore(hp2,hp1);
          asml.remove(hp1);
          hp1.free;
          DebugMsg(SPeepholeOptimization + 'MulAdd2Madd done', p);
          RemoveCurrentP(p);
          Result:=true;
        end;
    end;


  function TCpuAsmOptimizer.OptPass1FData(var p: tai): Boolean;
    var
      hp1: tai;
    begin
      Result := GetNextInstructionUsingReg(p, hp1, taicpu(p).oper[0]^.reg) and
        RemoveSuperfluousFMov(p, hp1, 'FOpFMov2FOp');
    end;


  { a floating point zero that is only stored doesn't need a register }
  function TCpuAsmOptimizer.OptPass1MOVI(var p: tai): Boolean;
    var
      hp1: tai;
      reg: tregister;
    begin
      Result:=false;
      {
        movi vN.16b,#0
        str  sN,[ref]              (or dN)

        into

        str  wzr,[ref]             (or xzr)
      }
      reg:=taicpu(p).oper[0]^.reg;
      if (taicpu(p).ops=2) and
        (taicpu(p).oper[1]^.typ=top_const) and
        (taicpu(p).oper[1]^.val=0) and
        GetNextInstruction(p,hp1) and
        MatchInstruction(hp1,[A_STR,A_STUR],[PF_None]) and
        (getregtype(taicpu(hp1).oper[0]^.reg)=R_MMREGISTER) and
        (getsupreg(taicpu(hp1).oper[0]^.reg)=getsupreg(reg)) and
        (getsubreg(taicpu(hp1).oper[0]^.reg) in [R_SUBMMS,R_SUBMMD]) then
        begin
          TransferUsedRegs(TmpUsedRegs);
          UpdateUsedRegs(TmpUsedRegs,tai(p.next));
          if not RegUsedAfterInstruction(taicpu(hp1).oper[0]^.reg,hp1,TmpUsedRegs) then
            begin
              DebugMsg(SPeepholeOptimization + 'MoviStr2Str', p);
              if getsubreg(taicpu(hp1).oper[0]^.reg)=R_SUBMMS then
                taicpu(hp1).oper[0]^.reg:=NR_WZR
              else
                taicpu(hp1).oper[0]^.reg:=NR_XZR;
              RemoveCurrentP(p,hp1);
              Result:=true;
            end;
        end;
    end;


  function TCpuAsmOptimizer.OptPass1STP(var p : tai): boolean;
    var
      hp1, hp2, hp3, hp4, tmp1 : tai;
    begin
      Result:=false;
      {
        change

	stp	x29,x30,[sp, #-16]!
	mov	x29,sp
	bl	abc
	ldp	x29,x30,[sp], #16
	ret

        into

        b         abc
      }
      if MatchInstruction(p, A_STP, [C_None], [PF_None]) and
        MatchOpType(taicpu(p),top_reg,top_reg,top_ref) and
        (taicpu(p).oper[0]^.reg = NR_X29) and
        (taicpu(p).oper[1]^.reg = NR_X30) and
        (taicpu(p).oper[2]^.ref^.base=NR_STACK_POINTER_REG) and
        (taicpu(p).oper[2]^.ref^.index=NR_NO) and
        (taicpu(p).oper[2]^.ref^.offset=-16) and
        (taicpu(p).oper[2]^.ref^.addressmode=AM_PREINDEXED) and

        GetNextInstruction(p, hp1) and
        MatchInstruction(hp1, A_MOV, [C_None], [PF_NONE]) and
        MatchOperand(taicpu(hp1).oper[0]^,taicpu(p).oper[0]^) and
        (taicpu(hp1).oper[1]^.typ = top_reg) and
        (taicpu(hp1).oper[1]^.reg = NR_STACK_POINTER_REG) and

        GetNextInstruction(hp1, hp2) and
        SkipEntryExitMarker(hp2, hp2) and
        MatchInstruction(hp2, A_BL, [C_None], [PF_NONE]) and
        (taicpu(hp2).oper[0]^.typ = top_ref) and

        GetNextInstruction(hp2, hp3) and
        SkipEntryExitMarker(hp3, hp3) and
        MatchInstruction(hp3, A_LDP, [C_None], [PF_NONE]) and
        MatchOpType(taicpu(hp3),top_reg,top_reg,top_ref) and
        (taicpu(hp3).oper[0]^.reg = NR_X29) and
        (taicpu(hp3).oper[1]^.reg = NR_X30) and
        (taicpu(hp3).oper[2]^.ref^.base=NR_STACK_POINTER_REG) and
        (taicpu(hp3).oper[2]^.ref^.index=NR_NO) and
        (taicpu(hp3).oper[2]^.ref^.offset=16) and
        (taicpu(hp3).oper[2]^.ref^.addressmode=AM_POSTINDEXED) and

        GetNextInstruction(hp3, hp4) and
        MatchInstruction(hp4, A_RET, [C_None], [PF_None]) and
        (taicpu(hp4).ops = 0) then
        begin
          { remove the SEH instruction for the STP FP,LR }
          if GetNextInstruction(p,tmp1,[ait_seh_directive]) and
              (tmp1.typ=ait_seh_directive) and
              (tai_seh_directive(tmp1).kind=ash_savefplr_x) then
            begin
              asml.Remove(tmp1);
              tmp1.free;
            end;
          { remove the SEH instruction for the MOV FP,SP }
          if GetNextInstruction(hp1,tmp1,[ait_seh_directive]) and
              (tmp1.typ=ait_seh_directive) and
              (tai_seh_directive(tmp1).kind=ash_setfp) then
            begin
              asml.Remove(tmp1);
              tmp1.free;
            end;
          asml.Remove(p);
          asml.Remove(hp1);
          asml.Remove(hp3);
          asml.Remove(hp4);
          taicpu(hp2).opcode:=A_B;
          p.free;
          hp1.free;
          hp3.free;
          hp4.free;
          p:=hp2;
          DebugMsg(SPeepholeOptimization + 'Bl2B done', p);
          Result:=true;
        end;
    end;


  function TCpuAsmOptimizer.OptPass1Mov(var p : tai): boolean;
    var
      hp1: tai;
      so: tshifterop;
    begin
     Result:=false;
     if MatchOperand(taicpu(p).oper[0]^,taicpu(p).oper[1]^) and
       (taicpu(p).oppostfix=PF_None) then
       begin
         RemoveCurrentP(p);
         DebugMsg(SPeepholeOptimization + 'Mov2None done', p);
         Result:=true;
       end


     else if (taicpu(p).ops=2) and
       { the source might be a constant as well }
       (taicpu(p).oper[1]^.typ=top_reg) and
       (getsubreg(taicpu(p).oper[0]^.reg)=R_SUBD) and
       GetNextInstruction(p, hp1) and
       { Faster to get it out of the way than go through MatchInstruction }
       (hp1.typ=ait_instruction) and
       (taicpu(hp1).ops=3) and
       MatchInstruction(hp1,[A_ADD,A_SUB],[taicpu(p).condition], [PF_None,PF_S]) and
       MatchOpType(taicpu(hp1),top_reg,top_reg,top_reg) and
       (getsubreg(taicpu(hp1).oper[2]^.reg)=R_SUBQ) and
       (getsupreg(taicpu(p).oper[0]^.reg)=getsupreg(taicpu(hp1).oper[2]^.reg)) and
       { the mov is removed, so its destination must not be used by the other operand }
       (getsupreg(taicpu(p).oper[0]^.reg)<>getsupreg(taicpu(hp1).oper[1]^.reg)) and
       RegEndOfLife(taicpu(hp1).oper[2]^.reg,taicpu(hp1)) then
       begin
         DebugMsg(SPeepholeOptimization + 'MovOp2AddUtxw 1 done', p);
         shifterop_reset(so);
         so.shiftmode:=SM_UXTW;
         taicpu(hp1).ops:=4;
         taicpu(hp1).loadreg(2,taicpu(p).oper[1]^.reg);
         taicpu(hp1).loadshifterop(3,so);
         RemoveCurrentP(p);
         Result:=true;
         exit;
       end
     {
       optimize
       mov rX, yyyy
       ....
     }
     else if GetNextInstructionUsingReg(p, hp1, taicpu(p).oper[0]^.reg) then
       begin
         if RemoveSuperfluousMove(p, hp1, 'MovMov2Mov') then
           Result:=true
         else if (taicpu(p).ops = 2) and
           (tai(hp1).typ = ait_instruction) and
           RedundantMovProcess(p,hp1) then
           Result:=true
       end;
    end;


  function TCpuAsmOptimizer.OptPass1MOVZ(var p: tai): boolean;
    var
      hp1: tai;
      TargetReg: TRegister;
    begin
      Result := False;
      hp1 := nil;

      TargetReg := taicpu(p).oper[0]^.reg;
      if (taicpu(p).oppostfix = PF_None) and (taicpu(p).condition = C_None) then
        begin
          if
            { Check next instruction first so hp1 gets set to something, then
              if it remains nil, we know for sure that there's no valid next
              instruction. }
            not GetNextInstruction(p, hp1) or
            { MOVZ and MOVK/MOVN instructions undergo macro-fusion. }
            not MatchInstruction(hp1, [A_MOVK, A_MOVN], [C_None], [PF_None]) or
            (taicpu(hp1).oper[0]^.reg <> TargetReg) then
            begin
              if (taicpu(p).oper[1]^.val = 0) then
                begin
                  { Change;
                      movz reg,#0
                      (no movk or movn)
                    To:
                      mov  reg,xzr (or wzr)

                    Easier to perform other optimisations with registers
                  }
                  DebugMsg(SPeepholeOptimization + 'Movz0ToMovZeroReg', p);

                  { Convert TargetReg to the correctly-sized zero register }
                  setsupreg(TargetReg, RS_XZR);

                  taicpu(p).opcode := A_MOV;
                  taicpu(p).loadreg(1, TargetReg);
                  Result := True;
                  Exit;
                end;
            end;
          {
             remove the second Movz from

             movz reg,...
             movz reg,...
          }
          if GetNextInstructionUsingReg(p,hp1,taicpu(p).oper[0]^.reg) and
            MatchInstruction(hp1,A_MOVZ,[C_None],[PF_none]) and
            MatchOperand(taicpu(p).oper[0]^,taicpu(hp1).oper[0]^) then
            begin
              DebugMsg(SPeepholeOptimization + 'MovzMovz2Movz', p);
              RemoveCurrentP(p);
              Result:=true;
              exit;
            end;
        end;

      if (getsupreg(TargetReg) <= RS_X30) and { Mostly to play safe }
        GetNextInstructionUsingReg(p, hp1, TargetReg) and
        (hp1.typ = ait_instruction) then
        begin
          case taicpu(hp1).opcode of
{$ifdef AARCH64}
            A_MOVK:
              { Try to avoid too much unnecessary processing by checking to see
                if the register is 32-bit }
              if (getsubreg(TargetReg) = R_SUBD) and
                (taicpu(hp1).oper[0]^.reg = TargetReg) and
                TryConstMerge(p, hp1) then
                begin
                  Result := True;
                  Exit;
                end;
{$endif AARCH64}
            A_STR:
              {
                With sequences such as:
                  movz  w0,x
                  strb  w0,[sp, #ofs]
                  movz  w0,y
                  strb  w0,[sp, #ofs+1]

                Merge the constants to:
                  movz  w0,x + (y shl 8)
                  strw  w0,[sp, #ofs]

                MergedStoreAllowed checks that the merged store is properly aligned
              }
              if TryConstMerge(p, hp1) then
                begin
                  Result := True;
                  Exit;
                end;
            else
              ;
          end;
        end;
    end;


  function TCpuAsmOptimizer.OptPass1FMov(var p: tai): Boolean;
    var
      hp1: tai;
      alloc, dealloc: tai_regalloc;
    begin
      {
        change
        fmov reg0,reg1
        fmov reg1,reg0
        into
        fmov reg0,reg1
      }
      Result := False;
      while GetNextInstruction(p, hp1) and
        MatchInstruction(hp1, A_FMOV, [taicpu(p).condition], [taicpu(p).oppostfix]) and
        MatchOperand(taicpu(p).oper[0]^, taicpu(hp1).oper[1]^) and
        MatchOperand(taicpu(p).oper[1]^, taicpu(hp1).oper[0]^) do
        begin
          { reg1 might have been released and allocated again, but now it keeps its value }
          AllocRegBetween(taicpu(p).oper[1]^.reg,p,hp1,UsedRegs);
          asml.Remove(hp1);
          hp1.free;
          DebugMsg(SPeepholeOptimization + 'FMovFMov2FMov 1 done', p);
          Result:=true;
        end;

      { change
          fmov reg0,const
          fmov reg1,reg0
          dealloc reg0
          into
          fmov reg1,const
      }
      if MatchOpType(taicpu(p),top_reg,top_realconst) and
        GetNextInstructionUsingReg(p,hp1,taicpu(p).oper[0]^.reg) and
        (not RegModifiedBetween(taicpu(p).oper[1]^.reg, p, hp1)) and
        MatchInstruction(hp1,A_FMOV,[taicpu(p).condition],[taicpu(p).oppostfix]) and
        MatchOpType(taicpu(hp1),top_reg,top_reg) and
        MatchOperand(taicpu(p).oper[0]^,taicpu(hp1).oper[1]^.reg) and
        (not RegModifiedByInstruction(taicpu(p).oper[0]^.reg, hp1)) and
        assigned(FindRegDeAlloc(taicpu(p).oper[0]^.reg,tai(hp1.Next)))
        then
        begin
          DebugMsg('Peephole FMovFMov2FMov 2 done', p);

          taicpu(hp1).loadrealconst(1,taicpu(p).oper[1]^.val_real);

          alloc:=FindRegAllocBackward(taicpu(p).oper[0]^.reg,tai(p.Previous));
          dealloc:=FindRegDeAlloc(taicpu(p).oper[0]^.reg,tai(hp1.Next));

          if assigned(alloc) and assigned(dealloc) then
            begin
              asml.Remove(alloc);
              alloc.Free;
              asml.Remove(dealloc);
              dealloc.Free;
            end;

          { p will be removed, update used register as we continue
            with the next instruction after p }

          result:=RemoveCurrentP(p);
        end;

      { change
          fmov reg1,reg0
          fmov reg2,reg1
          dealloc reg1
          into
          fmov reg2,reg0
      }
      if not Result and
        MatchOpType(taicpu(p),top_reg,top_reg) and
        (getregtype(taicpu(p).oper[0]^.reg)=R_MMREGISTER) and
        (getregtype(taicpu(p).oper[1]^.reg)=R_MMREGISTER) and
        GetNextInstructionUsingReg(p,hp1,taicpu(p).oper[0]^.reg) and
        RemoveSuperfluousFMov(p,hp1,'FMovFMov2FMov 3') then
        begin
          Result:=true;
          exit;
        end;

      { not enabled as apparently not happening
      if MatchOpType(taicpu(p),top_reg,top_reg) and
        GetNextInstructionUsingReg(p,hp1,taicpu(p).oper[0]^.reg) and
        MatchInstruction(hp1, [A_FSUB,A_FADD,A_FNEG,A_FMUL,A_FSQRT,A_FDIV,A_FABS], [PF_None]) and
        (MatchOperand(taicpu(p).oper[0]^,taicpu(hp1).oper[1]^) or
         ((taicpu(hp1).ops=3) and MatchOperand(taicpu(p).oper[0]^,taicpu(hp1).oper[2]^))
        ) and
        RegEndofLife(taicpu(p).oper[0]^.reg,taicpu(hp1)) and
        not(RegUsedBetween(taicpu(p).oper[0]^.reg,p,hp1)) then
        begin
          DebugMsg(SPeepholeOptimization + 'FMovFOp2FOp done', hp1);
          AllocRegBetween(taicpu(hp1).oper[1]^.reg,p,hp1,UsedRegs);
          if MatchOperand(taicpu(p).oper[0]^,taicpu(hp1).oper[1]^) then
            taicpu(hp1).oper[1]^.reg:=taicpu(p).oper[1]^.reg;
          if (taicpu(hp1).ops=3) and MatchOperand(taicpu(p).oper[0]^,taicpu(hp1).oper[2]^) then
            taicpu(hp1).oper[2]^.reg:=taicpu(p).oper[1]^.reg;
          RemoveCurrentP(p);
          Result:=true;
          exit;
        end;
      }
    end;


  function TCpuAsmOptimizer.OptPass1SXTW(var p : tai) : Boolean;
    var
      hp1: tai;
      GetNextInstructionUsingReg_hp1: Boolean;
    begin
      Result:=false;
      if GetNextInstructionUsingReg(p,hp1,taicpu(p).oper[0]^.reg) then
        begin
          {
            change
            sxtw reg2,reg1
            str reg2,[...]
            dealloc reg2
            to
            str reg1,[...]
          }
          if MatchInstruction(p, taicpu(p).opcode, [C_None], [PF_None]) and
            (taicpu(p).ops=2) and
            MatchInstruction(hp1, A_STR, [C_None], [PF_None]) and
            (getsubreg(taicpu(hp1).oper[0]^.reg)=R_SUBD) and
            RegEndofLife(taicpu(p).oper[0]^.reg,taicpu(hp1)) and
            { the reference in strb might not use reg2 }
            not(RegInRef(taicpu(p).oper[0]^.reg,taicpu(hp1).oper[1]^.ref^)) and
            { reg1 might not be modified in between }
            not(RegModifiedBetween(taicpu(p).oper[1]^.reg,p,hp1)) then
            begin
              DebugMsg('Peephole SXTHStr2Str done', p);
              taicpu(hp1).loadReg(0,taicpu(p).oper[1]^.reg);
              result:=RemoveCurrentP(p);
            end
          {
            change
            sxtw reg2,reg1
            sxtw reg3,reg2
            dealloc reg2
            to
            sxtw reg3,reg1
          }
          else if MatchInstruction(p, A_SXTW, [C_None], [PF_None]) and
            (taicpu(p).ops=2) and
            MatchInstruction(hp1, A_SXTW, [C_None], [PF_None]) and
            (taicpu(hp1).ops=2) and
            MatchOperand(taicpu(hp1).oper[1]^, taicpu(p).oper[0]^.reg) and
            RegEndofLife(taicpu(p).oper[0]^.reg,taicpu(hp1)) and
            { reg1 might not be modified in between }
            not(RegModifiedBetween(taicpu(p).oper[1]^.reg,p,hp1)) then
            begin
              DebugMsg('Peephole SxtwSxtw2Sxtw done', p);
              AllocRegBetween(taicpu(p).oper[1]^.reg,p,hp1,UsedRegs);
              taicpu(hp1).opcode:=A_SXTW;
              taicpu(hp1).loadReg(1,taicpu(p).oper[1]^.reg);
              result:=RemoveCurrentP(p);
            end
          else if USxtOp2Op(p,hp1,SM_SXTW) then
            Result:=true
          else if RemoveSuperfluousMove(p, hp1, 'SxtwMov2Data') then
            Result:=true;
        end;
    end;


  function TCpuAsmOptimizer.OptPass1B(var p: tai): boolean;
    var
      hp1, hp2, hp3, hp4, hp5: tai;
      Invert: Boolean;
    begin
      Result := False;
      {
          convert
          b<c>  .L1
          movz  reg,#1`
          b     .L2
        .L1
          movz  reg,#0 (or mov reg,xzr)
        .L2

        into
          cset  reg,<not(c)>

        Also do the same if the constants are reversed, instead converting it to:
          cset  reg,<c>
      }

      if (taicpu(p).condition <> C_None) and
        (taicpu(p).oper[0]^.typ = top_ref) and
        GetNextInstruction(p, hp1) and
        { Check individually instead of using MatchInstruction in order to save time }
        (hp1.typ = ait_instruction) and
        (taicpu(hp1).condition = C_None) and
        (taicpu(hp1).oppostfix = PF_None) and
        (taicpu(hp1).ops = 2) and
        (
          (
            (taicpu(hp1).opcode = A_MOVZ) and
            (taicpu(hp1).oper[1]^.val in [0, 1])
          ) or
          (
            (taicpu(hp1).opcode = A_MOV) and
            (getsupreg(taicpu(hp1).oper[1]^.reg) = RS_XZR)
          )
        ) and
        GetNextInstruction(hp1, hp2) and
        MatchInstruction(hp2, A_B, [PF_None]) and
        (taicpu(hp2).condition = C_None) and
        (taicpu(hp2).oper[0]^.typ = top_ref) and
        GetNextInstruction(hp2, hp3) and
        (hp3.typ = ait_label) and
        (tasmlabel(taicpu(p).oper[0]^.ref^.symbol) = tai_label(hp3).labsym) and
        GetNextInstruction(hp3, hp4) and
        { As before, check individually instead of using MatchInstruction in order to save time }
        (hp4.typ = ait_instruction) and
        (taicpu(hp4).condition = C_None) and
        (taicpu(hp4).oppostfix = PF_None) and
        (taicpu(hp4).ops = 2) and
        (taicpu(hp4).oper[0]^.reg = taicpu(hp1).oper[0]^.reg) and
        (
          (
            (taicpu(hp4).opcode = A_MOVZ) and
            (
              (
                { Check to confirm the following:
                  - First mov is either "movz reg,#0" or "mov reg,xzr"
                  - Second mov is "movz reg,#1"
                }
                (
                  (taicpu(hp1).oper[1]^.typ = top_reg) { Will be the zero register } or
                  (taicpu(hp1).oper[1]^.val = 0)
                ) and
                (taicpu(hp4).oper[1]^.val = 1)
              ) or
              (
                { Check to confirm the following:
                  - First mov is "movz reg,#1"
                  - Second mov is "movz reg,#0"
                }
                MatchOperand(taicpu(hp1).oper[1]^, 1) and
                (taicpu(hp4).oper[1]^.val = 0)
              )
            )
          ) or
          (
            { Check to confirm the following:
              - First mov is "movz reg,#1"
              - Second mov is "mov reg,xzr"
            }
            (taicpu(hp4).opcode = A_MOV) and
            (getsupreg(taicpu(hp4).oper[1]^.reg) = RS_XZR) and
            MatchOperand(taicpu(hp1).oper[1]^, 1)
          )
        ) and
        GetNextInstruction(hp4, hp5) and
        (hp5.typ = ait_label) and
        (tasmlabel(taicpu(hp2).oper[0]^.ref^.symbol) = tai_label(hp5).labsym) then
        begin
          Invert := MatchOperand(taicpu(hp1).oper[1]^, 1); { if true, hp4 will be mov reg,0 in some form }
          if Invert then
            taicpu(p).condition := inverse_cond(taicpu(p).condition);

          tai_label(hp3).labsym.DecRefs;

          { If this isn't the only reference to the middle label, we can
            still make a saving - only that the first jump and everything
            that follows will remain. }
          if (tai_label(hp3).labsym.getrefs = 0) then
            begin
              if Invert then
                DebugMsg(SPeepholeOptimization + 'B(c)Movz1BMovz0 -> Cset(~c)',p)
              else
                DebugMsg(SPeepholeOptimization + 'B(c)Movz0bMovZ1 -> Cset(c)',p);

              { remove jump, first label and second MOV (also catching any aligns) }
              repeat
                if not GetNextInstruction(hp2, hp3) then
                  InternalError(2022070801);

                RemoveInstruction(hp2);

                hp2 := hp3;
              until hp2 = hp5;

              { Don't decrement reference count before the removal loop
                above, otherwise GetNextInstruction won't stop on the
                the label }
              tai_label(hp5).labsym.DecRefs;
            end
          else
            begin
              if Invert then
                DebugMsg(SPeepholeOptimization + 'B(c)Movz1BMovz0 -> Cset(~c) (partial)',p)
              else
                DebugMsg(SPeepholeOptimization + 'B(c)Movz0BMovz1 -> Cset(c) (partial)',p);
            end;

          taicpu(hp1).opcode := A_CSET;
          taicpu(hp1).loadconditioncode(1, taicpu(p).condition);

          RemoveCurrentP(p, hp1);

          Result:=true;
          exit;
        end;
    end;


  function TCpuAsmOptimizer.OptPass2B(var p: tai): Boolean;
    var
      hp1, hp2: tai;
      reg, zr: TRegister;
      LabelSym: TAsmLabel;
      CSELTracking: PCSELTracking;
    begin
      Result := False;
      if (taicpu(p).condition = C_None) and
        IsJumpToLabel(taicpu(p)) then
        begin
          { Check for:
                B   @lbl
                ...
              @Lbl:
                RET

            Change to:
                RET (and reduce reference count on label)
          }

          LabelSym := TAsmLabel(JumpTargetOp(taicpu(p))^.ref^.symbol);
          hp1 := GetLabelWithSym(LabelSym);
          if Assigned(hp1) and
            GetNextInstruction(hp1, hp1) and
            (hp1.typ = ait_instruction) and
            (taicpu(hp1).opcode = A_RET) then
            begin
              DebugMsg(SPeepholeOptimization + 'B -> RET since a RET immediately follows the destination label (B2Ret)', p);
              taicpu(p).ops := 0;
              taicpu(p).clearop(0);
              taicpu(p).is_jmp := false;
              taicpu(p).opcode := A_RET;

              { Make sure the label is dereferenced now }
              LabelSym.decrefs;

              Result := True;
              Exit;
            end;
        end;


      { Check for:
            b.cond @lbl
            movn   reg,#0
          @Lbl:

        Change to:
            csinv  reg,reg,xzr,cond
      }
      if (taicpu(p).condition <> C_None) and
        IsJumpToLabel(taicpu(p)) and
        GetNextInstruction(p, hp1) and
        MatchInstruction(hp1, A_MOVN, []) and
        (taicpu(hp1).ops = 2) and
        MatchOperand(taicpu(hp1).oper[1]^, 0) and
        (getregtype(taicpu(hp1).oper[0]^.reg) = R_INTREGISTER) and
        GetNextInstruction(hp1, hp2) then
        begin
          LabelSym := TAsmLabel(JumpTargetOp(taicpu(p))^.ref^.symbol);
          if FindLabel(LabelSym, hp2) then
            begin
              DebugMsg(SPeepholeOptimization + 'BMovnLabel2Csinv', p);
              reg := taicpu(hp1).oper[0]^.reg;
              if getsubreg(reg) = R_SUBD then
                zr := NR_WZR
              else
                zr := NR_XZR;
              AllocRegBetween(reg, p, hp1, UsedRegs);
              hp2 := taicpu.op_reg_reg_reg_cond(A_CSINV, reg, reg, zr, taicpu(p).condition);
              taicpu(hp2).fileinfo := taicpu(p).fileinfo;
              InsertLLItem(p, hp1, hp2);
              LabelSym.decrefs;
              RemoveInstruction(hp1);
              RemoveCurrentP(p, hp2);
              Result := True;
              Exit;
            end;
        end;

      if (taicpu(p).condition <> C_None) and
        IsJumpToLabel(taicpu(p)) and
        GetNextInstruction(p, hp1) and
        (hp1.typ = ait_instruction) and
        (taicpu(hp1).opcode = A_MOV) then
        begin
          { check for
                jCC   xxx
                <several movs>
             xxx:

           Also spot:
                Jcc   xxx
                <several movs>
                jmp   xxx

           Change to:
                <several csets with inverted condition>
                jmp   xxx  (only for the 2nd case)
          }
          CSELTracking := New(PCSELTracking, Init(Self, p, hp1, TAsmLabel(JumpTargetOp(taicpu(p))^.ref^.symbol)));

          if CSELTracking^.State <> tsInvalid then
            begin
              CSELTracking^.Process(p);
              Result := True;
            end;

          CSELTracking^.Done;
        end;
    end;


  function TCpuAsmOptimizer.OptPass2CSEL(var p: tai): Boolean;
    begin
      Result := False;

      { Csel r0,r1,r1,cond -> mov r0,r1 }
      if (taicpu(p).oper[1]^.reg = taicpu(p).oper[2]^.reg) then
        begin
          DebugMsg(SPeepholeOptimization + 'CSel2Mov (identical true/false registers)', p);
          taicpu(p).opcode := A_MOV;
          taicpu(p).ops := 2;
          Result := True;
          Exit;
        end;
    end;


  function TCpuAsmOptimizer.OptPass2LDRSTR(var p: tai): boolean;
    var
      hp1, hp1_last: tai;
      ThisRegister: TRegister;
      OffsetVal, ValidOffset, MinOffset, MaxOffset: asizeint;
      TargetOpcode: TAsmOp;
    begin
      Result := False;
      ThisRegister := taicpu(p).oper[0]^.reg;

      case taicpu(p).opcode of
        A_LDR:
          TargetOpcode := A_LDP;
        A_STR:
          TargetOpcode := A_STP;
        else
          InternalError(2020081501);
      end;

      { reg appearing in ref invalidates these optimisations }
      if (TargetOpcode = A_STP) or not RegInRef(ThisRegister, taicpu(p).oper[1]^.ref^) then
        begin
          { LDP/STP has a smaller permitted offset range than LDR/STR.

            TODO: For a group of out-of-range LDR/STR instructions, can
            we declare a temporary register equal to the offset base
            address, modify the STR instructions to use that register
            and then convert them to STP instructions?  Note that STR
            generally takes 2 cycles (on top of the memory latency),
            while LDP/STP takes 3.
          }

          case MemAccessSize(taicpu(p)) of
            4:
              begin
                ValidOffset := 4;
                MinOffset := -256;
                MaxOffset := 252;
              end;
            8:
              begin
                ValidOffset := 8;
                MinOffset := -512;
                MaxOffset := 504;
              end;
            16:
              begin
                ValidOffset := 16;
                MinOffset := -1024;
                MaxOffset := 1008;
              end;
            else
              Exit;
          end;
          { the offset is encoded as a multiple of the size }
          if (taicpu(p).oper[1]^.ref^.offset mod ValidOffset) <> 0 then
            Exit;

          hp1_last := p;

          { Look for nearby LDR/STR instructions }
          if (taicpu(p).oppostfix = PF_NONE) and
            (taicpu(p).oper[1]^.ref^.addressmode = AM_OFFSET) and
            { LDP/STP do not support page offsets }
            (taicpu(p).oper[1]^.ref^.refaddr = addr_no) then
            { If SkipGetNext is True, GextNextInstruction isn't called }
            while GetNextInstruction(hp1_last, hp1) do
              begin
                if (hp1.typ <> ait_instruction) then
                  Break;

                if (taicpu(hp1).opcode = taicpu(p).opcode) then
                  begin
                    if (taicpu(hp1).oppostfix = PF_NONE) and
                      { Registers need to be the same size }
                      (getsubreg(ThisRegister) = getsubreg(taicpu(hp1).oper[0]^.reg)) and
                      (
                        (TargetOpcode = A_STP) or
                        { LDP x0, x0, [sp, #imm] is undefined behaviour, even
                          though such an LDR pair should have been optimised
                          out by now. STP is okay }
                        (ThisRegister <> taicpu(hp1).oper[0]^.reg)
                      ) and
                      (taicpu(hp1).oper[1]^.ref^.addressmode = AM_OFFSET) and
                      (taicpu(hp1).oper[1]^.ref^.refaddr = addr_no) and
                      (taicpu(p).oper[1]^.ref^.base = taicpu(hp1).oper[1]^.ref^.base) and
                      (taicpu(p).oper[1]^.ref^.index = taicpu(hp1).oper[1]^.ref^.index) and
                      { Make sure the address registers haven't changed }
                      not RegModifiedBetween(taicpu(hp1).oper[1]^.ref^.base, p, hp1) and
                      (
                        (taicpu(hp1).oper[1]^.ref^.index = NR_NO) or
                        not RegModifiedBetween(taicpu(hp1).oper[1]^.ref^.index, p, hp1)
                      ) and
                      { Don't need to check "RegInRef" because the base registers are identical,
                        and the first one was checked already. [Kit] }
                      (((TargetOpcode=A_LDP) and not RegUsedBetween(taicpu(hp1).oper[0]^.reg, p, hp1)) or
                       ((TargetOpcode=A_STP) and not RegModifiedBetween(taicpu(hp1).oper[0]^.reg, p, hp1))) then
                      begin
                        { Can we convert these two LDR/STR instructions into a
                          single LDR/STP? }

                        OffsetVal := taicpu(hp1).oper[1]^.ref^.offset - taicpu(p).oper[1]^.ref^.offset;
                        if (OffsetVal = ValidOffset) then
                          begin
                            if  (taicpu(p).oper[1]^.ref^.offset >= MinOffset) and (taicpu(hp1).oper[1]^.ref^.offset <= MaxOffset) then
                              begin
                                { Convert:
                                    LDR/STR reg0, [reg2, #ofs]
                                    ...
                                    LDR/STR reg1. [reg2, #ofs + 8] // 4 if registers are 32-bit
                                  To:
                                    LDP/STP reg0, reg1, [reg2, #ofs]
                                }
                                taicpu(p).opcode := TargetOpcode;
                                if TargetOpcode = A_STP then
                                  DebugMsg(SPeepholeOptimization + 'StrStr2Stp', p)
                                else
                                  DebugMsg(SPeepholeOptimization + 'LdrLdr2Ldp', p);
                                taicpu(p).ops := 3;
                                taicpu(p).loadref(2, taicpu(p).oper[1]^.ref^);
                                taicpu(p).loadreg(1, taicpu(hp1).oper[0]^.reg);

                                asml.Remove(hp1);
                                hp1.Free;
                                Result := True;
                                Exit;
                              end;
                          end
                        else if (OffsetVal = -ValidOffset) then
                          begin
                            if (taicpu(hp1).oper[1]^.ref^.offset >= MinOffset) and (taicpu(p).oper[1]^.ref^.offset <= MaxOffset) then
                              begin
                                { Convert:
                                    LDR/STR reg0, [reg2, #ofs + 8] // 4 if registers are 32-bit
                                    ...
                                    LDR/STR reg1. [reg2, #ofs]
                                  To:
                                    LDP/STP reg1, reg0, [reg2, #ofs]
                                }
                                taicpu(p).opcode := TargetOpcode;
                                if TargetOpcode = A_STP then
                                  DebugMsg(SPeepholeOptimization + 'StrStr2Stp (reverse)', p)
                                else
                                  DebugMsg(SPeepholeOptimization + 'LdrLdr2Ldp (reverse)', p);
                                taicpu(p).ops := 3;
                                taicpu(p).loadref(2, taicpu(hp1).oper[1]^.ref^);
                                taicpu(p).loadreg(1, taicpu(p).oper[0]^.reg);
                                taicpu(p).loadreg(0, taicpu(hp1).oper[0]^.reg);

                                asml.Remove(hp1);
                                hp1.Free;
                                Result := True;
                                Exit;
                              end;
                          end;
                      end;
                  end
                else
                  Break;

                { Don't continue looking for LDR/STR pairs if the address register
                  gets modified }
                if RegModifiedByInstruction(taicpu(p).oper[1]^.ref^.base, hp1) then
                  Break;

                hp1_last := hp1;
              end;
        end;
    end;


  {
    optimize
      mov   xA,xB
      ...             (instructions not writing xA or xB, reads of xA)
      op    xB,...    (xA still live)
      ...             (code until xA and xB are both released)

    into
      ...             (reads of xA replaced by xB)
      op    xA,...
      ...             (xA and xB swapped)

    Such moves remain if the register allocator assigned the same register to
    the source of a copy and to a value calculated from it.
  }
  function TCpuAsmOptimizer.RemoveMovBySwappingRegs(var p: tai): Boolean;
    const
      MaxScan = 32;
    var
      RegA, RegB: TRegister;
      hp, hp1, W: tai;
      Count: longint;
      LiveA, LiveB, WPassed: boolean;

      { replaces RegA by RegB and after W also RegB by RegA, up to W, RegB
        still contains the copied value }
      procedure RenameReg(var reg: TRegister);
        begin
          if SuperRegistersEqual(reg, RegA) then
            setsupreg(reg, getsupreg(RegB))
          else if WPassed and SuperRegistersEqual(reg, RegB) then
            setsupreg(reg, getsupreg(RegA));
        end;

      procedure RenameOperands(instr: taicpu);
        var
          j: longint;
        begin
          for j := 0 to instr.ops - 1 do
            case instr.oper[j]^.typ of
              top_reg:
                RenameReg(instr.oper[j]^.reg);
              top_ref:
                begin
                  RenameReg(instr.oper[j]^.ref^.base);
                  RenameReg(instr.oper[j]^.ref^.index);
                end;
              else
                ;
            end;
        end;

    begin
      Result := False;
      if (taicpu(p).ops <> 2) or
        (taicpu(p).condition <> C_None) or
        (taicpu(p).oppostfix <> PF_None) or
        (taicpu(p).oper[1]^.typ <> top_reg) then
        Exit;
      RegA := taicpu(p).oper[0]^.reg;
      RegB := taicpu(p).oper[1]^.reg;
      { the frame pointer, lr, sp and xzr cannot be swapped }
      if (RegA = RegB) or
        (getregtype(RegA) <> R_INTREGISTER) or
        (getsubreg(RegA) <> R_SUBQ) or
        (getsupreg(RegA) > RS_X28) or
        (getsupreg(RegB) > RS_X28) then
        Exit;

      { first part: look for the instruction W writing RegB }
      W := nil;
      hp := tai(p.Next);
      Count := 0;
      while not Assigned(W) do
        begin
          if not Assigned(hp) then
            Exit;
          case hp.typ of
            ait_regalloc:
              if SuperRegistersEqual(tai_regalloc(hp).reg, RegA) or
                SuperRegistersEqual(tai_regalloc(hp).reg, RegB) then
                Exit;
            ait_instruction:
              begin
                Inc(Count);
                if (Count > MaxScan) or
                  is_calljmp(taicpu(hp).opcode) or
                  RegModifiedByInstruction(RegA, hp) then
                  Exit;
                if RegModifiedByInstruction(RegB, hp) then
                  begin
                    { RegB must be the destination and not be modified in
                      another way, e.g. by movk or a pre-/post-indexed reference }
                    if (taicpu(hp).oper[0]^.typ <> top_reg) or
                      not SuperRegistersEqual(taicpu(hp).oper[0]^.reg, RegB) or
                      (taicpu(hp).spilling_get_operation_type(0) <> operand_write) then
                      Exit;
                    W := hp;
                  end;
              end;
            else
              if not (hp.typ in SkipInstr) then
                Exit;
          end;
          hp := tai(hp.Next);
        end;

      { second part: check that RegA and RegB are released before any
        label, jump or call }
      LiveA := True;
      LiveB := True;
      while LiveA or LiveB do
        begin
          if not Assigned(hp) then
            Exit;
          case hp.typ of
            ait_regalloc:
              if tai_regalloc(hp).ratype in [ra_alloc, ra_dealloc] then
                begin
                  if SuperRegistersEqual(tai_regalloc(hp).reg, RegA) then
                    LiveA := tai_regalloc(hp).ratype = ra_alloc
                  else if SuperRegistersEqual(tai_regalloc(hp).reg, RegB) then
                    LiveB := tai_regalloc(hp).ratype = ra_alloc;
                end;
            ait_instruction:
              begin
                Inc(Count);
                if (Count > MaxScan) or
                  is_calljmp(taicpu(hp).opcode) then
                  Exit;
              end;
            else
              if not (hp.typ in SkipInstr) then
                Exit;
          end;
          hp := tai(hp.Next);
        end;

      { everything is fine, do the transformation; hp is the first tai after
        the range in which RegA and RegB are swapped }
      DebugMsg(SPeepholeOptimization + 'Removed mov by swapping registers (MovOp2Op)', p);
      Result := True;
      hp1 := tai(p.Next);
      RemoveCurrentP(p);
      WPassed := False;
      while hp1 <> hp do
        begin
          case hp1.typ of
            ait_instruction:
              begin
                RenameOperands(taicpu(hp1));
                if hp1 = W then
                  begin
                    setsupreg(taicpu(W).oper[0]^.reg, getsupreg(RegA));
                    WPassed := True;
                  end;
              end;
            ait_regalloc:
              RenameReg(tai_regalloc(hp1).reg);
            else
              ;
          end;
          hp1 := tai(hp1.Next);
        end;
    end;


  function TCpuAsmOptimizer.OptPass2MOV(var p: tai): Boolean;
    var
      hp1: tai;
      X: Integer;
    begin
      Result := RemoveMovBySwappingRegs(p);
      if Result then
        Exit;

      { Merge MOV and CSEL instructions left behind by OptPass2B - that is,
        change:

          mov  r0,r1
          csel r0,r2,r0,cond

        To:
          csel r0,r2,r1,cond

        (Also if r0 is the second operand)
      }
      if (taicpu(p).oper[1]^.typ = top_reg) and
        GetNextInstructionUsingReg(p, hp1, taicpu(p).oper[0]^.reg) and
        (hp1.typ = ait_instruction) and
        (taicpu(hp1).opcode = A_CSEL) and
        (taicpu(hp1).oper[0]^.reg = taicpu(p).oper[0]^.reg) and
        not RegModifiedBetween(taicpu(p).oper[1]^.reg, p, hp1) then
        begin
          { Use "Result" to note if a change was made so we only have to do
            expensive register allocation once }
          for X := 1 to 2 do
            if (taicpu(hp1).oper[X]^.reg = taicpu(p).oper[0]^.reg) then
              begin
                taicpu(hp1).oper[X]^.reg := taicpu(p).oper[1]^.reg;
                Result := True;
              end;

          if Result then
            begin
              DebugMSg(SPeepholeOptimization + 'MovCSel2CSel', p);
              { Don't need to allocate the zero register - so save time by
                skipping it in this case }
              if getsupreg(taicpu(p).oper[1]^.reg) <> RS_XZR then
                AllocRegBetween(taicpu(p).oper[1]^.reg, p, hp1, UsedRegs);
              RemoveCurrentP(p);
              Exit;
            end;
        end;
    end;


  { Are the flags still needed after the conditional jump? This happens if the
    same comparison after the jump has been removed. The register allocation
    doesn't contain the information, because flags are only released there }
  function TCpuAsmOptimizer.FlagsUsedAfterJump(jump: tai): boolean;
    var
      i: longint;
    begin
      Result:=false;
      { the flags are never used after a label }
      while GetNextInstruction(jump,jump) and
        (jump.typ=ait_instruction) do
        begin
          if (taicpu(jump).condition<>C_None) or
             (taicpu(jump).opcode in [A_ADC,A_SBC,A_NGC,A_MRS]) then
            exit(true);
          for i:=0 to taicpu(jump).ops-1 do
            if taicpu(jump).oper[i]^.typ=top_conditioncode then
              exit(true);
          if is_calljmp(taicpu(jump).opcode) or
             (taicpu(jump).oppostfix=PF_S) or
             (taicpu(jump).opcode in [A_CMP,A_CMN,A_TST,A_FCMP,A_FCMPE]) then
            exit;
        end;
    end;


  {
    optimize
      ldr   reg1,[ref]
      ...                       (only conditional jumps, no call, no label, no
                                 write to memory that might be the same, no
                                 change of reg1 and the registers used by ref)
      ldr   reg2,[ref]

    into

      ldr   reg1,[ref]
      ...
      mov   reg2,reg1           (or nothing if reg1 and reg2 are the same)

    This also follows a conditional jump to a label that can not be reached in
    another way: "while (j>=lo) and (a[j]>t) do begin a[j+1]:=a[j]; ..."
  }
  function TCpuAsmOptimizer.PostPeepholeOptLDR(var p: tai): boolean;
    const
      MaxScan = 24;
    var
      LoadRef: treference;
      SrcReg: TRegister;
      LoadSize: longint;
      prev: tai;

    { the label the conditional jump goes to if nothing else reaches it }
    function OnlyTarget(jump: tai; out lab: tai): boolean;
      var
        sym: tasmlabel;
        prev: tai;
        op: longint;
      begin
        Result:=false;
        lab:=nil;
        op:=taicpu(jump).ops-1;
        if (op<0) or (taicpu(jump).oper[op]^.typ<>top_ref) or
          not assigned(taicpu(jump).oper[op]^.ref^.symbol) or
          not(taicpu(jump).oper[op]^.ref^.symbol is TAsmLabel) then
          exit;
        sym:=TAsmLabel(taicpu(jump).oper[op]^.ref^.symbol);
        if sym.getrefs<>1 then
          exit;
        lab:=getlabelwithsym(sym);
        if not assigned(lab) or
          not GetLastInstruction(lab,prev) or
          (prev.typ<>ait_instruction) or
          (taicpu(prev).condition<>C_None) or
          not(taicpu(prev).opcode in [A_B,A_RET]) then
          exit;
        Result:=true;
      end;


    { looks for other loads after start }
    function Scan(start: tai; count: longint; follow: boolean): boolean;
      var
        hp, hp2, lab: tai;
        i: longint;
        HasRef: boolean;
        AccessSize: longint;
      begin
        Result:=false;
        hp:=start;
        while (count>0) and GetNextInstruction(hp,hp2) and
          (hp2.typ=ait_instruction) do
          begin
            hp:=hp2;
            dec(count);
            if ((taicpu(hp).opcode=A_B) and (taicpu(hp).condition<>C_None)) or
              (taicpu(hp).opcode in [A_CBZ,A_CBNZ,A_TBZ,A_TBNZ]) then
              begin
                if follow and OnlyTarget(hp,lab) and
                  Scan(lab,count,false) then
                  begin
                    AllocRegBetween(SrcReg,p,hp,UsedRegs);
                    Result:=true;
                  end;
                continue;
              end;
            if (taicpu(hp).condition<>C_None) or
              is_calljmp(taicpu(hp).opcode) or
              (taicpu(hp).opcode in [A_SVC,A_HVC,A_SMC,A_BRK,A_HLT,
                A_DMB,A_DSB,A_ISB,A_MSR,A_DC,A_TLBI,A_HINT,A_WFE,A_WFI,
                A_SEV,A_CLREX,A_YIELD]) then
              exit;

            HasRef:=false;
            if not(taicpu(hp).opcode in [A_ADR,A_ADRP,A_ADD]) then
              for i:=0 to taicpu(hp).ops-1 do
                if taicpu(hp).oper[i]^.typ=top_ref then
                  HasRef:=true;

            if HasRef then
              case taicpu(hp).opcode of
                A_LDR,A_LDUR:
                  if (taicpu(hp).ops=2) and
                    (taicpu(hp).oppostfix=taicpu(p).oppostfix) and
                    (getregtype(taicpu(hp).oper[0]^.reg)=R_INTREGISTER) and
                    (getsubreg(taicpu(hp).oper[0]^.reg)=getsubreg(SrcReg)) and
                    RefsEqual(taicpu(hp).oper[1]^.ref^,LoadRef) then
                    begin
                      DebugMsg(SPeepholeOptimization+'Value is already loaded (LdrLdr2LdrMov)',hp);
                      AllocRegBetween(SrcReg,start,hp,UsedRegs);
                      Result:=true;
                      if taicpu(hp).oper[0]^.reg=SrcReg then
                        begin
                          hp2:=hp;
                          { there is always an instruction or a label before it }
                          GetLastInstruction(hp,hp);
                          RemoveInstruction(hp2);
                          continue;
                        end;
                      taicpu(hp).opcode:=A_MOV;
                      taicpu(hp).oppostfix:=PF_None;
                      taicpu(hp).loadreg(1,SrcReg);
                    end;
                A_LDP:
                  ;
                A_STR,A_STUR,A_STP:
                  begin
                    AccessSize:=MemAccessSize(taicpu(hp));
                    if (AccessSize=0) or
                      RefsMightOverlap(taicpu(hp).oper[taicpu(hp).ops-1]^.ref^,LoadRef,AccessSize,LoadSize) then
                      exit;
                  end;
                else
                  exit;
              end;

            if RegModifiedByInstruction(SrcReg,hp) or
              ((LoadRef.base<>NR_NO) and RegModifiedByInstruction(LoadRef.base,hp)) or
              ((LoadRef.index<>NR_NO) and RegModifiedByInstruction(LoadRef.index,hp)) then
              exit;
          end;
      end;

    begin
      Result:=false;
      if (taicpu(p).condition<>C_None) or
        (taicpu(p).ops<>2) or
        (taicpu(p).oper[1]^.typ<>top_ref) then
        exit;
      SrcReg:=taicpu(p).oper[0]^.reg;
      LoadRef:=taicpu(p).oper[1]^.ref^;
      LoadSize:=MemAccessSize(taicpu(p));
      { mov x19,x0
        ldr x0,[x0]
        the address is still in x19 }
      if (LoadRef.base<>NR_NO) and
        (LoadRef.base<>NR_SP) and
        (LoadRef.index=NR_NO) and
        (getsupreg(LoadRef.base)=getsupreg(SrcReg)) and
        (getregtype(SrcReg)=R_INTREGISTER) and
        GetLastInstruction(p,prev) and
        MatchInstruction(prev,A_MOV,[C_None],[PF_None]) and
        (taicpu(prev).ops=2) and
        (taicpu(prev).oper[0]^.typ=top_reg) and
        (getregtype(taicpu(prev).oper[0]^.reg)=R_INTREGISTER) and
        (getsupreg(taicpu(prev).oper[0]^.reg)<>getsupreg(SrcReg)) and
        MatchOperand(taicpu(prev).oper[1]^,LoadRef.base) then
        LoadRef.base:=taicpu(prev).oper[0]^.reg;
      if (getregtype(SrcReg)<>R_INTREGISTER) or
        (getsupreg(SrcReg)=RS_XZR) or
        (LoadRef.addressmode<>AM_OFFSET) or
        (LoadRef.refaddr<>addr_no) or
        (LoadRef.volatility<>[]) or
        (LoadSize=0) or
        ((LoadRef.base<>NR_NO) and (getsupreg(LoadRef.base)=getsupreg(SrcReg))) or
        ((LoadRef.index<>NR_NO) and (getsupreg(LoadRef.index)=getsupreg(SrcReg))) then
        exit;
      Scan(p,MaxScan,true);
    end;


  { ubfiz x1,x0,#0,#32 only clears the upper 32 bits. This is the last pass, so
    that nothing takes the move for one that copies 32 of 32 bits any more }
  { A search loop (see optsearch) doesn't have to wait for the copy of the index:

      mov  w1,w0                          ldr  w2,[x3,w0,sxtw #2]
      add  w0,w0,#1                 =>    mov  w1,w0
      ldr  w2,[x3,w1,sxtw #2]             add  w0,w0,#1
  }
  function TCpuAsmOptimizer.PostPeepholeOptMOV(var p: tai): boolean;
    var
      hp1,hp2 : tai;
      ref : preference;
      old,new : tregister;

    function usesreg(r,part : tregister) : boolean;
      begin
        result:=(r<>NR_NO) and (getregtype(r)=getregtype(part)) and (getsupreg(r)=getsupreg(part));
      end;

    begin
      Result:=false;
      if (taicpu(p).ops<>2) or
         (taicpu(p).oper[1]^.typ<>top_reg) then
        exit;
      old:=taicpu(p).oper[0]^.reg;
      new:=taicpu(p).oper[1]^.reg;
      if (getregtype(old)<>R_INTREGISTER) or
         (getregtype(new)<>R_INTREGISTER) or
         (getsubreg(old)<>getsubreg(new)) or
         (getsupreg(old)=getsupreg(new)) or
         (getsupreg(old) in [RS_SP,RS_XZR]) or
         (getsupreg(new) in [RS_SP,RS_XZR]) then
        exit;
      if not GetNextInstruction(p,hp1) or
         (hp1.typ<>ait_instruction) or
         not(taicpu(hp1).opcode in [A_ADD,A_SUB]) or
         (taicpu(hp1).oppostfix<>PF_None) or
         (taicpu(hp1).ops<>3) or
         not MatchOperand(taicpu(hp1).oper[0]^,new) or
         not MatchOperand(taicpu(hp1).oper[1]^,new) or
         (taicpu(hp1).oper[2]^.typ<>top_const) then
        exit;
      if not GetNextInstruction(hp1,hp2) or
         (hp2.typ<>ait_instruction) or
         (taicpu(hp2).opcode<>A_LDR) or
         (taicpu(hp2).ops<>2) or
         (taicpu(hp2).oper[0]^.typ<>top_reg) or
         (taicpu(hp2).oper[1]^.typ<>top_ref) then
        exit;
      ref:=taicpu(hp2).oper[1]^.ref;
      if (ref^.addressmode<>AM_OFFSET) or
         not(ref^.refaddr in [addr_no,addr_pageoffset,addr_gotpageoffset]) or
         { the register that is loaded must not be needed before }
         usesreg(taicpu(hp2).oper[0]^.reg,old) or
         usesreg(taicpu(hp2).oper[0]^.reg,new) or
         { the value after the addition }
         usesreg(ref^.base,new) or
         usesreg(ref^.index,new) or
         { only the part that has been copied }
         (usesreg(ref^.base,old) and (ref^.base<>old)) or
         (usesreg(ref^.index,old) and (ref^.index<>old)) or
         not(usesreg(ref^.base,old) or usesreg(ref^.index,old)) then
        exit;
      DebugMsg(SPeepholeOptimization + 'MovAddLdr2LdrMovAdd', p);
      if ref^.base=old then
        ref^.base:=new;
      if ref^.index=old then
        ref^.index:=new;
      AllocRegBetween(taicpu(hp2).oper[0]^.reg,p,hp2,UsedRegs);
      AsmL.Remove(hp2);
      AsmL.InsertBefore(hp2,p);
      p:=hp2;
      Result:=true;
    end;


  function TCpuAsmOptimizer.PostPeepholeOptUBFIZ(var p: tai): boolean;
    var
      hp1: tai;
      dst: TRegister;
      count, i: longint;
      used: boolean;
    begin
      Result:=false;
      if (taicpu(p).ops<>4) or
        (taicpu(p).oper[1]^.typ<>top_reg) or
        (taicpu(p).oper[2]^.typ<>top_const) or
        (taicpu(p).oper[2]^.val<>0) or
        (taicpu(p).oper[3]^.typ<>top_const) or
        (taicpu(p).oper[3]^.val<>32) then
        exit;
      dst:=taicpu(p).oper[0]^.reg;
      if getsupreg(dst)<>getsupreg(taicpu(p).oper[1]^.reg) then
        begin
          DebugMsg(SPeepholeOptimization+'Ubfiz2Mov done',p);
          taicpu(p).opcode:=A_MOV;
          setsubreg(taicpu(p).oper[0]^.reg,R_SUBD);
          setsubreg(taicpu(p).oper[1]^.reg,R_SUBD);
          taicpu(p).ops:=2;
          exit;
        end;
      { not needed if only the lower 32 bits are used afterwards }
      hp1:=p;
      for count:=1 to 12 do
        begin
          if not GetNextInstruction(hp1,hp1) or
            (hp1.typ<>ait_instruction) or
            is_calljmp(taicpu(hp1).opcode) then
            exit;
          used:=RegInInstruction(dst,hp1);
          if used then
            for i:=0 to taicpu(hp1).ops-1 do
              case taicpu(hp1).oper[i]^.typ of
                top_reg:
                  if (getregtype(taicpu(hp1).oper[i]^.reg)=R_INTREGISTER) and
                    (getsupreg(taicpu(hp1).oper[i]^.reg)=getsupreg(dst)) and
                    (getsubreg(taicpu(hp1).oper[i]^.reg)<>R_SUBD) then
                    exit;
                top_const,
                top_conditioncode,
                top_shifterop:
                  ;
                else
                  exit;
              end;
          if RegEndOfLife(dst,taicpu(hp1)) then
            begin
              DebugMsg(SPeepholeOptimization+'Upper bits are not used (Ubfiz2Nop)',p);
              Result:=RemoveCurrentP(p);
              exit;
            end;
        end;
    end;


  function TCpuAsmOptimizer.PostPeepholeOptAND(var p: tai): Boolean;
    var
      hp1, hp2: tai;
      hp3: taicpu;
      bitval : cardinal;
    begin
      Result:=false;
      {
        and reg1,reg0,<const=power of 2>
        cmp reg1,#0
        <reg1 end of life>
        b.e/b.ne label

        into

        tb(n)z reg0,<power of 2>,label
      }
      if MatchOpType(taicpu(p),top_reg,top_reg,top_const) and
        (PopCnt(QWord(taicpu(p).oper[2]^.val))=1) and
        GetNextInstruction(p,hp1) and
        MatchInstruction(hp1,A_CMP,[PF_None]) and
        MatchOpType(taicpu(hp1),top_reg,top_const) and
        (taicpu(hp1).oper[1]^.val=0) and
        MatchOperand(taicpu(p).oper[0]^,taicpu(hp1).oper[0]^) and
        RegEndOfLife(taicpu(p).oper[0]^.reg, taicpu(hp1)) and
        GetNextInstruction(hp1,hp2) and
        MatchInstruction(hp2,A_B,[PF_None]) and
        (taicpu(hp2).condition in [C_EQ,C_NE]) and
        not FlagsUsedAfterJump(hp2) then
        begin
           bitval:=BsfQWord(qword(taicpu(p).oper[2]^.val));
           case taicpu(hp2).condition of
            C_NE:
              hp3:=taicpu.op_reg_const_ref(A_TBNZ,taicpu(p).oper[1]^.reg,bitval,taicpu(hp2).oper[0]^.ref^);
            C_EQ:
              hp3:=taicpu.op_reg_const_ref(A_TBZ,taicpu(p).oper[1]^.reg,bitval,taicpu(hp2).oper[0]^.ref^);
            else
              Internalerror(2021100201);
          end;
          taicpu(hp3).fileinfo:=taicpu(hp1).fileinfo;
          asml.insertbefore(hp3, hp1);

          RemoveInstruction(hp1);
          RemoveInstruction(hp2);
          RemoveCurrentP(p);
          DebugMsg(SPeepholeOptimization + 'AndCmpB.E/NE2Tbnz/Tbz done', p);
          Result:=true;
        end;
    end;


  { Two tests that decide together whether a jump is taken need only one jump,
    which can be predicted better:

        cmp   reg1,#0
        b.eq  .L2
        cmp   reg1,reg2
        b.ne  .L1
      .L2:

    into

        cmp   reg1,#0
        ccmp  reg1,reg2,#4,ne
        b.ne  .L1
      .L2:

    and the same if both jumps have the same target. ccmp sets the flags to the
    given value if its condition is not met. jump is the first jump }
  function TCpuAsmOptimizer.MergeCompareAndJump(jump: tai): boolean;
    const
      { flags for which the condition is true }
      trueflags: array[C_EQ..C_LE] of byte =
        { EQ NE HS LO MI PL VS VC HI LS GE LT GT LE }
        (  4, 0, 2, 0, 8, 0, 1, 0, 2, 0, 0, 8, 0, 4);
    var
      cmp2, jump2, next: tai;
      firsttarget, secondtarget: tasmlabel;
      firstcond, secondcond, flagscond: tasmcond;
    begin
      Result:=false;
      if not(cs_opt_level2 in current_settings.optimizerswitches) or
        not MatchInstruction(jump,A_B,[PF_None]) or
        not(taicpu(jump).condition in [C_EQ..C_LE]) or
        not IsJumpToLabel(taicpu(jump)) or
        not GetNextInstruction(jump,cmp2) or
        not MatchInstruction(cmp2,[A_CMP,A_CMN],[C_None],[PF_None]) or
        (taicpu(cmp2).ops<>2) or
        (taicpu(cmp2).oper[0]^.typ<>top_reg) or
        (getsupreg(taicpu(cmp2).oper[0]^.reg)>=RS_XZR) or
        not(((taicpu(cmp2).oper[1]^.typ=top_const) and
             (taicpu(cmp2).oper[1]^.val>=0) and
             (taicpu(cmp2).oper[1]^.val<=31)) or
            ((taicpu(cmp2).oper[1]^.typ=top_reg) and
             (getsupreg(taicpu(cmp2).oper[1]^.reg)<RS_XZR) and
             (getsubreg(taicpu(cmp2).oper[1]^.reg)=getsubreg(taicpu(cmp2).oper[0]^.reg)))) or
        not GetNextInstruction(cmp2,jump2) or
        not MatchInstruction(jump2,A_B,[PF_None]) or
        not(taicpu(jump2).condition in [C_EQ..C_LE]) or
        not IsJumpToLabel(taicpu(jump2)) then
        exit;

      firsttarget:=tasmlabel(JumpTargetOp(taicpu(jump))^.ref^.symbol);
      secondtarget:=tasmlabel(JumpTargetOp(taicpu(jump2))^.ref^.symbol);
      firstcond:=taicpu(jump).condition;
      secondcond:=taicpu(jump2).condition;
      if firsttarget=secondtarget then
        flagscond:=secondcond
      else
        begin
          next:=tai(jump2.next);
          if not FindLabel(firsttarget,next) then
            exit;
          flagscond:=inverse_cond(secondcond);
        end;

      { does anything else use the result of the second comparison? }
      if FlagsUsedAfterJump(jump2) then
        exit;

      if taicpu(cmp2).opcode=A_CMP then
        taicpu(cmp2).opcode:=A_CCMP
      else
        taicpu(cmp2).opcode:=A_CCMN;
      taicpu(cmp2).allocate_oper(4);
      taicpu(cmp2).ops:=4;
      taicpu(cmp2).loadconst(2,trueflags[flagscond]);
      taicpu(cmp2).loadconditioncode(3,inverse_cond(firstcond));
      AllocRegBetween(NR_DEFAULTFLAGS,jump,cmp2,UsedRegs);
      firsttarget.decrefs;
      DebugMsg(SPeepholeOptimization + 'CmpBccCmpBcc2CmpCcmpBcc done', cmp2);
      RemoveInstruction(jump);
      Result:=true;
    end;


  function TCpuAsmOptimizer.PostPeepholeOptCMP(var p : tai): boolean;
    var
     hp1,hp2: tai;
     count: longint;
    begin
      Result:=false;
      { the jump behind the comparison may be merged with several others }
      count:=0;
      hp1:=p;
      while (count<3) and
        GetNextInstruction(hp1,hp1) do
        begin
          if MatchInstruction(hp1,[A_CCMP,A_CCMN],[C_None],[PF_None]) then
            continue;
          if not MergeCompareAndJump(hp1) then
            break;
          inc(count);
          Result:=true;
          hp1:=p;
        end;
      if Result then
        exit;
      {
         cmp reg0,#0
         b.e/b.ne label

         into

         cb(n)z reg0,label
      }
      if MatchOpType(taicpu(p),top_reg,top_const) and
        (taicpu(p).oper[0]^.reg<>NR_SP) and
        (taicpu(p).oper[1]^.val=0) and
        GetNextInstruction(p,hp1) and
        MatchInstruction(hp1,A_B,[PF_None]) and
        (taicpu(hp1).condition in [C_EQ,C_NE]) and
        not FlagsUsedAfterJump(hp1) then
        begin
          case taicpu(hp1).condition of
            C_NE:
              hp2:=taicpu.op_reg_sym_ofs(A_CBNZ,taicpu(p).oper[0]^.reg,taicpu(hp1).oper[0]^.ref^.symbol,taicpu(hp1).oper[0]^.ref^.offset);
            C_EQ:
              hp2:=taicpu.op_reg_sym_ofs(A_CBZ,taicpu(p).oper[0]^.reg,taicpu(hp1).oper[0]^.ref^.symbol,taicpu(hp1).oper[0]^.ref^.offset);
            else
              Internalerror(2019090801);
          end;
          taicpu(hp2).fileinfo:=taicpu(hp1).fileinfo;
          asml.insertbefore(hp2, hp1);

          asml.remove(p);
          asml.remove(hp1);
          p.free;
          hp1.free;
          p:=hp2;
          DebugMsg(SPeepholeOptimization + 'CMPB.E/NE2CBNZ/CBZ done', p);
          Result:=true;
          exit;
        end;
      {
         sub reg0,reg1,op                       (or add)
         cmp reg0,#0
         b.ge/b.lt label

         into

         subs reg0,reg1,op
         b.pl/b.mi label
      }
      if MatchOpType(taicpu(p),top_reg,top_const) and
        (taicpu(p).oper[1]^.val=0) and
        GetNextInstruction(p,hp1) and
        MatchInstruction(hp1,A_B,[PF_None]) and
        (taicpu(hp1).condition in [C_GE,C_LT]) and
        GetLastInstruction(p,hp2) and
        MatchInstruction(hp2,[A_ADD,A_SUB],[C_None],[PF_None]) and
        (taicpu(hp2).oper[0]^.reg=taicpu(p).oper[0]^.reg) and
        (getsupreg(taicpu(p).oper[0]^.reg)<RS_XZR) and
        (taicpu(hp2).oper[2]^.typ in [top_const,top_reg]) and
        not FlagsUsedAfterJump(hp1) then
        begin
          DebugMsg(SPeepholeOptimization + 'SubCmpB2SubsB done', p);
          taicpu(hp2).oppostfix:=PF_S;
          if taicpu(hp1).condition=C_GE then
            taicpu(hp1).condition:=C_PL
          else
            taicpu(hp1).condition:=C_MI;
          AllocRegBetween(NR_DEFAULTFLAGS,hp2,hp1,UsedRegs);
          RemoveCurrentP(p,hp1);
          Result:=true;
        end;
    end;


  function TCpuAsmOptimizer.PostPeepholeOptTST(var p : tai): boolean;
    var
      hp1: tai;
      hp3: taicpu;
      bitval : cardinal;
      swapoper: poper;
    begin
      Result:=false;
      if MatchOpType(taicpu(p),top_reg,top_const) and
        (PopCnt(QWord(taicpu(p).oper[1]^.val))=1) and
        GetNextInstruction(p,hp1) then
        begin
          {
            tst reg1,<const=power of 2>
            b.e/b.ne label

            into

            tb(n)z reg0,<index of said power of 2>,label
          }
          if MatchInstruction(hp1,A_B,[C_EQ,C_NE],[PF_None]) and
            not FlagsUsedAfterJump(hp1) then
            begin
               bitval:=BsfQWord(qword(taicpu(p).oper[1]^.val));
               case taicpu(hp1).condition of
                C_NE:
                  hp3:=taicpu.op_reg_const_ref(A_TBNZ,taicpu(p).oper[0]^.reg,bitval,taicpu(hp1).oper[0]^.ref^);
                C_EQ:
                  hp3:=taicpu.op_reg_const_ref(A_TBZ,taicpu(p).oper[0]^.reg,bitval,taicpu(hp1).oper[0]^.ref^);
                else
                  Internalerror(2021100210);
              end;
              taicpu(hp3).fileinfo:=taicpu(p).fileinfo;
              asml.insertafter(hp3, p);

              RemoveInstruction(hp1);
              RemoveCurrentP(p, hp3);
              DebugMsg(SPeepholeOptimization + 'TST; B(E/NE) -> TB(Z/NZ) done', p);
              Result:=true;
              Exit;
            end;

          {
            tst  reg1,#1
            cset reg2,ne

            into

            and  reg2,reg1,#1
          }
          if (taicpu(p).oper[1]^.val=1) and
            MatchInstruction(hp1,A_CSET,[PF_None]) and
            (taicpu(hp1).oper[1]^.typ=top_conditioncode) and
            (taicpu(hp1).oper[1]^.cc=C_NE) then
            begin
              if not FlagsUsedAfterJump(hp1) then
                begin
                  taicpu(p).opcode:=A_AND;
                  taicpu(p).allocate_oper(2);
                  taicpu(p).ops:=3;
                  taicpu(p).loadconst(2,1);
                  { Move p.oper[0] to p.oper[1] and hp1.oper[0] to p.oper[0] by cycling the pointers }
                  swapoper:=taicpu(p).oper[0];
                  taicpu(p).oper[0]:=taicpu(hp1).oper[0];
                  taicpu(hp1).oper[0]:=taicpu(p).oper[1];
                  taicpu(p).oper[1]:=swapoper;

                  if (taicpu(p).oper[0]^.reg<>taicpu(p).oper[1]^.reg) then
                    begin
                      { p.oper[0] contains the register that was written to by CSET.
                        Since we're deleting the next instruction, update UsedRegs directly }
                      AllocRegBetween(taicpu(p).oper[1]^.reg, p, hp1, UsedRegs);

                      { Ensure the registers are the same size (if the destination register
                        is shrunk fro 64 bits to 32 bits, the upper 32 bits will be set to
                        zero, preserving existing behaviour since only the least significant
                        bit is set or cleared with everything else zeroed }
                      setsubreg(taicpu(p).oper[0]^.reg, getsubreg(taicpu(p).oper[1]^.reg));
                    end;

                  RemoveInstruction(hp1);
                  DebugMsg(SPeepholeOptimization + 'TST #1; CSET NE -> AND #1 done', p);
                  Result:=true;
                  Exit;
                end;
            end;
        end;
    end;


  function TCpuAsmOptimizer.PrePeepHoleOptsCpu(var p: tai): boolean;
    begin
      result := false;
      if p.typ=ait_instruction then
        begin
          case taicpu(p).opcode of
            A_SBFX,
            A_UBFX:
              Result:=OptPreSBFXUBFX(p);
            else
              ;
          end;
        end;
    end;


  function TCpuAsmOptimizer.PeepHoleOptPass1Cpu(var p: tai): boolean;
    begin
      result := false;
      if p.typ=ait_instruction then
        begin
          case taicpu(p).opcode of
            A_B:
              Result:=OptPass1B(p);
            A_LDR:
              Result:=OptPass1LDR(p);
            A_STR:
              Result:=OptPass1STR(p);
            A_STUR:
              Result:=ForwardStoreToLoad(p);
            A_MOV:
              Result:=OptPass1Mov(p);
            A_MOVZ:
              Result:=OptPass1MOVZ(p);
            A_MOVI:
              Result:=OptPass1MOVI(p);
            A_STP:
              Result:=OptPass1STP(p);
            A_LSR,
            A_ROR,
            A_ASR,
            A_LSL:
              Result:=OptPass1Shift(p);
            A_AND:
              Result:=OptPass1And(p);
            A_LSRV,
            A_RORV,
            A_ASRV,
            A_LSLV,
            A_UDIV,
            A_SDIV,
            A_NEG,
            A_CSEL,
            A_ADD,
            A_ADC,
            A_SUB,
            A_SBC,
            A_BIC,
            A_EOR,
            A_ORR:
              Result:=OptPass1Data(p);
            A_MUL:
              Result:=OptPass1MUL(p);
            A_UXTB:
              Result:=OptPass1UXTB(p);
            A_UXTH:
              Result:=OptPass1UXTH(p);
            A_SXTB:
              Result:=OptPass1SXTB(p);
            A_SXTH:
              Result:=OptPass1SXTH(p);
            A_SXTW:
              Result:=OptPass1SXTW(p);
//            A_VLDR,
            A_FRINTA,
            A_FRINTI,
            A_FRINTM,
            A_FRINTN,
            A_FRINTP,
            A_FRINTX,
            A_FRINTZ,
            A_FCSEL,
            A_FMADD,
            A_FMSUB,
            A_FNMADD,
            A_FNMSUB,
            A_FNMUL,
            A_FADD,
            A_FMUL,
            A_FDIV,
            A_FSUB,
            A_FSQRT,
            A_FNEG,
            A_FCVT,
            A_FABS:
              Result:=OptPass1FData(p);
            A_FADDP,
            A_DUP:
              { only with a single number as result }
              if getsubreg(taicpu(p).oper[0]^.reg)=R_SUBMMD then
                Result:=OptPass1FData(p);
            A_FMOV:
              Result:=OptPass1FMov(p);
            else
              ;
          end;
        end;
    end;


  function TCpuAsmOptimizer.PeepHoleOptPass2Cpu(var p: tai): boolean;
    begin
      result := false;
      if p.typ=ait_instruction then
        begin
          case taicpu(p).opcode of
            A_AND,
            A_BIC:
              Result := OptPass2Bitwise(p);
            A_B:
              Result := OptPass2B(p);
            A_CSEL:
              Result := OptPass2CSEL(p);
            A_MOV:
              Result := OptPass2MOV(p);
            A_LDR,
            A_STR:
              Result := OptPass2LDRSTR(p);
            A_TST:
              Result := OptPass2TST(p);
            else
              ;
          end;
        end;
    end;


  { is it a memory location that is addressed with the stack pointer? }
  function IsStackRef(const op: toper): boolean;
    begin
      result:=(op.typ=top_ref) and
        (op.ref^.base=NR_SP) and
        (op.ref^.index=NR_NO) and
        not assigned(op.ref^.symbol);
    end;


  { change

      bl     abc
      ldp    x19,x20,[sp]
      ldp    x29,x30,[sp, #16]
      add    sp,sp,#32
      ret

    to

      ldp    x19,x20,[sp]
      ldp    x29,x30,[sp, #16]
      add    sp,sp,#32
      b      abc

    The exit code may also be reached by a jump. This is only possible if nothing
    in the stack frame is needed any more, so there must not be anything but
    saved registers }
  function TCpuAsmOptimizer.PostPeepholeOptCall(var p: tai): Boolean;

    { does anything in the routine use the frame pointer or the address of
      something in the stack frame? }
    function FrameIsUsed: boolean;
      var
        hp: tai;
        i: longint;
      begin
        result:=true;
        hp:=tai(asml.first);
        while assigned(hp) do
          begin
            if hp.typ=ait_instruction then
              case taicpu(hp).opcode of
                A_STP,A_LDP:
                  if RegInInstruction(NR_SP,hp) then
                    begin
                      { x29 and x30 are only saved and restored together }
                      if not IsStackRef(taicpu(hp).oper[2]^) then
                        exit;
                    end
                  else if RegInInstruction(NR_FP,hp) then
                    exit;
                A_STR,A_LDR:
                  if RegInInstruction(NR_FP,hp) or
                    (RegInInstruction(NR_SP,hp) and
                     not IsStackRef(taicpu(hp).oper[1]^)) then
                    exit;
                A_ADD,A_SUB,A_MOV:
                  if RegInInstruction(NR_SP,hp) or RegInInstruction(NR_FP,hp) then
                    begin
                      if (taicpu(hp).oper[0]^.typ<>top_reg) or
                        ((taicpu(hp).oper[0]^.reg<>NR_SP) and
                         (taicpu(hp).oper[0]^.reg<>NR_FP)) then
                        exit;
                      for i:=1 to taicpu(hp).ops-1 do
                        if (taicpu(hp).oper[i]^.typ=top_reg) and
                          (taicpu(hp).oper[i]^.reg<>NR_SP) then
                          exit;
                    end;
                else
                  if RegInInstruction(NR_SP,hp) or RegInInstruction(NR_FP,hp) then
                    exit;
              end;
            hp:=tai(hp.next);
          end;
        result:=false;
      end;

    { if the last call has become a jump and nothing is stored in the stack frame
      except for the frame pointer and the return address, no frame is needed }
    procedure RemoveUnusedFrame;
      var
        hp, next: tai;
        pass: longint;
      begin
        for pass:=1 to 2 do
          begin
            hp:=tai(asml.first);
            while assigned(hp) do
              begin
                next:=tai(hp.next);
                if hp.typ=ait_instruction then
                  begin
                    if (taicpu(hp).opcode in [A_STP,A_LDP]) and
                      (taicpu(hp).oper[0]^.reg=NR_FP) and
                      (taicpu(hp).oper[1]^.reg=NR_LR) and
                      IsStackRef(taicpu(hp).oper[2]^) and
                      (((taicpu(hp).opcode=A_STP) and
                        (taicpu(hp).oper[2]^.ref^.addressmode=AM_PREINDEXED) and
                        (taicpu(hp).oper[2]^.ref^.offset=-16)) or
                       ((taicpu(hp).opcode=A_LDP) and
                        (taicpu(hp).oper[2]^.ref^.addressmode=AM_POSTINDEXED) and
                        (taicpu(hp).oper[2]^.ref^.offset=16))) then
                      begin
                        if pass=2 then
                          RemoveInstruction(hp);
                      end
                    else if (taicpu(hp).opcode=A_MOV) and
                      (taicpu(hp).ops=2) and
                      MatchOperand(taicpu(hp).oper[0]^,NR_FP) and
                      MatchOperand(taicpu(hp).oper[1]^,NR_SP) then
                      begin
                        if pass=2 then
                          RemoveInstruction(hp);
                      end
                    else if (taicpu(hp).opcode in [A_BL,A_BLR]) or
                      RegInInstruction(NR_SP,hp) or
                      RegInInstruction(NR_FP,hp) or
                      RegInInstruction(NR_LR,hp) then
                      exit;
                  end;
                hp:=next;
              end;
          end;
      end;

    const
      maxexit = 14;
    var
      hp, target: tai;
      exitcode: array[1..maxexit] of tai;
      count, i: longint;
      framerestored: boolean;
    begin
      Result:=false;
      if not(cs_opt_level2 in current_settings.optimizerswitches) or
        (cs_opt_size in current_settings.optimizerswitches) or
        { a routine that has ended with a jump is missing in stack traces }
        (cs_use_lineinfo in current_settings.globalswitches) or
        (target_info.system=system_aarch64_win64) or
        not assigned(current_procinfo) or
        (current_procinfo.final_localsize<>0) or
        (current_procinfo.maxpushedparasize<>0) or
        current_procinfo.has_nestedprocs or
        (current_procinfo.procdef.proctypeoption=potype_exceptfilter) or
        (current_procinfo.flags*[pi_has_assembler_block,pi_is_assembler,pi_has_unwind_info,
          pi_uses_exceptions,pi_has_implicit_finally,pi_needs_implicit_finally]<>[]) then
        exit;
      if (taicpu(p).opcode=A_BLR) and
        ((taicpu(p).oper[0]^.typ<>top_reg) or
         (getsupreg(taicpu(p).oper[0]^.reg)>RS_X17)) then
        exit;
      if (taicpu(p).opcode=A_BL) and
        (taicpu(p).oper[0]^.typ<>top_ref) then
        exit;

      { find the exit code }
      count:=0;
      framerestored:=false;
      hp:=p;
      repeat
        hp:=tai(hp.next);
        if not assigned(hp) then
          exit;
        if hp.typ<>ait_instruction then
          begin
            if not(hp.typ in SkipInstr+[ait_label,ait_marker]) or
              ((hp.typ=ait_marker) and
               (tai_marker(hp).kind in [mark_AsmBlockStart,mark_AsmBlockEnd])) then
              exit;
            continue;
          end;
        case taicpu(hp).opcode of
          A_B:
            begin
              if (count<>0) or
                (taicpu(hp).condition<>C_None) or
                not IsJumpToLabel(taicpu(hp)) then
                exit;
              target:=getlabelwithsym(tasmlabel(JumpTargetOp(taicpu(hp))^.ref^.symbol));
              if not assigned(target) then
                exit;
              hp:=target;
              { protect against endless loops }
              inc(count);
              exitcode[count]:=nil;
              continue;
            end;
          A_LDP:
            begin
              if not IsStackRef(taicpu(hp).oper[2]^) then
                exit;
              if taicpu(hp).oper[0]^.reg=NR_FP then
                framerestored:=true;
            end;
          A_LDR:
            if not IsStackRef(taicpu(hp).oper[1]^) then
              exit;
          A_ADD:
            if (taicpu(hp).oper[0]^.typ<>top_reg) or
              (taicpu(hp).oper[0]^.reg<>NR_SP) then
              exit;
          A_RET:
            begin
              if (taicpu(hp).ops<>0) or not framerestored then
                exit;
              break;
            end;
          else
            exit;
        end;
        if count=maxexit then
          exit;
        inc(count);
        exitcode[count]:=hp;
      until false;

      if FrameIsUsed then
        exit;

      for i:=1 to count do
        if assigned(exitcode[i]) then
          asml.insertbefore(tai(exitcode[i].getcopy),p);
      if taicpu(p).opcode=A_BL then
        taicpu(p).opcode:=A_B
      else
        taicpu(p).opcode:=A_BR;
      DebugMsg(SPeepholeOptimization + 'Call2Jump done', p);
      RemoveDeadCodeAfterJump(p);
      RemoveUnusedFrame;
      Result:=true;
    end;


  function TCpuAsmOptimizer.PostPeepHoleOptsCpu(var p: tai): boolean;
    begin
      result := false;
      if p.typ=ait_instruction then
        begin
          case taicpu(p).opcode of
            A_MOV:
              Result:=PostPeepholeOptMOV(p);
            A_LDR,
            A_LDUR:
              Result:=PostPeepholeOptLDR(p);
            A_UBFIZ,
            A_UBFX:
              Result:=PostPeepholeOptUBFIZ(p);
            A_CMP:
              Result:=PostPeepholeOptCMP(p);
            A_AND:
              Result:=PostPeepholeOptAND(p);
            A_TST:
              Result:=PostPeepholeOptTST(p);
            A_BL,
            A_BLR:
              Result:=PostPeepholeOptCall(p);
            else
              ;
          end;
        end;
    end;


  { The code that can be executed before anything is called doesn't need a stack
    frame. The frame is set up when the first instruction is reached that needs
    it, so that a routine that finishes earlier does without it:

        stp   x19,x20,[sp,#-32]!             mov   x9,x0
        stp   x29,x30,[sp,#16]               ldr   x0,[x0]
        add   x29,sp,#16                     cbnz  x0,.L3
        mov   x19,x0                         mov   x0,x9
        ldr   x0,[x0]                        ret
        cbz   x0,.L1                  =>   .L3:
        bl    something                      stp   x19,x20,[sp,#-32]!
        ...                                  stp   x29,x30,[sp,#16]
      .L1:                                   add   x29,sp,#16
        mov   x0,x19                         mov   x19,x9
        ldp   x29,x30,[sp,#16]               bl    something
        ldp   x19,x20,[sp],#32               ...
        ret                                .L1:
                                             mov   x0,x19
                                             ldp   x29,x30,[sp,#16]
                                             ldp   x19,x20,[sp],#32
                                             ret

    All the basic blocks that can be reached without the frame and that may lead
    to the end of the routine are copied. In the copies, registers that have to
    be saved are replaced by registers that needn't be. The original blocks are
    removed unless they can also be reached after the frame has been set up }
  procedure TCpuAsmOptimizer.DelayFrame;
    const
      { limits for the number of basic blocks and instructions }
      maxblocks = 200;
      maxcopied = 100;
      maxduplicated = 24;
      { number of places where the frame is set up }
      maxsetups = 2;

    type
      tregsets = array[R_INTREGISTER..R_MMREGISTER] of tcpuregisterset;

      tblock = record
        { first instruction or label, and the last instruction }
        first,last: tai;
        { number of instructions }
        count: longint;
        { blocks that can follow, 0 if there is none }
        next,jump: longint;
        { saved registers that are read before they are changed, that are
          changed, and that are needed at the start of the block }
        reads,writes,live: tregsets;
        { can be executed without the frame }
        simple: boolean;
        { leaves the routine }
        leaves: boolean;
        { is copied, and the label of the copy }
        copied: boolean;
        lab: tasmlabel;
        { something else than a jump refers to the block }
        isroot: boolean;
        { can be reached after the frame has been set up }
        reachable: boolean;
      end;

    var
      blocks: array of tblock;
      blockcount: longint;
      replacement: array[R_INTREGISTER..R_MMREGISTER,tsuperregister] of tsuperregister;


    { instructions whose operands are described correctly by
      spilling_get_operation_type and that don't do anything unusual. This isn't
      a set because sets with more than 256 elements don't work with all versions
      of the compiler }
    function IsSimpleOpcode(op: tasmop): boolean;
      begin
        case op of
          A_MOV,A_MOVZ,A_MOVN,A_MOVK,A_MVN,A_NEG,A_ADD,A_SUB,A_AND,A_ORR,A_EOR,A_BIC,
          A_ORN,A_EON,A_LSL,A_LSR,A_ASR,A_ROR,A_LSLV,A_LSRV,A_ASRV,A_RORV,A_UBFX,
          A_UBFIZ,A_SBFX,A_BFI,A_BFXIL,A_SXTB,A_SXTH,A_SXTW,A_UXTB,A_UXTH,A_MUL,A_MADD,
          A_MSUB,A_UMULL,A_SMULL,A_UMULH,A_SMULH,A_UDIV,A_SDIV,A_CLZ,A_RBIT,A_CSEL,
          A_CSET,A_CSETM,A_CSINV,A_CMP,A_CMN,A_CCMP,A_CCMN,A_TST,A_ADRP,A_ADR,A_LDR,
          A_LDUR,A_LDP,A_STR,A_STUR,A_STP,A_FMOV,A_FADD,A_FSUB,A_FMUL,A_FDIV,A_FNEG,
          A_FABS,A_FSQRT,A_FMADD,A_FMSUB,A_FCMP,A_FCMPE,A_FCVT,A_FCVTZS,A_SCVTF,A_UCVTF,
          A_FCSEL:
            result:=true;
          else
            result:=false;
        end;
      end;


    function MustBeSaved(reg: tregister): boolean;
      begin
        result:=
          ((getregtype(reg)=R_INTREGISTER) and
           (getsupreg(reg) in [RS_X19..RS_X28])) or
          ((getregtype(reg)=R_MMREGISTER) and
           (getsupreg(reg) in [RS_D8..RS_D15]));
      end;


    { false for something that isn't expected here }
    function IsIgnored(p: tai): boolean;
      begin
        result:=
          (p.typ in SkipInstr+[ait_label]-[ait_section,ait_seh_directive]) or
          ((p.typ=ait_marker) and
           not(tai_marker(p).kind in [mark_AsmBlockStart,mark_AsmBlockEnd]));
      end;


    function JumpLabel(p: tai): tasmlabel;
      var
        op: poper;
      begin
        result:=nil;
        if not(taicpu(p).opcode in [A_B,A_CBZ,A_CBNZ,A_TBZ,A_TBNZ]) then
          exit;
        op:=taicpu(p).oper[taicpu(p).ops-1];
        if (op^.typ=top_ref) and
          assigned(op^.ref^.symbol) and
          (op^.ref^.symbol is tasmlabel) and
          (op^.ref^.offset=0) then
          result:=tasmlabel(op^.ref^.symbol);
      end;


    function IsConditionalJump(p: tai): boolean;
      begin
        result:=
          (taicpu(p).opcode in [A_CBZ,A_CBNZ,A_TBZ,A_TBNZ]) or
          ((taicpu(p).opcode=A_B) and
           (taicpu(p).condition<>C_None));
      end;


    { the registers that are saved must be in the first ops-1 operands, the
      last one must be in the stack frame }
    function SavesOrRestores(p: taicpu; writeback: taddressmode): boolean;
      var
        i: longint;
      begin
        result:=false;
        with p do
          begin
            if not IsStackRef(oper[ops-1]^) or
              not(oper[ops-1]^.ref^.addressmode in [AM_OFFSET,writeback]) or
              (oppostfix<>PF_None) then
              exit;
            for i:=0 to ops-2 do
              if (oper[i]^.typ<>top_reg) or
                not(MustBeSaved(oper[i]^.reg) or
                    (oper[i]^.reg=NR_FP) or
                    (oper[i]^.reg=NR_LR)) then
                exit;
          end;
        result:=true;
      end;


    function IsFrameSetup(p: tai): boolean;
      begin
        result:=false;
        with taicpu(p) do
          case opcode of
            A_STP,A_STR:
              result:=SavesOrRestores(taicpu(p),AM_PREINDEXED);
            A_SUB,A_ADD,A_MOV:
              result:=
                (oper[0]^.typ=top_reg) and
                ((oper[0]^.reg=NR_SP) or
                 ((oper[0]^.reg=NR_FP) and (opcode<>A_SUB))) and
                MatchOperand(oper[1]^,NR_SP) and
                ((ops=2) or
                 ((ops=3) and (oper[2]^.typ=top_const)));
            else
              ;
          end;
      end;


    function IsFrameRemoval(p: tai): boolean;
      begin
        result:=false;
        with taicpu(p) do
          case opcode of
            A_LDP,A_LDR:
              result:=SavesOrRestores(taicpu(p),AM_POSTINDEXED);
            A_ADD,A_MOV:
              result:=
                MatchOperand(oper[0]^,NR_SP) and
                (MatchOperand(oper[1]^,NR_SP) or
                 MatchOperand(oper[1]^,NR_FP)) and
                ((ops=2) or
                 ((ops=3) and (oper[2]^.typ=top_const)));
            else
              ;
          end;
      end;


    { can the register be used without the frame? }
    function IsUsableRegister(reg: tregister): boolean;
      begin
        case getregtype(reg) of
          R_INTREGISTER:
            result:=
              not(getsupreg(reg) in [RS_X16..RS_X18,RS_X29,RS_X30]) and
              (reg<>NR_SP) and
              (reg<>NR_WSP);
          R_MMREGISTER:
            { only the lower half of a register is saved }
            result:=
              not MustBeSaved(reg) or
              (getsubreg(reg) in [R_SUBFS,R_SUBFD,R_SUBMMS,R_SUBMMD]);
          else
            result:=reg=NR_NO;
        end;
      end;


    procedure AddUsed(reg: tregister; var used,saved: tregsets);
      begin
        if reg=NR_NO then
          exit;
        include(used[getregtype(reg)],getsupreg(reg));
        if MustBeSaved(reg) then
          include(saved[getregtype(reg)],getsupreg(reg));
      end;


    { can the instruction be executed without the frame? }
    function IsSimple(p: taicpu): boolean;
      var
        i: longint;
      begin
        result:=false;
        if not IsSimpleOpcode(p.opcode) and
          not assigned(JumpLabel(p)) then
          exit;
        for i:=0 to p.ops-1 do
          case p.oper[i]^.typ of
            top_reg:
              if not IsUsableRegister(p.oper[i]^.reg) then
                exit;
            top_ref:
              if not IsUsableRegister(p.oper[i]^.ref^.base) or
                not IsUsableRegister(p.oper[i]^.ref^.index) then
                exit;
            top_const,
            top_realconst,
            top_shifterop,
            top_conditioncode:
              ;
            else
              exit;
          end;
        result:=true;
      end;


    procedure AddReads(var block: tblock; reg: tregister);
      begin
        if (reg<>NR_NO) and
          MustBeSaved(reg) and
          not(getsupreg(reg) in block.writes[getregtype(reg)]) then
          include(block.reads[getregtype(reg)],getsupreg(reg));
      end;


    { which saved registers does the instruction read and change? }
    procedure AddRegisters(var block: tblock; p: taicpu);
      var
        i: longint;
        known: boolean;
      begin
        known:=IsSimpleOpcode(p.opcode);
        for i:=0 to p.ops-1 do
          case p.oper[i]^.typ of
            top_reg:
              if not known or (p.spilling_get_operation_type(i)<>operand_write) then
                AddReads(block,p.oper[i]^.reg);
            top_indexedreg:
              AddReads(block,p.oper[i]^.indexedreg);
            top_regset:
              block.reads[R_MMREGISTER]:=block.reads[R_MMREGISTER]+
                ([RS_D8..RS_D15]-block.writes[R_MMREGISTER]);
            top_ref:
              begin
                AddReads(block,p.oper[i]^.ref^.base);
                AddReads(block,p.oper[i]^.ref^.index);
              end;
            else
              ;
          end;
        if known then
          for i:=0 to p.ops-1 do
            if (p.oper[i]^.typ=top_reg) and
              (p.spilling_get_operation_type(i)=operand_write) and
              MustBeSaved(p.oper[i]^.reg) then
              include(block.writes[getregtype(p.oper[i]^.reg)],getsupreg(p.oper[i]^.reg));
      end;


    { number of the block that starts with the label }
    function FindBlock(lab: tasmlabel): longint;
      var
        hp: tai;
      begin
        for result:=1 to blockcount do
          begin
            hp:=blocks[result].first;
            while assigned(hp) and (hp.typ<>ait_instruction) do
              begin
                if (hp.typ=ait_label) and (tai_label(hp).labsym=lab) then
                  exit;
                hp:=tai(hp.next);
              end;
          end;
        result:=0;
      end;


    { splits the code behind the frame setup into basic blocks }
    function FindBlocks(start: tai): boolean;
      var
        hp: tai;
        newblock,removed,endofcode: boolean;
        i: longint;
      begin
        result:=false;
        setlength(blocks,maxblocks+1);
        blockcount:=0;
        newblock:=true;
        removed:=false;
        endofcode:=false;
        hp:=start;
        while assigned(hp) do
          begin
            if hp.typ<>ait_instruction then
              begin
                { constants follow the code, but may also be in between }
                if not IsIgnored(hp) then
                  begin
                    if not newblock then
                      exit;
                    endofcode:=true;
                  end
                else if (hp.typ=ait_label) and
                  tai_label(hp).labsym.is_used and
                  not endofcode then
                  { several labels belong to the same block }
                  if newblock or (blocks[blockcount].count<>0) then
                    begin
                      if blockcount=maxblocks then
                        exit;
                      inc(blockcount);
                      fillchar(blocks[blockcount],sizeof(tblock),0);
                      blocks[blockcount].first:=hp;
                      blocks[blockcount].simple:=true;
                      if not newblock then
                        blocks[blockcount-1].next:=blockcount;
                      newblock:=false;
                      removed:=false;
                    end;
              end
            else
              begin
                if endofcode then
                  exit;
                if newblock then
                  begin
                    if blockcount=maxblocks then
                      exit;
                    inc(blockcount);
                    fillchar(blocks[blockcount],sizeof(tblock),0);
                    blocks[blockcount].first:=hp;
                    blocks[blockcount].simple:=true;
                    newblock:=false;
                    removed:=false;
                  end;
                with blocks[blockcount] do
                  begin
                    last:=hp;
                    inc(count);
                    AddRegisters(blocks[blockcount],taicpu(hp));
                    case taicpu(hp).opcode of
                      A_RET,A_BR:
                        begin
                          newblock:=true;
                          leaves:=true;
                          if not removed then
                            begin
                              { a jump table }
                              if taicpu(hp).opcode=A_BR then
                                exit;
                              simple:=false;
                            end;
                          if (taicpu(hp).ops<>ord(taicpu(hp).opcode=A_BR)) or
                            ((taicpu(hp).opcode=A_BR) and
                             ((taicpu(hp).oper[0]^.typ<>top_reg) or
                              MustBeSaved(taicpu(hp).oper[0]^.reg) or
                              not IsUsableRegister(taicpu(hp).oper[0]^.reg))) then
                            simple:=false;
                        end;
                      A_B,A_CBZ,A_CBNZ,A_TBZ,A_TBNZ:
                        begin
                          newblock:=true;
                          if assigned(JumpLabel(hp)) then
                            begin
                              if removed or not IsSimple(taicpu(hp)) then
                                simple:=false;
                              if IsConditionalJump(hp) then
                                next:=blockcount+1;
                            end
                          else
                            begin
                              if IsConditionalJump(hp) or
                                (taicpu(hp).oper[0]^.typ<>top_ref) or
                                not assigned(taicpu(hp).oper[0]^.ref^.symbol) or
                                (taicpu(hp).oper[0]^.ref^.symbol is tasmlabel) then
                                exit;
                              leaves:=true;
                              if not removed then
                                simple:=false;
                            end;
                        end;
                      else
                        if IsFrameRemoval(hp) then
                          removed:=true
                        else if removed or not IsSimple(taicpu(hp)) then
                          simple:=false;
                    end;
                  end;
              end;
            hp:=tai(hp.next);
          end;
        if (blockcount=0) then
          exit;

        for i:=1 to blockcount do
          begin
            { the routine must not end within a block, but a call that never
              returns may be the last instruction }
            if blocks[i].next>blockcount then
              exit;
            if blocks[i].count=0 then
              blocks[i].simple:=false
            else if assigned(JumpLabel(blocks[i].last)) then
              begin
                blocks[i].jump:=FindBlock(JumpLabel(blocks[i].last));
                if blocks[i].jump=0 then
                  exit;
              end
            else if (blocks[i].next=0) and not blocks[i].leaves then
              blocks[i].simple:=false;
          end;
        { is the address of a label loaded? }
        hp:=start;
        while assigned(hp) do
          begin
            if (hp.typ=ait_instruction) and
              not assigned(JumpLabel(hp)) then
              for i:=0 to taicpu(hp).ops-1 do
                if (taicpu(hp).oper[i]^.typ=top_ref) and
                  assigned(taicpu(hp).oper[i]^.ref^.symbol) and
                  (taicpu(hp).oper[i]^.ref^.symbol is tasmlabel) then
                  blocks[FindBlock(tasmlabel(taicpu(hp).oper[i]^.ref^.symbol))].isroot:=true;
            hp:=tai(hp.next);
          end;
        result:=true;
      end;


    procedure FindLiveRegisters;
      var
        i: longint;
        rt: tregistertype;
        newlive: tcpuregisterset;
        changed: boolean;
      begin
        repeat
          changed:=false;
          for i:=blockcount downto 1 do
            for rt:=low(tregsets) to high(tregsets) do
              begin
                newlive:=[];
                if blocks[i].next<>0 then
                  newlive:=newlive+blocks[blocks[i].next].live[rt];
                if blocks[i].jump<>0 then
                  newlive:=newlive+blocks[blocks[i].jump].live[rt];
                newlive:=newlive-blocks[i].writes[rt]+blocks[i].reads[rt];
                if newlive<>blocks[i].live[rt] then
                  begin
                    blocks[i].live[rt]:=newlive;
                    changed:=true;
                  end;
              end;
        until not changed;
      end;


    { finds the blocks that can be reached without the frame }
    function FindCopiedBlocks: boolean;
      var
        i,j,total: longint;
        changed: boolean;
        useful: array of boolean;
      begin
        blocks[1].copied:=true;
        total:=blocks[1].count;
        repeat
          changed:=false;
          for i:=1 to blockcount do
            if blocks[i].copied then
              for j:=1 to blockcount do
                if ((blocks[i].next=j) or (blocks[i].jump=j)) and
                  blocks[j].simple and
                  not blocks[j].copied and
                  (total+blocks[j].count<=maxcopied) then
                  begin
                    blocks[j].copied:=true;
                    inc(total,blocks[j].count);
                    changed:=true;
                  end;
        until not changed;
        { only the ones that may lead to the end of the routine are useful }
        setlength(useful,blockcount+1);
        for i:=0 to blockcount do
          useful[i]:=false;
        repeat
          changed:=false;
          for i:=blockcount downto 1 do
            if blocks[i].copied and not useful[i] and
              (blocks[i].leaves or
               useful[blocks[i].next] or
               useful[blocks[i].jump]) then
              begin
                useful[i]:=true;
                changed:=true;
              end;
        until not changed;
        for i:=1 to blockcount do
          blocks[i].copied:=useful[i];
        result:=blocks[1].copied;
      end;


    procedure MarkReachable(nr: longint);
      begin
        while (nr<>0) and not blocks[nr].reachable do
          begin
            blocks[nr].reachable:=true;
            MarkReachable(blocks[nr].jump);
            nr:=blocks[nr].next;
          end;
      end;


    procedure ReplaceRegister(var reg: tregister);
      begin
        if (reg<>NR_NO) and MustBeSaved(reg) then
          setsupreg(reg,replacement[getregtype(reg),getsupreg(reg)]);
      end;


    function CopyInstruction(p: tai): taicpu;
      var
        i: longint;
      begin
        result:=taicpu(p.getcopy);
        for i:=0 to result.ops-1 do
          case result.oper[i]^.typ of
            top_reg:
              ReplaceRegister(result.oper[i]^.reg);
            top_ref:
              begin
                ReplaceRegister(result.oper[i]^.ref^.base);
                ReplaceRegister(result.oper[i]^.ref^.index);
              end;
            else
              ;
          end;
      end;


    var
      first,last: tai;
      setups: array[1..maxsetups] of longint;
      setuplabels: array[1..maxsetups] of tasmlabel;
      setupcount: longint;
      lastjump: tai;
      lastlabel: tasmlabel;


    { label of the code that has to be executed instead of the block as long as
      there is no frame }
    function NewLabel(nr: longint): tasmlabel;
      var
        i: longint;
      begin
        if blocks[nr].copied then
          exit(blocks[nr].lab);
        for i:=1 to setupcount do
          if setups[i]=nr then
            exit(setuplabels[i]);
        internalerror(2026123001);
        result:=nil;
      end;


    procedure InsertJump(nr: longint);
      var
        jump: taicpu;
      begin
        jump:=taicpu.op_sym(A_B,NewLabel(nr));
        jump.is_jmp:=true;
        asml.insertbefore(jump,first);
      end;


    procedure CopyBlock(nr,following: longint);
      var
        hp: tai;
        jump: taicpu;
        target,other: longint;
      begin
        asml.insertbefore(tai_label.create(blocks[nr].lab),first);
        hp:=blocks[nr].first;
        while hp<>blocks[nr].last do
          begin
            if (hp.typ=ait_instruction) and
              not IsFrameRemoval(hp) then
              asml.insertbefore(CopyInstruction(hp),first);
            hp:=tai(hp.next);
          end;
        if blocks[nr].jump=0 then
          begin
            asml.insertbefore(CopyInstruction(hp),first);
            if (blocks[nr].next<>0) and (blocks[nr].next<>following) then
              InsertJump(blocks[nr].next);
            exit;
          end;
        target:=blocks[nr].jump;
        other:=blocks[nr].next;
        { an unconditional jump }
        if other=0 then
          begin
            if target<>following then
              InsertJump(target);
            exit;
          end;
        jump:=CopyInstruction(hp);
        if target=following then
          begin
            case jump.opcode of
              A_CBZ:
                jump.opcode:=A_CBNZ;
              A_CBNZ:
                jump.opcode:=A_CBZ;
              A_TBZ:
                jump.opcode:=A_TBNZ;
              A_TBNZ:
                jump.opcode:=A_TBZ;
              else
                jump.condition:=inverse_cond(jump.condition);
            end;
            target:=other;
            other:=following;
          end;
        JumpLabel(jump).decrefs;
        jump.oper[jump.ops-1]^.ref^.symbol:=NewLabel(target);
        NewLabel(target).increfs;
        asml.insertbefore(jump,first);
        if other<>following then
          InsertJump(other);
      end;


    { sets up the frame and goes on with the original block }
    procedure InsertFrameSetup(nr: longint);
      var
        hp: tai;
        jump: taicpu;
        rt: tregistertype;
        sr: tsuperregister;
        lab: tasmlabel;
        subreg: tsubregister;
        op: tasmop;
        newcode: tasmlist;
      begin
        asml.insertbefore(tai_label.create(setuplabels[nr]),first);
        newcode:=tasmlist.create;
        { the original instructions are used for the last one, because the labels
          between them are used by the debug information }
        if nr<>setupcount then
          begin
            hp:=first;
            repeat
              if hp.typ=ait_instruction then
                newcode.concat(tai(hp.getcopy));
              if hp=last then
                break;
              hp:=tai(hp.next);
            until false;
          end;
        { the values that are needed }
        for rt:=low(tregsets) to high(tregsets) do
          begin
            if rt=R_INTREGISTER then
              begin
                op:=A_MOV;
                subreg:=R_SUBWHOLE;
              end
            else
              begin
                op:=A_FMOV;
                subreg:=R_SUBMMD;
              end;
            for sr:=RS_X0 to RS_X30 do
              if (sr in blocks[setups[nr]].live[rt]) and
                (replacement[rt,sr]<>RS_NO) then
                newcode.concat(taicpu.op_reg_reg(op,
                  newreg(rt,sr,subreg),newreg(rt,replacement[rt,sr],subreg)));
          end;
        current_asmdata.getjumplabel(lab);
        asml.insertbefore(tai_label.create(lab),blocks[setups[nr]].first);
        jump:=taicpu.op_sym(A_B,lab);
        jump.is_jmp:=true;
        newcode.concat(jump);
        if nr=setupcount then
          asml.insertlistafter(last,newcode)
        else
          asml.insertlistbefore(first,newcode);
        newcode.free;
        lastjump:=jump;
        lastlabel:=lab;
      end;


    { is the frame set up before the block is executed, although it is reached
      from a block that is executed without it? }
    function AddSetup(nr: longint): boolean;
      var
        i: longint;
      begin
        result:=true;
        if (nr=0) or blocks[nr].copied then
          exit;
        for i:=1 to setupcount do
          if setups[i]=nr then
            exit;
        if setupcount=maxsetups then
          exit(false);
        { the first one of the original blocks comes last, so that it follows }
        inc(setupcount);
        setups[setupcount]:=nr;
        if (setupcount>1) and (nr>setups[setupcount-1]) then
          begin
            setups[setupcount]:=setups[setupcount-1];
            setups[setupcount-1]:=nr;
          end;
      end;


    var
      hp,next: tai;
      i,j,duplicated: longint;
      used,saved: tregsets;
      rt: tregistertype;
      sr,newsr: tsuperregister;
      found: boolean;
    begin
      if not(cs_opt_level3 in current_settings.optimizerswitches) or
        (cs_opt_size in current_settings.optimizerswitches) or
        { the caller would be missing in the stack trace of an error that happens
          before the frame has been set up }
        (cs_use_lineinfo in current_settings.globalswitches) or
        (target_info.system=system_aarch64_win64) or
        not assigned(current_procinfo) or
        current_procinfo.has_nestedprocs or
        (current_procinfo.procdef.proctypeoption=potype_exceptfilter) or
        (current_procinfo.flags*[pi_has_assembler_block,pi_is_assembler,pi_has_unwind_info,
          pi_uses_exceptions,pi_has_implicit_finally,pi_needs_implicit_finally]<>[]) then
        exit;

      { find the instructions that set up the frame }
      first:=nil;
      last:=nil;
      hp:=tai(asml.first);
      while assigned(hp) do
        begin
          if hp.typ=ait_instruction then
            begin
              if not IsFrameSetup(hp) then
                break;
              if not assigned(first) then
                first:=hp;
              last:=hp;
            end
          { sections are only expected before the code }
          else if not IsIgnored(hp) and
            (assigned(first) or (hp.typ<>ait_section)) then
            exit
          else if assigned(first) and
            (hp.typ=ait_label) and tai_label(hp).labsym.is_used then
            break;
          hp:=tai(hp.next);
        end;
      if not assigned(first) or
        not FindBlocks(hp) or
        not blocks[1].simple then
        exit;
      found:=false;
      for i:=1 to blockcount do
        if blocks[i].leaves and blocks[i].simple then
          found:=true;
      if not found or
        not FindCopiedBlocks then
        exit;

      { where is the frame needed? }
      setupcount:=0;
      for i:=1 to blockcount do
        if blocks[i].copied and
          (not AddSetup(blocks[i].next) or
           not AddSetup(blocks[i].jump)) then
          exit;
      for i:=1 to setupcount do
        MarkReachable(setups[i]);
      for i:=1 to blockcount do
        if blocks[i].isroot then
          MarkReachable(i);
      duplicated:=0;
      for i:=1 to blockcount do
        if blocks[i].copied and blocks[i].reachable then
          inc(duplicated,blocks[i].count);
      if duplicated>maxduplicated then
        exit;

      { choose the replacements. No parameters are passed in x9-x15 and v16-v31 }
      fillchar(used,sizeof(used),0);
      fillchar(saved,sizeof(saved),0);
      for i:=1 to blockcount do
        if blocks[i].copied then
          begin
            hp:=blocks[i].first;
            repeat
              if (hp.typ=ait_instruction) and
                not IsFrameRemoval(hp) then
                for j:=0 to taicpu(hp).ops-1 do
                  case taicpu(hp).oper[j]^.typ of
                    top_reg:
                      AddUsed(taicpu(hp).oper[j]^.reg,used,saved);
                    top_ref:
                      begin
                        AddUsed(taicpu(hp).oper[j]^.ref^.base,used,saved);
                        AddUsed(taicpu(hp).oper[j]^.ref^.index,used,saved);
                      end;
                    else
                      ;
                  end;
              if hp=blocks[i].last then
                break;
              hp:=tai(hp.next);
            until false;
          end;
      for rt:=low(tregsets) to high(tregsets) do
        begin
          if rt=R_INTREGISTER then
            newsr:=RS_X9
          else
            newsr:=RS_D16;
          for sr:=RS_X0 to RS_X30 do
            begin
              replacement[rt,sr]:=RS_NO;
              if sr in saved[rt] then
                begin
                  while newsr in used[rt] do
                    inc(newsr);
                  if ((rt=R_INTREGISTER) and (newsr>RS_X15)) or
                    (newsr>RS_D31) then
                    exit;
                  replacement[rt,sr]:=newsr;
                  inc(newsr);
                end;
            end;
        end;
      FindLiveRegisters;

      { insert the new code }
      for i:=1 to blockcount do
        if blocks[i].copied then
          current_asmdata.getjumplabel(blocks[i].lab);
      for i:=1 to setupcount do
        current_asmdata.getjumplabel(setuplabels[i]);
      for i:=1 to blockcount do
        if blocks[i].copied then
          begin
            j:=i+1;
            while (j<=blockcount) and not blocks[j].copied do
              inc(j);
            if j>blockcount then
              if setupcount>0 then
                j:=setups[1]
              else
                j:=0;
            CopyBlock(i,j);
          end;
      lastjump:=nil;
      for i:=1 to setupcount do
        InsertFrameSetup(i);
      DebugMsg(SPeepholeOptimization + 'Frame delayed', first);

      { remove the code that has been replaced }
      if setupcount=0 then
        begin
          hp:=first;
          repeat
            next:=tai(hp.next);
            found:=hp=last;
            if hp.typ=ait_instruction then
              begin
                asml.remove(hp);
                hp.free;
              end;
            hp:=next;
          until found;
        end;
      for i:=1 to blockcount do
        if not blocks[i].reachable and (blocks[i].count<>0) then
          begin
            hp:=blocks[i].first;
            repeat
              next:=tai(hp.next);
              found:=hp=blocks[i].last;
              if hp.typ=ait_instruction then
                begin
                  if assigned(JumpLabel(hp)) then
                    JumpLabel(hp).decrefs;
                  asml.remove(hp);
                  hp.free;
                end;
              hp:=next;
            until found;
          end;

      { a jump to the next instruction }
      if assigned(lastjump) then
        begin
          hp:=tai(lastjump.next);
          while assigned(hp) and (hp.typ<>ait_instruction) do
            begin
              if (hp.typ=ait_label) and (tai_label(hp).labsym=lastlabel) then
                begin
                  lastlabel.decrefs;
                  asml.remove(lastjump);
                  lastjump.free;
                  break;
                end;
              hp:=tai(hp.next);
            end;
        end;
    end;


  procedure TCpuAsmOptimizer.PostPeepHoleOpts;
    begin
      inherited PostPeepHoleOpts;
      DelayFrame;
      SimplifyJumps;
    end;


  { Jumps to a "ret" are replaced by it, and loops with the check at the start
    (from tail recursion, for example) get it at the end as well:

      .L1:                            .L1:
        ldr   x0,[x19]                  ldr   x0,[x19]
        cbz   x0,.L2                    cbz   x0,.L2
        ...                     =>    .L3:
        b     .L1                       ...
      .L2:                              ldr   x0,[x19]
                                        cbnz  x0,.L3
                                      .L2:

    The first check is removed if it can't be reached anymore.  }
  procedure TCpuAsmOptimizer.SimplifyJumps;
    const
      { instructions before the conditional jump }
      maxcheck = 4;
    var
      labels: array of tai;
      firstnr: longint;

    function Target(p: tai): tasmlabel;
      var
        op: poper;
      begin
        result:=nil;
        if not(taicpu(p).opcode in [A_B,A_CBZ,A_CBNZ]) then
          exit;
        op:=taicpu(p).oper[taicpu(p).ops-1];
        if (op^.typ=top_ref) and
          assigned(op^.ref^.symbol) and
          (op^.ref^.symbol is tasmlabel) and
          (op^.ref^.offset=0) then
          result:=tasmlabel(op^.ref^.symbol);
      end;

    function FindLabel(l: tasmlabel): tai;
      begin
        result:=nil;
        if (l.labelnr>=firstnr) and (l.labelnr<firstnr+length(labels)) then
          result:=labels[l.labelnr-firstnr];
        if assigned(result) and (tai_label(result).labsym<>l) then
          result:=nil;
      end;

    procedure FindLabels;
      var
        hp: tai;
        lastnr: longint;
      begin
        labels:=nil;
        firstnr:=high(longint);
        lastnr:=-1;
        hp:=tai(asml.first);
        while assigned(hp) do
          begin
            if hp.typ=ait_label then
              begin
                firstnr:=min(firstnr,tai_label(hp).labsym.labelnr);
                lastnr:=max(lastnr,tai_label(hp).labsym.labelnr);
              end;
            hp:=tai(hp.next);
          end;
        if lastnr<firstnr then
          exit;
        setlength(labels,lastnr-firstnr+1);
        hp:=tai(asml.first);
        while assigned(hp) do
          begin
            if hp.typ=ait_label then
              labels[tai_label(hp).labsym.labelnr-firstnr]:=hp;
            hp:=tai(hp.next);
          end;
      end;

    { the next instruction; nil if there is something else than labels before it }
    function NextInstruction(hp: tai): tai;
      begin
        repeat
          hp:=tai(hp.next);
        until not assigned(hp) or
          not((hp.typ in SkipInstr) or (hp.typ in [ait_label,ait_align]));
        if assigned(hp) and (hp.typ<>ait_instruction) then
          hp:=nil;
        result:=hp;
      end;

    { is the label l between p and the next instruction? }
    function LabelFollows(p: tai; l: tasmlabel): boolean;
      begin
        result:=false;
        repeat
          p:=tai(p.next);
          if not assigned(p) or (p.typ=ait_instruction) then
            exit;
        until (p.typ=ait_label) and (tai_label(p).labsym=l);
        result:=true;
      end;

    procedure RemoveJump(p: tai);
      begin
        Target(p).decrefs;
        asml.remove(p);
        p.free;
      end;

    { the check starts at the label start; loopjump is the jump to it }
    procedure RotateLoop(start,loopjump: tai);
      var
        hp,next,check,last: tai;
        newjump: taicpu;
        bodylabel: tasmlabel;
        count,i: longint;
      begin
        { find the conditional jump }
        check:=start;
        count:=0;
        repeat
          check:=NextInstruction(check);
          if not assigned(check) or (check=loopjump) then
            exit;
          if is_calljmp(taicpu(check).opcode) then
            break;
          inc(count);
          if count>maxcheck then
            exit;
          for i:=0 to taicpu(check).ops-1 do
            if (taicpu(check).oper[i]^.typ=top_ref) and
              assigned(taicpu(check).oper[i]^.ref^.symbol) and
              (taicpu(check).oper[i]^.ref^.symbol is tasmlabel) then
              exit;
        until false;
        if not assigned(Target(check)) or
          ((taicpu(check).opcode=A_B) and (taicpu(check).condition=C_None)) or
          not LabelFollows(loopjump,Target(check)) then
          exit;
        { label of the loop body }
        bodylabel:=nil;
        hp:=tai(check.next);
        while assigned(hp) and (hp.typ<>ait_instruction) do
          begin
            if hp.typ=ait_label then
              bodylabel:=tai_label(hp).labsym;
            hp:=tai(hp.next);
          end;
        if not assigned(bodylabel) then
          begin
            current_asmdata.getjumplabel(bodylabel);
            asml.insertafter(tai_label.create(bodylabel),check);
          end;
        { copy the check }
        hp:=start;
        repeat
          hp:=NextInstruction(hp);
          if hp=check then
            break;
          asml.insertbefore(tai(hp.getcopy),loopjump);
        until false;
        newjump:=taicpu(check.getcopy);
        case newjump.opcode of
          A_CBZ:
            newjump.opcode:=A_CBNZ;
          A_CBNZ:
            newjump.opcode:=A_CBZ;
          else
            newjump.condition:=inverse_cond(newjump.condition);
        end;
        newjump.oper[newjump.ops-1]^.ref^.symbol:=bodylabel;
        bodylabel.increfs;
        asml.insertbefore(newjump,loopjump);
        RemoveJump(loopjump);

        { can the first check still be reached? }
        hp:=start;
        while hp<>check do
          begin
            if (hp.typ=ait_label) and (tai_label(hp).labsym.getrefs<>0) then
              exit;
            hp:=tai(hp.next);
          end;
        last:=tai(start.previous);
        while assigned(last) and (last.typ<>ait_instruction) do
          begin
            if not((last.typ in SkipInstr) or (last.typ=ait_align) or
               ((last.typ=ait_label) and (tai_label(last).labsym.getrefs=0))) then
              exit;
            last:=tai(last.previous);
          end;
        if not assigned(last) or
          (taicpu(last).opcode<>A_B) or
          (taicpu(last).condition<>C_None) then
          exit;
        hp:=start;
        repeat
          next:=tai(hp.next);
          if hp=check then
            begin
              RemoveJump(hp);
              break;
            end;
          if hp.typ=ait_instruction then
            begin
              asml.remove(hp);
              hp.free;
            end;
          hp:=next;
        until false;
        if assigned(Target(last)) and LabelFollows(last,Target(last)) then
          RemoveJump(last);
      end;

    var
      hp,next,lab,hp2: tai;
      seen: array of boolean;
    begin
      if not(cs_opt_level2 in current_settings.optimizerswitches) or
        (current_procinfo.flags*[pi_has_assembler_block,pi_is_assembler]<>[]) then
        exit;
      FindLabels;
      if length(labels)=0 then
        exit;
      setlength(seen,length(labels));
      hp:=tai(asml.first);
      while assigned(hp) do
        begin
          next:=tai(hp.next);
          if (hp.typ=ait_label) and (FindLabel(tai_label(hp).labsym)=hp) then
            seen[tai_label(hp).labsym.labelnr-firstnr]:=true
          else if (hp.typ=ait_instruction) and
            (taicpu(hp).opcode=A_B) and
            (taicpu(hp).condition=C_None) and
            assigned(Target(hp)) then
            begin
              lab:=FindLabel(Target(hp));
              if assigned(lab) then
                begin
                  hp2:=NextInstruction(lab);
                  if assigned(hp2) and
                    (taicpu(hp2).opcode=A_RET) and
                    (taicpu(hp2).ops=0) then
                    begin
                      if LabelFollows(hp,Target(hp)) then
                        RemoveJump(hp)
                      else
                        begin
                          asml.insertbefore(tai(hp2.getcopy),hp);
                          RemoveJump(hp);
                        end;
                    end
                  else if seen[Target(hp).labelnr-firstnr] and
                    not(cs_opt_size in current_settings.optimizerswitches) then
                    RotateLoop(lab,hp);
                end;
            end;
          hp:=next;
        end;
    end;


  class procedure TCpuAsmOptimizer.UpdateIntRegsNoDealloc(var AUsedRegs: TAllUsedRegs; p: Tai);
    begin
      { Update integer registers, ignoring deallocations }
      repeat
        while assigned(p) and
              ((p.typ in (SkipInstr - [ait_RegAlloc])) or
               (p.typ = ait_label) or
               ((p.typ = ait_marker) and
                (tai_Marker(p).Kind in [mark_AsmBlockEnd,mark_NoLineInfoStart,mark_NoLineInfoEnd]))) do
             p := tai(p.next);
        while assigned(p) and
              (p.typ=ait_RegAlloc) Do
          begin
            if (getregtype(tai_regalloc(p).reg) = R_INTREGISTER) then
              begin
                case tai_regalloc(p).ratype of
                  ra_alloc :
                    IncludeRegInUsedRegs(tai_regalloc(p).reg, AUsedRegs);
                  else
                    ;
                end;
              end;
            p := tai(p.next);
          end;
      until not(assigned(p)) or
            (not(p.typ in SkipInstr) and
             not((p.typ = ait_label) and
                 labelCanBeSkipped(tai_label(p))));
    end;

  { Attempts to allocate a volatile integer register for use between p and hp,
    using AUsedRegs for the current register usage information.  Returns NR_NO
    if no free register could be found }
  function TCpuAsmOptimizer.GetIntRegisterBetween(RegSize: TSubRegister; var AUsedRegs: TAllUsedRegs; p, hp: tai; DontAlloc: Boolean = False): TRegister;
    var
      RegSet: TCPURegisterSet;
      CurrentSuperReg: Integer;
      CurrentReg: TRegister;
      Currentp: tai;
      Breakout: Boolean;
    begin
      Result := NR_NO;
      RegSet :=
        paramanager.get_volatile_registers_int(current_procinfo.procdef.proccalloption) +
        current_procinfo.saved_regs_int;
(*
      { Don't use the frame register unless explicitly allowed (fixes i40111) }
      if ([cs_useebp, cs_userbp] * current_settings.optimizerswitches) = [] then
        Exclude(RegSet, RS_FRAME_POINTER_REG);
*)
      for CurrentSuperReg in RegSet do
        begin
          CurrentReg := newreg(R_INTREGISTER, TSuperRegister(CurrentSuperReg), RegSize);
          if not AUsedRegs[R_INTREGISTER].IsUsed(CurrentReg)
            then
            begin
              Currentp := p;
              Breakout := False;
              while not Breakout and GetNextInstruction(Currentp, Currentp) and (Currentp <> hp) do
                begin
                  case Currentp.typ of
                    ait_instruction:
                      begin
                        if RegInInstruction(CurrentReg, Currentp) then
                          begin
                            Breakout := True;
                            Break;

                          end;
                        { Cannot allocate across an unconditional jump }
                        if is_calljmpmaybeuncondret(taicpu(Currentp).opcode) and (taicpu(Currentp).condition = C_None) then
                          Exit;
                      end;
                    ait_marker:
                      { Don't try anything more if a marker is hit }
                      Exit;
                    ait_regalloc:
                      if (tai_regalloc(Currentp).ratype <> ra_dealloc) and SuperRegistersEqual(CurrentReg, tai_regalloc(Currentp).reg) then
                        begin
                          Breakout := True;
                          Break;
                        end;
                    else
                      ;
                  end;
                end;

              if Breakout then
                { Try the next register }
                Continue;

              { We have a free register available }
              Result := CurrentReg;
              if not DontAlloc then
                AllocRegBetween(CurrentReg, p, hp, AUsedRegs);
              Exit;
            end;
        end;
    end;


  function TCSELTracking.InitialiseBlock(BlockStart, OneBeforeBlock: tai; out BlockStop: tai; out EndJump: tai): Boolean;
    begin
      Result := False;
      EndJump := nil;
      BlockStop := nil;

      while (BlockStart <> fOptimizer.BlockEnd) and
        { stop on labels }
        (BlockStart.typ <> ait_label) do
        begin
          { Keep track of all integer registers that are used }
          fOptimizer.UpdateIntRegsNoDealloc(RegisterTracking, tai(OneBeforeBlock.Next));
          if BlockStart.typ = ait_instruction then
            begin
              if MatchInstruction(BlockStart, A_B, [C_None], []) then
                begin
                  if not IsJumpToLabel(taicpu(BlockStart)) or
                    (JumpTargetOp(taicpu(BlockStart))^.ref^.index <> NR_NO) then
                    Exit;

                  EndJump := BlockStart;
                  Break;
                end
              { Check to see if we have a valid MOV instruction instead }
              else if (taicpu(BlockStart).opcode <> A_MOV) or
                { Can't include the stack pointer in CSEL }
                fOptimizer.RegInInstruction(NR_SP, BlockStart) then
                begin
                  Exit;
                end
              else
                { This will be a valid MOV }
                fAllocationRange := BlockStart;
            end;

          OneBeforeBlock := BlockStart;
          fOptimizer.GetNextInstruction(BlockStart, BlockStart);
        end;

      if (BlockStart = fOptimizer.BlockEnd) then
        Exit;

      BlockStop := BlockStart;
      Result := True;
    end;


  function TCSELTracking.AnalyseMOVBlock(BlockStart, BlockStop, SearchStart: tai): LongInt;
    var
      hp1: tai;
      RefModified: Boolean;
    begin
      Result := 0;
      hp1 := BlockStart;
      RefModified := False; { As long as the condition is inverted, this can be reset }

      while assigned(hp1) and
        (hp1 <> BlockStop) do
        begin
          case hp1.typ of
            ait_instruction:
              if MatchInstruction(hp1, A_MOV, []) then
                begin
                  Inc(Result);
                  if taicpu(hp1).oper[1]^.typ = top_reg then
                    begin
                      Inc(Result);
                    end
                  else if not (cs_opt_size in current_settings.optimizerswitches) and
                    { CSEL with constants grows the code size }
                    TryCSELConst(hp1, SearchStart, BlockStop, Result) then
                    begin
                      { Register was reserved by TryCSELConst and
                        stored on ConstRegs }
                    end
                  else
                    begin
                      Result := -1;
                      Exit;
                    end;
                end
              else
                begin
                  Result := -1;
                  Exit;
                end;
            else
              { Most likely an align };
          end;
          fOptimizer.GetNextInstruction(hp1, hp1);
        end;
    end;


  constructor TCSELTracking.Init(Optimizer: TCpuAsmOptimizer; var p_initialjump, p_initialmov: tai; var AFirstLabel: TAsmLabel);

    { For the tsBranching type, increase the weighting score to account for the new conditional jump
      (this is done as a separate stage because the double types are extensions of the branching type,
      but we can't discount the conditional jump until the last step) }
    procedure EvaluateBranchingType;
      begin
        Inc(CSELScore);
        if (CSELScore > MAX_CSEL_INSTRUCTIONS) then
          { Too many instructions to be worthwhile }
          fState := tsInvalid;
      end;

    var
      hp1: tai;
      Count: Integer;
    begin
      { Table of valid CSEL block types

        Block type                  2nd Jump    Mid-label   2nd MOVs    3rd Jump    End-label
        ----------                  ---------   ---------   ---------   ---------   ---------
        tsSimple                        X          Yes          X           X           X
        tsDetour                      = 1st         X           X           X           X
        tsBranching                  <> Mid        Yes          X           X           X
        tsDouble                    End-label      Yes *       Yes          X          Yes
        tsDoubleBranchSame           <> Mid        Yes *       Yes        = 2nd         X
        tsDoubleBranchDifferent      <> Mid        Yes *       Yes       <> 2nd         X
        tsDoubleSecondBranching     End-label      Yes *       Yes       <> 2nd        Yes

        * Only one reference allowed
      }

      hp1 := nil; { To prevent compiler warnings }

      Optimizer.CopyUsedRegs(RegisterTracking);
      fOptimizer := Optimizer;
      fLabel := AFirstLabel;

      CSELScore := 0;
      ConstCount := 0;

      { Initialise RegWrites, ConstRegs, ConstVals, ConstSizes, ConstWriteSizes and ConstMovs }
      FillChar(RegWrites[0], MAX_CSEL_INSTRUCTIONS * 2 * SizeOf(TRegister), 0);
      FillChar(ConstRegs[0], MAX_CSEL_REGISTERS * SizeOf(TRegister), 0);
      FillChar(ConstVals[0], MAX_CSEL_REGISTERS * SizeOf(TCGInt), 0);
      FillChar(ConstSizes[0], MAX_CSEL_REGISTERS * SizeOf(TSubRegister), 0);
      FillChar(ConstWriteSizes[0], first_int_imreg * SizeOf(TOpSize), 0);
      FillChar(ConstMovs[0], MAX_CSEL_REGISTERS * SizeOf(taicpu), 0);

      fInsertionPoint := p_initialjump;
      fCondition := nil;
      fInitialJump := p_initialjump;
      fFirstMovBlock := p_initialmov;
      fFirstMovBlockStop := nil;

      fSecondJump := nil;
      fSecondMovBlock := nil;
      fSecondMovBlockStop := nil;

      fMidLabel := nil;

      fSecondJump := nil;
      fSecondMovBlock := nil;

      fEndLabel := nil;

      fAllocationRange := nil;

      { Assume it all goes horribly wrong! }
      fState := tsInvalid;

      { Look backwards at the comparisons to get an accurate picture of register usage and a better position for any MOV const,reg insertions }
      if Optimizer.GetLastInstruction(p_initialjump, fCondition) and
        (
          MatchInstruction(fCondition, [A_CMP, A_CMN, A_TST], []) or
          (
            (fCondition.typ = ait_instruction) and
            (taicpu(fCondition).opcode = A_AND) and
            (taicpu(fCondition).oppostfix = PF_S)
          )
        ) then
        begin
          { Mark all the registers in the comparison as 'in use', even if they've just been deallocated }
          for Count := 0 to taicpu(fCondition).ops - 1 do
            with taicpu(fCondition).oper[Count]^ do
              case typ of
                top_reg:
                  if getregtype(reg) = R_INTREGISTER then
                    Optimizer.IncludeRegInUsedRegs(reg, RegisterTracking);
                top_ref:
                  begin
                    if
                      (ref^.base <> NR_NO) then
                      Optimizer.IncludeRegInUsedRegs(ref^.base, RegisterTracking);

                    if (ref^.index <> NR_NO) then
                      Optimizer.IncludeRegInUsedRegs(ref^.index, RegisterTracking);
                  end
                else
                  ;
              end;

          { When inserting instructions before hp_prev, try to insert them
            before the allocation of the FLAGS register }
          if not SetAndTest(Optimizer.FindRegAllocBackward(NR_DEFAULTFLAGS, tai(fCondition.Previous)), fInsertionPoint) or
            (tai_regalloc(fInsertionPoint).ratype = ra_dealloc) then
            { If not found, set it equal to the condition so it's something sensible }
            fInsertionPoint := fCondition;

        end
      else
        fCondition := nil;

      { When inserting instructions, try to insert them before the allocation of the FLAGS register }
      if SetAndTest(Optimizer.FindRegAllocBackward(NR_DEFAULTFLAGS, tai(p_initialjump.Previous)), hp1) and
        (tai_regalloc(hp1).ratype <> ra_dealloc) then
        { If not found, set it equal to p so it's something sensible }
        fInsertionPoint := hp1;

      hp1 := p_initialmov;

      if not InitialiseBlock(p_initialmov, p_initialjump, fFirstMovBlockStop, fSecondJump) then
        Exit;

      hp1 := fFirstMovBlockStop; { Will either be on a label or a jump }

      if (hp1.typ <> ait_label) then { should be on a jump }
        begin
          if not Optimizer.GetNextInstruction(hp1, fMidLabel) or (fMidLabel.typ <> ait_label) then
            { Need a label afterwards }
            Exit;
        end
      else
        fMidLabel := hp1;

      if tai_label(fMidLabel).labsym <> AFirstLabel then
        { Not the correct label }
        fMidLabel := nil;

      if not Assigned(fSecondJump) and not Assigned(fMidLabel) then
        { If there's neither a 2nd jump nor correct label, then it's invalid
          (see above table) }
        Exit;

      { Analyse the first block of MOVs more closely }
      CSELScore := AnalyseMOVBlock(fFirstMovBlock, fFirstMovBlockStop, fInsertionPoint);

      if Assigned(fSecondJump) then
        begin
          if (JumpTargetOp(taicpu(fSecondJump))^.ref^.symbol = AFirstLabel) then
            begin
              fState := tsDetour
            end
          else
            begin
              { Need the correct mid-label for this one }
              if not Assigned(fMidLabel) then
                Exit;

              fState := tsBranching;
            end;
        end
      else
        { No jump. but mid-label is present }
        fState := tsSimple;

      if (CSELScore > MAX_CSEL_INSTRUCTIONS) or (CSELScore <= 0) then
        begin
          { Invalid or too many instructions to be worthwhile }
          fState := tsInvalid;
          Exit;
        end;


      { check further for
             b     xxx
             <several movs 1>
             bl    yyy
         xxx:
             <several movs 2>
         yyy:

        etc.
      }
      if (fState = tsBranching) and
        { Estimate for required savings for extra jump }
        (CSELScore <= MAX_CSEL_INSTRUCTIONS - 1) and
        { Only one reference is allowed for double blocks }
        (AFirstLabel.getrefs = 1) then
        begin
          Optimizer.GetNextInstruction(fMidLabel, hp1);
          fSecondMovBlock := hp1;

          if not InitialiseBlock(fSecondMovBlock, fMidLabel, fSecondMovBlockStop, fThirdJump) then
            begin
              EvaluateBranchingType;
              Exit;
            end;

          hp1 := fSecondMovBlockStop; { Will either be on a label or a jump }

          if (hp1.typ <> ait_label) then { should be on a jump }
            begin
              if not Optimizer.GetNextInstruction(hp1, fEndLabel) or (fEndLabel.typ <> ait_label) then
                begin
                  { Need a label afterwards }
                  EvaluateBranchingType;
                  Exit;
                end;
            end
          else
            fEndLabel := hp1;

          if tai_label(fEndLabel).labsym <> JumpTargetOp(taicpu(fSecondJump))^.ref^.symbol then
            { Second jump doesn't go to the end }
            fEndLabel := nil;

          if not Assigned(fThirdJump) and not Assigned(fEndLabel) then
            begin
            { If there's neither a 3rd jump nor correct end label, then it's
              not a invalid double block, but is a valid single branching
              block (see above table) }
              EvaluateBranchingType;
              Exit;
            end;

          Count := AnalyseMOVBlock(fSecondMovBlock, fSecondMovBlockStop, fMidLabel);

          if (Count > MAX_CSEL_INSTRUCTIONS) or (Count <= 0) then
            { Invalid or too many instructions to be worthwhile }
            Exit;

          Inc(CSELScore, Count);

          if Assigned(fThirdJump) then
            begin
              if not Assigned(fSecondJump) then
                fState := tsDoubleSecondBranching
              else if (JumpTargetOp(taicpu(fSecondJump))^.ref^.symbol = JumpTargetOp(taicpu(fThirdJump))^.ref^.symbol) then
                fState := tsDoubleBranchSame
              else
                fState := tsDoubleBranchDifferent;
            end
          else
            fState := tsDouble;
        end;

      if fState = tsBranching then
        EvaluateBranchingType;
    end;

  { Tries to convert a mov const,%reg instruction into a CSEL by reserving a
    new register to store the constant }
  function TCSELTracking.TryCSELConst(p, start, stop: tai; var Count: LongInt): Boolean;
    var
      RegSize: TSubRegister;
      CurrentVal: TCGInt;
      ANewReg: TRegister;
      X: ShortInt;
    begin
      Result := False;

      if not MatchOpType(taicpu(p), top_reg, top_const) then
        Exit;

      if ConstCount >= MAX_CSEL_REGISTERS then
        { Arrays are full }
        Exit;

      { See if the value has already been reserved for another CSEL instruction }
      CurrentVal := taicpu(p).oper[1]^.val;
      RegSize := getsubreg(taicpu(p).oper[0]^.reg);
      for X := 0 to ConstCount - 1 do
        if ConstVals[X] = CurrentVal then
          begin
            ConstRegs[ConstCount] := ConstRegs[X];
            ConstSizes[ConstCount] := RegSize;
            ConstVals[ConstCount] := CurrentVal;

            Inc(ConstCount);
            Inc(Count);

            Result := True;
            Exit;
          end;

      ANewReg := fOptimizer.GetIntRegisterBetween(R_SUBWHOLE, RegisterTracking, start, stop, True);
      if ANewReg = NR_NO then
        { No free registers }
        Exit;

      { Reserve the register so subsequent TryCSELConst calls don't all end
        up vying for the same register }
      fOptimizer.IncludeRegInUsedRegs(ANewReg, RegisterTracking);

      ConstRegs[ConstCount] := ANewReg;
      ConstSizes[ConstCount] := RegSize;
      ConstVals[ConstCount] := CurrentVal;

      Inc(ConstCount);
      Inc(Count);

      Result := True;
    end;

  destructor TCSELTracking.Done;
    begin
      TAOptObj.ReleaseUsedRegs(RegisterTracking);
    end;

  procedure TCSELTracking.Process(out new_p: tai);
    var
      Count, Writes: LongInt;
      RegMatch: Boolean;
      hp1, hp_new: tai;
      inverted_condition, condition: TAsmCond;
    begin
      if (fState in [tsInvalid, tsProcessed]) then
        InternalError(2023110702);

      { Repurpose RegisterTracking to mark registers that we've defined }
      RegisterTracking[R_INTREGISTER].Clear;

      Count := 0;
      Writes := 0;
      condition := taicpu(fInitialJump).condition;
      inverted_condition := inverse_cond(condition);

      { Exclude tsDoubleBranchDifferent from this check, as the second block
        doesn't get CSELs in this case }
      if (fState in [tsDouble, tsDoubleBranchSame, tsDoubleSecondBranching]) then
        begin
          { Include the jump in the flag tracking }
          if Assigned(fThirdJump) then
            begin
              if (fState = tsDoubleBranchSame) then
                begin
                  { Will be an unconditional jump, so track to the instruction before it }
                  if not fOptimizer.GetLastInstruction(fThirdJump, hp1) then
                    InternalError(2023110712);
                end
              else
                hp1 := fThirdJump;
            end
          else
            hp1 := fSecondMovBlockStop;
        end
      else
        begin
          { Include a conditional jump in the flag tracking }
          if Assigned(fSecondJump) then
            begin
              if (fState = tsDetour) then
                begin
                  { Will be an unconditional jump, so track to the instruction before it }
                  if not fOptimizer.GetLastInstruction(fSecondJump, hp1) then
                    InternalError(2023110713);
                end
              else
                hp1 := fSecondJump;
            end
          else
            hp1 := fFirstMovBlockStop;
        end;

      fOptimizer.AllocRegBetween(NR_DEFAULTFLAGS, fInitialJump, hp1, fOptimizer.UsedRegs);

      { Process the second set of MOVs first, because if a destination
        register is shared between the first and second MOV sets, it is more
        efficient to turn the first one into a MOV instruction and place it
        before the CMP if possible, but we won't know which registers are
        shared until we've processed at least one list, so we might as well
        make it the second one since that won't be modified again. }

      if (fState in [tsDouble, tsDoubleBranchSame, tsDoubleBranchDifferent, tsDoubleSecondBranching]) then
        begin
          hp1 := fSecondMovBlock;
          repeat
            if not Assigned(hp1) then
              InternalError(2018062902);

            if (hp1.typ = ait_instruction) then
              begin
                { Extra safeguard }
                if (taicpu(hp1).opcode <> A_MOV) then
                  InternalError(2018062903);

                { Note: tsDoubleBranchDifferent is essentially identical to
                  tsBranching and the 2nd block is best left largely
                  untouched, but we need to evaluate which registers the MOVs
                  write to in order to track what would be complementary CSEL
                  pairs that can be further optimised. [Kit] }
                if fState <> tsDoubleBranchDifferent then
                  begin
                    if taicpu(hp1).oper[1]^.typ = top_const then
                      begin
                        RegMatch := False;

                        for Count := 0 to ConstCount - 1 do
                          if (ConstVals[Count] = taicpu(hp1).oper[1]^.val) and
                            (getsubreg(taicpu(hp1).oper[0]^.reg) = ConstSizes[Count]) then
                            begin
                              RegMatch := True;

                              { If it's in RegisterTracking, then this register
                                is being used more than once and hence has
                                already had its value defined (it gets added to
                                UsedRegs through AllocRegBetween below) }
                              if not RegisterTracking[R_INTREGISTER].IsUsed(ConstRegs[Count]) then
                                begin
                                  hp_new := tai(hp1.getcopy);
                                  taicpu(hp_new).oper[0]^.reg := ConstRegs[Count];
                                  taicpu(hp_new).fileinfo := taicpu(fInitialJump).fileinfo;

                                  fOptimizer.asml.InsertBefore(hp_new, fInsertionPoint);
                                  fOptimizer.IncludeRegInUsedRegs(ConstRegs[Count], RegisterTracking);

                                  ConstMovs[Count] := hp_new;
                                end
                              else
                                { We just need an instruction between hp_prev and hp1
                                  where we know the register is marked as in use }
                                hp_new := fSecondMovBlock;

                              { Keep track of largest write for this register so it can be optimised later }
                              if (getsubreg(taicpu(hp1).oper[0]^.reg) > ConstWriteSizes[getsupreg(ConstRegs[Count])]) then
                                ConstWriteSizes[getsupreg(ConstRegs[Count])] := getsubreg(taicpu(hp1).oper[0]^.reg);

                              fOptimizer.AllocRegBetween(ConstRegs[Count], hp_new, hp1, fOptimizer.UsedRegs);
                              taicpu(hp1).loadreg(1, newreg(R_INTREGISTER, getsupreg(ConstRegs[Count]), ConstSizes[Count]));
                              Break;
                            end;

                        if not RegMatch then
                          InternalError(2021100413);
                      end;

                    taicpu(hp1).opcode := A_CSEL;
                    taicpu(hp1).ops := 4;
                    taicpu(hp1).loadreg(2, taicpu(hp1).oper[0]^.reg);
                    taicpu(hp1).loadconditioncode(3, condition);
                  end;

                { Store these writes to search for duplicates later on }
                RegWrites[Writes] := taicpu(hp1).oper[0]^.reg;
                Inc(Writes);
              end;

            fOptimizer.GetNextInstruction(hp1, hp1);
          until (hp1 = fSecondMovBlockStop);
        end;

      { Now do the first set of MOVs }
      hp1 := fFirstMovBlock;
      repeat
        if not Assigned(hp1) then
          InternalError(2018062904);

        if (hp1.typ = ait_instruction) then
          begin
            RegMatch := False;

            { Extra safeguard }
            if (taicpu(hp1).opcode <> A_MOV) then
              InternalError(2018062905);

            { Search through the RegWrites list to see if there are any
              opposing CSEL pairs that write to the same register }
            for Count := 0 to Writes - 1 do
              if (RegWrites[Count] = taicpu(hp1).oper[0]^.reg) then
                begin
                  { We have a match.  Keep this as a MOV }

                  { Move ahead in preparation }
                  fOptimizer.GetNextInstruction(hp1, hp1);

                  RegMatch := True;
                  Break;
                end;

            if RegMatch then
              Continue;

            if taicpu(hp1).oper[1]^.typ = top_const then
              begin
                for Count := 0 to ConstCount - 1 do
                  if (ConstVals[Count] = taicpu(hp1).oper[1]^.val) and
                    (getsubreg(taicpu(hp1).oper[0]^.reg) = ConstSizes[Count]) then
                    begin
                      RegMatch := True;

                      { If it's in RegisterTracking, then this register is
                        being used more than once and hence has already had
                        its value defined (it gets added to UsedRegs through
                        AllocRegBetween below) }
                      if not RegisterTracking[R_INTREGISTER].IsUsed(ConstRegs[Count]) then
                        begin
                          hp_new := tai(hp1.getcopy);
                          taicpu(hp_new).oper[0]^.reg := ConstRegs[Count];
                          taicpu(hp_new).fileinfo := taicpu(fInitialJump).fileinfo;

                          fOptimizer.asml.InsertBefore(hp_new, fInsertionPoint);
                          fOptimizer.IncludeRegInUsedRegs(ConstRegs[Count], RegisterTracking);

                          ConstMovs[Count] := hp_new;
                        end
                      else
                        { We just need an instruction between hp_prev and hp1
                          where we know the register is marked as in use }
                          hp_new := fFirstMovBlock;

                      { Keep track of largest write for this register so it can be optimised later }
                      if (getsubreg(taicpu(hp1).oper[0]^.reg) > ConstWriteSizes[getsupreg(ConstRegs[Count])]) then
                        ConstWriteSizes[getsupreg(ConstRegs[Count])] := getsubreg(taicpu(hp1).oper[0]^.reg);

                      fOptimizer.AllocRegBetween(ConstRegs[Count], hp_new, hp1, fOptimizer.UsedRegs);
                      taicpu(hp1).loadreg(1, newreg(R_INTREGISTER, getsupreg(ConstRegs[Count]), ConstSizes[Count]));
                      Break;
                    end;

                if not RegMatch then
                  InternalError(2021100412);
              end;

              taicpu(hp1).opcode := A_CSEL;
              taicpu(hp1).ops := 4;
              taicpu(hp1).loadreg(2, taicpu(hp1).oper[0]^.reg);
              taicpu(hp1).loadconditioncode(3, inverted_condition);

            if (fState = tsDoubleBranchDifferent) then
              begin
                { Store these writes to search for duplicates later on }
                RegWrites[Writes] := taicpu(hp1).oper[0]^.reg;
                Inc(Writes);
              end;
          end;

        fOptimizer.GetNextInstruction(hp1, hp1);
      until (hp1 = fFirstMovBlockStop);

      { Update initialisation MOVs to the smallest possible size }
      for Count := 0 to ConstCount - 1 do
        if Assigned(ConstMovs[Count]) then
          setsubreg(taicpu(ConstMovs[Count]).oper[0]^.reg, ConstWriteSizes[Word(ConstRegs[Count])]);

      case fState of
        tsSimple:
          begin
            fOptimizer.DebugMsg(SPeepholeOptimization + 'CSEL Block (Simple type)', fInitialJump);
            { No branch to delete }
          end;
        tsDetour:
          begin
            fOptimizer.DebugMsg(SPeepholeOptimization + 'CSEL Block (Detour type)', fInitialJump);
            { Preserve jump }
          end;
        tsBranching, tsDoubleBranchDifferent:
          begin
            if (fState = tsBranching) then
              fOptimizer.DebugMsg(SPeepholeOptimization + 'CSEL Block (Branching type)', fInitialJump)
            else
              fOptimizer.DebugMsg(SPeepholeOptimization + 'CSEL Block (Double branching (different) type)', fInitialJump);
            taicpu(fSecondJump).condition := inverted_condition;
          end;
        tsDouble, tsDoubleBranchSame:
          begin
            if (fState = tsDouble) then
              fOptimizer.DebugMsg(SPeepholeOptimization + 'CSEL Block (Double type)', fInitialJump)
            else
              fOptimizer.DebugMsg(SPeepholeOptimization + 'CSEL Block (Double branching (same) type)', fInitialJump);
            { Delete second jump }
            JumpTargetOp(taicpu(fSecondJump))^.ref^.symbol.decrefs;
            fOptimizer.RemoveInstruction(fSecondJump);
          end;
        tsDoubleSecondBranching:
          begin
            fOptimizer.DebugMsg(SPeepholeOptimization + 'CSEL Block (Double, second branching type)', fInitialJump);
            { Delete second jump, preserve third jump as conditional }
            JumpTargetOp(taicpu(fSecondJump))^.ref^.symbol.decrefs;
            fOptimizer.RemoveInstruction(fSecondJump);
            taicpu(fThirdJump).condition := condition;
          end;
        else
          InternalError(2023110721);
      end;

      { Now we can safely decrement the reference count }
      tasmlabel(fLabel).decrefs;

      fOptimizer.UpdateUsedRegs(tai(fInitialJump.next));

      { Remove the original jump }
      fOptimizer.RemoveInstruction(fInitialJump); { Note, the choice to not use RemoveCurrentp is deliberate }

      new_p := fFirstMovBlock; { Appears immediately after the initial jump }

      fState := tsProcessed;
    end;

begin
  casmoptimizer:=TCpuAsmOptimizer;
End.


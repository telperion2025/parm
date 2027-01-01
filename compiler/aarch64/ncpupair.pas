{
    Calculations with pairs of numbers for AArch64 (Advanced SIMD)

    Copyright (c) 2026 by the PARMA developers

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
unit ncpupair;

{$i fpcdefs.inc}

interface

    uses
      cgbase,cpubase,aasmdata,
      node,optpair;

    type
      taarch64pairnode = class(tpairnode)
       private
        list : TAsmList;
        { registers of the parameters and of the results of the operations }
        params,
        regs : array of tregister;
        function getpair : tregister;
        function vector(r : tregister) : tregister;
        function element(r : tregister) : tregister;
        function element2(r : tregister) : tregister;
        { the number that a splat consists of }
        function splatted(nr : longint) : tregister;
        { operand of a multiplication: the splats don't need a register }
        function factor(nr : longint) : tregister;
        procedure move(dest,source : tregister);
        procedure splat(nr : longint);
        procedure operation(nr : longint;dest : tregister);
       public
        procedure pass_generate_code;override;
      end;

implementation

    uses
      verbose,globtype,
      aasmtai,aasmcpu,
      symtype,symdef,defutil,
      cgutils,cgobj,hlcgobj,
      rgcpu,
      ncal,pass_2;

    function taarch64pairnode.getpair : tregister;
      begin
        result:=cg.getmmregister(list,OS_M128);
      end;


    { both numbers }
    function taarch64pairnode.vector(r : tregister) : tregister;
      begin
        result:=r;
        setsubreg(result,R_SUBMM2D);
      end;


    { the first number as operand of an instruction for vectors }
    function taarch64pairnode.element(r : tregister) : tregister;
      begin
        result:=r;
        setsubreg(result,R_SUBMMD1);
        has_element_operands:=true;
      end;


    { the second number, see rgcpu }
    function taarch64pairnode.element2(r : tregister) : tregister;
      begin
        result:=r;
        setsubreg(result,R_SUBMMH1);
        has_element_operands:=true;
      end;


    function taarch64pairnode.splatted(nr : longint) : tregister;
      begin
        if ops[nr].kind=po_splat2 then
          result:=element2(params[ops[nr].a])
        else
          result:=element(params[ops[nr].a]);
      end;


    function taarch64pairnode.factor(nr : longint) : tregister;
      begin
        if ops[nr].kind in po_splats then
          result:=splatted(nr)
        else
          result:=vector(regs[nr]);
      end;


    { a copy of both numbers }
    procedure taarch64pairnode.move(dest,source : tregister);
      begin
        if dest=source then
          exit;
        setsubreg(dest,R_SUBMM16B);
        setsubreg(source,R_SUBMM16B);
        list.concat(taicpu.op_reg_reg_reg(A_ORR,dest,source,source));
      end;


    { a register with the same number twice }
    procedure taarch64pairnode.splat(nr : longint);
      begin
        if (ops[nr].kind in po_splats) and (regs[nr]=NR_NO) then
          begin
            regs[nr]:=getpair;
            list.concat(taicpu.op_reg_reg(A_DUP,vector(regs[nr]),splatted(nr)));
          end;
      end;


    { dest is NR_NO if the result is not assigned to a variable }
    procedure taarch64pairnode.operation(nr : longint;dest : tregister);

      procedure op2(op : tasmop);
        begin
          splat(ops[nr].a);
          if dest=NR_NO then
            dest:=getpair;
          list.concat(taicpu.op_reg_reg(op,vector(dest),vector(regs[ops[nr].a])));
        end;


      procedure op3(op : tasmop);
        begin
          splat(ops[nr].a);
          splat(ops[nr].b);
          if dest=NR_NO then
            dest:=getpair;
          list.concat(taicpu.op_reg_reg_reg(op,vector(dest),vector(regs[ops[nr].a]),vector(regs[ops[nr].b])));
        end;


      { only the second factor can be a splat }
      procedure factors(out a,b : longint);
        begin
          a:=ops[nr].a;
          b:=ops[nr].b;
          if ops[a].kind in po_splats then
            begin
              a:=ops[nr].b;
              b:=ops[nr].a;
            end;
          splat(a);
        end;


      var
        f1,f2 : longint;
        r : tregister;
        op : tasmop;
      begin
        with ops[nr] do
          case kind of
            po_pair:
              if dest=NR_NO then
                dest:=params[a]
              else
                move(dest,params[a]);
            po_splat,po_splat1,po_splat2:
              if dest<>NR_NO then
                list.concat(taicpu.op_reg_reg(A_DUP,vector(dest),splatted(nr)));
            po_combine:
              begin
                if dest=NR_NO then
                  dest:=getpair;
                list.concat(taicpu.op_reg_reg_reg(A_ZIP1,vector(dest),vector(params[a]),vector(params[b])));
              end;
            po_add:
              op3(A_FADD);
            po_sub:
              op3(A_FSUB);
            po_div:
              op3(A_FDIV);
            po_addp:
              op3(A_FADDP);
            po_neg:
              op2(A_FNEG);
            po_abs:
              op2(A_FABS);
            po_sqrt:
              op2(A_FSQRT);
            po_mul:
              begin
                factors(f1,f2);
                if dest=NR_NO then
                  dest:=getpair;
                list.concat(taicpu.op_reg_reg_reg(A_FMUL,vector(dest),vector(regs[f1]),factor(f2)));
              end;
            po_fma,po_fms:
              begin
                factors(f1,f2);
                splat(c);
                { the instruction overwrites c }
                r:=dest;
                if (r=NR_NO) or (r=regs[f1]) or (r=regs[f2]) then
                  if (ops[c].kind=po_pair) or (c=f1) or (c=f2) then
                    r:=getpair
                  else
                    r:=regs[c];
                move(r,regs[c]);
                if kind=po_fma then
                  op:=A_FMLA
                else
                  op:=A_FMLS;
                list.concat(taicpu.op_reg_reg_reg(op,vector(r),vector(regs[f1]),factor(f2)));
                if dest=NR_NO then
                  dest:=r
                else
                  move(dest,r);
              end;
            po_sum:
              begin
                splat(a);
                dest:=cg.getmmregister(list,OS_F64);
                list.concat(taicpu.op_reg_reg(A_FADDP,dest,vector(regs[a])));
              end;
            po_mul1,po_mul2:
              begin
                dest:=cg.getmmregister(list,OS_F64);
                if kind=po_mul1 then
                  r:=element(params[b])
                else
                  r:=element2(params[b]);
                list.concat(taicpu.op_reg_reg_reg(A_FMUL,dest,params[a],r));
              end;
            po_first:
              begin
                dest:=cg.getmmregister(list,OS_F64);
                r:=regs[a];
                setsubreg(r,R_SUBMMD);
                list.concat(taicpu.op_reg_reg(A_FMOV,dest,r));
              end;
            po_second:
              begin
                dest:=cg.getmmregister(list,OS_F64);
                { the register allocator replaces it with the actual instruction }
                has_element_operands:=true;
                list.concat(taicpu.op_reg_reg_reg(A_ZIP2,dest,vector(regs[a]),vector(regs[a])));
              end;
          end;
        regs[nr]:=dest;
      end;


    procedure taarch64pairnode.pass_generate_code;
      var
        p : tcallparanode;
        i : longint;
        dest : tregister;
      begin
        list:=current_asmdata.CurrAsmList;
        location_reset(location,LOC_VOID,OS_NO);
        params:=nil;
        p:=tcallparanode(left);
        while assigned(p) do
          begin
            secondpass(p.left);
            if is_vector(p.left.resultdef) then
              begin
                if not(p.left.location.loc in [LOC_MMREGISTER,LOC_CMMREGISTER]) then
                  internalerror(2026122906);
              end
            else
              hlcg.location_force_mmregscalar(list,p.left.location,p.left.resultdef,true);
            setlength(params,length(params)+1);
            params[high(params)]:=p.left.location.register;
            p:=tcallparanode(p.right);
          end;

        setlength(regs,length(ops));
        for i:=0 to high(regs) do
          regs[i]:=NR_NO;
        dest:=NR_NO;
        if not isnumber then
          dest:=params[0];
        for i:=0 to high(ops)-1 do
          operation(i,NR_NO);
        operation(high(ops),dest);
        if isnumber then
          begin
            location_reset(location,LOC_MMREGISTER,OS_F64);
            location.register:=regs[high(regs)];
          end;
        params:=nil;
        regs:=nil;
      end;

begin
  cpairnode:=taarch64pairnode;
end.

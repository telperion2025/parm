{
    Generate vector loops for x86-64 (SSE2 and later)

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
unit nx64vec;

{$i fpcdefs.inc}

interface

    uses
      cgbase,cpubase,aasmdata,
      node,optvect;

    type
      tx8664vecloopnode = class(tvecloopnode)
       private
        list : TAsmList;
        params : array of tnode;
        pointers : array of tregister;
        { number of iterations, and first value of the counter }
        counter,start : tregister;
        { assigned registers of the current loop }
        regs : tvecregs;
        lanes : longint;
        function valreg(v,nr : longint) : tregister;
        procedure op2(op : tasmop;d,s : tregister);
        procedure opimm(op : tasmop;d : tregister;imm : longint);
        procedure op2imm(op : tasmop;d,s : tregister;imm : longint);
        procedure move(d,s : tregister);
        procedure arith(op : tasmop;d,a,b : tregister;commutative : boolean);
        procedure shift(d : tregister;size : byte;up : boolean;count : longint);
        procedure compareeq(d,s : tregister;size : byte);
        procedure comparegt(d,a,b : tregister;size : byte;signed : boolean);
        procedure minmax(d,s : tregister;size : byte;signed,ismax : boolean);
        procedure multiply(d,a,b : tregister;size : byte);
        function multiplyconst(d,a : tregister;size : byte;factor : int64) : boolean;
        procedure product(d : tregister;a,b,nr : longint;size : byte);
        function upperbound(v,depth : longint) : qword;
        procedure loadvector(d : tregister;low,high : qword);
        procedure broadcast(d,r : tregister;size : byte);
        function intparam(nr : longint;is64 : boolean) : tregister;
        procedure loadconst(v : longint);
        procedure loadsplat(v : longint);
        procedure loadindex(v : longint);
        procedure prepare;
        procedure combine(v : longint;d,s : tregister);
        procedure mergereductions(v,n,m : longint);
        function usedlanes(v,n : longint) : longint;
        procedure foldreduction(v,n,m : longint);
        procedure finishreduction(v,n : longint);
        procedure operation(v : longint);
        procedure vectorloop(n : longint);
       public
        class function supports(aplan : tvecplan;v : longint) : boolean;override;
        procedure pass_generate_code;override;
      end;

implementation

    uses
      cutils,verbose,globals,globtype,cpuinfo,
      aasmbase,aasmtai,aasmcpu,
      symtype,symdef,
      cgutils,cgobj,cgx86,hlcgobj,
      ncal,pass_2;

    const
      { the registers with the numbers 0 to 2 are for intermediate results, the last
        one stays free for the register allocator }
      firstvalreg = 3;
      paddop : array[0..3] of tasmop = (A_PADDB,A_PADDW,A_PADDD,A_PADDQ);
      psubop : array[0..3] of tasmop = (A_PSUBB,A_PSUBW,A_PSUBD,A_PSUBQ);


    function mm(nr : longint) : tregister;
      begin
        result:=newreg(R_MMREGISTER,nr,R_SUBMMX);
      end;


    function hassse41 : boolean;
      begin
        result:=FPUX86_HAS_SSE4_1 in fpu_capabilities[current_settings.fputype];
      end;


    function hassse42 : boolean;
      begin
        result:=FPUX86_HAS_SSE4_2 in fpu_capabilities[current_settings.fputype];
      end;


    class function tx8664vecloopnode.supports(aplan : tvecplan;v : longint) : boolean;
      var
        value,arg : tvecvalue;
      begin
        result:=true;
        value:=aplan.values[v];
        { the additions take so long that the rest hardly matters }
        if value.ordered then
          exit(false);
        case value.op of
          { division by zero, overflows and invalid operations raise exceptions, also
            if the result is not needed }
          vo_fadd,vo_fsub,vo_fmul,vo_fdiv,vo_fsqrt,vo_fmin,vo_fmax,
          vo_fext,vo_ftrunc,vo_fcmpeq,vo_fcmpgt,vo_fcmpge:
            result:=not value.conditional;
          vo_fma:
            result:=false;
          vo_mul,vo_mla,vo_mls:
            result:=value.size in [2,4];
          vo_wmul:
            result:=(value.size=8) and (not value.signed or hassse41);
          vo_shl,vo_shr:
            result:=(value.size<>1) and not value.signed;
          vo_abs:
            result:=(value.size<>8) or hassse42;
          vo_min,vo_max,vo_cmpgt,vo_cmpge:
            result:=(value.size<>8) or hassse42;
          vo_itof:
            if value.size=4 then
              result:=value.signed
            else
              begin
                { only 32 bit integers can be converted }
                arg:=aplan.values[value.a];
                case arg.op of
                  vo_ext:
                    result:=arg.signed or (aplan.values[arg.a].op=vo_ext);
                  vo_index:
                    result:=aplan.smallcounter;
                  else
                    result:=false;
                end;
              end;
          else
            ;
        end;
      end;


    { register nr of value v }
    function tx8664vecloopnode.valreg(v,nr : longint) : tregister;
      begin
        if regs[v][nr]=vec_no_register then
          internalerror(2026123001);
        result:=mm(regs[v][nr]+firstvalreg);
      end;


    procedure tx8664vecloopnode.op2(op : tasmop;d,s : tregister);
      begin
        list.concat(taicpu.op_reg_reg(op,S_NO,s,d));
      end;


    procedure tx8664vecloopnode.opimm(op : tasmop;d : tregister;imm : longint);
      begin
        list.concat(taicpu.op_const_reg(op,S_NO,imm,d));
      end;


    procedure tx8664vecloopnode.op2imm(op : tasmop;d,s : tregister;imm : longint);
      begin
        list.concat(taicpu.op_const_reg_reg(op,S_NO,imm,s,d));
      end;


    procedure tx8664vecloopnode.move(d,s : tregister);
      begin
        if d<>s then
          op2(A_MOVDQA,d,s);
      end;


    { d:=a op b }
    procedure tx8664vecloopnode.arith(op : tasmop;d,a,b : tregister;commutative : boolean);
      begin
        if (d=b) and (d<>a) then
          if commutative then
            op2(op,d,a)
          else
            begin
              move(mm(0),a);
              op2(op,mm(0),b);
              move(d,mm(0));
            end
        else
          begin
            move(d,a);
            op2(op,d,b);
          end;
      end;


    procedure tx8664vecloopnode.shift(d : tregister;size : byte;up : boolean;count : longint);
      const
        ops : array[boolean,1..3] of tasmop = (
          (A_PSRLW,A_PSRLD,A_PSRLQ),
          (A_PSLLW,A_PSLLD,A_PSLLQ));
      begin
        if count=0 then
          exit;
        if up and (count=1) then
          op2(paddop[BsrByte(size)],d,d)
        else
          opimm(ops[up,BsrByte(size)],d,count);
      end;


    { d:=d=s; uses register 1 }
    procedure tx8664vecloopnode.compareeq(d,s : tregister;size : byte);
      begin
        case size of
          1: op2(A_PCMPEQB,d,s);
          2: op2(A_PCMPEQW,d,s);
          4: op2(A_PCMPEQD,d,s);
          else
            begin
              op2(A_PCMPEQD,d,s);
              op2imm(A_PSHUFD,mm(1),d,$b1);
              op2(A_PAND,d,mm(1));
            end;
        end;
      end;


    { d:=a>b; d must not be a or b, uses register 1 }
    procedure tx8664vecloopnode.comparegt(d,a,b : tregister;size : byte;signed : boolean);
      const
        ops : array[0..3] of tasmop = (A_PCMPGTB,A_PCMPGTW,A_PCMPGTD,A_PCMPGTQ);
      begin
        if signed then
          begin
            move(d,a);
            op2(ops[BsrByte(size)],d,b);
            exit;
          end;
        case size of
          1,2:
            begin
              { the difference with saturation is 0 if a<=b }
              move(d,a);
              if size=1 then
                op2(A_PSUBUSB,d,b)
              else
                op2(A_PSUBUSW,d,b);
              op2(A_PXOR,mm(1),mm(1));
              compareeq(d,mm(1),size);
              op2(A_PCMPEQD,mm(1),mm(1));
              op2(A_PXOR,d,mm(1));
            end;
          else
            begin
              { invert the highest bit }
              op2(A_PCMPEQD,mm(1),mm(1));
              shift(mm(1),size,true,size*8-1);
              move(d,a);
              op2(A_PXOR,d,mm(1));
              op2(A_PXOR,mm(1),b);
              op2(ops[BsrByte(size)],d,mm(1));
            end;
        end;
      end;


    { d:=min(d,s) or max(d,s); uses the registers 0 and 1 }
    procedure tx8664vecloopnode.minmax(d,s : tregister;size : byte;signed,ismax : boolean);
      const
        sse41ops : array[boolean,boolean,0..2] of tasmop = (
          ((A_PMINUB,A_PMINUW,A_PMINUD),(A_PMAXUB,A_PMAXUW,A_PMAXUD)),
          ((A_PMINSB,A_PMINSW,A_PMINSD),(A_PMAXSB,A_PMAXSW,A_PMAXSD)));
      begin
        if (size<=4) and
           (hassse41 or ((size=1) and not signed) or ((size=2) and signed)) then
          begin
            op2(sse41ops[signed,ismax,BsrByte(size)],d,s);
            exit;
          end;
        { the mask of the lanes that change }
        if ismax then
          comparegt(mm(0),s,d,size,signed)
        else
          comparegt(mm(0),d,s,size,signed);
        move(mm(1),d);
        op2(A_PXOR,mm(1),s);
        op2(A_PAND,mm(1),mm(0));
        op2(A_PXOR,d,mm(1));
      end;


    { d:=a*b; d is register 0, uses the registers 1 and 2 }
    procedure tx8664vecloopnode.multiply(d,a,b : tregister;size : byte);
      begin
        if size=2 then
          begin
            move(d,a);
            op2(A_PMULLW,d,b);
          end
        else if hassse41 then
          begin
            move(d,a);
            op2(A_PMULLD,d,b);
          end
        else
          begin
            { the odd lanes separately }
            op2imm(A_PSHUFD,mm(1),a,$f5);
            if a=b then
              op2(A_PMULUDQ,mm(1),mm(1))
            else
              begin
                op2imm(A_PSHUFD,mm(2),b,$f5);
                op2(A_PMULUDQ,mm(1),mm(2));
              end;
            move(d,a);
            op2(A_PMULUDQ,d,b);
            op2imm(A_PSHUFD,d,d,8);
            op2imm(A_PSHUFD,mm(1),mm(1),8);
            op2(A_PUNPCKLDQ,d,mm(1));
          end;
      end;


    { d:=a*factor with shifts, if that is possible with at most one addition }
    function tx8664vecloopnode.multiplyconst(d,a : tregister;size : byte;factor : int64) : boolean;
      var
        high,low : longint;
      begin
        result:=false;
        if factor<=0 then
          exit;
        low:=BsfQWord(qword(factor));
        high:=BsrQWord(qword(factor));
        if factor=int64(1) shl high then
          begin
            move(d,a);
            shift(d,size,true,high);
          end
        else if factor=(int64(1) shl high)+(int64(1) shl low) then
          begin
            { a*(2^x+1)*2^y }
            move(d,a);
            shift(d,size,true,high-low);
            op2(paddop[BsrByte(size)],d,a);
            shift(d,size,true,low);
          end
        else if factor=(int64(1) shl (high+1))-1 then
          begin
            if high+1>=size*8 then
              exit;
            move(d,a);
            shift(d,size,true,high+1);
            op2(psubop[BsrByte(size)],d,a);
          end
        else
          exit;
        result:=true;
      end;


    { The lanes of v are between 0 and the result; high(qword) if nothing is known }
    function tx8664vecloopnode.upperbound(v,depth : longint) : qword;
      var
        value : tvecvalue;
        a,b : qword;
      begin
        result:=high(qword);
        if depth=0 then
          exit;
        dec(depth);
        value:=plan.values[v];
        case value.op of
          vo_const:
            if value.imm>=0 then
              result:=value.imm;
          vo_and:
            result:=min(upperbound(value.a,depth),upperbound(value.b,depth));
          vo_shr:
            if not value.signed and (value.size<8) then
              result:=((qword(1) shl (value.size*8))-1) shr value.imm;
          vo_add,vo_mul:
            begin
              a:=upperbound(value.a,depth);
              b:=upperbound(value.b,depth);
              { no overflow in 32 bit lanes }
              if (value.size>=4) and (a<=$7fff) and (b<=$7fff) then
                if value.op=vo_add then
                  result:=a+b
                else
                  result:=a*b;
            end;
          vo_sub:
            if (plan.values[value.a].op=vo_const) and (plan.values[value.a].imm>=0) and
               (upperbound(value.b,depth)<=qword(plan.values[value.a].imm)) then
              result:=plan.values[value.a].imm;
          else
            ;
        end;
      end;


    { d:=product of the registers nr of the values a and b; d is register 0 }
    procedure tx8664vecloopnode.product(d : tregister;a,b,nr : longint;size : byte);
      begin
        if (plan.values[b].op=vo_const) and
           multiplyconst(d,valreg(a,nr),size,plan.values[b].imm) then
          exit;
        if (plan.values[a].op=vo_const) and
           multiplyconst(d,valreg(b,nr),size,plan.values[a].imm) then
          exit;
        { the upper halves of the lanes are 0, so this adds 0 to the product of the lower ones }
        if (size=4) and (upperbound(a,8)<=$7fff) and (upperbound(b,8)<=$7fff) then
          begin
            move(d,valreg(a,nr));
            op2(A_PMADDWD,d,valreg(b,nr));
            exit;
          end;
        multiply(d,valreg(a,nr),valreg(b,nr),size);
      end;


    { from a constant in memory }
    procedure tx8664vecloopnode.loadvector(d : tregister;low,high : qword);
      var
        l : tasmlabel;
        href : treference;
      begin
        current_asmdata.getdatalabel(l);
        new_section(current_asmdata.asmlists[al_typedconsts],sec_rodata_norel,l.name,const_align(16));
        current_asmdata.asmlists[al_typedconsts].concat(tai_label.create(l));
        current_asmdata.asmlists[al_typedconsts].concat(tai_const.create_64bit(int64(low)));
        current_asmdata.asmlists[al_typedconsts].concat(tai_const.create_64bit(int64(high)));
        reference_reset_symbol(href,l,0,16,[]);
        tcgx86(cg).make_simple_ref(list,href);
        list.concat(taicpu.op_ref_reg(A_MOVDQU,S_NO,href,d));
      end;


    { all lanes of d get the value of r }
    procedure tx8664vecloopnode.broadcast(d,r : tregister;size : byte);
      begin
        if size=8 then
          begin
            list.concat(taicpu.op_reg_reg(A_MOVQ,S_NO,r,d));
            op2(A_PUNPCKLQDQ,d,d);
            exit;
          end;
        list.concat(taicpu.op_reg_reg(A_MOVD,S_NO,r,d));
        if size=1 then
          op2(A_PUNPCKLBW,d,d);
        if size<=2 then
          op2(A_PUNPCKLWD,d,d);
        op2imm(A_PSHUFD,d,d,0);
      end;


    { a copy of an integer parameter }
    function tx8664vecloopnode.intparam(nr : longint;is64 : boolean) : tregister;
      begin
        if is64 then
          result:=cg.getintregister(list,OS_64)
        else
          result:=cg.getintregister(list,OS_32);
        hlcg.a_load_loc_reg(list,params[nr].resultdef,params[nr].resultdef,params[nr].location,result);
      end;


    procedure tx8664vecloopnode.loadconst(v : longint);
      var
        value : tvecvalue;
        d : tregister;
        half : qword;
        size : longint;
      begin
        value:=plan.values[v];
        d:=valreg(v,0);
        if value.imm=0 then
          op2(A_PXOR,d,d)
        else if (value.size=8) and (value.imm=-1) or
           (value.size<8) and (value.imm=(int64(1) shl (value.size*8))-1) then
          op2(A_PCMPEQD,d,d)
        else
          begin
            half:=qword(value.imm);
            size:=value.size;
            while size<8 do
              begin
                half:=half and ((qword(1) shl (size*8))-1);
                half:=half or (half shl (size*8));
                size:=size*2;
              end;
            loadvector(d,half,half);
          end;
      end;


    procedure tx8664vecloopnode.loadsplat(v : longint);
      var
        value : tvecvalue;
        p : tnode;
        d : tregister;
      begin
        value:=plan.values[v];
        p:=params[value.imm];
        d:=valreg(v,0);
        if value.isfloat then
          begin
            hlcg.location_force_mmregscalar(list,p.location,p.resultdef,true);
            if value.size=4 then
              begin
                list.concat(taicpu.op_reg_reg(A_MOVAPS,S_NO,p.location.register,d));
                op2imm(A_SHUFPS,d,d,0);
              end
            else
              begin
                list.concat(taicpu.op_reg_reg(A_MOVAPD,S_NO,p.location.register,d));
                op2(A_UNPCKLPD,d,d);
              end;
          end
        else
          broadcast(d,intparam(value.imm,value.size=8),value.size);
      end;


    { the values of the counter in the first round }
    procedure tx8664vecloopnode.loadindex(v : longint);
      var
        value : tvecvalue;
        size,cnt,i,j,perhalf : longint;
        half : qword;
        halves : array[0..1] of qword;
        first,lane : longint;
        step,d,r : tregister;
      begin
        value:=plan.values[v];
        size:=value.size;
        cnt:=plan.regcount(v,lanes);
        { the register after the ones for the loop with the most lanes is used for the increment }
        step:=valreg(v,plan.regcount(v,plan.mainlanes));
        { a round of a loop that counts down begins with the item with the lowest address }
        first:=0;
        if plan.backward then
          first:=-(lanes-1);
        perhalf:=8 div size;
        r:=start;
        if size<>8 then
          setsubreg(r,R_SUBD);
        broadcast(step,r,size);
        for i:=0 to cnt-1 do
          begin
            d:=valreg(v,i);
            for j:=0 to 1 do
              begin
                half:=0;
                for lane:=perhalf-1 downto 0 do
                  if size=8 then
                    half:=qword(int64(first+i*2+j))
                  else
                    half:=(half shl (size*8)) or
                      (qword(int64(first+(i*2+j)*perhalf+lane)) and ((qword(1) shl (size*8))-1));
                halves[j]:=half;
              end;
            loadvector(d,halves[0],halves[1]);
            op2(paddop[BsrByte(size)],d,step);
          end;
        r:=cg.getintregister(list,OS_64);
        if plan.backward then
          cg.a_load_const_reg(list,OS_64,-lanes,r)
        else
          cg.a_load_const_reg(list,OS_64,lanes,r);
        if size<>8 then
          setsubreg(r,R_SUBD);
        broadcast(step,r,size);
      end;


    procedure tx8664vecloopnode.prepare;
      var
        v,i : longint;
        r : tregister;
      begin
        for v:=0 to plan.count-1 do
          if plan.values[v].live then
            case plan.values[v].op of
              vo_const:
                loadconst(v);
              vo_splat:
                loadsplat(v);
              vo_phi:
                case plan.values[v].redop of
                  vo_min,vo_max:
                    begin
                      r:=intparam(plan.values[v].imm,plan.values[v].size=8);
                      broadcast(valreg(v,0),r,plan.values[v].size);
                      for i:=1 to plan.regcount(v,lanes)-1 do
                        move(valreg(v,i),valreg(v,0));
                    end;
                  vo_fmin,vo_fmax:
                    begin
                      loadsplat(v);
                      for i:=1 to plan.regcount(v,lanes)-1 do
                        move(valreg(v,i),valreg(v,0));
                    end;
                  vo_and:
                    for i:=0 to plan.regcount(v,lanes)-1 do
                      op2(A_PCMPEQD,valreg(v,i),valreg(v,i));
                  else
                    for i:=0 to plan.regcount(v,lanes)-1 do
                      op2(A_PXOR,valreg(v,i),valreg(v,i));
                end;
              else
                ;
            end;
      end;


    { d:=d op s for the reduction v }
    procedure tx8664vecloopnode.combine(v : longint;d,s : tregister);
      var
        value : tvecvalue;
      begin
        value:=plan.values[v];
        case value.redop of
          vo_add: op2(paddop[BsrByte(value.size)],d,s);
          vo_and: op2(A_PAND,d,s);
          vo_or: op2(A_POR,d,s);
          vo_xor: op2(A_PXOR,d,s);
          vo_min,vo_max:
            minmax(d,s,value.size,value.signed,value.redop=vo_max);
          vo_fadd:
            if value.size=4 then
              op2(A_ADDPS,d,s)
            else
              op2(A_ADDPD,d,s);
          vo_fmin:
            if value.size=4 then
              op2(A_MINPS,d,s)
            else
              op2(A_MINPD,d,s);
          vo_fmax:
            if value.size=4 then
              op2(A_MAXPS,d,s)
            else
              op2(A_MAXPD,d,s);
          else
            internalerror(2026123002);
        end;
      end;


    { from n to m registers }
    procedure tx8664vecloopnode.mergereductions(v,n,m : longint);
      var
        i : longint;
      begin
        while n>m do
          begin
            n:=n div 2;
            for i:=0 to n-1 do
              combine(v,valreg(v,i),valreg(v,i+n));
          end;
      end;


    { lanes per register if there are n iterations at once }
    function tx8664vecloopnode.usedlanes(v,n : longint) : longint;
      begin
        result:=16 div plan.values[v].size;
        if result>n then
          result:=n;
      end;


    { From n to m lanes in a single register. What is in the other lanes afterwards
      has no meaning. }
    procedure tx8664vecloopnode.foldreduction(v,n,m : longint);
      begin
        while n>m do
          begin
            n:=n div 2;
            move(mm(2),valreg(v,0));
            opimm(A_PSRLDQ,mm(2),n*plan.values[v].size);
            combine(v,valreg(v,0),mm(2));
          end;
      end;


    { combines the n lanes of the register that is left and stores the result }
    procedure tx8664vecloopnode.finishreduction(v,n : longint);
      var
        value : tvecvalue;
        p : tnode;
        d,r : tregister;
      begin
        value:=plan.values[v];
        p:=params[value.imm];
        foldreduction(v,n,1);
        d:=valreg(v,0);
        if value.isfloat then
          begin
            if value.size=4 then
              setsubreg(d,R_SUBMMS)
            else
              setsubreg(d,R_SUBMMD);
            hlcg.a_loadmm_reg_loc(list,p.resultdef,p.resultdef,d,p.location,mms_movescalar);
          end
        else
          begin
            if value.size=8 then
              begin
                r:=cg.getintregister(list,OS_64);
                list.concat(taicpu.op_reg_reg(A_MOVQ,S_NO,d,r));
              end
            else
              begin
                r:=cg.getintregister(list,OS_32);
                list.concat(taicpu.op_reg_reg(A_MOVD,S_NO,d,r));
              end;
            hlcg.a_load_reg_loc(list,p.resultdef,p.resultdef,r,p.location);
          end;
      end;


    procedure tx8664vecloopnode.operation(v : longint);
      var
        value : tvecvalue;
        i,cnt,bytes,ofs : longint;
        ref : treference;
        r,a,b : tregister;
        op : tasmop;
        size : byte;

      procedure simple(op : tasmop;commutative : boolean);
        var
          i : longint;
        begin
          for i:=0 to cnt-1 do
            arith(op,valreg(v,i),valreg(value.a,i),valreg(value.b,i),commutative);
        end;

      function sd(s,d : tasmop) : tasmop;
        begin
          if size=4 then
            result:=s
          else
            result:=d;
        end;

      procedure floatcompare(predicate : longint);
        var
          i : longint;
        begin
          for i:=0 to cnt-1 do
            begin
              { a>b is b<a }
              move(mm(0),valreg(value.b,i));
              op2imm(sd(A_CMPPS,A_CMPPD),mm(0),valreg(value.a,i),predicate);
              move(valreg(v,i),mm(0));
            end;
        end;

      { both halves of register nr div 2 of a in twice the lane size }
      procedure extend(d,s : tregister;high : boolean);
        const
          ops : array[boolean,1..3] of tasmop = (
            (A_PUNPCKLBW,A_PUNPCKLWD,A_PUNPCKLDQ),
            (A_PUNPCKHBW,A_PUNPCKHWD,A_PUNPCKHDQ));
        begin
          if value.signed and (size<8) then
            begin
              move(d,s);
              op2(ops[high,BsrByte(size)],d,d);
              if size=2 then
                opimm(A_PSRAW,d,8)
              else
                opimm(A_PSRAD,d,16);
            end
          else
            begin
              op2(A_PXOR,mm(0),mm(0));
              if value.signed then
                op2(A_PCMPGTD,mm(0),s);
              move(d,s);
              op2(ops[high,BsrByte(size)],d,mm(0));
            end;
        end;

      begin
        value:=plan.values[v];
        cnt:=plan.regcount(v,lanes);
        size:=value.size;
        case value.op of
          vo_load,vo_store:
            begin
              bytes:=min(16,lanes*size);
              case bytes of
                16: op:=A_MOVDQU;
                8: op:=A_MOVQ;
                4: op:=A_MOVD;
                else
                  internalerror(2026123003);
              end;
              for i:=0 to cnt-1 do
                begin
                  ofs:=value.imm+i*16;
                  if plan.backward then
                    dec(ofs,(lanes-1)*size);
                  reference_reset_base(ref,pointers[value.param],ofs,ctempposinvalid,size,[]);
                  if value.op=vo_load then
                    list.concat(taicpu.op_ref_reg(op,S_NO,ref,valreg(v,i)))
                  else
                    list.concat(taicpu.op_reg_ref(op,S_NO,valreg(value.a,i),ref));
                end;
            end;
          vo_add: simple(paddop[BsrByte(size)],true);
          vo_sub: simple(psubop[BsrByte(size)],false);
          vo_and: simple(A_PAND,true);
          vo_or: simple(A_POR,true);
          vo_xor: simple(A_PXOR,true);
          vo_fadd: simple(sd(A_ADDPS,A_ADDPD),true);
          vo_fsub: simple(sd(A_SUBPS,A_SUBPD),false);
          vo_fmul: simple(sd(A_MULPS,A_MULPD),true);
          vo_fdiv: simple(sd(A_DIVPS,A_DIVPD),false);
          { which operand is the result matters for NaNs }
          vo_fmin: simple(sd(A_MINPS,A_MINPD),false);
          vo_fmax: simple(sd(A_MAXPS,A_MAXPD),false);
          vo_fsqrt:
            for i:=0 to cnt-1 do
              op2(sd(A_SQRTPS,A_SQRTPD),valreg(v,i),valreg(value.a,i));
          vo_mul:
            for i:=0 to cnt-1 do
              begin
                product(mm(0),value.a,value.b,i,size);
                move(valreg(v,i),mm(0));
              end;
          vo_mla,vo_mls:
            for i:=0 to cnt-1 do
              begin
                product(mm(0),value.a,value.b,i,size);
                move(valreg(v,i),valreg(value.c,i));
                if value.op=vo_mla then
                  op2(paddop[BsrByte(size)],valreg(v,i),mm(0))
                else
                  op2(psubop[BsrByte(size)],valreg(v,i),mm(0));
              end;
          vo_neg:
            for i:=0 to cnt-1 do
              begin
                op2(A_PXOR,mm(0),mm(0));
                op2(psubop[BsrByte(size)],mm(0),valreg(value.a,i));
                move(valreg(v,i),mm(0));
              end;
          vo_abs:
            for i:=0 to cnt-1 do
              begin
                { inverts all bits and adds 1 if the number is negative }
                op2(A_PXOR,mm(1),mm(1));
                comparegt(mm(0),mm(1),valreg(value.a,i),size,true);
                move(valreg(v,i),valreg(value.a,i));
                op2(A_PXOR,valreg(v,i),mm(0));
                op2(psubop[BsrByte(size)],valreg(v,i),mm(0));
              end;
          vo_min,vo_max:
            for i:=0 to cnt-1 do
              begin
                a:=valreg(value.a,i);
                b:=valreg(value.b,i);
                if valreg(v,i)=b then
                  b:=a
                else
                  move(valreg(v,i),a);
                minmax(valreg(v,i),b,size,value.signed,value.op=vo_max);
              end;
          vo_not:
            for i:=0 to cnt-1 do
              begin
                op2(A_PCMPEQD,mm(0),mm(0));
                move(valreg(v,i),valreg(value.a,i));
                op2(A_PXOR,valreg(v,i),mm(0));
              end;
          vo_fneg,vo_fabs:
            for i:=0 to cnt-1 do
              begin
                op2(A_PCMPEQD,mm(0),mm(0));
                move(valreg(v,i),valreg(value.a,i));
                if value.op=vo_fneg then
                  begin
                    shift(mm(0),size,true,size*8-1);
                    op2(A_PXOR,valreg(v,i),mm(0));
                  end
                else
                  begin
                    shift(mm(0),size,false,1);
                    op2(A_PAND,valreg(v,i),mm(0));
                  end;
              end;
          vo_itof:
            for i:=0 to cnt-1 do
              if size=4 then
                op2(A_CVTDQ2PS,valreg(v,i),valreg(value.a,i))
              else
                begin
                  { the lower halves of both integers }
                  op2imm(A_PSHUFD,mm(0),valreg(value.a,i),8);
                  op2(A_CVTDQ2PD,valreg(v,i),mm(0));
                end;
          vo_cmpeq:
            for i:=0 to cnt-1 do
              begin
                move(mm(0),valreg(value.a,i));
                compareeq(mm(0),valreg(value.b,i),size);
                move(valreg(v,i),mm(0));
              end;
          vo_cmpgt:
            for i:=0 to cnt-1 do
              begin
                comparegt(mm(0),valreg(value.a,i),valreg(value.b,i),size,value.signed);
                move(valreg(v,i),mm(0));
              end;
          vo_cmpge:
            for i:=0 to cnt-1 do
              begin
                { not b>a }
                comparegt(mm(0),valreg(value.b,i),valreg(value.a,i),size,value.signed);
                op2(A_PCMPEQD,mm(1),mm(1));
                op2(A_PXOR,mm(0),mm(1));
                move(valreg(v,i),mm(0));
              end;
          vo_fcmpeq: floatcompare(0);
          vo_fcmpgt: floatcompare(1);
          vo_fcmpge: floatcompare(2);
          vo_shl,vo_shr:
            for i:=0 to cnt-1 do
              begin
                move(valreg(v,i),valreg(value.a,i));
                shift(valreg(v,i),size,value.op=vo_shl,value.imm);
              end;
          vo_select:
            for i:=0 to cnt-1 do
              begin
                r:=valreg(v,i);
                move(mm(0),valreg(value.a,i));
                op2(A_PANDN,mm(0),valreg(value.c,i));
                move(r,valreg(value.a,i));
                op2(A_PAND,r,valreg(value.b,i));
                op2(A_POR,r,mm(0));
              end;
          vo_wmul:
            for i:=0 to cnt-1 do
              begin
                if odd(i) then
                  op:=A_PUNPCKHDQ
                else
                  op:=A_PUNPCKLDQ;
                r:=valreg(v,i);
                move(r,valreg(value.a,i div 2));
                op2(op,r,r);
                move(mm(0),valreg(value.b,i div 2));
                op2(op,mm(0),mm(0));
                if value.signed then
                  op2(A_PMULDQ,r,mm(0))
                else
                  op2(A_PMULUDQ,r,mm(0));
              end;
          vo_ext:
            for i:=0 to cnt-1 do
              extend(valreg(v,i),valreg(value.a,i div 2),odd(i));
          vo_fext:
            for i:=0 to cnt-1 do
              if odd(i) then
                begin
                  op2imm(A_PSHUFD,mm(0),valreg(value.a,i div 2),$ee);
                  op2(A_CVTPS2PD,valreg(v,i),mm(0));
                end
              else
                op2(A_CVTPS2PD,valreg(v,i),valreg(value.a,i div 2));
          vo_trunc:
            for i:=0 to cnt-1 do
              begin
                a:=valreg(value.a,i*2);
                if lanes*size>=16 then
                  b:=valreg(value.a,i*2+1)
                else
                  b:=a;
                move(mm(0),a);
                case size of
                  1:
                    begin
                      op2(A_PCMPEQD,mm(1),mm(1));
                      opimm(A_PSRLW,mm(1),8);
                      op2(A_PAND,mm(0),mm(1));
                      op2(A_PAND,mm(1),b);
                      op2(A_PACKUSWB,mm(0),mm(1));
                    end;
                  2:
                    begin
                      move(mm(1),b);
                      opimm(A_PSLLD,mm(0),16);
                      opimm(A_PSRAD,mm(0),16);
                      opimm(A_PSLLD,mm(1),16);
                      opimm(A_PSRAD,mm(1),16);
                      op2(A_PACKSSDW,mm(0),mm(1));
                    end;
                  else
                    op2imm(A_SHUFPS,mm(0),b,$88);
                end;
                move(valreg(v,i),mm(0));
              end;
          vo_ftrunc:
            for i:=0 to cnt-1 do
              begin
                op2(A_CVTPD2PS,mm(0),valreg(value.a,i*2));
                if lanes*size>=16 then
                  begin
                    op2(A_CVTPD2PS,mm(1),valreg(value.a,i*2+1));
                    op2(A_PUNPCKLQDQ,mm(0),mm(1));
                  end;
                move(valreg(v,i),mm(0));
              end;
          else
            internalerror(2026123004);
        end;
      end;


    { does all rounds of n iterations; afterwards counter has the number of iterations that are left }
    procedure tx8664vecloopnode.vectorloop(n : longint);
      var
        rounds : tregister;
        lloop,lend : tasmlabel;
        i,v,j : longint;
      begin
        lanes:=n;
        current_asmdata.getjumplabel(lloop);
        current_asmdata.getjumplabel(lend);
        rounds:=cg.getintregister(list,OS_64);
        cg.a_op_const_reg_reg(list,OP_SHR,OS_64,BsrDWord(n),counter,rounds);
        cg.a_cmp_const_reg_label(list,OS_64,OC_EQ,0,rounds,lend);
        for v:=0 to plan.count-1 do
          if plan.values[v].live and (plan.values[v].op=vo_index) then
            loadindex(v);
        list.concat(cai_align.create_max(current_settings.alignment.jumpalign,current_settings.alignment.jumpalignskipmax));
        cg.a_label(list,lloop);
        for v:=0 to plan.count-1 do
          if plan.values[v].live and not(plan.values[v].op in vec_persistent) then
            operation(v);
        for v:=0 to plan.count-1 do
          if plan.values[v].live and (plan.values[v].op=vo_index) then
            begin
              j:=plan.regcount(v,plan.mainlanes);
              for i:=0 to plan.regcount(v,n)-1 do
                op2(paddop[BsrByte(plan.values[v].size)],valreg(v,i),valreg(v,j));
            end;
        for i:=0 to high(pointers) do
          if plan.backward then
            list.concat(taicpu.op_const_reg(A_SUB,S_Q,plan.pointersize[i]*n,pointers[i]))
          else
            list.concat(taicpu.op_const_reg(A_ADD,S_Q,plan.pointersize[i]*n,pointers[i]));
        cg.a_reg_alloc(list,NR_DEFAULTFLAGS);
        list.concat(taicpu.op_const_reg(A_SUB,S_Q,1,rounds));
        cg.a_jmp_flags(list,F_NE,lloop);
        cg.a_reg_dealloc(list,NR_DEFAULTFLAGS);
        { everything that is used in the loop has to keep its register until here }
        for i:=0 to high(pointers) do
          cg.a_reg_sync(list,pointers[i]);
        cg.a_reg_sync(list,rounds);
        cg.a_label(list,lend);
      end;


    procedure tx8664vecloopnode.pass_generate_code;
      var
        p : tcallparanode;
        i,v,last : longint;
        used : set of 0..vec_max_regs-1;
        mainregs,restregs : tvecregs;
        done : tregister;
        hasindex : boolean;

      procedure addused(const r : tvecregs);
        var
          v,i : longint;
        begin
          for v:=0 to plan.count-1 do
            for i:=0 to vec_max_regs_per_value-1 do
              if r[v][i]<>vec_no_register then
                include(used,r[v][i]);
        end;

      begin
        location_reset(location,LOC_VOID,OS_NO);
        list:=current_asmdata.CurrAsmList;

        params:=nil;
        p:=tcallparanode(left);
        while assigned(p) do
          begin
            secondpass(p.left);
            setlength(params,length(params)+1);
            params[high(params)]:=p.left;
            p:=tcallparanode(p.right);
          end;

        counter:=intparam(0,true);
        hasindex:=false;
        for v:=0 to plan.count-1 do
          hasindex:=hasindex or plan.values[v].live and (plan.values[v].op=vo_index);
        if hasindex then
          start:=intparam(1,true);
        setlength(pointers,plan.pointercount);
        for i:=0 to high(pointers) do
          pointers[i]:=intparam(2+i,true);

        { the registers are chosen by the plan, the register allocator only has to
          know about them }
        if not plan.assignregs(plan.mainlanes,plan.mainlanes,mainregs) then
          internalerror(2026123005);
        used:=[];
        addused(mainregs);
        if plan.restlanes<>0 then
          begin
            if not plan.assignregs(plan.restlanes,plan.mainlanes,restregs) then
              internalerror(2026123006);
            addused(restregs);
          end;
        for i:=0 to firstvalreg-1 do
          cg.getcpuregister(list,mm(i));
        for i:=0 to vec_max_regs-1 do
          if i in used then
            cg.getcpuregister(list,mm(i+firstvalreg));

        regs:=mainregs;
        lanes:=plan.mainlanes;
        prepare;
        vectorloop(plan.mainlanes);
        last:=plan.mainlanes;
        if plan.restlanes<>0 then
          begin
            for v:=0 to plan.count-1 do
              if plan.values[v].live and (plan.values[v].op=vo_phi) then
                begin
                  mergereductions(v,plan.regcount(v,last),plan.regcount(v,plan.restlanes));
                  if plan.restlanes*plan.values[v].size<16 then
                    foldreduction(v,usedlanes(v,plan.mainlanes),plan.restlanes);
                end;
            if hasindex then
              begin
                done:=cg.getintregister(list,OS_64);
                cg.a_op_const_reg_reg(list,OP_AND,OS_64,-int64(plan.mainlanes),counter,done);
                if plan.backward then
                  cg.a_op_reg_reg_reg(list,OP_SUB,OS_64,done,start,start)
                else
                  cg.a_op_reg_reg_reg(list,OP_ADD,OS_64,done,start,start);
              end;
            cg.a_op_const_reg_reg(list,OP_AND,OS_64,plan.mainlanes-1,counter,counter);
            regs:=restregs;
            vectorloop(plan.restlanes);
            last:=plan.restlanes;
          end;
        for v:=0 to plan.count-1 do
          if plan.values[v].live and (plan.values[v].op=vo_phi) then
            begin
              mergereductions(v,plan.regcount(v,last),1);
              finishreduction(v,usedlanes(v,last));
            end;

        for i:=0 to vec_max_regs-1 do
          if i in used then
            cg.ungetcpuregister(list,mm(i+firstvalreg));
        for i:=0 to firstvalreg-1 do
          cg.ungetcpuregister(list,mm(i));
        params:=nil;
        pointers:=nil;
        regs:=nil;
      end;

begin
  cvecloopnode:=tx8664vecloopnode;
end.

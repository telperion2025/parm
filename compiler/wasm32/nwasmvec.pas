{
    Generate vector loops for WebAssembly (128-bit SIMD)

    Copyright (c) 2026 by the PARM developers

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
unit nwasmvec;

{$i fpcdefs.inc}

interface

    uses
      cgbase,cgutils,cpubase,aasmdata,
      symtype,
      node,optvect;

    type
      { bytes of two vectors, the second one has the numbers 16 to 31 }
      tshufflebytes = array[0..15] of byte;

      { The registers of the plan are local variables of type v128. Everything is
        calculated on the evaluation stack. }
      twasmvecloopnode = class(tvecloopnode)
       private
        list : TAsmList;
        params : array of tnode;
        pointers : array of tregister;
        { smallest offset used with the pointer if it is negative, already added to it }
        pointerbias : array of longint;
        { number of iterations (32 bits), and first value of the counter (64 bits) }
        counter,start : tregister;
        locals : array[0..vec_max_regs] of treference;
        localused : array[0..vec_max_regs] of boolean;
        { assigned registers of the current loop }
        regs : tvecregs;
        lanes : longint;
        function valreg(v,nr : longint) : longint;
        procedure op(o : tasmop);
        procedure getreg(r : longint);
        procedure setreg(r : longint);
        procedure getval(v,nr : longint);
        procedure setval(v,nr : longint);
        procedure vectorconst(low,high : int64);
        procedure shuffle(const b : tshufflebytes);
        { moves the lanes from offset ofs (in bytes) on of a vector to the beginning }
        procedure movedown(ofs : longint);
        procedure pushint(r : tregister);
        procedure popint(r : tregister);
        procedure constint(v : longint);
        procedure pushparam(nr : longint;is64 : boolean);
        procedure signbits(size : byte);
        procedure minmax(d,a,b : longint;size : byte;signed,ismax : boolean);
        procedure loadconst(v : longint);
        procedure loadsplat(v : longint);
        procedure loadindex(v : longint);
        procedure prepare;
        procedure combine(v,d,s : longint);
        procedure mergereductions(v,n,m : longint);
        function usedlanes(v,n : longint) : longint;
        procedure foldreduction(v,n,m : longint);
        procedure finishreduction(v,n : longint);
        function memoffset(v,nr,n : longint) : longint;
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
      symdef,defutil,
      tgobj,tgcpu,cgobj,hlcgobj,hlcgcpu,
      ncal,pass_2;

    const
      { for intermediate results }
      tempreg = vec_max_regs;

      addop : array[0..3] of tasmop = (a_i8x16_add,a_i16x8_add,a_i32x4_add,a_i64x2_add);
      subop : array[0..3] of tasmop = (a_i8x16_sub,a_i16x8_sub,a_i32x4_sub,a_i64x2_sub);
      mulop : array[1..3] of tasmop = (a_i16x8_mul,a_i32x4_mul,a_i64x2_mul);
      negop : array[0..3] of tasmop = (a_i8x16_neg,a_i16x8_neg,a_i32x4_neg,a_i64x2_neg);
      absop : array[0..3] of tasmop = (a_i8x16_abs,a_i16x8_abs,a_i32x4_abs,a_i64x2_abs);
      splatop : array[0..3] of tasmop = (a_i8x16_splat,a_i16x8_splat,a_i32x4_splat,a_i64x2_splat);
      shlop : array[0..3] of tasmop = (a_i8x16_shl,a_i16x8_shl,a_i32x4_shl,a_i64x2_shl);
      shrop : array[boolean,0..3] of tasmop = (
        (a_i8x16_shr_u,a_i16x8_shr_u,a_i32x4_shr_u,a_i64x2_shr_u),
        (a_i8x16_shr_s,a_i16x8_shr_s,a_i32x4_shr_s,a_i64x2_shr_s));
      eqop : array[0..3] of tasmop = (a_i8x16_eq,a_i16x8_eq,a_i32x4_eq,a_i64x2_eq);
      { the unsigned comparisons of 64 bit lanes get numbers with an inverted sign }
      gtop : array[boolean,0..3] of tasmop = (
        (a_i8x16_gt_u,a_i16x8_gt_u,a_i32x4_gt_u,a_i64x2_gt_s),
        (a_i8x16_gt_s,a_i16x8_gt_s,a_i32x4_gt_s,a_i64x2_gt_s));
      geop : array[boolean,0..3] of tasmop = (
        (a_i8x16_ge_u,a_i16x8_ge_u,a_i32x4_ge_u,a_i64x2_ge_s),
        (a_i8x16_ge_s,a_i16x8_ge_s,a_i32x4_ge_s,a_i64x2_ge_s));
      minmaxop : array[boolean,boolean,0..2] of tasmop = (
        ((a_i8x16_min_u,a_i16x8_min_u,a_i32x4_min_u),(a_i8x16_max_u,a_i16x8_max_u,a_i32x4_max_u)),
        ((a_i8x16_min_s,a_i16x8_min_s,a_i32x4_min_s),(a_i8x16_max_s,a_i16x8_max_s,a_i32x4_max_s)));
      { signed, upper half }
      extop : array[boolean,boolean,1..3] of tasmop = (
        ((a_i16x8_extend_low_i8x16_u,a_i32x4_extend_low_i16x8_u,a_i64x2_extend_low_i32x4_u),
         (a_i16x8_extend_high_i8x16_u,a_i32x4_extend_high_i16x8_u,a_i64x2_extend_high_i32x4_u)),
        ((a_i16x8_extend_low_i8x16_s,a_i32x4_extend_low_i16x8_s,a_i64x2_extend_low_i32x4_s),
         (a_i16x8_extend_high_i8x16_s,a_i32x4_extend_high_i16x8_s,a_i64x2_extend_high_i32x4_s)));
      extmulop : array[boolean,boolean,1..3] of tasmop = (
        ((a_i16x8_extmul_low_i8x16_u,a_i32x4_extmul_low_i16x8_u,a_i64x2_extmul_low_i32x4_u),
         (a_i16x8_extmul_high_i8x16_u,a_i32x4_extmul_high_i16x8_u,a_i64x2_extmul_high_i32x4_u)),
        ((a_i16x8_extmul_low_i8x16_s,a_i32x4_extmul_low_i16x8_s,a_i64x2_extmul_low_i32x4_s),
         (a_i16x8_extmul_high_i8x16_s,a_i32x4_extmul_high_i16x8_s,a_i64x2_extmul_high_i32x4_s)));


    class function twasmvecloopnode.supports(aplan : tvecplan;v : longint) : boolean;
      var
        value,arg : tvecvalue;
      begin
        if current_settings.fputype<>fpu_simd128 then
          exit(false);
        result:=true;
        value:=aplan.values[v];
        { the additions take so long that the rest hardly matters }
        if value.ordered then
          exit(false);
        case value.op of
          vo_fma:
            result:=false;
          vo_mul,vo_mla,vo_mls:
            result:=value.size<>1;
          vo_itof:
            if value.size=8 then
              begin
                { only 32 bit integers can be converted }
                arg:=aplan.values[value.a];
                case arg.op of
                  vo_ext:
                    result:=true;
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
    function twasmvecloopnode.valreg(v,nr : longint) : longint;
      begin
        result:=regs[v][nr];
        if result=vec_no_register then
          internalerror(2027010110);
      end;


    procedure twasmvecloopnode.op(o : tasmop);
      begin
        list.concat(taicpu.op_none(o));
      end;


    procedure twasmvecloopnode.getreg(r : longint);
      begin
        list.concat(taicpu.op_ref(a_local_get,locals[r]));
      end;


    procedure twasmvecloopnode.setreg(r : longint);
      begin
        list.concat(taicpu.op_ref(a_local_set,locals[r]));
      end;


    procedure twasmvecloopnode.getval(v,nr : longint);
      begin
        getreg(valreg(v,nr));
      end;


    procedure twasmvecloopnode.setval(v,nr : longint);
      begin
        setreg(valreg(v,nr));
      end;


    procedure twasmvecloopnode.vectorconst(low,high : int64);
      begin
        list.concat(taicpu.op_const_const(a_v128_const,low,high));
      end;


    procedure twasmvecloopnode.shuffle(const b : tshufflebytes);
      var
        halves : array[0..1] of qword;
        i : longint;
      begin
        halves[0]:=0;
        halves[1]:=0;
        for i:=0 to 15 do
          halves[i div 8]:=halves[i div 8] or (qword(b[i]) shl ((i and 7)*8));
        list.concat(taicpu.op_const_const(a_i8x16_shuffle,int64(halves[0]),int64(halves[1])));
      end;


    procedure twasmvecloopnode.movedown(ofs : longint);
      var
        b : tshufflebytes;
        i : longint;
      begin
        { repeating what is moved gives patterns the processors have instructions for }
        for i:=0 to 15 do
          b[i]:=ofs+(i mod (16-ofs)) mod ofs;
        { the second operand isn't used }
        vectorconst(0,0);
        shuffle(b);
      end;


    procedure twasmvecloopnode.pushint(r : tregister);
      begin
        list.concat(taicpu.op_reg(a_local_get,r));
      end;


    procedure twasmvecloopnode.popint(r : tregister);
      begin
        list.concat(taicpu.op_reg(a_local_set,r));
      end;


    procedure twasmvecloopnode.constint(v : longint);
      begin
        list.concat(taicpu.op_const(a_i32_const,v));
      end;


    { an integer parameter }
    procedure twasmvecloopnode.pushparam(nr : longint;is64 : boolean);
      var
        def : tdef;
      begin
        def:=params[nr].resultdef;
        thlcgwasm(hlcg).a_load_loc_stack(list,def,params[nr].location);
        thlcgwasm(hlcg).decstack(list,1);
        if is64 and (def.size<>8) then
          if is_signed(def) then
            op(a_i64_extend_i32_s)
          else
            op(a_i64_extend_i32_u)
        else if not is64 and (def.size=8) then
          op(a_i32_wrap_i64);
      end;


    procedure twasmvecloopnode.signbits(size : byte);
      begin
        if size<>8 then
          internalerror(2027010111);
        vectorconst(low(int64),low(int64));
        op(a_v128_xor);
      end;


    { d:=min(a,b) or max(a,b) }
    procedure twasmvecloopnode.minmax(d,a,b : longint;size : byte;signed,ismax : boolean);
      begin
        if size<8 then
          begin
            getreg(a);
            getreg(b);
            op(minmaxop[signed,ismax,BsrByte(size)]);
          end
        else
          begin
            if ismax then
              begin
                getreg(a);
                getreg(b);
              end
            else
              begin
                getreg(b);
                getreg(a);
              end;
            getreg(a);
            if not signed then
              signbits(size);
            getreg(b);
            if not signed then
              signbits(size);
            op(a_i64x2_gt_s);
            op(a_v128_bitselect);
          end;
        setreg(d);
      end;


    procedure twasmvecloopnode.loadconst(v : longint);
      var
        half : qword;
        size : longint;
      begin
        half:=qword(plan.values[v].imm);
        size:=plan.values[v].size;
        while size<8 do
          begin
            half:=half and ((qword(1) shl (size*8))-1);
            half:=half or (half shl (size*8));
            size:=size*2;
          end;
        vectorconst(int64(half),int64(half));
        setval(v,0);
      end;


    procedure twasmvecloopnode.loadsplat(v : longint);
      var
        value : tvecvalue;
      begin
        value:=plan.values[v];
        if value.isfloat then
          begin
            thlcgwasm(hlcg).a_load_loc_stack(list,params[value.imm].resultdef,params[value.imm].location);
            thlcgwasm(hlcg).decstack(list,1);
            if value.size=4 then
              op(a_f32x4_splat)
            else
              op(a_f64x2_splat);
          end
        else
          begin
            pushparam(value.imm,value.size=8);
            op(splatop[BsrByte(value.size)]);
          end;
        setval(v,0);
      end;


    { the values of the counter in the first round }
    procedure twasmvecloopnode.loadindex(v : longint);
      var
        size,cnt,i,j,perhalf : longint;
        half : qword;
        halves : array[0..1] of qword;
        first,lane,step : longint;
      begin
        size:=plan.values[v].size;
        cnt:=plan.regcount(v,lanes);
        { a round of a loop that counts down begins with the item with the lowest address }
        first:=0;
        step:=lanes;
        if plan.backward then
          begin
            first:=-(lanes-1);
            step:=-lanes;
          end;
        perhalf:=8 div size;
        for i:=0 to cnt-1 do
          begin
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
            pushint(start);
            if size<>8 then
              op(a_i32_wrap_i64);
            op(splatop[BsrByte(size)]);
            vectorconst(int64(halves[0]),int64(halves[1]));
            op(addop[BsrByte(size)]);
            setval(v,i);
          end;
        { the register after the ones for the loop with the most lanes is used for the increment }
        if size=8 then
          list.concat(taicpu.op_const(a_i64_const,step))
        else
          constint(step);
        op(splatop[BsrByte(size)]);
        setval(v,plan.regcount(v,plan.mainlanes));
      end;


    procedure twasmvecloopnode.prepare;
      var
        v,i : longint;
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
                  vo_min,vo_max,vo_fmin,vo_fmax:
                    begin
                      loadsplat(v);
                      for i:=1 to plan.regcount(v,lanes)-1 do
                        begin
                          getval(v,0);
                          setval(v,i);
                        end;
                    end;
                  else
                    for i:=0 to plan.regcount(v,lanes)-1 do
                      begin
                        if plan.values[v].redop=vo_and then
                          vectorconst(-1,-1)
                        else
                          vectorconst(0,0);
                        setval(v,i);
                      end;
                end;
              else
                ;
            end;
      end;


    { register d:=d op s for the reduction v }
    procedure twasmvecloopnode.combine(v,d,s : longint);
      var
        value : tvecvalue;
      begin
        value:=plan.values[v];
        case value.redop of
          vo_min,vo_max:
            begin
              minmax(d,d,s,value.size,value.signed,value.redop=vo_max);
              exit;
            end;
          vo_fmin,vo_fmax:
            begin
              { see vo_fmin in operation }
              getreg(s);
              getreg(d);
            end;
          else
            begin
              getreg(d);
              getreg(s);
            end;
        end;
        case value.redop of
          vo_add: op(addop[BsrByte(value.size)]);
          vo_and: op(a_v128_and);
          vo_or: op(a_v128_or);
          vo_xor: op(a_v128_xor);
          vo_fadd:
            if value.size=4 then
              op(a_f32x4_add)
            else
              op(a_f64x2_add);
          vo_fmin:
            if value.size=4 then
              op(a_f32x4_pmin)
            else
              op(a_f64x2_pmin);
          vo_fmax:
            if value.size=4 then
              op(a_f32x4_pmax)
            else
              op(a_f64x2_pmax);
          else
            internalerror(2027010112);
        end;
        setreg(d);
      end;


    { from n to m registers }
    procedure twasmvecloopnode.mergereductions(v,n,m : longint);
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
    function twasmvecloopnode.usedlanes(v,n : longint) : longint;
      begin
        result:=min(longint(16 div plan.values[v].size),n);
      end;


    { From n to m lanes in a single register. What is in the other lanes afterwards
      has no meaning. }
    procedure twasmvecloopnode.foldreduction(v,n,m : longint);
      begin
        while n>m do
          begin
            n:=n div 2;
            getval(v,0);
            movedown(n*plan.values[v].size);
            setreg(tempreg);
            combine(v,valreg(v,0),tempreg);
          end;
      end;


    { combines the n lanes of the register that is left and stores the result }
    procedure twasmvecloopnode.finishreduction(v,n : longint);
      var
        value : tvecvalue;
        p : tnode;
        r : tregister;
      begin
        value:=plan.values[v];
        p:=params[value.imm];
        foldreduction(v,n,1);
        getval(v,0);
        if value.isfloat then
          begin
            if value.size=4 then
              begin
                r:=cg.getfpuregister(list,OS_F32);
                list.concat(taicpu.op_const(a_f32x4_extract_lane,0));
              end
            else
              begin
                r:=cg.getfpuregister(list,OS_F64);
                list.concat(taicpu.op_const(a_f64x2_extract_lane,0));
              end;
            popint(r);
            hlcg.a_loadfpu_reg_loc(list,p.resultdef,p.resultdef,r,p.location);
          end
        else
          begin
            if value.size=8 then
              begin
                r:=cg.getintregister(list,OS_64);
                list.concat(taicpu.op_const(a_i64x2_extract_lane,0));
              end
            else
              begin
                r:=cg.getintregister(list,OS_32);
                list.concat(taicpu.op_const(a_i32x4_extract_lane,0));
              end;
            popint(r);
            hlcg.a_load_reg_loc(list,p.resultdef,p.resultdef,r,p.location);
          end;
      end;


    { offset from the pointer for register nr of the load or store v in a loop doing n iterations per round }
    function twasmvecloopnode.memoffset(v,nr,n : longint) : longint;
      begin
        result:=plan.values[v].imm+nr*16;
        if plan.backward then
          dec(result,(n-1)*plan.values[v].size);
      end;


    procedure twasmvecloopnode.operation(v : longint);
      var
        value : tvecvalue;
        i,j,k,cnt,sizelog : longint;
        size : byte;
        b : tshufflebytes;

      procedure unary(o : tasmop);
        var
          i : longint;
        begin
          for i:=0 to cnt-1 do
            begin
              getval(value.a,i);
              op(o);
              setval(v,i);
            end;
        end;

      procedure simple(o : tasmop);
        var
          i : longint;
        begin
          for i:=0 to cnt-1 do
            begin
              getval(value.a,i);
              getval(value.b,i);
              op(o);
              setval(v,i);
            end;
        end;

      procedure reversed(o : tasmop);
        var
          i : longint;
        begin
          for i:=0 to cnt-1 do
            begin
              getval(value.b,i);
              getval(value.a,i);
              op(o);
              setval(v,i);
            end;
        end;

      function sd(s,d : tasmop) : tasmop;
        begin
          if size=4 then
            result:=s
          else
            result:=d;
        end;

      procedure compare(o : tasmop);
        var
          i : longint;
        begin
          if (size<>8) or value.signed then
            simple(o)
          else
            for i:=0 to cnt-1 do
              begin
                getval(value.a,i);
                signbits(size);
                getval(value.b,i);
                signbits(size);
                op(o);
                setval(v,i);
              end;
        end;

      begin
        value:=plan.values[v];
        cnt:=plan.regcount(v,lanes);
        size:=value.size;
        sizelog:=BsrByte(size);
        case value.op of
          vo_load:
            for i:=0 to cnt-1 do
              begin
                pushint(pointers[value.param]);
                k:=memoffset(v,i,lanes)-pointerbias[value.param];
                case min(16,lanes*size) of
                  16: list.concat(taicpu.op_const(a_v128_load,k));
                  8: list.concat(taicpu.op_const(a_v128_load64_zero,k));
                  4: list.concat(taicpu.op_const(a_v128_load32_zero,k));
                  else
                    internalerror(2027010113);
                end;
                setval(v,i);
              end;
          vo_store:
            for i:=0 to cnt-1 do
              begin
                pushint(pointers[value.param]);
                getval(value.a,i);
                k:=memoffset(v,i,lanes)-pointerbias[value.param];
                case min(16,lanes*size) of
                  16: list.concat(taicpu.op_const(a_v128_store,k));
                  8: list.concat(taicpu.op_const_const(a_v128_store64_lane,k,0));
                  4: list.concat(taicpu.op_const_const(a_v128_store32_lane,k,0));
                  else
                    internalerror(2027010114);
                end;
              end;
          vo_add: simple(addop[sizelog]);
          vo_sub: simple(subop[sizelog]);
          vo_mul: simple(mulop[sizelog]);
          vo_and: simple(a_v128_and);
          vo_or: simple(a_v128_or);
          vo_xor: simple(a_v128_xor);
          vo_fadd: simple(sd(a_f32x4_add,a_f64x2_add));
          vo_fsub: simple(sd(a_f32x4_sub,a_f64x2_sub));
          vo_fmul: simple(sd(a_f32x4_mul,a_f64x2_mul));
          vo_fdiv: simple(sd(a_f32x4_div,a_f64x2_div));
          { b if the comparison is false, also for NaNs; pmin(x,y) is x if y<x is false }
          vo_fmin: reversed(sd(a_f32x4_pmin,a_f64x2_pmin));
          vo_fmax: reversed(sd(a_f32x4_pmax,a_f64x2_pmax));
          vo_fsqrt: unary(sd(a_f32x4_sqrt,a_f64x2_sqrt));
          vo_fneg: unary(sd(a_f32x4_neg,a_f64x2_neg));
          vo_fabs: unary(sd(a_f32x4_abs,a_f64x2_abs));
          vo_neg: unary(negop[sizelog]);
          vo_abs: unary(absop[sizelog]);
          vo_not: unary(a_v128_not);
          vo_mla,vo_mls:
            for i:=0 to cnt-1 do
              begin
                getval(value.c,i);
                getval(value.a,i);
                getval(value.b,i);
                op(mulop[sizelog]);
                if value.op=vo_mla then
                  op(addop[sizelog])
                else
                  op(subop[sizelog]);
                setval(v,i);
              end;
          vo_min,vo_max:
            for i:=0 to cnt-1 do
              minmax(valreg(v,i),valreg(value.a,i),valreg(value.b,i),size,value.signed,value.op=vo_max);
          vo_itof:
            if size=4 then
              if value.signed then
                unary(a_f32x4_convert_i32x4_s)
              else
                unary(a_f32x4_convert_i32x4_u)
            else
              begin
                { the lower halves of both integers, twice }
                for i:=0 to 15 do
                  b[i]:=((i div 4) and 1)*8+(i and 3);
                for i:=0 to cnt-1 do
                  begin
                    getval(value.a,i);
                    vectorconst(0,0);
                    shuffle(b);
                    with plan.values[value.a] do
                      if (op=vo_ext) and not signed and (plan.values[a].op<>vo_ext) then
                        self.op(a_f64x2_convert_low_i32x4_u)
                      else
                        self.op(a_f64x2_convert_low_i32x4_s);
                    setval(v,i);
                  end;
              end;
          vo_cmpeq: simple(eqop[sizelog]);
          vo_cmpgt: compare(gtop[value.signed,sizelog]);
          vo_cmpge: compare(geop[value.signed,sizelog]);
          vo_fcmpeq: simple(sd(a_f32x4_eq,a_f64x2_eq));
          vo_fcmpgt: simple(sd(a_f32x4_gt,a_f64x2_gt));
          vo_fcmpge: simple(sd(a_f32x4_ge,a_f64x2_ge));
          vo_shl,vo_shr:
            for i:=0 to cnt-1 do
              begin
                getval(value.a,i);
                constint(value.imm);
                if value.op=vo_shl then
                  op(shlop[sizelog])
                else
                  op(shrop[value.signed,sizelog]);
                setval(v,i);
              end;
          vo_select:
            for i:=0 to cnt-1 do
              begin
                getval(value.b,i);
                getval(value.c,i);
                getval(value.a,i);
                op(a_v128_bitselect);
                setval(v,i);
              end;
          vo_wmul:
            for i:=0 to cnt-1 do
              begin
                getval(value.a,i div 2);
                getval(value.b,i div 2);
                op(extmulop[value.signed,odd(i),sizelog]);
                setval(v,i);
              end;
          vo_ext:
            for i:=0 to cnt-1 do
              begin
                getval(value.a,i div 2);
                op(extop[value.signed,odd(i),sizelog]);
                setval(v,i);
              end;
          vo_fext:
            for i:=0 to cnt-1 do
              begin
                getval(value.a,i div 2);
                if odd(i) then
                  movedown(8);
                op(a_f64x2_promote_low_f32x4);
                setval(v,i);
              end;
          vo_trunc:
            begin
              { the lower half of every lane }
              for j:=0 to (16 div size)-1 do
                for k:=0 to size-1 do
                  b[j*size+k]:=j*size*2+k;
              for i:=0 to cnt-1 do
                begin
                  getval(value.a,i*2);
                  if lanes*size>=16 then
                    getval(value.a,i*2+1)
                  else
                    getval(value.a,i*2);
                  shuffle(b);
                  setval(v,i);
                end;
            end;
          vo_ftrunc:
            for i:=0 to cnt-1 do
              begin
                getval(value.a,i*2);
                op(a_f32x4_demote_f64x2_zero);
                if lanes*size>=16 then
                  begin
                    getval(value.a,i*2+1);
                    op(a_f32x4_demote_f64x2_zero);
                    for j:=0 to 15 do
                      b[j]:=j+(j and 8);
                    shuffle(b);
                  end;
                setval(v,i);
              end;
          else
            internalerror(2027010115);
        end;
      end;


    { does all rounds of n iterations }
    procedure twasmvecloopnode.vectorloop(n : longint);
      var
        rounds : tregister;
        i,v,step : longint;
      begin
        lanes:=n;
        rounds:=cg.getintregister(list,OS_32);
        pushint(counter);
        constint(BsrDWord(n));
        op(a_i32_shr_u);
        popint(rounds);
        for v:=0 to plan.count-1 do
          if plan.values[v].live and (plan.values[v].op=vo_index) then
            loadindex(v);
        op(a_block);
        pushint(rounds);
        op(a_i32_eqz);
        list.concat(taicpu.op_const(a_br_if,0));
        op(a_loop);
        for v:=0 to plan.count-1 do
          if plan.values[v].live and not(plan.values[v].op in vec_persistent) then
            operation(v);
        for v:=0 to plan.count-1 do
          if plan.values[v].live and (plan.values[v].op=vo_index) then
            for i:=0 to plan.regcount(v,n)-1 do
              begin
                getval(v,i);
                getval(v,plan.regcount(v,plan.mainlanes));
                op(addop[BsrByte(plan.values[v].size)]);
                setval(v,i);
              end;
        for i:=0 to high(pointers) do
          begin
            step:=plan.pointersize[i]*n;
            if plan.backward then
              step:=-step;
            pushint(pointers[i]);
            constint(step);
            op(a_i32_add);
            popint(pointers[i]);
          end;
        pushint(rounds);
        constint(-1);
        op(a_i32_add);
        popint(rounds);
        pushint(rounds);
        list.concat(taicpu.op_const(a_br_if,0));
        op(a_end_loop);
        op(a_end_block);
        { everything that is used in the loop has to keep its local variable until here }
        for i:=0 to high(pointers) do
          cg.a_reg_sync(list,pointers[i]);
        cg.a_reg_sync(list,rounds);
      end;


    procedure twasmvecloopnode.pass_generate_code;
      var
        p : tcallparanode;
        i,v,last : longint;
        mainregs,restregs : tvecregs;
        hasindex : boolean;

      procedure addused(const r : tvecregs);
        var
          v,i : longint;
        begin
          for v:=0 to plan.count-1 do
            for i:=0 to vec_max_regs_per_value-1 do
              if r[v][i]<>vec_no_register then
                localused[r[v][i]]:=true;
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

        { the arrays fit in memory, so there are less than 2^32 iterations }
        counter:=cg.getintregister(list,OS_32);
        pushparam(0,false);
        popint(counter);
        hasindex:=false;
        for v:=0 to plan.count-1 do
          hasindex:=hasindex or plan.values[v].live and (plan.values[v].op=vo_index);
        if hasindex then
          begin
            start:=cg.getintregister(list,OS_64);
            pushparam(1,true);
            popint(start);
          end;
        { the offsets of loads and stores can't be negative }
        pointerbias:=nil;
        setlength(pointerbias,plan.pointercount);
        for v:=0 to plan.count-1 do
          with plan.values[v] do
            if live and (op in [vo_load,vo_store]) then
              pointerbias[param]:=min(pointerbias[param],memoffset(v,0,plan.mainlanes));
        setlength(pointers,plan.pointercount);
        for i:=0 to high(pointers) do
          begin
            pointers[i]:=cg.getintregister(list,OS_32);
            pushparam(2+i,false);
            if pointerbias[i]<>0 then
              begin
                constint(pointerbias[i]);
                op(a_i32_add);
              end;
            popint(pointers[i]);
          end;

        if not plan.assignregs(plan.mainlanes,plan.mainlanes,mainregs) then
          internalerror(2027010116);
        fillchar(localused,sizeof(localused),0);
        addused(mainregs);
        if plan.restlanes<>0 then
          begin
            if not plan.assignregs(plan.restlanes,plan.mainlanes,restregs) then
              internalerror(2027010117);
            addused(restregs);
          end;
        for v:=0 to plan.count-1 do
          localused[tempreg]:=localused[tempreg] or plan.values[v].live and (plan.values[v].op=vo_phi);
        for i:=0 to high(locals) do
          if localused[i] then
            ttgwasm(tg).getvectorlocal(list,locals[i]);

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
                pushint(start);
                pushint(counter);
                constint(-plan.mainlanes);
                op(a_i32_and);
                op(a_i64_extend_i32_u);
                if plan.backward then
                  op(a_i64_sub)
                else
                  op(a_i64_add);
                popint(start);
              end;
            pushint(counter);
            constint(plan.mainlanes-1);
            op(a_i32_and);
            popint(counter);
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

        for i:=0 to high(locals) do
          if localused[i] then
            tg.ungettemp(list,locals[i]);
        params:=nil;
        pointers:=nil;
        pointerbias:=nil;
        regs:=nil;
      end;

begin
  cvecloopnode:=twasmvecloopnode;
end.

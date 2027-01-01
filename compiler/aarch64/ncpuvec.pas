{
    Generate vector loops for AArch64 (Advanced SIMD)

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
unit ncpuvec;

{$i fpcdefs.inc}

interface

    uses
      cgbase,cpubase,aasmdata,
      node,optvect;

    type
      taarch64vecloopnode = class(tvecloopnode)
       private
        list : TAsmList;
        params : array of tnode;
        pointers : array of tregister;
        { number of iterations, and first value of the counter }
        counter,start : tregister;
        { assigned registers of the current loop }
        regs : tvecregs;
        lanes : longint;
        { free after the loops }
        scratch : longint;
        function reg(nr : longint;size : byte;full : boolean) : tregister;
        function valreg(v,nr : longint) : tregister;
        function whole(nr : longint) : tregister;
        procedure move(dst,src : longint);
        procedure op2(op : tasmop;d,a : tregister);
        procedure op3(op : tasmop;d,a,b : tregister);
        function intparam(nr : longint;is64 : boolean) : tregister;
        procedure loadconst(v : longint);
        procedure loadsplat(v : longint);
        procedure loadindex(v : longint);
        procedure prepare;
        procedure mergereductions(v,n,m : longint);
        function usedlanes(v,n : longint) : longint;
        procedure foldreduction(v,n,m : longint);
        procedure finishreduction(v,n : longint);
        procedure combine(v : longint;d,a,b : longint);
        procedure orderedsum(v : longint);
        procedure operation(v : longint);
        procedure vectorloop(n : longint);
       public
        procedure pass_generate_code;override;
      end;

implementation

    uses
      cutils,verbose,globals,globtype,
      aasmbase,aasmtai,aasmcpu,
      symtype,
      cgutils,cgobj,hlcgobj,
      ncal,pass_2;

    function physical(nr : longint) : tsuperregister;
      begin
        { v8 to v15 belong to the caller }
        if nr<8 then
          result:=nr
        else
          result:=nr+8;
      end;


    { register with the arrangement for lanes of size bytes; full: 16 instead of 8 bytes }
    function taarch64vecloopnode.reg(nr : longint;size : byte;full : boolean) : tregister;
      const
        fullsub : array[0..3] of tsubregister = (R_SUBMM16B,R_SUBMM8H,R_SUBMM4S,R_SUBMM2D);
        halfsub : array[0..3] of tsubregister = (R_SUBMM8B,R_SUBMM4H,R_SUBMM2S,R_SUBMM1D);
      begin
        if nr=vec_no_register then
          internalerror(2026122810);
        if full then
          result:=newreg(R_MMREGISTER,physical(nr),fullsub[BsrByte(size)])
        else
          result:=newreg(R_MMREGISTER,physical(nr),halfsub[BsrByte(size)]);
      end;


    { register nr of value v }
    function taarch64vecloopnode.valreg(v,nr : longint) : tregister;
      begin
        { upper halves that aren't used are always cleared, that's
          important for the results of reductions }
        result:=reg(regs[v][nr],plan.values[v].size,(lanes*plan.values[v].size>=16));
      end;


    function taarch64vecloopnode.whole(nr : longint) : tregister;
      begin
        result:=newreg(R_MMREGISTER,physical(nr),R_SUBMMWHOLE);
      end;


    procedure taarch64vecloopnode.op2(op : tasmop;d,a : tregister);
      begin
        list.concat(taicpu.op_reg_reg(op,d,a));
      end;


    procedure taarch64vecloopnode.op3(op : tasmop;d,a,b : tregister);
      begin
        list.concat(taicpu.op_reg_reg_reg(op,d,a,b));
      end;


    procedure taarch64vecloopnode.move(dst,src : longint);
      begin
        if dst<>src then
          op3(A_ORR,reg(dst,1,true),reg(src,1,true),reg(src,1,true));
      end;


    { a copy of an integer parameter }
    function taarch64vecloopnode.intparam(nr : longint;is64 : boolean) : tregister;
      begin
        if is64 then
          result:=cg.getintregister(list,OS_64)
        else
          result:=cg.getintregister(list,OS_32);
        hlcg.a_load_loc_reg(list,params[nr].resultdef,params[nr].resultdef,params[nr].location,result);
      end;


    procedure taarch64vecloopnode.loadconst(v : longint);
      var
        value : tvecvalue;
        d : longint;
        r : tregister;
        same : boolean;
        s : single;
        dv : double;
      begin
        value:=plan.values[v];
        d:=regs[v][0];
        { all bytes the same? }
        case value.size of
          1:
            same:=true;
          2:
            same:=word(value.imm)=word(byte(value.imm)*$101);
          4:
            same:=dword(value.imm)=dword(byte(value.imm)*dword($1010101));
          else
            same:=(value.imm=0) or (value.imm=-1);
        end;
        if same then
          list.concat(taicpu.op_reg_const(A_MOVI,reg(d,1,true),byte(value.imm)))
        else if value.isfloat and (value.size=4) then
          begin
            s:=psingle(@value.imm)^;
            if IsFloatImmediate(s32real,s) then
              begin
                list.concat(taicpu.op_reg_realconst(A_FMOV,reg(d,4,true),s));
                exit;
              end;
          end
        else if value.isfloat then
          begin
            dv:=pdouble(@value.imm)^;
            if IsFloatImmediate(s64real,dv) then
              begin
                list.concat(taicpu.op_reg_realconst(A_FMOV,reg(d,8,true),dv));
                exit;
              end;
          end
        else if (value.size in [2,4]) and (value.imm>=0) and (value.imm<=255) then
          begin
            list.concat(taicpu.op_reg_const(A_MOVI,reg(d,value.size,true),value.imm));
            exit;
          end;
        if same then
          exit;
        if value.size=8 then
          begin
            r:=cg.getintregister(list,OS_64);
            cg.a_load_const_reg(list,OS_64,value.imm,r);
          end
        else
          begin
            r:=cg.getintregister(list,OS_32);
            cg.a_load_const_reg(list,OS_32,longint(value.imm),r);
          end;
        op2(A_DUP,reg(d,value.size,true),r);
      end;


    procedure taarch64vecloopnode.loadsplat(v : longint);
      var
        value : tvecvalue;
        p : tnode;
        r : tregister;
        size : tdef;
      begin
        value:=plan.values[v];
        p:=params[value.imm];
        if value.isfloat then
          begin
            size:=p.resultdef;
            hlcg.location_force_mmregscalar(list,p.location,size,true);
            r:=newreg(R_MMREGISTER,physical(regs[v][0]),getsubreg(p.location.register));
            { the register allocator doesn't know registers with an index }
            op2(A_FMOV,r,p.location.register);
            if value.size=4 then
              setsubreg(r,R_SUBMMS1)
            else
              setsubreg(r,R_SUBMMD1);
            list.concat(taicpu.op_reg_indexedreg(A_DUP,reg(regs[v][0],value.size,true),r,0));
          end
        else
          op2(A_DUP,reg(regs[v][0],value.size,true),intparam(value.imm,value.size=8));
      end;


    { the values of the counter in the first round }
    procedure taarch64vecloopnode.loadindex(v : longint);
      var
        value : tvecvalue;
        size,cnt,i,j,perhalf : longint;
        half : qword;
        step,first,lane : longint;
        r : tregister;
        l : tasmlabel;
        href : treference;
      begin
        value:=plan.values[v];
        size:=value.size;
        cnt:=plan.regcount(v,lanes);
        { the register after the ones for the loop with the most lanes is used for the increment }
        step:=regs[v][plan.regcount(v,plan.mainlanes)];
        { a round of a loop that counts down begins with the item with the lowest address }
        first:=0;
        if plan.backward then
          first:=-(lanes-1);
        perhalf:=8 div size;
        r:=start;
        if size<>8 then
          setsubreg(r,R_SUBD);
        op2(A_DUP,reg(step,size,true),r);
        { the numbers of the lanes }
        current_asmdata.getdatalabel(l);
        new_section(current_asmdata.asmlists[al_typedconsts],sec_rodata_norel,l.name,const_align(16));
        current_asmdata.asmlists[al_typedconsts].concat(tai_label.create(l));
        reference_reset_symbol(href,l,0,16,[]);
        r:=cg.getaddressregister(list);
        cg.a_loadaddr_ref_reg(list,href,r);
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
                current_asmdata.asmlists[al_typedconsts].concat(tai_const.create_64bit(int64(half)));
              end;
            reference_reset_base(href,r,i*16,ctempposinvalid,16,[]);
            list.concat(taicpu.op_reg_ref(A_LDR,whole(regs[v][i]),href));
            op3(A_ADD,reg(regs[v][i],size,true),reg(regs[v][i],size,true),reg(step,size,true));
          end;
        r:=cg.getintregister(list,OS_64);
        if plan.backward then
          cg.a_load_const_reg(list,OS_64,-lanes,r)
        else
          cg.a_load_const_reg(list,OS_64,lanes,r);
        if size<>8 then
          setsubreg(r,R_SUBD);
        op2(A_DUP,reg(step,size,true),r);
      end;


    procedure taarch64vecloopnode.prepare;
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
                if plan.values[v].ordered then
                  loadsplat(v)
                else
                case plan.values[v].redop of
                  vo_min,vo_max:
                    begin
                      r:=intparam(plan.values[v].imm,plan.values[v].size=8);
                      for i:=0 to plan.regcount(v,lanes)-1 do
                        op2(A_DUP,reg(regs[v][i],plan.values[v].size,true),r);
                    end;
                  vo_fmin,vo_fmax:
                    begin
                      loadsplat(v);
                      for i:=1 to plan.regcount(v,lanes)-1 do
                        move(regs[v][i],regs[v][0]);
                    end;
                  vo_and:
                    for i:=0 to plan.regcount(v,lanes)-1 do
                      list.concat(taicpu.op_reg_const(A_MOVI,reg(regs[v][i],1,true),255));
                  else
                    for i:=0 to plan.regcount(v,lanes)-1 do
                      list.concat(taicpu.op_reg_const(A_MOVI,reg(regs[v][i],1,true),0));
                end;
              else
                ;
            end;
      end;


    { d:=a op b for the reduction v, with whole registers }
    procedure taarch64vecloopnode.combine(v : longint;d,a,b : longint);
      var
        op : tasmop;
        size : byte;
      begin
        size:=plan.values[v].size;
        case plan.values[v].redop of
          vo_add: op:=A_ADD;
          vo_and: op:=A_AND;
          vo_or: op:=A_ORR;
          vo_xor: op:=A_EOR;
          vo_min:
            if plan.values[v].signed then
              op:=A_SMIN
            else
              op:=A_UMIN;
          vo_max:
            if plan.values[v].signed then
              op:=A_SMAX
            else
              op:=A_UMAX;
          vo_fadd: op:=A_FADD;
          vo_fmin: op:=A_FMINNM;
          vo_fmax: op:=A_FMAXNM;
          else
            internalerror(2026122811);
        end;
        if plan.values[v].redop in [vo_and,vo_or,vo_xor] then
          size:=1;
        op3(op,reg(d,size,true),reg(a,size,true),reg(b,size,true));
      end;


    { from n to m registers }
    procedure taarch64vecloopnode.mergereductions(v,n,m : longint);
      var
        i : longint;
      begin
        while n>m do
          begin
            n:=n div 2;
            for i:=0 to n-1 do
              combine(v,regs[v][i],regs[v][i],regs[v][i+n]);
          end;
      end;


    { lanes per register if there are n iterations at once }
    function taarch64vecloopnode.usedlanes(v,n : longint) : longint;
      begin
        result:=16 div plan.values[v].size;
        if result>n then
          result:=n;
      end;


    { From n to m lanes in a single register. What is in the other lanes afterwards
      has no meaning. }
    procedure taarch64vecloopnode.foldreduction(v,n,m : longint);
      var
        r : longint;
      begin
        r:=regs[v][0];
        while n>m do
          begin
            n:=n div 2;
            if n*plan.values[v].size=8 then
              list.concat(taicpu.op_reg_indexedreg(A_DUP,reg(scratch,8,true),newreg(R_MMREGISTER,physical(r),R_SUBMMD1),1))
            else
              list.concat(taicpu.op_reg_reg_const(A_USHR,reg(scratch,8,true),reg(r,8,true),n*plan.values[v].size*8));
            combine(v,r,r,scratch);
          end;
      end;


    { combines the n lanes of the register that is left and stores the result }
    procedure taarch64vecloopnode.finishreduction(v,n : longint);
      var
        value : tvecvalue;
        p : tnode;
        d,r,r2 : tregister;
        size : tdef;
        op : tasmop;
      begin
        value:=plan.values[v];
        p:=params[value.imm];
        size:=p.resultdef;
        if value.ordered then
          begin
            d:=whole(regs[v][0]);
            if value.size=4 then
              setsubreg(d,R_SUBMMS)
            else
              setsubreg(d,R_SUBMMD);
            hlcg.a_loadmm_reg_loc(list,size,size,d,p.location,mms_movescalar);
            exit;
          end;
        if n*value.size<16 then
          begin
            { the instructions below would include lanes that aren't used }
            foldreduction(v,n,1);
            d:=whole(regs[v][0]);
            if value.isfloat then
              begin
                if value.size=4 then
                  setsubreg(d,R_SUBMMS)
                else
                  setsubreg(d,R_SUBMMD);
                hlcg.a_loadmm_reg_loc(list,size,size,d,p.location,mms_movescalar);
              end
            else
              begin
                setsubreg(d,R_SUBMMS);
                r:=cg.getintregister(list,OS_32);
                op2(A_FMOV,r,d);
                hlcg.a_load_reg_loc(list,size,size,r,p.location);
              end;
            exit;
          end;
        if value.redop in [vo_and,vo_or,vo_xor] then
          begin
            { there are no instructions for this }
            r:=cg.getintregister(list,OS_64);
            r2:=cg.getintregister(list,OS_64);
            d:=newreg(R_MMREGISTER,physical(regs[v][0]),R_SUBMMD1);
            list.concat(taicpu.op_reg_indexedreg(A_UMOV,r,d,0));
            list.concat(taicpu.op_reg_indexedreg(A_UMOV,r2,d,1));
            case value.redop of
              vo_and: op:=A_AND;
              vo_or: op:=A_ORR;
              else op:=A_EOR;
            end;
            op3(op,r,r,r2);
            if value.size<8 then
              begin
                cg.a_op_const_reg_reg(list,OP_SHR,OS_64,32,r,r2);
                op3(op,r,r,r2);
              end;
            if value.size<4 then
              begin
                cg.a_op_const_reg_reg(list,OP_SHR,OS_64,16,r,r2);
                op3(op,r,r,r2);
              end;
            if value.size<2 then
              begin
                cg.a_op_const_reg_reg(list,OP_SHR,OS_64,8,r,r2);
                op3(op,r,r,r2);
              end;
            if value.size<8 then
              setsubreg(r,R_SUBD);
            hlcg.a_load_reg_loc(list,size,size,r,p.location);
            exit;
          end;
        if value.isfloat then
          begin
            { more than two lanes: first combine pairs }
            case value.redop of
              vo_fadd: op:=A_FADDP;
              vo_fmin: op:=A_FMINNMP;
              else op:=A_FMAXNMP;
            end;
            if value.size=4 then
              begin
                op3(op,reg(regs[v][0],4,true),reg(regs[v][0],4,true),reg(regs[v][0],4,true));
                d:=newreg(R_MMREGISTER,physical(regs[v][0]),R_SUBMMS);
                op2(op,d,reg(regs[v][0],4,false));
              end
            else
              begin
                d:=newreg(R_MMREGISTER,physical(regs[v][0]),R_SUBMMD);
                op2(op,d,reg(regs[v][0],8,true));
              end;
            hlcg.a_loadmm_reg_loc(list,size,size,d,p.location,mms_movescalar);
            exit;
          end;
        case value.redop of
          vo_add: op:=A_ADDV;
          vo_min:
            if value.signed then
              op:=A_SMINV
            else
              op:=A_UMINV;
          else
            if value.signed then
              op:=A_SMAXV
            else
              op:=A_UMAXV;
        end;
        case value.size of
          1: d:=newreg(R_MMREGISTER,physical(regs[v][0]),R_SUBL);
          2: d:=newreg(R_MMREGISTER,physical(regs[v][0]),R_SUBW);
          4: d:=newreg(R_MMREGISTER,physical(regs[v][0]),R_SUBMMS);
          else
            begin
              if value.redop<>vo_add then
                internalerror(2026122812);
              op:=A_ADDP;
              d:=newreg(R_MMREGISTER,physical(regs[v][0]),R_SUBMMD);
            end;
        end;
        op2(op,d,reg(regs[v][0],value.size,true));
        if value.size=8 then
          begin
            r:=cg.getintregister(list,OS_64);
            setsubreg(d,R_SUBMMD);
          end
        else
          begin
            { the rest of the register has been cleared }
            r:=cg.getintregister(list,OS_32);
            setsubreg(d,R_SUBMMS);
          end;
        op2(A_FMOV,r,d);
        hlcg.a_load_reg_loc(list,size,size,r,p.location);
      end;


    { Adds the items of all lanes to the sum of which v is the last operation, in the
      order of the iterations. A cpu does this faster if the additions, which have to
      wait for each other, are not mixed with other instructions. }
    procedure taarch64vecloopnode.orderedsum(v : longint);
      var
        links : array of longint;
        pending : array of record
          op : tasmop;
          reg : tregister;
        end;
        cnt,temps,maxtemps,size,perreg : longint;
        scalarsub,indexsub : tsubregister;
        sum : tregister;

      procedure flush;
        var
          i : longint;
        begin
          for i:=0 to cnt-1 do
            op3(pending[i].op,sum,sum,pending[i].reg);
          cnt:=0;
          temps:=0;
        end;

      var
        h,i,j,lane,nr : longint;
        d : tregister;
      begin
        size:=plan.values[v].size;
        if size=4 then
          begin
            scalarsub:=R_SUBMMS;
            indexsub:=R_SUBMMS1;
          end
        else
          begin
            scalarsub:=R_SUBMMD;
            indexsub:=R_SUBMMD1;
          end;
        sum:=newreg(R_MMREGISTER,physical(regs[v][0]),scalarsub);
        perreg:=16 div size;
        maxtemps:=0;
        while (maxtemps<vec_max_regs_per_value-1) and (regs[v][maxtemps+1]<>vec_no_register) do
          inc(maxtemps);
        { the operations of one iteration, the first one last }
        links:=nil;
        h:=v;
        repeat
          setlength(links,length(links)+1);
          links[high(links)]:=h;
          h:=plan.values[h].a;
        until h=plan.values[v].home;
        setlength(pending,length(links)*lanes);
        cnt:=0;
        temps:=0;
        for i:=0 to lanes-1 do
          begin
            lane:=i;
            if plan.backward then
              lane:=lanes-1-i;
            for j:=high(links) downto 0 do
              begin
                h:=plan.values[links[j]].b;
                nr:=regs[h][lane div perreg];
                if lane mod perreg=0 then
                  d:=newreg(R_MMREGISTER,physical(nr),scalarsub)
                else
                  begin
                    if temps=maxtemps then
                      flush;
                    inc(temps);
                    d:=newreg(R_MMREGISTER,physical(regs[v][temps]),scalarsub);
                    list.concat(taicpu.op_reg_indexedreg(A_DUP,d,
                      newreg(R_MMREGISTER,physical(nr),indexsub),lane mod perreg));
                  end;
                if plan.values[links[j]].op=vo_fsub then
                  pending[cnt].op:=A_FSUB
                else
                  pending[cnt].op:=A_FADD;
                pending[cnt].reg:=d;
                inc(cnt);
              end;
          end;
        flush;
      end;


    procedure taarch64vecloopnode.operation(v : longint);
      var
        value : tvecvalue;
        i,cnt,bytes,ofs,d,tmp : longint;
        ref : treference;
        r : tregister;
        op : tasmop;
        size : byte;

      procedure simple(op : tasmop);
        var
          i : longint;
        begin
          for i:=0 to cnt-1 do
            if value.b>=0 then
              op3(op,valreg(v,i),valreg(value.a,i),valreg(value.b,i))
            else
              op2(op,valreg(v,i),valreg(value.a,i));
        end;

      { bitwise operations don't have a lane size }
      function bytesof(r : tregister) : tregister;
        begin
          result:=r;
          if getsubreg(r) in [R_SUBMM16B,R_SUBMM8H,R_SUBMM4S,R_SUBMM2D] then
            setsubreg(result,R_SUBMM16B)
          else
            setsubreg(result,R_SUBMM8B);
        end;

      procedure bitwise(op : tasmop);
        var
          i : longint;
        begin
          for i:=0 to cnt-1 do
            if value.b>=0 then
              op3(op,bytesof(valreg(v,i)),bytesof(valreg(value.a,i)),bytesof(valreg(value.b,i)))
            else
              op2(op,bytesof(valreg(v,i)),bytesof(valreg(value.a,i)));
        end;

      function su(s,u : tasmop) : tasmop;
        begin
          if value.signed then
            result:=s
          else
            result:=u;
        end;

      begin
        value:=plan.values[v];
        if value.ordered then
          begin
            if plan.values[value.home].chainend=v then
              orderedsum(v);
            exit;
          end;
        cnt:=plan.regcount(v,lanes);
        size:=value.size;
        case value.op of
          vo_load,vo_store:
            begin
              bytes:=min(16,lanes*size);
              if value.op=vo_load then
                begin
                  op:=A_LDR;
                  d:=v;
                end
              else
                begin
                  op:=A_STR;
                  d:=value.a;
                end;
              for i:=0 to cnt-1 do
                begin
                  ofs:=value.imm+i*16;
                  if plan.backward then
                    dec(ofs,(lanes-1)*size);
                  reference_reset_base(ref,pointers[value.param],ofs,ctempposinvalid,size,[]);
                  r:=whole(regs[d][i]);
                  case bytes of
                    16:
                      ;
                    8:
                      setsubreg(r,R_SUBMMD);
                    4:
                      setsubreg(r,R_SUBMMS);
                    else
                      internalerror(2026122813);
                  end;
                  list.concat(taicpu.op_reg_ref(op,r,ref));
                end;
            end;
          vo_add: simple(A_ADD);
          vo_sub: simple(A_SUB);
          vo_mul: simple(A_MUL);
          vo_neg: simple(A_NEG);
          vo_abs: simple(A_ABS);
          vo_min: simple(su(A_SMIN,A_UMIN));
          vo_max: simple(su(A_SMAX,A_UMAX));
          vo_and: bitwise(A_AND);
          vo_or: bitwise(A_ORR);
          vo_xor: bitwise(A_EOR);
          vo_not: bitwise(A_MVN);
          vo_fadd: simple(A_FADD);
          vo_fsub: simple(A_FSUB);
          vo_fmul: simple(A_FMUL);
          vo_fdiv: simple(A_FDIV);
          vo_fsqrt: simple(A_FSQRT);
          vo_fneg: simple(A_FNEG);
          vo_fabs: simple(A_FABS);
          vo_fmin: simple(A_FMINNM);
          vo_fmax: simple(A_FMAXNM);
          vo_itof: simple(su(A_SCVTF,A_UCVTF));
          vo_cmpeq: simple(A_CMEQ);
          vo_cmpgt: simple(su(A_CMGT,A_CMHI));
          vo_cmpge: simple(su(A_CMGE,A_CMHS));
          vo_fcmpeq: simple(A_FCMEQ);
          vo_fcmpgt: simple(A_FCMGT);
          vo_fcmpge: simple(A_FCMGE);
          vo_shl,vo_shr:
            begin
              if value.op=vo_shl then
                op:=A_SHL
              else
                op:=su(A_SSHR,A_USHR);
              for i:=0 to cnt-1 do
                if value.imm=0 then
                  move(regs[v][i],regs[value.a][i])
                else
                  list.concat(taicpu.op_reg_reg_const(op,valreg(v,i),valreg(value.a,i),value.imm));
            end;
          vo_mla,vo_mls,vo_fma:
            begin
              case value.op of
                vo_mla: op:=A_MLA;
                vo_mls: op:=A_MLS;
                else op:=A_FMLA;
              end;
              for i:=0 to cnt-1 do
                begin
                  move(regs[v][i],regs[value.c][i]);
                  op3(op,valreg(v,i),valreg(value.a,i),valreg(value.b,i));
                end;
            end;
          vo_select:
            for i:=0 to cnt-1 do
              begin
                move(regs[v][i],regs[value.a][i]);
                op3(A_BSL,bytesof(valreg(v,i)),bytesof(valreg(value.b,i)),bytesof(valreg(value.c,i)));
              end;
          vo_wmul:
            for i:=0 to cnt-1 do
              begin
                tmp:=i div 2;
                if odd(i) then
                  op3(su(A_SMULL2,A_UMULL2),reg(regs[v][i],size,true),reg(regs[value.a][tmp],size div 2,true),reg(regs[value.b][tmp],size div 2,true))
                else
                  op3(su(A_SMULL,A_UMULL),reg(regs[v][i],size,true),reg(regs[value.a][tmp],size div 2,false),reg(regs[value.b][tmp],size div 2,false));
              end;
          vo_ext:
            for i:=0 to cnt-1 do
              if odd(i) then
                list.concat(taicpu.op_reg_reg_const(su(A_SSHLL2,A_USHLL2),reg(regs[v][i],size,true),reg(regs[value.a][i div 2],size div 2,true),0))
              else
                list.concat(taicpu.op_reg_reg_const(su(A_SSHLL,A_USHLL),reg(regs[v][i],size,true),reg(regs[value.a][i div 2],size div 2,false),0));
          vo_fext:
            for i:=0 to cnt-1 do
              if odd(i) then
                op2(A_FCVTL2,reg(regs[v][i],8,true),reg(regs[value.a][i div 2],4,true))
              else
                op2(A_FCVTL,reg(regs[v][i],8,true),reg(regs[value.a][i div 2],4,false));
          vo_trunc:
            for i:=0 to cnt-1 do
              begin
                op2(A_XTN,reg(regs[v][i],size,false),reg(regs[value.a][i*2],size*2,true));
                if lanes*size>=16 then
                  op2(A_XTN2,reg(regs[v][i],size,true),reg(regs[value.a][i*2+1],size*2,true));
              end;
          vo_ftrunc:
            for i:=0 to cnt-1 do
              begin
                op2(A_FCVTN,reg(regs[v][i],4,false),reg(regs[value.a][i*2],8,true));
                if lanes*size>=16 then
                  op2(A_FCVTN2,reg(regs[v][i],4,true),reg(regs[value.a][i*2+1],8,true));
              end;
          else
            internalerror(2026122814);
        end;
      end;


    { does all rounds of n iterations; afterwards counter has the number of iterations that are left }
    procedure taarch64vecloopnode.vectorloop(n : longint);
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
              j:=regs[v][plan.regcount(v,plan.mainlanes)];
              for i:=0 to plan.regcount(v,n)-1 do
                op3(A_ADD,reg(regs[v][i],plan.values[v].size,true),reg(regs[v][i],plan.values[v].size,true),reg(j,plan.values[v].size,true));
            end;
        for i:=0 to high(pointers) do
          if plan.backward then
            list.concat(taicpu.op_reg_reg_const(A_SUB,pointers[i],pointers[i],plan.pointersize[i]*n))
          else
            list.concat(taicpu.op_reg_reg_const(A_ADD,pointers[i],pointers[i],plan.pointersize[i]*n));
        cg.a_reg_alloc(list,NR_DEFAULTFLAGS);
        list.concat(setoppostfix(taicpu.op_reg_reg_const(A_SUB,rounds,rounds,1),PF_S));
        cg.a_jmp_flags(list,F_NE,lloop);
        cg.a_reg_dealloc(list,NR_DEFAULTFLAGS);
        { everything that is used in the loop has to keep its register until here }
        for i:=0 to high(pointers) do
          cg.a_reg_sync(list,pointers[i]);
        cg.a_reg_sync(list,rounds);
        cg.a_label(list,lend);
      end;


    procedure taarch64vecloopnode.pass_generate_code;
      var
        p : tcallparanode;
        i,v,last : longint;
        used : set of 0..vec_max_regs-1;
        mainregs : tvecregs;
        done : tregister;
        hasindex : boolean;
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

        { The registers are chosen by the plan, the register allocator only has to
          know about them: it could spill only their lower halves. }
        if not plan.assignregs(plan.mainlanes,plan.mainlanes,mainregs) then
          internalerror(2026122815);
        used:=[];
        scratch:=0;
        for v:=0 to plan.count-1 do
          for i:=0 to vec_max_regs_per_value-1 do
            if mainregs[v][i]<>vec_no_register then
              begin
                include(used,mainregs[v][i]);
                { constants and reductions get their registers first, one after the other }
                if (plan.values[v].op in vec_persistent) and (longint(mainregs[v][i])>=scratch) then
                  scratch:=mainregs[v][i]+1;
              end;
        if scratch>=vec_max_regs then
          internalerror(2026122817);
        include(used,scratch);
        if plan.restlanes<>0 then
          begin
            if not plan.assignregs(plan.restlanes,plan.mainlanes,regs) then
              internalerror(2026122816);
            for v:=0 to plan.count-1 do
              for i:=0 to vec_max_regs_per_value-1 do
                if regs[v][i]<>vec_no_register then
                  include(used,regs[v][i]);
          end;
        for i:=0 to vec_max_regs-1 do
          if i in used then
            cg.getcpuregister(list,newreg(R_MMREGISTER,physical(i),R_SUBMMWHOLE));

        regs:=mainregs;
        lanes:=plan.mainlanes;
        prepare;
        vectorloop(plan.mainlanes);
        last:=plan.mainlanes;
        if plan.restlanes<>0 then
          begin
            for v:=0 to plan.count-1 do
              if plan.values[v].live and (plan.values[v].op=vo_phi) and not plan.values[v].ordered then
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
            plan.assignregs(plan.restlanes,plan.mainlanes,regs);
            vectorloop(plan.restlanes);
            last:=plan.restlanes;
          end;
        for v:=0 to plan.count-1 do
          if plan.values[v].live and (plan.values[v].op=vo_phi) then
            begin
              if not plan.values[v].ordered then
                mergereductions(v,plan.regcount(v,last),1);
              finishreduction(v,usedlanes(v,last));
            end;

        for i:=0 to vec_max_regs-1 do
          if i in used then
            cg.ungetcpuregister(list,newreg(R_MMREGISTER,physical(i),R_SUBMMWHOLE));
        params:=nil;
        pointers:=nil;
        regs:=nil;
      end;

begin
  cvecloopnode:=taarch64vecloopnode;
end.

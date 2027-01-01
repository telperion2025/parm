{
    Load values before a loop instead of in the loop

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
{
  The address of the elements of a dynamic array or a string is in a variable,
  which has to be in memory, because the routines that allocate and free the
  elements need its address. Without this unit it is loaded again each time an
  element is accessed. If the variable isn't changed in a loop, it only has to
  be loaded once:

    while a[i]<>x do
      inc(i);

  is replaced by

    t:=pointer(a);
    while t[i]<>x do
      inc(i);

  The same is done with constants that cannot be part of an instruction, with
  floating point constants, and with the addresses of arrays in memory.
}
unit optloopinv;

{$i fpcdefs.inc}

  interface

    uses
      node;

    { returns true if something has been changed }
    function MoveOutOfLoops(var n: tnode): boolean;

  implementation

    uses
      globtype,globals,cutils,constexp,verbose,
      cpubase,cgbase,compinnr,
      symconst,symbase,symtype,symdef,symsym,
      defutil,
      paramgr,
      nutils,nbas,nld,nmem,nadd,ncnv,ncal,ncon,ninl,nflw,
      pass_1,
      procinfo;

    const
      { so many values may be put into registers for one loop, provided that not
        more than maxused registers are used in it afterwards }
{$if defined(aarch64) or defined(riscv64) or defined(powerpc64)}
      maxvalues = 10;
      maxused = 18;
{$elseif defined(x86_64) or defined(wasm)}
      maxvalues = 4;
      maxused = 9;
{$else}
      maxvalues = 0;
      maxused = 0;
{$endif}
      { the same for floating point constants }
{$ifdef aarch64}
      maxrealvalues = 8;
      maxrealused = 22;
      { if the loop contains calls: only few registers keep their values then }
      maxrealcallvalues = 6;
      maxrealcallused = 10;
{$else}
      maxrealvalues = 0;
      maxrealused = 0;
      maxrealcallvalues = 0;
      maxrealcallused = 0;
{$endif}
      { more different variables are not worth the time }
      maxvars = 60;

    type
      tvalueinfo = record
        { variable that contains an address, or nil }
        sym: tabstractnormalvarsym;
        { sym is an array, and its address is needed }
        isarray: boolean;
        { constant if sym is nil }
        value: tconstexprint;
        { floating point constant }
        isreal: boolean;
        realvalue: bestreal;
        def: tdef;
        { number of accesses, and how many of them can be replaced }
        total,
        usable: longint;
        temp: ttempcreatenode;
      end;

      tloopinfo = object
        values: array[0..maxvars-1] of tvalueinfo;
        valuecount: longint;
        { variables that are probably in a register }
        regs: array[0..maxused] of pointer;
        regcount: longint;
        { the same for floating point registers }
        realregs: array[0..maxrealused] of pointer;
        realregcount: longint;
        possible: boolean;
        hascall: boolean;
        procedure init;
        function findvar(n: tnode): longint;
        function findconst(n: tnode): longint;
        function findarray(n: tnode): longint;
        function findreal(n: tnode): longint;
        procedure useconst(n: tnode);
        procedure usereal(n: tnode);
        procedure useregister(p: pointer);
        procedure userealregister(p: pointer);
        procedure checknode(n: tnode);
        function select: boolean;
        procedure replaceconst(var n: tnode);
        procedure replacereal(var n: tnode);
        function build(loop: tnode): tnode;
      end;
      ploopinfo = ^tloopinfo;


    { does the variable contain the address of the elements? }
    function has_element_address(def: tdef): boolean;
      begin
        result:=
          is_dynamic_array(def) or
          is_ansistring(def) or
          is_wide_or_unicode_string(def);
      end;


    { can the operand of the operation op only be in a register, and does it take
      more than one instruction to load it? opsize is the size of the operation,
      the type of the constant might still be a larger one }
    function is_expensive_const(op: tnodetype; n: tnode; opsize: asizeint): boolean;
{$ifdef aarch64}
      var
        v: qword;
        size: tcgsize;
        i, bits, zeros, ones: longint;
        dummy: longint;
{$endif aarch64}
      begin
        result:=false;
{$ifdef aarch64}
        if (n.nodetype<>ordconstn) or
           not is_integer(n.resultdef) or
           not(n.resultdef.size in [4,8]) or
           (n.resultdef.size<>opsize) then
          exit;
        v:=qword(tordconstnode(n).value.svalue);
        bits:=n.resultdef.size*8;
        if bits=32 then
          begin
            v:=v and $ffffffff;
            size:=OS_32;
          end
        else
          size:=OS_64;
        { number of 16 bit parts that have to be loaded separately }
        zeros:=0;
        ones:=0;
        for i:=0 to bits div 16-1 do
          case (v shr (i*16)) and $ffff of
            0:
              inc(zeros);
            $ffff:
              inc(ones);
            else
              ;
          end;
        if bits div 16-max(zeros,ones)<2 then
          exit;
        case op of
          addn,subn:
            { up to two additions }
            if (tordconstnode(n).value<$1000000) and
               (tordconstnode(n).value>-$1000000) then
              exit;
          andn,orn,xorn:
            if is_shifter_const(aint(v),size) then
              exit;
          muln:
            { shift and add }
            if ispowerof2(int64(v),dummy) or
               ispowerof2(int64(v-1),dummy) or
               ispowerof2(int64(v+1),dummy) then
              exit;
          else
            exit;
        end;
        result:=true;
{$endif aarch64}
      end;


    { size of an operation, or 0 if the operands have different sizes }
    function operationsize(n: tbinarynode): asizeint;
      var
        other: tnode;
      begin
        if n.left.nodetype=ordconstn then
          other:=n.right
        else
          other:=n.left;
        result:=n.resultdef.size;
        if other.resultdef.size<>result then
          result:=0;
      end;


    { is n a floating point constant that should be in a register? Comparing with
      0 does not need one }
    function is_real_operand(n: tnode): boolean;
      begin
        result:=(maxrealvalues>0) and
          (n.nodetype=realconstn) and
          (trealconstnode(n).value_real<>0.0) and
          (n.resultdef.typ=floatdef) and
          (tfloatdef(n.resultdef).floattype in [s32real,s64real]) and
          not(nf_address_taken in n.flags);
      end;


    { ************************** tloopinfo ************************** }

    procedure tloopinfo.init;
      begin
        valuecount:=0;
        regcount:=0;
        realregcount:=0;
        possible:=true;
        hascall:=false;
      end;


    function tloopinfo.findvar(n: tnode): longint;
      var
        sym: tabstractnormalvarsym;
      begin
        result:=-1;
        if (n.nodetype<>loadn) or
           not(tloadnode(n).symtableentry.typ in [localvarsym,paravarsym]) or
           assigned(tloadnode(n).left) then
          exit;
        sym:=tabstractnormalvarsym(tloadnode(n).symtableentry);
        for result:=0 to valuecount-1 do
          if (values[result].sym=sym) and
             not values[result].isarray then
            exit;
        result:=-1;
        if not has_element_address(sym.vardef) or
           (valuecount=maxvars) or
           { somebody else may change it }
           sym.addr_taken or
           sym.different_scope or
           ((sym.owner<>current_procinfo.procdef.localst) and
            (sym.owner<>current_procinfo.procdef.parast)) or
           (sym.varoptions*[vo_is_public,vo_is_external,vo_volatile,vo_is_thread_var,vo_is_funcret,
              vo_is_typed_const,vo_has_local_copy]<>[]) or
           { already in a register }
           sym.is_regvar(false) then
          exit;
        if (sym.typ=paravarsym) and
           (not(sym.varspez in [vs_value,vs_const]) or
            paramanager.push_addr_param(sym.varspez,sym.vardef,current_procinfo.procdef.proccalloption)) then
          exit;
        result:=valuecount;
        inc(valuecount);
        fillchar(values[result],sizeof(values[result]),0);
        values[result].sym:=sym;
        values[result].def:=sym.vardef;
      end;


    function tloopinfo.findconst(n: tnode): longint;
      begin
        for result:=0 to valuecount-1 do
          if not assigned(values[result].sym) and
             not values[result].isreal and
             (values[result].value=tordconstnode(n).value) and
             (values[result].def=n.resultdef) then
            exit;
        result:=-1;
        if valuecount=maxvars then
          exit;
        result:=valuecount;
        inc(valuecount);
        fillchar(values[result],sizeof(values[result]),0);
        values[result].value:=tordconstnode(n).value;
        values[result].def:=n.resultdef;
      end;


    function tloopinfo.findreal(n: tnode): longint;
      begin
        for result:=0 to valuecount-1 do
          if values[result].isreal and
             (CompareByte(values[result].realvalue,trealconstnode(n).value_real,sizeof(bestreal))=0) and
             (values[result].def=n.resultdef) then
            exit;
        result:=-1;
        if valuecount=maxvars then
          exit;
        result:=valuecount;
        inc(valuecount);
        fillchar(values[result],sizeof(values[result]),0);
        values[result].isreal:=true;
        values[result].realvalue:=trealconstnode(n).value_real;
        values[result].def:=n.resultdef;
      end;


    { is n an element of an array in memory whose address isn't part of the
      instruction that accesses the element? }
    function tloopinfo.findarray(n: tnode): longint;
{$ifdef aarch64}
      var
        arr, index: tnode;
        sym: tabstractvarsym;
{$endif aarch64}
      begin
        result:=-1;
{$ifdef aarch64}
        arr:=tvecnode(n).left;
        if (arr.nodetype<>loadn) or
           (cs_check_range in n.localswitches) or
           not is_normal_array(arr.resultdef) or
           is_packed_array(arr.resultdef) or
           not(tarraydef(arr.resultdef).elementdef.typ in [orddef,enumdef,floatdef,pointerdef]) or
           not(tarraydef(arr.resultdef).elesize in [1,2,4,8]) or
           (tarraydef(arr.resultdef).lowrange<-1000000) or
           (tarraydef(arr.resultdef).lowrange>1000000) or
           not(tloadnode(arr).symtableentry.typ in [staticvarsym,localvarsym]) or
           assigned(tloadnode(arr).left) then
          exit;
        sym:=tabstractvarsym(tloadnode(arr).symtableentry);
        if not(sym is tabstractnormalvarsym) or
           (sym.varoptions*[vo_volatile,vo_is_thread_var,vo_is_weak_external]<>[]) or
           sym.is_regvar(false) then
          exit;
        index:=tvecnode(n).right;
        if is_constnode(index) then
          exit;
        if sym.typ=localvarsym then
          begin
            { adding an offset takes an instruction anyway }
            while index.nodetype=typeconvn do
              index:=ttypeconvnode(index).left;
            if (index.nodetype in [addn,subn]) and
               (is_constnode(tbinarynode(index).left) or is_constnode(tbinarynode(index).right)) then
              exit;
          end;
        for result:=0 to valuecount-1 do
          if (values[result].sym=sym) and
             values[result].isarray and
             (values[result].def=arr.resultdef) then
            exit;
        result:=-1;
        if valuecount=maxvars then
          exit;
        result:=valuecount;
        inc(valuecount);
        fillchar(values[result],sizeof(values[result]),0);
        values[result].sym:=tabstractnormalvarsym(sym);
        values[result].def:=arr.resultdef;
        values[result].isarray:=true;
{$endif aarch64}
      end;


    procedure tloopinfo.useconst(n: tnode);
      var
        i: longint;
      begin
        i:=findconst(n);
        if i>=0 then
          begin
            inc(values[i].total);
            inc(values[i].usable);
          end;
      end;


    procedure tloopinfo.useregister(p: pointer);
      var
        i: longint;
      begin
        for i:=0 to regcount-1 do
          if regs[i]=p then
            exit;
        if regcount<=maxused then
          begin
            regs[regcount]:=p;
            inc(regcount);
          end;
      end;


    procedure tloopinfo.usereal(n: tnode);
      begin
        if is_real_operand(n) then
          findreal(n);
      end;


    procedure tloopinfo.userealregister(p: pointer);
      var
        i: longint;
      begin
        for i:=0 to realregcount-1 do
          if realregs[i]=p then
            exit;
        if realregcount<=maxrealused then
          begin
            realregs[realregcount]:=p;
            inc(realregcount);
          end;
      end;


    procedure tloopinfo.checknode(n: tnode);
      var
        i: longint;
        para: tcallparanode;
        opsize: asizeint;
      begin
        case n.nodetype of
          calln:
            { then only floating point constants can be moved }
            if maxrealcallvalues>0 then
              hascall:=true
            else
              possible:=false;
          asmn,
          tryexceptn,
          tryfinallyn,
          raisen,
          onn,
          labeln,
          goton:
            possible:=false;
          loadn:
            begin
              if tloadnode(n).symtableentry.typ=absolutevarsym then
                { this can be any variable }
                possible:=false
              else if tloadnode(n).symtableentry.typ in [localvarsym,paravarsym] then
                begin
                  i:=findvar(n);
                  if i>=0 then
                    inc(values[i].total)
                  else if tabstractvarsym(tloadnode(n).symtableentry).is_regvar(false) then
                    begin
                      if tabstractvarsym(tloadnode(n).symtableentry).vardef.typ<>floatdef then
                        useregister(tloadnode(n).symtableentry)
                      else
                        userealregister(tloadnode(n).symtableentry);
                    end;
                end;
            end;
          temprefn:
            if ti_may_be_in_reg in ttemprefnode(n).tempflags then
              begin
                if n.resultdef.typ<>floatdef then
                  useregister(ttemprefnode(n).tempinfo)
                else
                  userealregister(ttemprefnode(n).tempinfo);
              end;
          vecn:
            if not(cs_check_range in n.localswitches) and
               has_element_address(tvecnode(n).left.resultdef) then
              begin
                i:=findvar(tvecnode(n).left);
                if i>=0 then
                  inc(values[i].usable);
              end
            else
              begin
                i:=findarray(n);
                if i>=0 then
                  inc(values[i].usable);
              end;
          inlinen:
            if (tinlinenode(n).inlinenumber=in_length_x) and
               has_element_address(tinlinenode(n).left.resultdef) then
              begin
                { reading the length does not prevent anything }
                i:=findvar(tinlinenode(n).left);
                if i>=0 then
                  dec(values[i].total);
              end
            else if (tinlinenode(n).inlinenumber in [in_and_assign_x_y,in_or_assign_x_y,in_xor_assign_x_y]) then
              begin
                case tinlinenode(n).inlinenumber of
                  in_and_assign_x_y:
                    if is_expensive_const(andn,tcallparanode(tinlinenode(n).left).left,
                      tcallparanode(tcallparanode(tinlinenode(n).left).right).left.resultdef.size) then
                      useconst(tcallparanode(tinlinenode(n).left).left);
                  else
                    if is_expensive_const(orn,tcallparanode(tinlinenode(n).left).left,
                      tcallparanode(tcallparanode(tinlinenode(n).left).right).left.resultdef.size) then
                      useconst(tcallparanode(tinlinenode(n).left).left);
                end;
              end
            else if tinlinenode(n).inlinenumber=in_pair_x then
              begin
                para:=tcallparanode(tinlinenode(n).left);
                while assigned(para) do
                  begin
                    usereal(para.left);
                    para:=tcallparanode(para.right);
                  end;
              end;
          addn,subn,muln,andn,orn,xorn:
            begin
              opsize:=operationsize(tbinarynode(n));
              if is_expensive_const(n.nodetype,tbinarynode(n).left,opsize) then
                useconst(tbinarynode(n).left);
              if is_expensive_const(n.nodetype,tbinarynode(n).right,opsize) then
                useconst(tbinarynode(n).right);
              usereal(tbinarynode(n).left);
              usereal(tbinarynode(n).right);
            end;
          slashn,ltn,lten,gtn,gten,equaln,unequaln:
            begin
              usereal(tbinarynode(n).left);
              usereal(tbinarynode(n).right);
            end;
          else
            ;
        end;
      end;


    { selects the values that are put into registers }
    function tloopinfo.select: boolean;
      var
        i, count, realcount: longint;

      procedure createtemp(var v: tvalueinfo);
        var
          def: tdef;
        begin
          if (count>=maxvalues) or
             (count+regcount>=maxused) then
            exit;
          inc(count);
          if assigned(v.sym) then
            def:=voidpointertype
          else
            def:=v.def;
          v.temp:=ctempcreatenode.create(def,def.size,tt_persistent,true);
        end;

      function isimmediate(const v: tvalueinfo): boolean;
        begin
{$ifdef aarch64}
          result:=IsFloatImmediate(tfloatdef(v.def).floattype,v.realvalue);
{$else}
          result:=false;
{$endif}
        end;

      begin
        count:=0;
        realcount:=0;
        if hascall then
          begin
            { constants that can be part of an instruction are not worth it }
            for i:=0 to valuecount-1 do
              if values[i].isreal and
                 not isimmediate(values[i]) and
                 (realcount<maxrealcallvalues) and
                 (realcount+realregcount<maxrealcallused) then
                begin
                  inc(realcount);
                  values[i].temp:=ctempcreatenode.create(values[i].def,values[i].def.size,tt_persistent,true);
                end;
            result:=realcount>0;
            exit;
          end;
        { addresses are more important than constants }
        for i:=0 to valuecount-1 do
          if assigned(values[i].sym) and
             not values[i].isarray and
             (values[i].usable>0) and
             (values[i].usable=values[i].total) then
            createtemp(values[i]);
        { the address of a global variable takes two instructions }
        for i:=0 to valuecount-1 do
          if values[i].isarray and
             (values[i].sym.typ=staticvarsym) then
            createtemp(values[i]);
        for i:=0 to valuecount-1 do
          if not assigned(values[i].sym) and
             not values[i].isreal then
            createtemp(values[i]);
        for i:=0 to valuecount-1 do
          if values[i].isarray and
             (values[i].sym.typ<>staticvarsym) then
            createtemp(values[i]);
        for i:=0 to valuecount-1 do
          if values[i].isreal and
             (realcount<maxrealvalues) and
             (realcount+realregcount<maxrealused) then
            begin
              inc(realcount);
              values[i].temp:=ctempcreatenode.create(values[i].def,values[i].def.size,tt_persistent,true);
            end;
        result:=count+realcount>0;
      end;


    procedure tloopinfo.replaceconst(var n: tnode);
      var
        i: longint;
        hp: tnode;
      begin
        for i:=0 to valuecount-1 do
          if assigned(values[i].temp) and
             not assigned(values[i].sym) and
             not values[i].isreal and
             (values[i].value=tordconstnode(n).value) and
             (values[i].def=n.resultdef) then
            begin
              hp:=ctemprefnode.create(values[i].temp);
              hp.fileinfo:=n.fileinfo;
              n.free;
              n:=hp;
              do_firstpass(n);
              exit;
            end;
      end;


    procedure tloopinfo.replacereal(var n: tnode);
      var
        i: longint;
        hp: tnode;
      begin
        if not is_real_operand(n) then
          exit;
        i:=findreal(n);
        if (i<0) or
           not assigned(values[i].temp) then
          exit;
        hp:=ctemprefnode.create(values[i].temp);
        hp.fileinfo:=n.fileinfo;
        n.free;
        n:=hp;
        do_firstpass(n);
      end;


    function replacevalue(var n: tnode; arg: pointer): foreachnoderesult;
      var
        info: ploopinfo;
        hp: tnode;
        i: longint;
        arrdef: tarraydef;
        nflags: tnodeflags;
        opsize: asizeint;
        para: tcallparanode;
      begin
        result:=fen_false;
        info:=ploopinfo(arg);
        case n.nodetype of
          vecn:
            if not(cs_check_range in n.localswitches) and
               has_element_address(tvecnode(n).left.resultdef) then
              begin
                i:=info^.findvar(tvecnode(n).left);
                if (i>=0) and
                   assigned(info^.values[i].temp) then
                  begin
                    hp:=ctypeconvnode.create_internal(
                      ctemprefnode.create(info^.values[i].temp),tvecnode(n).left.resultdef);
                    hp.fileinfo:=tvecnode(n).left.fileinfo;
                    tvecnode(n).left.free;
                    tvecnode(n).left:=hp;
                    do_firstpass(tvecnode(n).left);
                  end;
              end
            else
              begin
                i:=info^.findarray(n);
                if (i>=0) and
                   assigned(info^.values[i].temp) then
                  begin
                    { the temp contains the address of element 0 even if there
                      is no such element }
                    arrdef:=tarraydef(tvecnode(n).left.resultdef);
                    if arrdef.lowrange<>0 then
                      arrdef:=carraydef.getreusable(arrdef.elementdef,max(arrdef.highrange,0)+1);
                    hp:=cderefnode.create(ctypeconvnode.create_internal(
                      ctemprefnode.create(info^.values[i].temp),cpointerdef.getreusable(arrdef)));
                    hp.fileinfo:=tvecnode(n).left.fileinfo;
                    hp.flags:=hp.flags+tvecnode(n).left.flags*[nf_write,nf_modify];
                    tvecnode(n).left.free;
                    tvecnode(n).left:=hp;
                    nflags:=n.flags*[nf_write,nf_modify];
                    exclude(n.transientflags,tnf_pass1_done);
                    do_firstpass(n);
                    n.flags:=n.flags+nflags;
                  end;
              end;
          inlinen:
            case tinlinenode(n).inlinenumber of
              in_and_assign_x_y:
                if is_expensive_const(andn,tcallparanode(tinlinenode(n).left).left,
                      tcallparanode(tcallparanode(tinlinenode(n).left).right).left.resultdef.size) then
                  info^.replaceconst(tcallparanode(tinlinenode(n).left).left);
              in_or_assign_x_y,
              in_xor_assign_x_y:
                if is_expensive_const(orn,tcallparanode(tinlinenode(n).left).left,
                      tcallparanode(tcallparanode(tinlinenode(n).left).right).left.resultdef.size) then
                  info^.replaceconst(tcallparanode(tinlinenode(n).left).left);
              in_pair_x:
                begin
                  para:=tcallparanode(tinlinenode(n).left);
                  while assigned(para) do
                    begin
                      info^.replacereal(para.left);
                      para:=tcallparanode(para.right);
                    end;
                end;
              else
                ;
            end;
          addn,subn,muln,andn,orn,xorn:
            begin
              opsize:=operationsize(tbinarynode(n));
              if is_expensive_const(n.nodetype,tbinarynode(n).left,opsize) then
                info^.replaceconst(tbinarynode(n).left);
              if is_expensive_const(n.nodetype,tbinarynode(n).right,opsize) then
                info^.replaceconst(tbinarynode(n).right);
              info^.replacereal(tbinarynode(n).left);
              info^.replacereal(tbinarynode(n).right);
            end;
          slashn,ltn,lten,gtn,gten,equaln,unequaln:
            begin
              info^.replacereal(tbinarynode(n).left);
              info^.replacereal(tbinarynode(n).right);
            end;
          else
            ;
        end;
      end;


    { the loop with the assignments before it }
    function tloopinfo.build(loop: tnode): tnode;
      var
        block: tblocknode;
        statements: tstatementnode;
        value: tnode;
        i: longint;
      begin
        foreachnodestatic(pm_postprocess,loop,@replacevalue,@self);
        block:=internalstatements(statements);
        for i:=0 to valuecount-1 do
          if assigned(values[i].temp) then
            begin
              addstatement(statements,values[i].temp);
              if values[i].isarray then
                value:=caddnode.create_internal(subn,
                  ctypeconvnode.create_internal(
                    caddrnode.create_internal(cloadnode.create(values[i].sym,values[i].sym.owner)),
                    voidpointertype),
                  cordconstnode.create(asizeint(tarraydef(values[i].def).lowrange)*
                    tarraydef(values[i].def).elesize,sinttype,false))
              else if assigned(values[i].sym) then
                value:=ctypeconvnode.create_internal(
                  cloadnode.create(values[i].sym,values[i].sym.owner),voidpointertype)
              else if values[i].isreal then
                value:=crealconstnode.create(values[i].realvalue,values[i].def)
              else
                value:=cordconstnode.create(values[i].value,values[i].def,false);
              addstatement(statements,cassignmentnode.create_internal(
                ctemprefnode.create(values[i].temp),value));
            end;
        addstatement(statements,loop);
        for i:=0 to valuecount-1 do
          if assigned(values[i].temp) then
            addstatement(statements,ctempdeletenode.create(values[i].temp));
        result:=block;
      end;


    { ************************* search loops ************************* }

    function checkloopnode(var n: tnode; arg: pointer): foreachnoderesult;
      begin
        ploopinfo(arg)^.checknode(n);
        if ploopinfo(arg)^.possible then
          result:=fen_false
        else
          result:=fen_norecurse_true;
      end;


    procedure searchloops(var n: tnode; changed: pboolean); forward;

    function changeloop(var n: tnode; arg: pointer): foreachnoderesult;
      var
        info: ^tloopinfo;
        storefilepos: tfileposinfo;
        loop: tnode;
      begin
        result:=fen_false;
        if n.nodetype<>whilerepeatn then
          exit;
        new(info);
        info^.init;
        foreachnodestatic(pm_postprocess,n,@checkloopnode,info);
        if info^.possible and
           info^.select then
          begin
            storefilepos:=current_filepos;
            current_filepos:=n.fileinfo;
            loop:=n;
            n:=info^.build(loop);
            { variables that are only changed outside the loops inside }
            searchloops(twhilerepeatnode(loop).left,arg);
            searchloops(twhilerepeatnode(loop).right,arg);
            do_firstpass(n);
            current_filepos:=storefilepos;
            pboolean(arg)^:=true;
            result:=fen_norecurse_true;
          end;
        dispose(info);
      end;


    { the outermost loops first }
    procedure searchloops(var n: tnode; changed: pboolean);
      begin
        if assigned(n) then
          foreachnodestatic(pm_postprocess,n,@changeloop,changed);
      end;


    function MoveOutOfLoops(var n: tnode): boolean;
      begin
        result:=false;
        if (maxvalues=0) or
           not(cs_opt_regvar in current_settings.optimizerswitches) or
           { a loop might have more than one entry, or no variables are in registers }
           (current_procinfo.flags*[pi_has_assembler_block,pi_uses_exceptions,pi_has_interproclabel,
              pi_is_assembler]<>[]) or
           ((pi_has_label in current_procinfo.flags) and
            not current_procinfo.only_tail_label) then
          exit;
        searchloops(n,@result);
      end;

end.

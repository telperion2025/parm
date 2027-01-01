{
    Variables whose address is not needed after all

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
  A variable has to be in memory if its address is taken, or if it is passed to
  a var parameter. This is decided while the code is parsed. Often the address
  is not needed any more later on, because the called routine has been inlined,
  or because the address was only used to access the variable as another type:

    hash:=PUInt32(@key)^;

  If a variable is only passed to routines that are known not to keep the address,
  like

    sincos(x,s,c);

  these calls get the address of a temp, and the variable is copied before and
  after the call.

  This unit replaces the accesses as another type by type conversions, and then looks at all
  accesses to each such variable. If none of them needs an address, the variable
  may be kept in a register.

  The decision only holds for the code of the current routine. Other routines
  that inline it get a copy of the tree as it was before, so the symbols have to
  get their old state back when the code has been generated.
}
unit optregvar;

{$i fpcdefs.inc}

  interface

    uses
      cclasses,
      node;

    { restore gets the information for RestoreVariables, or stays nil }
    procedure KeepVariablesInRegisters(var n: tnode; var restore: TFPList);
    procedure RestoreVariables(var restore: TFPList);
    { is n a variable that can only be in a register because of this unit? }
    function IsChangedVariable(n: tnode; restore: TFPList): boolean;

  implementation

    uses
      globtype,globals,cutils,verbose,
      cgbase,compinnr,
      symconst,symbase,symtype,symdef,symsym,
      defutil,defcmp,
      paramgr,
      nutils,nbas,nld,nmem,ncnv,ncal,ninl,nflw,nset,
      pass_1,
      procinfo;

    type
      pvarinfo = ^tvarinfo;
      tvarinfo = record
        { either sym or temp is assigned }
        sym: tabstractnormalvarsym;
        temp: ptempinfo;
        { one of the nodes that access temp }
        tempnode: ttemprefnode;
        { number of accesses, and how many of them do not need an address }
        total,
        harmless: longint;
        { parameters that could get the address of a temp instead }
        arguments: TFPList;
        newregable: tvarregable;
        oldregable: tvarregable;
        oldaddrtaken: boolean;
      end;

      pargument = ^targument;
      targument = record
        call: tcallnode;
        para: tcallparanode;
      end;

      tregvarfinder = object
        vars: TFPList;
        possible: boolean;
        folded: boolean;
        { second pass: remove wrong marks from the variables that are changed }
        clearmarks: boolean;
        constructor init;
        destructor done;
        function find(n: tnode): pvarinfo;
        procedure findargument(call: tcallnode; para: tcallparanode);
        procedure usetemps(info: pvarinfo);
        procedure harmless(n: tnode; convert: boolean);
        procedure checknode(n: tnode);
      end;
      pregvarfinder = ^tregvarfinder;


    { kind of register for a variable of type def, vr_none if there is none }
    function registerkind(def: tdef): tvarregable;
      begin
        result:=vr_none;
        case def.typ of
          orddef,
          enumdef,
          pointerdef,
          classrefdef:
            if tstoreddef(def).is_intregable then
              result:=vr_intreg;
          floatdef:
            if (tfloatdef(def).floattype in [s32real,s64real]) and
               use_vectorfpu(def) then
              result:=vr_mmreg;
          objectdef:
            if is_implicit_pointer_object_type(def) and
               not is_managed_type(def) and
               tstoreddef(def).is_intregable then
              result:=vr_intreg;
          else
            ;
        end;
      end;


    { ****************** access as another type ****************** }

    function is_plain_ordinal(def: tdef): boolean;
      begin
        result:=
          ((def.typ=orddef) and is_integer(def)) or
          (def.typ=pointerdef);
      end;


    { taking the address counts as writing to the variable, reading its value
      does not }
    function getaccess(p: tnode): tnode;
      begin
        result:=p.getcopy;
        result.flags:=result.flags-[nf_write,nf_modify,nf_address_taken];
      end;


    { ptype(@x)^ -> type(x) }
    function foldaddress(var n: tnode; arg: pointer): foreachnoderesult;
      var
        p,
        hp: tnode;
      begin
        result:=fen_false;
        if n.nodetype<>derefn then
          exit;
        p:=tderefnode(n).left;
        while (p.nodetype=typeconvn) and
              (p.resultdef.typ=pointerdef) and
              (ttypeconvnode(p).left.resultdef.typ=pointerdef) do
          p:=ttypeconvnode(p).left;
        if p.nodetype<>addrn then
          exit;
        p:=taddrnode(p).left;
        case p.nodetype of
          loadn:
            if not(tloadnode(p).symtableentry.typ in [localvarsym,paravarsym]) or
               assigned(tloadnode(p).left) then
              exit;
          temprefn:
            ;
          else
            exit;
        end;
        if registerkind(p.resultdef)=vr_none then
          exit;
        if equal_defs(p.resultdef,n.resultdef) and
           (registerkind(n.resultdef)<>vr_none) then
          begin
            hp:=getaccess(p);
            hp.flags:=hp.flags+n.flags*[nf_write,nf_modify];
          end
        else if (n.flags*[nf_write,nf_modify,nf_address_taken]=[]) and
           is_plain_ordinal(p.resultdef) and
           is_plain_ordinal(n.resultdef) and
           (p.resultdef.size=n.resultdef.size) then
          hp:=ctypeconvnode.create_internal(getaccess(p),n.resultdef)
        else
          exit;
        hp.fileinfo:=n.fileinfo;
        n.free;
        n:=hp;
        do_firstpass(n);
        pregvarfinder(arg)^.folded:=true;
        result:=fen_true;
      end;


    { ************************ tregvarfinder ************************ }

    procedure disposeinfo(info: pvarinfo);
      var
        i: longint;
      begin
        if assigned(info^.arguments) then
          begin
            for i:=0 to info^.arguments.count-1 do
              dispose(pargument(info^.arguments[i]));
            info^.arguments.free;
          end;
        dispose(info);
      end;


    constructor tregvarfinder.init;
      begin
        vars:=TFPList.create;
        possible:=true;
        folded:=false;
        clearmarks:=false;
      end;


    destructor tregvarfinder.done;
      var
        i: longint;
      begin
        for i:=0 to vars.count-1 do
          disposeinfo(pvarinfo(vars[i]));
        vars.free;
        vars:=nil;
      end;


    { information about the variable accessed by n, nil if it is not one that
      could be put into a register }
    function tregvarfinder.find(n: tnode): pvarinfo;
      var
        i: longint;
        sym: tabstractnormalvarsym;
        temp: ptempinfo;
        kind: tvarregable;
      begin
        result:=nil;
        sym:=nil;
        temp:=nil;
        case n.nodetype of
          loadn:
            begin
              if not(tloadnode(n).symtableentry.typ in [localvarsym,paravarsym]) then
                exit;
              sym:=tabstractnormalvarsym(tloadnode(n).symtableentry);
              { already in a register, or not a variable of this routine }
              if not(sym.varregable in [vr_none,vr_addr]) or
                 sym.different_scope or
                 ((sym.owner<>current_procinfo.procdef.localst) and
                  (sym.owner<>current_procinfo.procdef.parast)) or
                 (sym.varoptions*[vo_is_public,vo_is_external,vo_volatile,vo_is_thread_var,vo_is_funcret,
                    vo_is_parentfp,vo_is_self,vo_is_vmt,vo_is_high_para,vo_is_hidden_para,
                    vo_is_typed_const,vo_has_local_copy]<>[]) then
                exit;
              if (sym.typ=paravarsym) and
                 (not(sym.varspez in [vs_value,vs_const]) or
                  paramanager.push_addr_param(sym.varspez,sym.vardef,current_procinfo.procdef.proccalloption)) then
                exit;
              kind:=registerkind(sym.vardef);
            end;
          temprefn:
            begin
              temp:=ttemprefnode(n).tempinfo;
              if (ti_may_be_in_reg in ttemprefnode(n).tempflags) or
                 (ttemprefnode(n).tempflags*[ti_reference,ti_const,ti_addr_taken]<>[ti_addr_taken]) or
                 not assigned(temp^.typedef) then
                exit;
              kind:=registerkind(temp^.typedef);
            end;
          else
            exit;
        end;
        if kind=vr_none then
          exit;
        for i:=0 to vars.count-1 do
          if (pvarinfo(vars[i])^.sym=sym) and
             (pvarinfo(vars[i])^.temp=temp) then
            exit(pvarinfo(vars[i]));
        new(result);
        fillchar(result^,sizeof(result^),0);
        result^.sym:=sym;
        result^.temp:=temp;
        if assigned(temp) then
          result^.tempnode:=ttemprefnode(n);
        result^.newregable:=kind;
        vars.add(result);
      end;


    { the parent of n does not need the address of n. If convert is true, n may be
      the converted value of a variable, else it is the variable itself }
    procedure tregvarfinder.harmless(n: tnode; convert: boolean);
      var
        info: pvarinfo;
      begin
        if not assigned(n) then
          exit;
        if convert then
          while (n.nodetype=typeconvn) and
                not(nf_absolute in n.flags) and
                (ttypeconvnode(n).convtype in [tc_equal,tc_int_2_int,tc_int_2_bool,tc_bool_2_int,
                   tc_bool_2_bool,tc_int_2_real,tc_real_2_real]) and
                (registerkind(n.resultdef)<>vr_none) and
                { no reinterpretation of floating point values }
                ((n.resultdef.typ=floatdef)=(ttypeconvnode(n).left.resultdef.typ=floatdef)) do
            n:=ttypeconvnode(n).left;
        if (n.nodetype=loadn) and assigned(tloadnode(n).left) then
          exit;
        info:=find(n);
        if assigned(info) then
          begin
            if clearmarks then
              begin
                { the argument of an inlined var parameter may still be marked as
                  written where its value is read, which would confuse the dfa }
                if convert and (info^.total=info^.harmless) then
                  n.flags:=n.flags-[nf_write,nf_modify];
                exit;
              end;
            { accessed with another type? }
            if assigned(info^.temp) and
               ((ttemprefnode(n).tempinfo^.typedef.size<>n.resultdef.size) or
                (registerkind(n.resultdef)<>info^.newregable)) then
              exit;
            inc(info^.harmless);
          end;
      end;


    type
      pvariablecounter = ^tvariablecounter;
      tvariablecounter = record
        sym: tsym;
        count: longint;
      end;

    function countvariable(var n: tnode; arg: pointer): foreachnoderesult;
      begin
        result:=fen_false;
        if (n.nodetype=loadn) and (tloadnode(n).symtableentry=pvariablecounter(arg)^.sym) then
          inc(pvariablecounter(arg)^.count);
      end;


    { can para get the address of a copy? }
    procedure tregvarfinder.findargument(call: tcallnode; para: tcallparanode);
      var
        pd: tprocdef;
        info: pvarinfo;
        counter: tvariablecounter;
        arg: pargument;
        n: tnode;
      begin
        if not assigned(para.parasym) or
           (cpf_varargs_para in para.callparaflags) or
           not(para.parasym.varspez in [vs_var,vs_out,vs_constref]) or
           (para.parasym.varoptions*[vo_is_hidden_para,vo_is_self,vo_is_funcret]<>[]) or
           assigned(para.fparainit) or
           assigned(para.fparacopyback) or
           (para.left.nodetype<>loadn) or
           assigned(tloadnode(para.left).left) or
           (registerkind(para.parasym.vardef)=vr_none) or
           (para.parasym.vardef.size<>para.left.resultdef.size) or
           (call.procdefinition.typ<>procdef) then
          exit;
        pd:=tprocdef(call.procdefinition);
        { the body has to be known, and must not store the address }
        if not pd.is_implemented or
           para.parasym.addr_taken or
           para.parasym.different_scope or
           (pd.procoptions*[po_external,po_assembler,po_virtualmethod,po_abstractmethod,po_overridingmethod,
              po_inline,po_dispid,po_noreturn,po_objc,po_syscall]<>[]) then
          exit;
        info:=find(para.left);
        if not assigned(info) or not assigned(info^.sym) then
          exit;
        { the routine must not get the variable in another way as well }
        counter.sym:=info^.sym;
        counter.count:=0;
        n:=call;
        foreachnodestatic(n,@countvariable,@counter);
        if counter.count<>1 then
          exit;
        new(arg);
        arg^.call:=call;
        arg^.para:=para;
        if not assigned(info^.arguments) then
          info^.arguments:=TFPList.create;
        info^.arguments.add(arg);
      end;


    { use temps for the arguments }
    procedure tregvarfinder.usetemps(info: pvarinfo);
      var
        temp: ttempcreatenode;
        oldfilepos: tfileposinfo;
        source: tnode;
        i: longint;

      function variable: tnode;
        begin
          result:=cloadnode.create(info^.sym,info^.sym.owner);
        end;

      procedure add(n: tnode; after: boolean; call: tcallnode);
        begin
          do_firstpass(n);
          if after then
            call.add_done_statement(n)
          else
            call.add_init_statement(n);
        end;

      begin
        oldfilepos:=current_filepos;
        for i:=0 to info^.arguments.count-1 do
          with pargument(info^.arguments[i])^ do
            begin
              current_filepos:=para.left.fileinfo;
              temp:=ctempcreatenode.create(info^.sym.vardef,info^.sym.vardef.size,tt_persistent,false);
              add(temp,false,call);
              { also for out parameters, in case that the routine doesn't set it }
              source:=variable;
              if para.parasym.varspez<>vs_constref then
                include(tloadnode(source).loadnodeflags,loadnf_argument_copy);
              if para.parasym.varspez=vs_var then
                include(tloadnode(source).loadnodeflags,loadnf_only_uninitialized_hint);
              add(cassignmentnode.create_internal(ctemprefnode.create(temp),source),false,call);
              if para.parasym.varspez<>vs_constref then
                add(cassignmentnode.create_internal(variable,ctemprefnode.create(temp)),true,call);
              add(ctempdeletenode.create(temp),true,call);
              para.left.free;
              para.left:=ctemprefnode.create(temp);
              do_firstpass(para.left);
            end;
        current_filepos:=oldfilepos;
        info^.total:=info^.harmless;
      end;


    procedure tregvarfinder.checknode(n: tnode);
      var
        info: pvarinfo;
        para: tcallparanode;
      begin
        case n.nodetype of
          loadn:
            begin
              if tloadnode(n).symtableentry.typ=absolutevarsym then
                { this can be any variable }
                possible:=false;
              info:=find(n);
              if assigned(info) and not clearmarks then
                inc(info^.total);
            end;
          temprefn:
            begin
              info:=find(n);
              if assigned(info) and not clearmarks then
                inc(info^.total);
            end;
          asmn:
            possible:=false;
          assignn:
            begin
              harmless(tassignmentnode(n).left,false);
              harmless(tassignmentnode(n).right,true);
            end;
          addn,subn,muln,divn,modn,slashn,
          andn,orn,xorn,shln,shrn,
          ltn,lten,gtn,gten,equaln,unequaln:
            begin
              harmless(tbinarynode(n).left,true);
              harmless(tbinarynode(n).right,true);
            end;
          notn,
          unaryminusn,
          derefn:
            harmless(tunarynode(n).left,true);
          ifn,
          whilerepeatn:
            harmless(tloopnode(n).left,true);
          casen:
            harmless(tcasenode(n).left,true);
          forn:
            begin
              harmless(tfornode(n).left,false);
              harmless(tfornode(n).right,true);
              harmless(tfornode(n).t1,true);
            end;
          vecn:
            begin
              if tvecnode(n).left.resultdef.typ=pointerdef then
                harmless(tvecnode(n).left,true);
              harmless(tvecnode(n).right,true);
            end;
          subscriptn:
            if is_implicit_pointer_object_type(tsubscriptnode(n).left.resultdef) then
              harmless(tsubscriptnode(n).left,false);
          calln:
            begin
              if assigned(tcallnode(n).methodpointer) and
                 is_implicit_pointer_object_type(tcallnode(n).methodpointer.resultdef) then
                harmless(tcallnode(n).methodpointer,false);
              para:=tcallparanode(tcallnode(n).left);
              while assigned(para) do
                begin
                  if assigned(para.parasym) and
                     not(cpf_varargs_para in para.callparaflags) and
                     (para.parasym.varspez in [vs_value,vs_const]) and
                     (registerkind(para.parasym.vardef)<>vr_none) and
                     not assigned(para.fparainit) and
                     not assigned(para.fparacopyback) and
                     not paramanager.push_addr_param(para.parasym.varspez,para.parasym.vardef,
                       tcallnode(n).procdefinition.proccalloption) then
                    harmless(para.left,true)
                  else if not clearmarks then
                    findargument(tcallnode(n),para);
                  para:=tcallparanode(para.right);
                end;
            end;
          inlinen:
            case tinlinenode(n).inlinenumber of
              in_inc_x,
              in_dec_x:
                begin
                  harmless(tcallparanode(tinlinenode(n).left).left,false);
                  if assigned(tcallparanode(tinlinenode(n).left).right) then
                    harmless(tcallparanode(tcallparanode(tinlinenode(n).left).right).left,true);
                end;
              in_abs_long,
              in_ror_x,in_ror_x_y,in_rol_x,in_rol_x_y,in_sar_x,in_sar_x_y,
              in_bsf_x,in_bsr_x,in_popcnt_x,
              in_sqr_real,in_sqrt_real,in_abs_real,
              in_fma_single,in_fma_double:
                if tinlinenode(n).left.nodetype=callparan then
                  begin
                    para:=tcallparanode(tinlinenode(n).left);
                    while assigned(para) do
                      begin
                        harmless(para.left,true);
                        para:=tcallparanode(para.right);
                      end;
                  end
                else
                  harmless(tinlinenode(n).left,true);
              else
                ;
            end;
          else
            ;
        end;
      end;


    function countaccess(var n: tnode; arg: pointer): foreachnoderesult;
      begin
        result:=fen_false;
        pregvarfinder(arg)^.checknode(n);
        if not pregvarfinder(arg)^.possible then
          result:=fen_norecurse_true;
      end;


    { the expected locations have already been set when the variables were
      thought to be in memory }
    function updatelocation(var n: tnode; arg: pointer): foreachnoderesult;
      var
        info: pvarinfo;
        i: longint;
      begin
        result:=fen_false;
        case n.nodetype of
          loadn,
          temprefn:
            for i:=0 to pregvarfinder(arg)^.vars.count-1 do
              begin
                info:=pvarinfo(pregvarfinder(arg)^.vars[i]);
                if (info^.total=info^.harmless) and
                   (((n.nodetype=loadn) and
                     assigned(info^.sym) and
                     (tloadnode(n).symtableentry=info^.sym)) or
                    ((n.nodetype=temprefn) and
                     assigned(info^.temp) and
                     (ttemprefnode(n).tempinfo=info^.temp))) then
                  begin
                    n.expectloc:=tvarregable2tcgloc[info^.newregable];
                    break;
                  end;
              end;
          typeconvn:
            if (n.expectloc in [LOC_REFERENCE,LOC_CREFERENCE]) and
               (ttypeconvnode(n).left.expectloc in [LOC_CREGISTER,LOC_CMMREGISTER]) then
              n.expectloc:=ttypeconvnode(n).left.expectloc;
          else
            ;
        end;
      end;


    procedure KeepVariablesInRegisters(var n: tnode; var restore: TFPList);
      var
        finder: tregvarfinder;
        info: pvarinfo;
        changed: boolean;
        i: longint;
      begin
        restore:=nil;
        if not(cs_opt_regvar in current_settings.optimizerswitches) or
           { no variables in registers in these cases, see is_regvar }
           (current_procinfo.flags*[pi_has_assembler_block,pi_uses_exceptions,pi_has_interproclabel,
              pi_is_assembler]<>[]) then
          exit;
        finder.init;
        { children first }
        foreachnodestatic(pm_preprocess,n,@foldaddress,@finder);
        foreachnodestatic(pm_postprocess,n,@countaccess,@finder);
        { changed or not, everything has to be restored }
        for i:=0 to finder.vars.count-1 do
          begin
            info:=pvarinfo(finder.vars[i]);
            if assigned(info^.sym) then
              begin
                info^.oldregable:=info^.sym.varregable;
                info^.oldaddrtaken:=info^.sym.addr_taken;
              end;
          end;
        if finder.possible then
          begin
            for i:=0 to finder.vars.count-1 do
              begin
                info:=pvarinfo(finder.vars[i]);
                { worthwhile if it is used more often than it is copied }
                if assigned(info^.arguments) and
                   (info^.total=info^.harmless+info^.arguments.count) and
                   (info^.harmless>2*info^.arguments.count) then
                  finder.usetemps(info);
              end;
            finder.clearmarks:=true;
            foreachnodestatic(pm_postprocess,n,@countaccess,@finder);
            changed:=false;
            for i:=0 to finder.vars.count-1 do
              begin
                info:=pvarinfo(finder.vars[i]);
                if info^.total<>info^.harmless then
                  continue;
                changed:=true;
                if assigned(info^.sym) then
                  begin
                    info^.sym.varregable:=info^.newregable;
                    info^.sym.addr_taken:=false;
                  end
                else
                  begin
                    info^.tempnode.includetempflag(ti_may_be_in_reg);
                    info^.tempnode.excludetempflag(ti_addr_taken);
                  end;
              end;
            if changed then
              { children first }
              foreachnodestatic(pm_preprocess,n,@updatelocation,@finder);
          end;
        for i:=finder.vars.count-1 downto 0 do
          begin
            info:=pvarinfo(finder.vars[i]);
            if assigned(info^.sym) then
              begin
                if not assigned(restore) then
                  restore:=TFPList.create;
                restore.add(info);
                finder.vars.delete(i);
              end;
          end;
        finder.done;
      end;


    procedure RestoreVariables(var restore: TFPList);
      var
        info: pvarinfo;
        i: longint;
      begin
        if not assigned(restore) then
          exit;
        for i:=0 to restore.count-1 do
          begin
            info:=pvarinfo(restore[i]);
            info^.sym.varregable:=info^.oldregable;
            info^.sym.addr_taken:=info^.oldaddrtaken;
            disposeinfo(info);
          end;
        restore.free;
        restore:=nil;
      end;


    function IsChangedVariable(n: tnode; restore: TFPList): boolean;
      var
        i: longint;
      begin
        result:=true;
        if assigned(restore) and
           (n.nodetype=loadn) then
          for i:=0 to restore.count-1 do
            if (pvarinfo(restore[i])^.sym=tloadnode(n).symtableentry) and
               pvarinfo(restore[i])^.oldaddrtaken and
               not pvarinfo(restore[i])^.sym.addr_taken then
              exit;
        result:=false;
      end;

end.

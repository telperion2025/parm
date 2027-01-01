{
    Replaces calls by inline code

    Copyright (c) 1998-2026 by Florian Klaempfl and others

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

unit optcall;

{$i fpcdefs.inc}

{ $define EXTDEBUG_INLINE}

  interface

    uses
      node;

    procedure do_optinline(var rootnode : tnode;out changed: boolean);

  implementation

    uses
      cclasses,
      globtype,verbose,globals,
      defutil,defcmp,
      symconst,symtype,symdef,symsym,
      parabase,paramgr,
      procinfo,
      nutils,
      fmodule,
      pass_1,
      compinnr,cpubase,
      nbas,ncal,ncnv,ninl,nmem,nld;

    { this procedure removes the user code flag because it prevents optimizations }
    function removeusercodeflag(var n : tnode; arg : pointer) : foreachnoderesult;
      begin
        result:=fen_false;
        if nf_usercode_entry in n.flags then
          begin
            exclude(n.flags,nf_usercode_entry);
            result:=fen_norecurse_true;
          end;
      end;


    function setinlinelevel(var n:tnode; arg:pointer):foreachnoderesult;
      begin
        if n.nodetype=calln then
          tcallnode(n).inlinelevel:=PtrUInt(arg);
        result:=fen_false;
      end;


    { reference symbols that are imported from another unit }
    function importglobalsyms(var n:tnode; arg:pointer):foreachnoderesult;
      var
        sym : tsym;
      begin
        result:=fen_false;
        if n.nodetype=loadn then
          begin
            sym:=tloadnode(n).symtableentry;
            if sym.typ=staticvarsym then
              begin
                if FindUnitSymtable(tloadnode(n).symtable).moduleid<>current_module.moduleid then
                  current_module.addimportedsym(sym);
              end
            else if (sym.typ=constsym) and (tconstsym(sym).consttyp in [constwresourcestring,constresourcestring]) then
              begin
                if tloadnode(n).symtableentry.owner.moduleid<>current_module.moduleid then
                  current_module.addimportedsym(sym);
              end;
          end
        else if (n.nodetype=calln) then
          begin
            if (assigned(tcallnode(n).procdefinition)) and
               (tcallnode(n).procdefinition.typ=procdef) and
               (findunitsymtable(tcallnode(n).procdefinition.owner).moduleid<>current_module.moduleid) then
              current_module.addimportedsym(tprocdef(tcallnode(n).procdefinition).procsym);
          end;
      end;


    function redoalinaparams(var n: tnode; arg: pointer): foreachnoderesult;
      begin
        result:=fen_false;
        if n.nodetype=calln then
          begin
            { re-init varargs paraloc that may have been invalidated by inlining }
            if assigned(tcallnode(n).varargsparas) then
              paramanager.create_varargs_paraloc_info(tcallnode(n).procdefinition,callerside,tcallnode(n).varargsparas);
            tcallnode(n).order_parameters;
          end;
      end;


    function doinline(var _n: tnode; arg: pointer): foreachnoderesult;
      var
        n,
        body : tnode;
        para : tcallparanode;
        inlineblock,
        inlinecleanupblock : tblocknode;
        callnode: tcallnode;
        oldfilepos : tfileposinfo;
      begin
        result:=fen_false;
        if not(_n.nodetype=calln) or not(po_inline in tcallnode(_n).procdefinition.procoptions) then
          exit;
        callnode:=tcallnode(_n);

        if not(callnode.doinlining) then
          begin
            if not(po_compilerproc in callnode.procdefinition.procoptions) then
              MessagePos1(callnode.fileinfo,cg_n_no_inline,tprocdef(callnode.procdefinition).customprocname([pno_proctypeoption, pno_paranames,pno_ownername, pno_noclassmarker, pno_prettynames]));
            exit;
          end;

        if not(assigned(tprocdef(callnode.procdefinition).inlininginfo) and
          assigned(tprocdef(callnode.procdefinition).inlininginfo^.code)) then
          internalerror(200412021);

        oldfilepos:=current_filepos;
        current_filepos:=callnode.fileinfo;

        callnode.inlinelocals:=TFPObjectList.create(true);

        { inherit flags }
        current_procinfo.flags:=current_procinfo.flags+
          ((callnode.procdefinition as tprocdef).inlininginfo^.flags*inherited_inlining_flags);

        { Create new code block for inlining }
        inlineblock:=internalstatements(callnode.inlineinitstatement);
        { make sure that valid_for_assign() returns false for this block
          (otherwise assigning values to the block will result in assigning
           values to the inlined function's result) }
        include(inlineblock.flags,nf_no_lvalue);
        inlinecleanupblock:=internalstatements(callnode.inlinecleanupstatement);

        if assigned(callnode.callinitblock) then
          addstatement(callnode.inlineinitstatement,callnode.callinitblock.getcopy);

        { replace complex parameters with temps }
        callnode.createinlineparas;

        { create a copy of the body and replace parameter loads with the parameter values }
        body:=tprocdef(callnode.procdefinition).inlininginfo^.code.getcopy;
        foreachnodestatic(pm_postprocess,body,@ removeusercodeflag,nil);
        foreachnodestatic(pm_postprocess,body,@importglobalsyms,nil);
        foreachnodestatic(pm_postprocess,body,@setinlinelevel,pointer(callnode.inlinelevel+1));
        foreachnode(pm_preprocess,body,@callnode.replaceparaload,@callnode.fileinfo);

        { Concat the body and finalization parts }
        addstatement(callnode.inlineinitstatement,body);
        addstatement(callnode.inlineinitstatement,inlinecleanupblock);
        inlinecleanupblock:=nil;

        if assigned(callnode.callcleanupblock) then
          addstatement(callnode.inlineinitstatement,callnode.callcleanupblock.getcopy);

        { the last statement of the new inline block must return the
          location and type of the function result.
          This is not needed when the result is not used, also the tempnode is then
          already destroyed  by a tempdelete in the callcleanupblock tree }
        if not is_void(callnode.resultdef) and
           (cnf_return_value_used in callnode.callnodeflags) then
          begin
            if assigned(callnode.funcretnode) then
              addstatement(callnode.inlineinitstatement,callnode.funcretnode.getcopy)
            else
              begin
                para:=tcallparanode(callnode.left);
                while assigned(para) do
                  begin
                    if (vo_is_hidden_para in para.parasym.varoptions) and
                       (vo_is_funcret in para.parasym.varoptions) then
                      begin
                        addstatement(callnode.inlineinitstatement,para.left.getcopy);
                        break;
                      end;
                    para:=tcallparanode(para.right);
                  end;
              end;
          end;

        typecheckpass(tnode(inlineblock));
        doinlinesimplify(tnode(inlineblock));
        firstpass(tnode(inlineblock));
        _n:=inlineblock;

        { if the function result is used then verify that the blocknode
          returns the same result type as the original callnode }
        if (cnf_return_value_used in callnode.callnodeflags) and
           not(equal_defs(_n.resultdef,callnode.resultdef)) then
          internalerror(200709171);

        { free the temps for the locals }
        callnode.inlinelocals.free;
        callnode.inlinelocals:=nil;
        callnode.inlineinitstatement:=nil;
        callnode.inlinecleanupstatement:=nil;

        n:=callnode.optimize_funcret_assignment(inlineblock);
        if assigned(n) then
          begin
            inlineblock.free;
            inlineblock:=nil;
            _n:=n;
          end;

        { the inlined block takes the place of the call node, so it has to
          inherit its currency scaling state: without it, the enclosing
          taddnode sees an operand that is no longer marked as scaled and
          taddnode.do_currency_corrections applies the 10000 scalar a second
          time }
        if (cnf_return_value_used in callnode.callnodeflags) and
           (nf_is_currency in callnode.flags) then
          include(_n.flags,nf_is_currency);

        PBoolean(arg)^:=true;
        current_filepos:=oldfilepos;

{$ifdef EXTDEBUG_INLINE}
        writeln;
        writeln('**************************************************************************************************************');
        writeln('************************** Inlined ',tprocdef(callnode.procdefinition).mangledname,'**************************');
        writeln('**************************************************************************************************************');
{$endif EXTDEBUG_INLINE}
      end;


{$ifndef llvm}
{*****************************************************************************
                      Expressions of inlined functions
*****************************************************************************}

    { The code of an inlined function that only calculates an expression is

        create temp for the result and for x
        x:=a[i];
        result:=x shr 3;
        result

      Other optimizations and the code generator cannot look into such blocks,
      so replace them by the expression itself: a[i] shr 3 }

    const
      maxinlinetemps = 12;

    type
      tinlinetemp = record
        info: ptempinfo;
        assign: tassignmentnode;
        usecount: longint;
      end;

      tinlineblock = object
        temps: array[0..maxinlinetemps-1] of tinlinetemp;
        tempcount: longint;
        { values available up to now }
        valuecount: longint;
        order: array[0..maxinlinetemps-1] of longint;
        { statement with the result of the block }
        last: tstatementnode;
        possible: boolean;
        function find(info: ptempinfo): longint;
        function check(n: tnode): boolean;
        procedure collect(block: tblocknode; toplevel: boolean);
        procedure replace(var n: tnode);
      end;
      pinlineblock = ^tinlineblock;


    { values of these types are always handled as a whole }
    function is_simple_type(def: tdef): boolean;
      begin
        result:=
          (is_integer(def) and (def.size<=sizeof(aint))) or
{$if defined(aarch64) or defined(x86_64) or defined(wasm)}
          (is_single(def) or is_double(def)) or
{$endif}
          (def.typ=enumdef) or
          is_char(def) or
          is_widechar(def) or
          ((def.typ=pointerdef) and
           (def.size=voidpointertype.size));
      end;


    { does calculating the value have no effect on anything else, and does nothing
      depend on when it is calculated, unless variables are changed? }
    function checkinlinevalue(var n: tnode; arg: pointer): foreachnoderesult;
      var
        i: longint;
      begin
        result:=fen_false;
        case n.nodetype of
          addn,subn,muln,andn,orn,xorn,shln,shrn,notn,unaryminusn,
          ordconstn,realconstn,pointerconstn,niln,
          derefn,callparan:
            { parts of short evaluated expressions might not be calculated }
            if (n.nodetype in [andn,orn]) and
               is_boolean(n.resultdef) then
              pinlineblock(arg)^.possible:=false;
          typeconvn:
            if not is_simple_type(n.resultdef) and
               not(n.resultdef.typ in [arraydef,recorddef,objectdef]) then
              pinlineblock(arg)^.possible:=false;
          subscriptn:
            if vo_volatile in tsubscriptnode(n).vs.varoptions then
              pinlineblock(arg)^.possible:=false;
          vecn:
            if tvecnode(n).left.resultdef.typ=variantdef then
              pinlineblock(arg)^.possible:=false;
          loadn:
            if not(tloadnode(n).symtableentry.typ in [localvarsym,paravarsym,staticvarsym,constsym]) or
               ((tloadnode(n).symtableentry.typ<>constsym) and
                (vo_volatile in tabstractvarsym(tloadnode(n).symtableentry).varoptions)) then
              pinlineblock(arg)^.possible:=false;
          inlinen:
            if not(tinlinenode(n).inlinenumber in [in_ror_x,in_ror_x_y,in_rol_x,in_rol_x_y,
              in_sar_x,in_sar_x_y,in_abs_long,in_abs_real,in_sqr_real,in_sqrt_real,in_length_x,in_ord_x]) then
              pinlineblock(arg)^.possible:=false;
          temprefn:
            begin
              i:=pinlineblock(arg)^.find(ttemprefnode(n).tempinfo);
              if i>=0 then
                if assigned(pinlineblock(arg)^.temps[i].assign) then
                  inc(pinlineblock(arg)^.temps[i].usecount)
                else
                  pinlineblock(arg)^.possible:=false;
            end;
          else
            pinlineblock(arg)^.possible:=false;
        end;
        if (n.flags*[nf_write,nf_modify,nf_address_taken,nf_is_currency]<>[]) then
          pinlineblock(arg)^.possible:=false;
        if not pinlineblock(arg)^.possible then
          result:=fen_norecurse_true;
      end;


    function replaceinlinevalue(var n: tnode; arg: pointer): foreachnoderesult;
      begin
        result:=fen_false;
        if n.nodetype=temprefn then
          pinlineblock(arg)^.replace(n);
      end;


    function tinlineblock.find(info: ptempinfo): longint;
      begin
        for find:=0 to tempcount-1 do
          if temps[find].info=info then
            exit;
        find:=-1;
      end;


    function tinlineblock.check(n: tnode): boolean;
      begin
        foreachnodestatic(pm_postprocess,n,@checkinlinevalue,@self);
        check:=possible;
      end;


    procedure tinlineblock.collect(block: tblocknode; toplevel: boolean);
      var
        st: tstatementnode;
        n: tnode;
        i: longint;
      begin
        st:=tstatementnode(block.left);
        while possible and assigned(st) do
          begin
            n:=st.left;
            if assigned(n) then
              case n.nodetype of
                nothingn:
                  ;
                blockn:
                  if is_void(n.resultdef) then
                    collect(tblocknode(n),false)
                  else
                    possible:=false;
                tempcreaten:
                  if (tempcount<maxinlinetemps) and
                     is_simple_type(ttempcreatenode(n).tempinfo^.typedef) and
                     (ttempcreatenode(n).size=ttempcreatenode(n).tempinfo^.typedef.size) and
                     not assigned(ttempcreatenode(n).ftemplvalue) and
                     not assigned(ttempcreatenode(n).tempinfo^.tempinitcode) and
                     not assigned(ttempcreatenode(n).tempinfo^.withnode) and
                     (ttempcreatenode(n).tempflags*[ti_addr_taken,ti_reference]=[]) then
                    begin
                      fillchar(temps[tempcount],sizeof(temps[tempcount]),0);
                      temps[tempcount].info:=ttempcreatenode(n).tempinfo;
                      inc(tempcount);
                    end
                  else
                    possible:=false;
                tempdeleten:
                  if find(ttempdeletenode(n).tempinfo)<0 then
                    possible:=false;
                assignn:
                  begin
                    possible:=false;
                    n:=tassignmentnode(n).left;
                    while (n.nodetype=typeconvn) and
                          is_integer(n.resultdef) and
                          is_integer(ttypeconvnode(n).left.resultdef) and
                          (n.resultdef.size=ttypeconvnode(n).left.resultdef.size) and
                          (is_signed(n.resultdef)=is_signed(ttypeconvnode(n).left.resultdef)) do
                      n:=ttypeconvnode(n).left;
                    if n.nodetype<>temprefn then
                      exit;
                    i:=find(ttemprefnode(n).tempinfo);
                    if (i<0) or
                       assigned(temps[i].assign) or
                       not equal_defs(n.resultdef,temps[i].info^.typedef) or
                       (tassignmentnode(st.left).assigntype<>at_normal) then
                      exit;
                    n:=tassignmentnode(st.left).right;
                    if not is_simple_type(n.resultdef) or
                       (n.resultdef.size<>temps[i].info^.typedef.size) or
                       ((n.resultdef.typ=floatdef)<>(temps[i].info^.typedef.typ=floatdef)) or
                       (is_signed(n.resultdef)<>is_signed(temps[i].info^.typedef)) then
                      exit;
                    possible:=true;
                    if check(n) then
                      begin
                        temps[i].assign:=tassignmentnode(st.left);
                        order[valuecount]:=i;
                        inc(valuecount);
                      end;
                  end;
                else
                  if toplevel and
                     not assigned(st.right) and
                     is_simple_type(n.resultdef) and
                     check(n) then
                    last:=st
                  else
                    possible:=false;
              end;
            st:=tstatementnode(st.right);
          end;
      end;


    procedure tinlineblock.replace(var n: tnode);
      var
        i: longint;
        hp: tnode;
      begin
        i:=find(ttemprefnode(n).tempinfo);
        if i<0 then
          exit;
        hp:=temps[i].assign.right;
        if temps[i].usecount=1 then
          temps[i].assign.right:=nil
        else
          hp:=hp.getcopy;
        if not equal_defs(hp.resultdef,n.resultdef) then
          hp:=ctypeconvnode.create_internal(hp,n.resultdef);
        n.free;
        n:=hp;
      end;


    { is it cheaper to calculate the value again than to keep it? }
    function is_trivial_value(n: tnode): boolean;
      begin
        while (n.nodetype=typeconvn) and
              (ttypeconvnode(n).left.resultdef.size=n.resultdef.size) do
          n:=ttypeconvnode(n).left;
        result:=
          is_constnode(n) or
          ((n.nodetype=loadn) and
           (tloadnode(n).symtableentry.typ in [localvarsym,paravarsym]) and
           not assigned(tloadnode(n).left) and
           tabstractvarsym(tloadnode(n).symtableentry).is_regvar(false));
      end;


    { the messages were already written for the inlined function }
    function nomessages(var n: tnode; arg: pointer): foreachnoderesult;
      begin
        n.verbosity:=n.verbosity and not(V_Warning or V_Note or V_Hint);
        result:=fen_false;
      end;


    function inlineexpression(var n: tnode; arg: pointer): foreachnoderesult;
      var
        info: tinlineblock;
        i: longint;
        hp: tnode;
        isused: boolean;
      begin
        result:=fen_false;
        if (n.nodetype<>blockn) or
           not assigned(n.resultdef) or
           not is_simple_type(n.resultdef) or
           not assigned(tblocknode(n).left) or
           (n.flags*[nf_write,nf_modify,nf_address_taken,nf_is_currency]<>[]) then
          exit;
        info.tempcount:=0;
        info.valuecount:=0;
        info.last:=nil;
        info.possible:=true;
        info.collect(tblocknode(n),true);
        if not info.possible or
           not assigned(info.last) or
           (info.last.left.resultdef.size<>n.resultdef.size) then
          exit;
        for i:=0 to info.tempcount-1 do
          if not assigned(info.temps[i].assign) or
             ((info.temps[i].usecount<>1) and
              not is_trivial_value(info.temps[i].assign.right)) then
            exit;
        { the block isn't a variable, so its replacement may not be one }
        hp:=info.last.left;
        repeat
          isused:=false;
          while hp.nodetype=typeconvn do
            hp:=ttypeconvnode(hp).left;
          if hp.nodetype=temprefn then
            begin
              i:=info.find(ttemprefnode(hp).tempinfo);
              if i>=0 then
                begin
                  hp:=info.temps[i].assign.right;
                  isused:=true;
                end;
            end;
        until not isused;
        if hp.nodetype in [loadn,temprefn,vecn,subscriptn,derefn] then
          exit;
        { each value may only refer to the ones before it }
        for i:=0 to info.valuecount-1 do
          foreachnodestatic(pm_postprocess,info.temps[info.order[i]].assign.right,@replaceinlinevalue,@info);
        foreachnodestatic(pm_postprocess,info.last.left,@replaceinlinevalue,@info);
        hp:=info.last.left;
        info.last.left:=nil;
        if not equal_defs(hp.resultdef,n.resultdef) then
          hp:=ctypeconvnode.create_internal(hp,n.resultdef);
        n.free;
        n:=hp;
        node_reset_flags(n,[],[tnf_pass1_done]);
        foreachnodestatic(n,@nomessages,nil);
        do_firstpass(n);
        pboolean(arg)^:=true;
      end;


    procedure UseInlinedExpressions(var n: tnode);
      var
        changed: boolean;
      begin
        changed:=false;
        { inner blocks first }
        foreachnodestatic(pm_preprocess,n,@inlineexpression,@changed);
      end;
{$endif llvm}


    procedure do_optinline(var rootnode: tnode;out changed: boolean);
      begin
        changed:=false;
{$ifdef EXTDEBUG_INLINE}
        writeln('************************ Tree before inlining ******************************');
        printnode(rootnode);
        writeln('****************************************************************************');
{$endif EXTDEBUG_INLINE}
        foreachnodestatic(pm_postprocess, rootnode, @doinline, @changed);
        if changed then
          begin
            doinlinesimplify(rootnode);
            { after inlining, call nodes in the tree may have parameters
              whose subtrees now contain additional calls (e.g. fpc_shortstr_sint
              from an inlined str() call). The parent call nodes need their
              parameter analysis redone to recalculate parameter ordering and
              stack tainting info, otherwise parameters may be evaluated in the
              wrong order corrupting already pushed stack parameters }
            foreachnodestatic(pm_postprocess,rootnode,@redoalinaparams,nil);
{$ifndef llvm}
            if cs_opt_level3 in current_settings.optimizerswitches then
              UseInlinedExpressions(rootnode);
{$endif llvm}
{$ifdef EXTDEBUG_INLINE}
            writeln('************************ Tree after inlining ******************************');
            printnode(rootnode);
            writeln('****************************************************************************');
{$endif EXTDEBUG_INLINE}
          end;
      end;

end.


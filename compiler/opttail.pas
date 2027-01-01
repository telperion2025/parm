{
    Tail recursion optimization

    Copyright (c) 2006 by Florian Klaempfl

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
unit opttail;

{$i fpcdefs.inc}

  interface

    uses
      symdef,node;

    procedure do_opttail(var n : tnode;p : tprocdef);

  implementation

    uses
      globtype,globals,constexp,cclasses,
      symconst,symbase,symtype,symsym,
      defcmp,defutil,
      nutils,nbas,nflw,ncal,nld,ncnv,nmem,nadd,ncon,ninl,compinnr,
      pass_1,
      procinfo,
      paramgr,
      optreturn;

    { A function that adds something to the result of the recursive call

        result:=x+f(y);

      isn't tail recursive, but the additions can be done in any order, so the
      sum can be collected in a variable:

          sum:=0;
        start:
          ...
          sum:=sum+x;
          parameter:=y;
          goto start;
          ...
          result:=result+sum;

      The same is possible with multiplications. }
    type
      paccumulator = ^taccumulator;
      taccumulator = record
        { is it allowed in this function? }
        possible: boolean;
        { the function doesn't change anything except for its own variables }
        readonly: boolean;
        { addn, muln or nothingn if nothing has been found yet }
        op: tnodetype;
        def: tdef;
        temp: ttempcreatenode;
        funcretsym: tsym;
        ressize: asizeint;
      end;


    { expressions that have the same value before and after the recursive call }
    function is_not_simple(var n: tnode; arg: pointer): foreachnoderesult;
      begin
        result:=fen_false;
        case n.nodetype of
          ordconstn,
          typeconvn,
          addn,subn,muln:
            ;
          loadn:
            if not(tloadnode(n).symtableentry.typ in [localvarsym,paravarsym]) or
               assigned(tloadnode(n).left) then
              result:=fen_norecurse_true;
          else
            result:=fen_norecurse_true;
        end;
      end;


    function is_call(var n: tnode; arg: pointer): foreachnoderesult;
      begin
        if n.nodetype=calln then
          result:=fen_norecurse_true
        else
          result:=fen_false;
      end;


    { can the node change something other than the variables of the function p? }
    function may_change_memory(var n: tnode; arg: pointer): foreachnoderesult;

      function is_own_variable(n: tnode): boolean;
        begin
          while (n.nodetype=typeconvn) and
                (ttypeconvnode(n).convtype in [tc_equal,tc_int_2_int]) do
            n:=ttypeconvnode(n).left;
          result:=(n.nodetype=temprefn) or
            ((n.nodetype=loadn) and
             (tloadnode(n).symtableentry.typ in [localvarsym,paravarsym]) and
             not assigned(tloadnode(n).left));
        end;

      begin
        result:=fen_false;
        case n.nodetype of
          blockn,statementn,nothingn,ifn,whilerepeatn,forn,casen,exitn,breakn,continuen,
          tempcreaten,temprefn,tempdeleten,
          ordconstn,pointerconstn,niln,loadn,typeconvn,callparan,
          derefn,subscriptn,vecn,
          addn,subn,muln,divn,modn,andn,orn,xorn,notn,unaryminusn,shln,shrn,
          equaln,unequaln,ltn,lten,gtn,gten:
            ;
          calln:
            if tcallnode(n).procdefinition<>tdef(arg) then
              result:=fen_norecurse_true;
          assignn:
            if not is_own_variable(tassignmentnode(n).left) then
              result:=fen_norecurse_true;
          inlinen:
            case tinlinenode(n).inlinenumber of
              in_inc_x,in_dec_x:
                if not is_own_variable(tcallparanode(tinlinenode(n).left).left) then
                  result:=fen_norecurse_true;
              in_ord_x,in_succ_x,in_pred_x,in_lo_word,in_hi_word,in_lo_long,in_hi_long:
                ;
              else
                result:=fen_norecurse_true;
            end;
          else
            result:=fen_norecurse_true;
        end;
      end;


    { calculates with the sum or product, overflows don't matter }
    function accumulate(const acc: taccumulator; dest: tnode; destdef: tdef; value: tnode): tnode;
      var
        oldswitches: tlocalswitches;
      begin
        oldswitches:=current_settings.localswitches;
        current_settings.localswitches:=oldswitches-[cs_check_overflow,cs_check_range];
        result:=cassignmentnode.create_internal(dest,
          ctypeconvnode.create_internal(
            caddnode.create_internal(acc.op,
              ctemprefnode.create(acc.temp),
              ctypeconvnode.create_internal(value,acc.def)),
            destdef));
        do_firstpass(result);
        current_settings.localswitches:=oldswitches;
      end;


    function add_before_exit(var n: tnode; arg: pointer): foreachnoderesult;
      var
        acc: paccumulator;
        statements: tstatementnode;
        block: tnode;
      begin
        result:=fen_false;
        if n.nodetype<>exitn then
          exit;
        acc:=paccumulator(arg);
        block:=internalstatements(statements);
        addstatement(statements,accumulate(acc^,
          cloadnode.create(acc^.funcretsym,acc^.funcretsym.owner),
          tabstractvarsym(acc^.funcretsym).vardef,
          cloadnode.create(acc^.funcretsym,acc^.funcretsym.owner)));
        addstatement(statements,n);
        n:=block;
        do_firstpass(n);
        result:=fen_norecurse_true;
      end;


    { n assigns a value to the result: add the sum to it }
    procedure add_to_return(var n: tnode; const acc: taccumulator);
      var
        oldnode: tassignmentnode;
      begin
        oldnode:=tassignmentnode(n);
        n:=accumulate(acc,
          cloadnode.create(acc.funcretsym,acc.funcretsym.owner),
          tabstractvarsym(acc.funcretsym).vardef,
          oldnode.right);
        oldnode.right:=nil;
        oldnode.free;
      end;


    { can the address of a variable be used by the recursive call? }
    function has_shared_variables(st: tsymtable): boolean;
      var
        i: longint;
        sym: tsym;
      begin
        result:=true;
        for i:=0 to st.symlist.count-1 do
          begin
            sym:=tsym(st.symlist[i]);
            if (sym.typ in [localvarsym,paravarsym]) and
               (tabstractvarsym(sym).addr_taken or
                tabstractvarsym(sym).different_scope or
                is_managed_type(tabstractvarsym(sym).vardef) or
                ((sym.typ=paravarsym) and
                 not(tparavarsym(sym).varspez in [vs_value,vs_const]))) then
              exit;
          end;
        result:=false;
      end;

    function is_no_temp_cleanup(var n: tnode; arg: pointer): foreachnoderesult;
      begin
        if n.nodetype in [tempdeleten,blockn,statementn,temprefn,nothingn] then
          result:=fen_false
        else
          result:=fen_norecurse_true;
      end;


    procedure do_opttail(var n : tnode;p : tprocdef);

      var
        labelnode : tlabelnode;
        acc : taccumulator;

      { n is a statement; tail is true if nothing is executed after it }
      function find_and_replace_tailcalls(var n : tnode;tail : boolean) : boolean;

        var
          usedcallnode : tcallnode;
          splitcall : tnode;

        function has_copyback_paras(call: tcallnode): boolean;
          var
            n: tcallparanode;
          begin
            n:=tcallparanode(call.left);
            result:=false;
            while assigned(n) do
              begin
                if assigned(n.fparacopyback) then
                  begin
                    result:=true;
                    exit;
                  end;
                n:=tcallparanode(n.right);
              end;
          end;

        { Every call makes its own copy of an open array that is passed by value.
          It can only be left out if the array is (a part of) the copy that this
          call made for the same parameter, because that isn't used afterwards }
        function needs_array_copy(call: tcallnode): boolean;
          var
            para: tcallparanode;
            hp: tnode;
          begin
            result:=true;
            para:=tcallparanode(call.left);
            while assigned(para) do
              begin
                if (para.parasym.varspez=vs_value) and
                   (is_open_array(para.parasym.vardef) or
                    is_array_of_const(para.parasym.vardef)) then
                  begin
                    hp:=para.left;
                    { the type of a slice is the one of its elements }
                    while ((hp.nodetype=vecn) and
                           (tvecnode(hp).left.resultdef.typ=arraydef) and
                           not is_dynamic_array(tvecnode(hp).left.resultdef)) or
                          ((hp.nodetype=typeconvn) and
                           (ttypeconvnode(hp).convtype in [tc_equal,tc_elem_2_openarray])) do
                      hp:=tunarynode(hp).left;
                    if (hp.nodetype<>loadn) or
                       (tloadnode(hp).symtableentry<>para.parasym) then
                      exit;
                  end;
                para:=tcallparanode(para.right);
              end;
            result:=false;
          end;

        function is_optimizable_recursivecall(n : tnode) : boolean;
          begin
            result:=
              (n.nodetype=calln) and
              (tcallnode(n).procdefinition=p) and
              (not assigned(tcallnode(n).methodpointer)) and
              (not has_copyback_paras(tcallnode(n))) and
              (not needs_array_copy(tcallnode(n))) and
              { the cleanup is skipped by the jump, so it may only release
                temps, but not e.g. the copy of a value parameter made by
                the caller }
              not(foreachnodestatic(tnode(tcallnode(n).callcleanupblock),@is_no_temp_cleanup,nil));
            if result then
              usedcallnode:=tcallnode(n)
            else
              { obsolete type cast? }
              result:=((n.nodetype=typeconvn) and (ttypeconvnode(n).convtype=tc_equal) and is_optimizable_recursivecall(ttypeconvnode(n).left));
          end;

        function is_resultassignment(n : tnode) : boolean;
          begin
            result:=((n.nodetype=loadn) and (tloadnode(n).symtableentry=p.funcretsym)) or
              ((n.nodetype=typeconvn) and (ttypeconvnode(n).convtype=tc_equal) and is_resultassignment(ttypeconvnode(n).left));
          end;

        { looks for a recursive call in the sum or product n that can be made
          after everything else has been calculated }
        function find_call_in_expression(var n : tnode;op : tnodetype) : pnode;
          { is the value of the other operand the same after the recursive call? }
          function independent(other : tnode) : boolean;
            begin
              result:=acc.readonly or
                not foreachnodestatic(other,@is_not_simple,nil);
            end;

          begin
            result:=nil;
            if is_optimizable_recursivecall(n) then
              begin
                result:=@n;
                exit;
              end;
            usedcallnode:=nil;
            if not is_integer(n.resultdef) or
               (n.resultdef.size<acc.ressize) or
               (n.localswitches*[cs_check_overflow,cs_check_range]<>[]) then
              exit;
            if n.nodetype=typeconvn then
              begin
                if (ttypeconvnode(n).convtype in [tc_equal,tc_int_2_int]) and
                   is_integer(ttypeconvnode(n).left.resultdef) then
                  result:=find_call_in_expression(ttypeconvnode(n).left,op);
              end
            else if n.nodetype=op then
              begin
                { If only one operand contains a call, the code generator
                  calculates that one first. The language doesn't define an
                  order, but don't change it }
                if independent(tbinarynode(n).left) or
                   foreachnodestatic(tbinarynode(n).left,@is_call,nil) then
                  result:=find_call_in_expression(tbinarynode(n).right,op);
                if not assigned(result) and
                   independent(tbinarynode(n).right) then
                  result:=find_call_in_expression(tbinarynode(n).left,op);
              end
            else if (n.nodetype=subn) and
               (op=addn) and
               independent(tbinarynode(n).right) then
              result:=find_call_in_expression(tbinarynode(n).left,op);
          end;

        { If the expression that is assigned to the result contains the recursive
          call, returns the statement that adds the rest of it to the sum }
        function split_expression(var n : tnode) : tnode;
          var
            callnode : pnode;
            op : tnodetype;
            replacement : tnode;
          begin
            result:=nil;
            if not acc.possible then
              exit;
            op:=addn;
            callnode:=nil;
            if acc.op in [addn,nothingn] then
              callnode:=find_call_in_expression(n,addn);
            if not assigned(callnode) and
               (acc.op in [muln,nothingn]) then
              begin
                op:=muln;
                callnode:=find_call_in_expression(n,muln);
              end;
            if not assigned(callnode) then
              exit;
            if not assigned(acc.temp) then
              begin
                acc.op:=op;
                acc.temp:=ctempcreatenode.create(acc.def,acc.def.size,tt_persistent,true);
              end;
            { the call is still needed for its parameters }
            replacement:=cordconstnode.create(ord(op=muln),callnode^.resultdef,false);
            do_firstpass(replacement);
            splitcall:=callnode^;
            callnode^:=replacement;
            result:=accumulate(acc,ctemprefnode.create(acc.temp),acc.def,n);
            n:=nil;
          end;

        var
          calcnodes,
          copynodes,
          accnode,
          hp : tnode;
          next : tnode;
          nodes,
          calcstatements,
          copystatements : tstatementnode;
          paranode : tcallparanode;
          tempnode : ttempcreatenode;
          loadnode : tloadnode;
          oldnodetree : tnode;
          useaddr : boolean;
        begin
          { no tail call found and replaced so far }
          result:=false;
          if n=nil then
            exit;
          usedcallnode:=nil;
          splitcall:=nil;
          accnode:=nil;
          case n.nodetype of
            statementn:
              begin
                hp:=n;
                while assigned(hp) do
                  begin
                    next:=tstatementnode(hp).right;
                    { avoid short bool eval here }
                    if assigned(next) then
                      { "exit" may follow }
                      result:=find_and_replace_tailcalls(tstatementnode(hp).left,
                        assigned(tstatementnode(next).left) and
                        (tstatementnode(next).left.nodetype=exitn)) or result
                    else
                      result:=find_and_replace_tailcalls(tstatementnode(hp).left,tail) or result;
                    hp:=next;
                  end;
              end;
            ifn:
              begin
                result:=find_and_replace_tailcalls(tifnode(n).right,tail);
                { avoid short bool eval here }
                result:=find_and_replace_tailcalls(tifnode(n).t1,tail) or result;
              end;
            calln,
            assignn:
              begin
                if not tail then
                  exit;
                if (n.nodetype=assignn) and
                   is_resultassignment(tbinarynode(n).left) and
                   not is_optimizable_recursivecall(tbinarynode(n).right) then
                  begin
                    accnode:=split_expression(tbinarynode(n).right);
                    { the assignment is only used to free the call afterwards }
                    if assigned(accnode) then
                      tbinarynode(n).right:=splitcall;
                  end;
                if ((n.nodetype=calln) and is_optimizable_recursivecall(n) and is_void(n.resultdef)) or
                   ((n.nodetype=assignn) and is_resultassignment(tbinarynode(n).left) and
                   is_optimizable_recursivecall(tbinarynode(n).right)) then
                  begin
                    { found one! }
                    {
                    writeln('tail recursion optimization for ',p.mangledname);
                    printnode(output,n);
                    }
                    { create assignments for all parameters }

                    { this is hairy to do because one parameter could be used to calculate another one, so
                      assign them first to temps and then add them }

                    calcnodes:=internalstatements(calcstatements);
                    copynodes:=internalstatements(copystatements);
                    paranode:=tcallparanode(usedcallnode.left);
                    while assigned(paranode) do
                      begin
                        if assigned(paranode.fparainit) then
                          begin
                            addstatement(calcstatements,paranode.fparainit);
                            paranode.fparainit:=nil;
                          end;
                        useaddr:=(paranode.parasym.varspez in [vs_var,vs_constref]) or
                          ((paranode.parasym.varspez=vs_const) and
                          paramanager.push_addr_param(paranode.parasym.varspez,paranode.parasym.vardef,p.proccalloption)) or
                          { see needs_array_copy }
                          ((paranode.parasym.varspez=vs_value) and
                          is_open_array(paranode.parasym.vardef));
                        if useaddr then
                          begin
                            tempnode:=ctempcreatenode.create(voidpointertype,voidpointertype.size,tt_persistent,true);
                            addstatement(calcstatements,tempnode);
                            addstatement(calcstatements,
                              cassignmentnode.create(
                                ctemprefnode.create(tempnode),
                                caddrnode.create_internal(paranode.left)
                                ));
                          end
                        else
                          begin
                            tempnode:=ctempcreatenode.create(paranode.left.resultdef,paranode.left.resultdef.size,tt_persistent,true);
                            addstatement(calcstatements,tempnode);
                            addstatement(calcstatements,
                              cassignmentnode.create_internal(
                                ctemprefnode.create(tempnode),
                                paranode.left
                                ));
                          end;

                        { "cast" away const varspezs }
                        loadnode:=cloadnode.create(paranode.parasym,paranode.parasym.owner);
                        include(tloadnode(loadnode).loadnodeflags,loadnf_isinternal_ignoreconst);

                        { load the address of the symbol instead of symbol }
                        if useaddr then
                          include(tloadnode(loadnode).loadnodeflags,loadnf_load_addr);
                        addstatement(copystatements,
                          cassignmentnode.create_internal(
                            loadnode,
                            ctemprefnode.create(tempnode)
                            ));
                        addstatement(copystatements,ctempdeletenode.create_normal_temp(tempnode));

                        { reused }
                        paranode.left:=nil;
                        paranode:=tcallparanode(paranode.right);
                      end;

                    oldnodetree:=n;
                    n:=internalstatements(nodes);

                    if assigned(usedcallnode.callinitblock) then
                      begin
                        addstatement(nodes,usedcallnode.callinitblock);
                        usedcallnode.callinitblock:=nil;
                      end;

                    if assigned(accnode) then
                      addstatement(nodes,accnode);
                    addstatement(nodes,calcnodes);
                    addstatement(nodes,copynodes);

                    { create goto }
{$ifdef wasm}
                    { WebAssembly has no goto. The call isn't part of a loop, so this
                      continues with the loop around the whole routine }
                    addstatement(nodes,ccontinuenode.create);
{$else wasm}
                    addstatement(nodes,cgotonode.create(labelnode.labsym));
{$endif wasm}

                    if assigned(usedcallnode.callcleanupblock) then
                      begin
                        { callcleanupblock should contain only temp. node clean up }
                        checktreenodetypes(usedcallnode.callcleanupblock,
                          [tempdeleten,blockn,statementn,temprefn,nothingn]);
                        addstatement(nodes,usedcallnode.callcleanupblock);
                        usedcallnode.callcleanupblock:=nil;
                      end;

                    oldnodetree.free;
                    oldnodetree := nil;

                    do_firstpass(n);
                    result:=true;
                  end;
              end;
            blockn:
              result:=find_and_replace_tailcalls(tblocknode(n).left,tail);
            else
              ;
          end;
        end;

      var
        s : tstatementnode;
        oldnodes : tnode;
        i : longint;
        labelsym : tlabelsym;
{$ifdef wasm}
        loopnodes : tnode;
        loopstatements : tstatementnode;
{$endif wasm}
        returns : tfplist;
        addatreturns : boolean;
      begin
        { a routine's capturer is allocated and populated with captured
          parameters once at routine entry (before the label we would jump to),
          while the body reads those copies; turning a tail call into a jump
          would leave captured parameters unchanged and reuse the same capturer
          across recursive invocations for captured locals }
        if p.has_capturer then
          begin
{$ifdef debug_opttail}
        writeln('====================================================================================');
        writeln('callnode: ',p.gettypename,' tail call opt disabled because routine has a capturer');
        writeln('====================================================================================');
{$endif debug_opttail}
            exit;
          end;

        { check if the parameters actually would support tail recursion elimination }
        for i:=0 to p.paras.count-1 do
          with tparavarsym(p.paras[i]) do
            if (varspez=vs_out) or
               { parameters requiring tables are too complicated to handle
                 and slow down things anyways so a tail recursion call
                 makes no sense
               }
               is_managed_type(vardef) then
              begin
{$ifdef debug_opttail}
        writeln('====================================================================================');
        write('callnode: ',p.gettypename,' tail call opt disabled because parameter ',i,' ',realname,' ');
        if is_managed_type(vardef) then
          write('is managed ')
        else if (varspez=vs_out) then
          write('is out parameter');
        writeln;
        writeln('====================================================================================');
{$endif debug_opttail}
                exit;
              end;

{$ifdef fix_opttail}
        { check if the local parameters should prevent tail recursion elimination }
        for i:=0 to p.localst.count-1 do
          with tabstractvarsym(p.localst[i]) do
            if is_managed_type(vardef) then
              begin
{$ifdef debug_opttail}
        writeln('====================================================================================');
        writeln('callnode: ',p.gettypename,' tail call opt disabled because local ',i,' ',realname,' is managed');
        writeln('====================================================================================');
{$endif debug_opttail}
                exit;
              end;
{$endif fix_opttail}

        if not(pi_has_label in current_procinfo.flags) then
          current_procinfo.only_tail_label:=true;
        labelsym:=clabelsym.create('$opttail');
        labelnode:=clabelnode.create(cnothingnode.create,labelsym);
        fillchar(acc,sizeof(acc),0);
        acc.op:=nothingn;
{$ifndef llvm}
        if assigned(p.funcretsym) and
           (p.funcretsym.typ=localvarsym) and
           is_integer(p.returndef) and
           (p.returndef.size in [1,2,4,8]) and
           equal_defs(tabstractvarsym(p.funcretsym).vardef,p.returndef) and
           not p.is_generic and
           not current_procinfo.has_nestedprocs and
           (current_procinfo.flags*[pi_has_assembler_block,pi_uses_exceptions,pi_has_interproclabel,
             pi_is_assembler,pi_has_label,pi_needs_implicit_finally,pi_has_implicit_finally]=[]) and
           not has_shared_variables(p.localst) and
           not has_shared_variables(p.parast) then
          begin
            acc.possible:=true;
            acc.readonly:=not foreachnodestatic(n,@may_change_memory,p);
            acc.funcretsym:=p.funcretsym;
            acc.ressize:=p.returndef.size;
            case acc.ressize of
              1: acc.def:=u8inttype;
              2: acc.def:=u16inttype;
              4: acc.def:=u32inttype;
              else
                acc.def:=u64inttype;
            end;
          end;
{$endif llvm}
        if find_and_replace_tailcalls(n,true) then
          begin
{$ifdef debug_opttail}
        writeln('====================================================================================');
        writeln('Tail call optimization found:');
        writeln('====================================================================================');
        write('callnode: ',p.gettypename);
        writeln('====================================================================================');
{$endif debug_opttail}
            oldnodes:=n;
            n:=internalstatements(s);
            if assigned(acc.temp) then
              begin
                { add the sum where the result is set, if nothing is done afterwards }
                returns:=tfplist.create;
                addatreturns:=CollectReturns(oldnodes,acc.funcretsym,returns);
                if addatreturns then
                  for i:=0 to returns.count-1 do
                    add_to_return(pnode(returns[i])^,acc)
                else
                  foreachnodestatic(pm_postprocess,oldnodes,@add_before_exit,@acc);
                returns.free;
                addstatement(s,acc.temp);
                addstatement(s,cassignmentnode.create_internal(
                  ctemprefnode.create(acc.temp),
                  cordconstnode.create(ord(acc.op=muln),acc.def,false)));
              end;
{$ifdef wasm}
            labelnode.free;
            labelnode:=nil;
            loopnodes:=internalstatements(loopstatements);
            addstatement(loopstatements,oldnodes);
            addstatement(loopstatements,cbreaknode.create);
            addstatement(s,cwhilerepeatnode.create(
              cordconstnode.create(1,pasbool1type,false),loopnodes,true,false));
{$else wasm}
            addstatement(s,labelnode);
            addstatement(s,oldnodes);
{$endif wasm}
            if assigned(acc.temp) then
              begin
                if not addatreturns then
                  addstatement(s,accumulate(acc,
                    cloadnode.create(acc.funcretsym,acc.funcretsym.owner),
                    tabstractvarsym(acc.funcretsym).vardef,
                    cloadnode.create(acc.funcretsym,acc.funcretsym.owner)));
                addstatement(s,ctempdeletenode.create_normal_temp(acc.temp));
{$ifndef wasm}
                do_firstpass(n);
{$endif wasm}
              end;
{$ifdef wasm}
            do_firstpass(n);
{$endif wasm}
{$ifdef debug_opttail}
        writeln('====================================================================================');
        write('Tail call replaced by: ');
        printnode(output,n);
        writeln('====================================================================================');
        writeln;
{$endif debug_opttail}
          end
        else
          labelnode.free;
          labelnode := nil;
      end;

end.


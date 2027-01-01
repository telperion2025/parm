{
    Returning a value directly

    Copyright (c) 2027 by the PARMA developers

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
  A function with several places that set the result and return at once, like

    if c then
      exit(a);
    exit(f(b));

  keeps the result in a variable until the end. This variable exists during the
  call, so that it needs a register that has to be saved, and the call isn't the
  last instruction. If the result is only set this way, no variable is needed:
  the value is put where the caller expects it, followed by a jump behind the
  code that would load it from the variable.
}
unit optreturn;

{$i fpcdefs.inc}

  interface

    uses
      cclasses,
      symtype,
      node;

    { Collects the assignments to the result in the procedure body n after which
      the procedure is left without doing anything else, as pointers to the nodes.
      Returns true if the result isn't used in any other way. }
    function CollectReturns(var n: tnode; funcretsym: tsym; sites: tfplist): boolean;

    { n is the body of the current procedure; no code may follow its exit label }
    procedure ReturnDirectly(var n: tnode);

  implementation

    uses
      globtype,globals,systems,
      aasmdata,
      symconst,symdef,symsym,
      defcmp,defutil,
      nutils,nbas,nld,ncnv,nflw,nset,
      paramgr,
      pass_1,
      procinfo;

    type
      ploadcounter = ^tloadcounter;
      tloadcounter = record
        sym: tsym;
        count: longint;
      end;


    function countloads(var n: tnode; arg: pointer): foreachnoderesult;
      begin
        result:=fen_false;
        if (n.nodetype=loadn) and (tloadnode(n).symtableentry=ploadcounter(arg)^.sym) then
          inc(ploadcounter(arg)^.count);
      end;


    function CollectReturns(var n: tnode; funcretsym: tsym; sites: tfplist): boolean;

      { ends: the procedure is left after n without doing anything else }
      procedure collect(var n: tnode; ends: boolean);

        { the following statements until the end of the block do nothing }
        function nothingfollows(st: tstatementnode; ends: boolean): boolean;
          begin
            st:=tstatementnode(st.next);
            while assigned(st) do
              begin
                if assigned(st.statement) then
                  case st.statement.nodetype of
                    nothingn,tempdeleten:
                      ;
                    exitn:
                      exit(true);
                    else
                      exit(false);
                  end;
                st:=tstatementnode(st.next);
              end;
            result:=ends;
          end;

        function isresult(n: tnode): boolean;
          begin
            while (n.nodetype=typeconvn) and (ttypeconvnode(n).convtype=tc_equal) do
              n:=ttypeconvnode(n).left;
            result:=(n.nodetype=loadn) and (tloadnode(n).symtableentry=funcretsym);
          end;

        var
          st: tstatementnode;
          i: longint;
        begin
          if not assigned(n) then
            exit;
          case n.nodetype of
            blockn:
              begin
                st:=tstatementnode(tblocknode(n).statements);
                while assigned(st) do
                  begin
                    collect(st.left,nothingfollows(st,ends));
                    st:=tstatementnode(st.next);
                  end;
              end;
            ifn:
              begin
                collect(tifnode(n).right,ends);
                collect(tifnode(n).t1,ends);
              end;
            casen:
              begin
                for i:=0 to tcasenode(n).blocks.count-1 do
                  collect(pcaseblock(tcasenode(n).blocks[i])^.statement,ends);
                collect(tcasenode(n).elseblock,ends);
              end;
            whilerepeatn:
              collect(twhilerepeatnode(n).right,false);
            assignn:
              if ends and
                 isresult(tassignmentnode(n).left) and
                 (tassignmentnode(n).assigntype=at_normal) and
                 (tassignmentnode(n).left.resultdef.size=tassignmentnode(n).right.resultdef.size) and
                 (tassignmentnode(n).right.resultdef.typ in [orddef,enumdef,pointerdef,classrefdef,objectdef]) and
                 not is_managed_type(tassignmentnode(n).right.resultdef) then
                sites.add(@n);
            else
              ;
          end;
        end;

      var
        counter: tloadcounter;
      begin
        collect(n,true);
        counter.sym:=funcretsym;
        counter.count:=0;
        if sites.count>0 then
          foreachnodestatic(pm_postprocess,n,@countloads,@counter);
        result:=(sites.count>0) and (counter.count=sites.count);
      end;


    procedure ReturnDirectly(var n: tnode);
      var
        pd: tprocdef;
        sites: tfplist;
        exitnode: tnode;
        oldfilepos: tfileposinfo;
        i: longint;
      begin
{$if defined(aarch64) and not defined(llvm)}
        pd:=current_procinfo.procdef;
        if not(cs_opt_level2 in current_settings.optimizerswitches) or
           (target_info.system=system_aarch64_win64) or
           not assigned(pd.funcretsym) or
           not(pd.proctypeoption in [potype_function,potype_operator]) or
           not(pd.returndef.typ in [orddef,enumdef,pointerdef,classrefdef,objectdef]) or
           ((pd.returndef.typ=objectdef) and not is_class(pd.returndef)) or
           is_void(pd.returndef) or
           is_managed_type(pd.returndef) or
           pd.generate_safecall_wrapper or
           paramanager.ret_in_param(pd.returndef,pd) or
           (pd.returndef.size>sizeof(aint)) or
           (pd.funcretsym.typ<>localvarsym) or
           not tabstractvarsym(pd.funcretsym).is_regvar(false) or
           tabstractvarsym(pd.funcretsym).different_scope or
           (current_procinfo.flags*[pi_has_assembler_block,pi_is_assembler,pi_uses_exceptions,
              pi_needs_implicit_finally,pi_has_implicit_finally,pi_has_interproclabel]<>[]) then
          exit;
        sites:=tfplist.create;
        if CollectReturns(n,pd.funcretsym,sites) and
           (sites.count>1) then
          begin
            current_asmdata.getjumplabel(current_procinfo.CurrReturnLabel);
            oldfilepos:=current_filepos;
            for i:=0 to sites.count-1 do
              with tassignmentnode(pnode(sites[i])^) do
                begin
                  current_filepos:=fileinfo;
                  exitnode:=cexitnode.create(nil);
                  texitnode(exitnode).left:=right;
                  right:=nil;
                  free;
                  pnode(sites[i])^:=exitnode;
                  exitnode.resultdef:=voidtype;
                  do_firstpass(pnode(sites[i])^);
                end;
            current_filepos:=oldfilepos;
          end;
        sites.free;
{$endif defined(aarch64) and not defined(llvm)}
      end;

end.

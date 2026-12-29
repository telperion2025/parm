{
    Helper routines for the optimizer

    Copyright (c) 2007 by Florian Klaempfl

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
unit optutils;

{$i fpcdefs.inc}

  interface

    uses
      cclasses,
      node,
      globtype;

    type
      { this implementation should be really improved,
        its purpose is to find equal nodes }
      TIndexedNodeSet = class(TFPList)
        function Add(node : tnode) : boolean;
        function Includes(node : tnode) : tnode;
        function Remove(node : tnode) : boolean;
      end;

    procedure SetNodeSucessors(p,last : tnode);
    procedure PrintDFAInfo(var f : text;p : tnode);
    procedure PrintIndexedNodeSet(var f : text;s : TIndexedNodeSet);

    { determines the optinfo.defsum field for the given node
      this field contains a sum of all expressions defined by
      all child expressions reachable through p
    }
    procedure CalcDefSum(p : tnode);

    { calculates/estimates the field execution weight of optinfo }
    procedure CalcExecutionWeights(p : tnode;Initial : longint = 100);

    { determines the optinfo.defsum field for the given node
      this field contains a sum of all expressions defined by
      all child expressions reachable through p
    }
    procedure CalcUseSum(p : tnode);

    { returns true, if n is a valid node and has life info }
    function has_life_info(n : tnode) : boolean;

    { returns true, if a call or a store through a pointer or a reference in code might
      change the value of the variable or temp. v is a reference to }
    function might_change_indirectly(v,code : tnode) : boolean;

  implementation

    uses
      cutils,cdynset,
      verbose,
      optbase,
      compinnr,
      symconst,symdef,symsym,
      defutil,defcmp,
      paramgr,procinfo,
      ncal,nbas,ncnv,nflw,ninl,nld,nmem,nutils,nset,ncon;

    function TIndexedNodeSet.Add(node : tnode) : boolean;
      var
        i : Integer;
        p : tnode;
      begin
        node.allocoptinfo;
        p:=Includes(node);
        if assigned(p) then
          begin
            result:=false;
            node.optinfo^.index:=p.optinfo^.index;
          end
        else
          begin
            i:=inherited Add(node);
            node.optinfo^.index:=i;
            result:=true;
          end
      end;


    function TIndexedNodeSet.Includes(node : tnode) : tnode;
      var
        i : longint;
      begin
        for i:=0 to Count-1 do
          if tnode(List[i]).isequal(node) then
            begin
              result:=tnode(List[i]);
              exit;
            end;
        result:=nil;
      end;


    function TIndexedNodeSet.Remove(node : tnode) : boolean;
      var
        p : tnode;
      begin
        result:=false;
        p:=Includes(node);
        if assigned(p) then
          begin
            if inherited Remove(p)<>-1 then
              result:=true;
          end;
      end;


    procedure PrintIndexedNodeSet(var f : text;s : TIndexedNodeSet);
      var
        i : integer;
      begin
        for i:=0 to s.count-1 do
          begin
            writeln(f,'=============================== Node ',i,' ===============================');
            printnode(f,tnode(s[i]));
            writeln(f);
          end;
      end;


    function PrintNodeDFA(var n: tnode; arg: pointer): foreachnoderesult;
      begin
        if assigned(n.optinfo) and (not n.optinfo^.life.IsEmpty or not n.optinfo^.use.IsEmpty or not n.optinfo^.def.IsEmpty) then
          begin
            write(text(arg^),nodetype2str[n.nodetype],'(',n.fileinfo.line,',',n.fileinfo.column,') Life: ');
            n.optinfo^.life.Print(text(arg^));
            write(text(arg^),' Def: ');
            n.optinfo^.def.Print(text(arg^));
            write(text(arg^),' Use: ');
            n.optinfo^.use.Print(text(arg^));
            if assigned(n.successor) then
              write(text(arg^),' Successor: ',nodetype2str[n.successor.nodetype],'(',n.successor.fileinfo.line,',',n.successor.fileinfo.column,')')
            else
              write(text(arg^),' Successor: nil');
            write(text(arg^),' DefSum: ');
            n.optinfo^.defsum.Print(text(arg^));
            writeln(text(arg^));
          end;
        result:=fen_false;
      end;


    procedure PrintDFAInfo(var f : text;p : tnode);
      begin
        foreachnodestatic(pm_postprocess,p,@PrintNodeDFA,@f);
      end;


    type
      PBreakContinueStackNode = ^TBreakContinueStackNode;
      TBreakContinueStackNode = record
        { successor node for a break statement in the current loop }
        brk,
        { successor node for a continue statement in the current loop }
        cont : tnode;
        next : PBreakContinueStackNode;
      end;

      { implements a stack to track successor nodes for break and continue
        statements }
      TBreakContinueStack = object
        top: PBreakContinueStackNode;
        constructor Init;
        destructor Done;
        procedure Push(brk,cont : tnode);
        procedure Pop;
      end;

    const
      NullBreakContinueStackNode : TBreakContinueStackNode = (brk: nil; cont: nil; next: nil);


    constructor TBreakContinueStack.Init;
      begin
        top:=@NullBreakContinueStackNode;
      end;


    destructor TBreakContinueStack.Done;
      begin
        while top<>@NullBreakContinueStackNode do
          Pop;
      end;


    procedure TBreakContinueStack.Push(brk,cont : tnode);
      var
        n : PBreakContinueStackNode;
      begin
        new(n);
        n^.brk:=brk;
        n^.cont:=cont;
        n^.next:=top;
        top:=n;
      end;


    procedure TBreakContinueStack.Pop;
      var
        n : PBreakContinueStackNode;
      begin
        n:=top;
        top:=n^.next;
        Dispose(n);
      end;


    procedure SetNodeSucessors(p,last : tnode);
      var
        BreakContinueStack : TBreakContinueStack;
        Exitsuccessor: TNode;
      { sets the successor nodes of a node tree block
        returns the first node of the tree if it's a control flow node }
      function DoSet(p : tnode;succ : tnode) : tnode;
        var
          hp1,hp2, oldexitsuccessor: tnode;
          i : longint;
        begin
          result:=nil;
          if p=nil then
            exit;
          case p.nodetype of
            statementn:
              begin
                hp1:=p;
                result:=p;
                while assigned(hp1) do
                  begin
                    { does another statement follow? }
                    if assigned(tstatementnode(hp1).next) then
                      begin
                        hp2:=DoSet(tstatementnode(hp1).statement,tstatementnode(hp1).next);
                        if assigned(hp2) then
                          tstatementnode(hp1).successor:=hp2
                        else
                          tstatementnode(hp1).successor:=tstatementnode(hp1).next;
                      end
                    else
                      begin
                        hp2:=DoSet(tstatementnode(hp1).statement,succ);
                        if assigned(hp2) then
                          tstatementnode(hp1).successor:=hp2
                        else
                          tstatementnode(hp1).successor:=succ;
                      end;
                    hp1:=tstatementnode(hp1).next;
                  end;
              end;
            blockn:
              begin
                result:=p;
                oldexitsuccessor:=Exitsuccessor;
                if nf_block_with_exit in p.flags then
                  Exitsuccessor:=succ;
                DoSet(tblocknode(p).statements,succ);
                if assigned(tblocknode(p).statements) then
                  p.successor:=tblocknode(p).statements
                else
                  p.successor:=succ;
                Exitsuccessor:=oldexitsuccessor;
              end;
            forn:
              begin
                result:=p;
                { the successor of the last node of the for body and of continue statements is the
                  dummy loop iteration node, it allows the dfa to inject needed life information into
                  the loop }
                tfornode(p).loopiteration.free;
                tfornode(p).loopiteration:=cnothingnode.create;
                BreakContinueStack.Push(succ,tfornode(p).loopiteration);

                DoSet(tfornode(p).t2,tfornode(p).loopiteration);
                p.successor:=succ;
                BreakContinueStack.Pop;
              end;
            breakn:
              begin
                result:=p;
                p.successor:=BreakContinueStack.top^.brk;
              end;
            continuen:
              begin
                result:=p;
                p.successor:=BreakContinueStack.top^.cont;
              end;
            whilerepeatn:
              begin
                result:=p;
                twhilerepeatnode(p).loopiteration.free;
                twhilerepeatnode(p).loopiteration:=nil;
                if lnf_testatbegin in twhilerepeatnode(p).loopflags then
                  begin
                    { the condition of a while loop is evaluated at the while node, so the
                      successor of the last node of the body and of continue statements is the
                      while node itself }
                    BreakContinueStack.Push(succ,p);
                    DoSet(twhilerepeatnode(p).right,p);
                  end
                else
                  begin
                    { the condition of a repeat loop is evaluated after the body, this is represented
                      by the dummy loop iteration node: it is the successor of the last node of the body
                      and of continue statements, the repeat node itself represents the start of the body }
                    twhilerepeatnode(p).loopiteration:=cnothingnode.create;
                    BreakContinueStack.Push(succ,twhilerepeatnode(p).loopiteration);
                    DoSet(twhilerepeatnode(p).right,twhilerepeatnode(p).loopiteration);
                  end;

                p.successor:=succ;

                { special case: we do not do a dyn. dfa, but we should handle endless loops }
                if is_constboolnode(twhilerepeatnode(p).left) then
                  begin
                    if ((lnf_testatbegin in twhilerepeatnode(p).loopflags) and
                      getbooleanvalue(twhilerepeatnode(p).left)) or (not(lnf_testatbegin in twhilerepeatnode(p).loopflags) and
                      not(getbooleanvalue(twhilerepeatnode(p).left))) then
                      p.successor:=nil;
                  end;

                BreakContinueStack.Pop;
              end;
            ifn:
              begin
                result:=p;
                DoSet(tifnode(p).right,succ);
                DoSet(tifnode(p).t1,succ);
                p.successor:=succ;
              end;
            labeln:
              begin
                result:=p;
                p.successor:=succ;
              end;
            assignn:
              begin
                result:=p;
                p.successor:=succ;
              end;
            goton:
              begin
                result:=p;
                if not(assigned(tgotonode(p).labelnode)) then
                  internalerror(2007050701);
                p.successor:=tgotonode(p).labelnode;
              end;
            exitn:
              begin
                result:=p;
                p.successor:=Exitsuccessor;
              end;
            casen:
              begin
                result:=p;
                DoSet(tcasenode(p).elseblock,succ);
                for i:=0 to tcasenode(p).blocks.count-1 do
                  DoSet(pcaseblock(tcasenode(p).blocks[i])^.statement,succ);
                p.successor:=succ;
              end;
            calln:
              begin
                { not sure if this is enough (FK) }
                result:=p;
                if cnf_call_never_returns in tcallnode(p).callnodeflags then
                  p.successor:=nil
                else
                  p.successor:=succ;
              end;
            inlinen:
              begin
                { not sure if this is enough (FK) }
                result:=p;
                p.successor:=succ;
              end;
            loadn,
            tempcreaten,
            tempdeleten,
            nothingn:
               begin
                result:=p;
                p.successor:=succ;
              end;
            raisen:
              begin
                result:=p;
                { raise never returns }
                p.successor:=nil;
              end;
            tryexceptn,
            tryfinallyn,
            onn:
              internalerror(2007050501);
            else
              ;
          end;
        end;

      begin
        BreakContinueStack.Init;
        Exitsuccessor:=nil;
        DoSet(p,last);
        BreakContinueStack.Done;
      end;


    function adddef(var n: tnode; arg: pointer): foreachnoderesult;
      var
        defsum : PDFASet absolute arg;
      begin
        if assigned(n.optinfo) then
          begin
            defsum^.IncludeSet(n.optinfo^.def);
            { for nodes itself do not necessarily expose the definition of the counter as
              the counter might be undefined after the for loop, so include here the counter
              explicitly }
            if (n.nodetype=forn) and assigned(tfornode(n).left.optinfo) then
              defsum^.Include(tfornode(n).left.optinfo^.index);
          end;
        Result:=fen_false;
      end;


    procedure CalcDefSum(p : tnode);
      var
        defsum : PDFASet;
      begin
        p.allocoptinfo;
        defsum:=@p.optinfo^.defsum;
        if defsum^.IsEmpty then
            foreachnodestatic(pm_postprocess,p,@adddef,defsum);
      end;


    function SetExecutionWeight(var n: tnode; arg: pointer): foreachnoderesult;
      var
        Weight, CaseWeight : longint;
        i : Integer;
      begin
        Result:=fen_false;
        n.allocoptinfo;
        Weight:=max(plongint(arg)^,1);
        case n.nodetype of
          casen:
            begin
              CalcExecutionWeights(tcasenode(n).left,Weight);
              CaseWeight:=max(Weight div tcasenode(n).labelcnt,1);
              for i:=0 to tcasenode(n).blocks.count-1 do
                CalcExecutionWeights(pcaseblock(tcasenode(n).blocks[i])^.statement,CaseWeight);

              CalcExecutionWeights(tcasenode(n).elseblock,CaseWeight);
              Result:=fen_norecurse_false;
            end;
          whilerepeatn:
            begin
              CalcExecutionWeights(twhilerepeatnode(n).right,Weight*8);
              CalcExecutionWeights(twhilerepeatnode(n).left,Weight*8);
              Result:=fen_norecurse_false;
            end;
          ifn:
            begin
              CalcExecutionWeights(tifnode(n).left,Weight);
              CalcExecutionWeights(tifnode(n).right,Weight div 2);
              CalcExecutionWeights(tifnode(n).t1,Weight div 2);
              Result:=fen_norecurse_false;
            end;
          else
            ;
        end;
        n.optinfo^.executionweight:=Weight;
      end;


    procedure CalcExecutionWeights(p : tnode;Initial : longint = 100);
      begin
        if assigned(p) then
          foreachnodestatic(pm_postprocess,p,@SetExecutionWeight,Pointer(@Initial));
      end;


    function adduse(var n: tnode; arg: pointer): foreachnoderesult;
      var
        usesum : PDFASet absolute arg;
      begin
        if assigned(n.optinfo) then
          usesum^.IncludeSet(n.optinfo^.use);
        Result:=fen_false;
      end;


    procedure CalcUseSum(p : tnode);
      var
        usesum : PDFASet;
      begin
        p.allocoptinfo;
        usesum:=@p.optinfo^.usesum;
        if usesum^.IsEmpty then
            foreachnodestatic(pm_postprocess,p,@adduse,usesum);
      end;


    function has_life_info(n : tnode) : boolean;
      begin
        result:=assigned(n) and assigned(n.optinfo) and
          not n.optinfo^.life.IsEmpty;
      end;


    { checks for everything that might change a variable without mentioning it }
    function checkindirectwrite(var n:tnode; arg: pointer): foreachnoderesult;

      function indirect(p : tnode) : boolean;
        begin
          repeat
            case p.nodetype of
              typeconvn:
                begin
                  if ttypeconvnode(p).convtype=tc_pointer_2_array then
                    exit(true);
                  p:=ttypeconvnode(p).left;
                end;
              vecn:
                begin
                  if tvecnode(p).left.resultdef.typ=pointerdef then
                    exit(true);
                  { the elements are in no variable }
                  if is_dynamic_array(tvecnode(p).left.resultdef) then
                    exit(false);
                  p:=tvecnode(p).left;
                end;
              subscriptn:
                begin
                  if is_implicit_pointer_object_type(tsubscriptnode(p).left.resultdef) then
                    exit(false);
                  p:=tsubscriptnode(p).left;
                end;
              loadn:
                exit((tloadnode(p).left<>nil) or
                  not(tloadnode(p).symtableentry.typ in [localvarsym,staticvarsym,paravarsym]) or
                  ((tloadnode(p).symtableentry.typ=paravarsym) and
                   (tparavarsym(tloadnode(p).symtableentry).varspez<>vs_value)));
              temprefn:
                exit(ti_reference in ttemprefnode(p).tempflags);
              else
                exit(true);
            end;
          until false;
        end;

      var
        p : tnode;
      begin
        result:=fen_false;
        case n.nodetype of
          calln,asmn:
            result:=fen_norecurse_true;
          inlinen:
            if tinlinenode(n).inlinenumber in [in_inc_x,in_dec_x,in_include_x_y,in_exclude_x_y,
              in_and_assign_x_y,in_or_assign_x_y,in_xor_assign_x_y,in_sar_assign_x_y,
              in_shl_assign_x_y,in_shr_assign_x_y,in_rol_assign_x_y,in_ror_assign_x_y,
              in_neg_assign_x,in_not_assign_x] then
              begin
                { which one is changed depends on the intrinsic }
                p:=tinlinenode(n).left;
                while assigned(p) and (p.nodetype=callparan) do
                  begin
                    if not is_constnode(tcallparanode(p).left) and indirect(tcallparanode(p).left) then
                      exit(fen_norecurse_true);
                    p:=tcallparanode(p).right;
                  end;
                if assigned(p) and indirect(p) then
                  result:=fen_norecurse_true;
              end;
          assignn:
            if indirect(tassignmentnode(n).left) then
              result:=fen_norecurse_true;
          derefn,vecn,subscriptn,loadn:
            if (n.flags*[nf_write,nf_modify]<>[]) and indirect(n) then
              result:=fen_norecurse_true;
          else
            ;
        end;
      end;


    function might_change_indirectly(v,code : tnode) : boolean;
      var
        sym : tabstractvarsym;
      begin
        case v.nodetype of
          temprefn:
            result:=ti_addr_taken in ttemprefnode(v).tempflags;
          loadn:
            begin
              sym:=tabstractvarsym(tloadnode(v).symtableentry);
              case sym.typ of
                localvarsym:
                  result:=sym.addr_taken or sym.different_scope;
                paravarsym:
                  result:=sym.addr_taken or sym.different_scope or
                    not(sym.varspez in [vs_value,vs_const]) or
                    paramanager.push_addr_param(sym.varspez,sym.vardef,current_procinfo.procdef.proccalloption);
                else
                  { other procedures can access it and take its address }
                  result:=true;
              end;
            end;
          else
            result:=true;
        end;
        result:=result and assigned(code) and foreachnodestatic(pm_postprocess,code,@checkindirectwrite,nil);
      end;

end.

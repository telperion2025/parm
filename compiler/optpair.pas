{
    Pairs of floating point variables in vector registers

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
{
  Coordinates and complex numbers are usually calculated one part after the
  other, in the same way:

    x:=x+t*vx;
    y:=y+t*vy;

  If this happens in a loop, x and y can share one vector register, and so can
  vx and vy. Then the two statements are a single one:

    (x,y):=(x,y)+t*(vx,vy);

  The loop must not contain anything but assignments. Two variables become a
  pair if all assignments to them in the loop are of the same kind and can be
  moved next to each other. The code around the loop still uses the variables
  themselves, as does everything in the loop that does not fit: the variables
  are combined before the loop, and separated after it and after assignments
  whose results are also needed separately. This is only done if it saves
  operations altogether. The results are exactly the same as without pairs.

  What is done with pairs is a single node (tpairnode) with a list of
  operations. Its parameters are the variables and everything that is not
  calculated in pairs. If a target has no such node (cpairnode is nil),
  nothing is done.
}
unit optpair;

{$i fpcdefs.inc}

{ $define DEBUG_OPTPAIR}

  interface

    uses
      node,ninl;

    type
      tpairopkind = (
        { a: number of the parameter }
        po_pair,          { a pair }
        po_splat,         { the same number twice }
        { a, b: numbers of the parameters }
        po_combine,
        { a, b, c: numbers of the operations }
        po_add,po_sub,po_mul,po_div,
        po_neg,po_abs,po_sqrt,
        po_fma,           { c+a*b }
        po_fms,           { c-a*b }
        { the last operation if the result is a number }
        po_sum,           { first and second number of a added }
        po_first,         { first number of a }
        po_second
      );

      tpairop = record
        kind : tpairopkind;
        a,b,c : longint;
      end;
      tpairops = array of tpairop;

      { if the last operation has a pair as result, it is assigned to the first
        parameter; otherwise the node is a number }
      tpairnode = class(tinlinenode)
        ops : tpairops;
        constructor create_ops(const aops : tpairops;params : tnode);virtual;
        function isnumber : boolean;
        function dogetcopy : tnode;override;
        function docompare(p : tnode) : boolean;override;
        function pass_typecheck : tnode;override;
        function pass_1 : tnode;override;
        function simplify(forinline : boolean) : tnode;override;
      end;
      tpairnodeclass = class of tpairnode;

    const
      po_parameters = [po_pair,po_splat,po_combine];
      po_numbers = [po_sum,po_first,po_second];

    var
      cpairnode : tpairnodeclass = nil;

    type
      tbeforepairs = procedure of object;

    { is it worth to look for pairs with the current settings? }
    function CanUsePairs : boolean;

    { returns true if something has been changed; beforechange is called before the first change }
    function CombinePairsInLoops(var node : tnode;beforechange : tbeforepairs) : boolean;

  implementation

    uses
      cutils,compinnr,
      globtype,globals,verbose,
      symconst,symtype,symdef,symsym,
      defutil,defcmp,
      nutils,pass_1,
      nbas,ncal,ncnv,ncon,nflw,nld,nmem,
      optvect,
      cgbase,procinfo;

{****************************************************************************
                                 TPAIRNODE
****************************************************************************}

    constructor tpairnode.create_ops(const aops : tpairops;params : tnode);
      begin
        inherited createintern(in_pair_x,false,params);
        ops:=aops;
      end;


    function tpairnode.isnumber : boolean;
      begin
        result:=ops[high(ops)].kind in po_numbers;
      end;


    function tpairnode.dogetcopy : tnode;
      begin
        result:=inherited dogetcopy;
        tpairnode(result).ops:=copy(ops);
      end;


    function tpairnode.docompare(p : tnode) : boolean;
      begin
        result:=false;
      end;


    function tpairnode.pass_typecheck : tnode;
      var
        p : tcallparanode;
      begin
        result:=nil;
        if isnumber then
          resultdef:=s64floattype
        else
          resultdef:=voidtype;
        p:=tcallparanode(left);
        while assigned(p) do
          begin
            p.get_paratype;
            p:=tcallparanode(p.right);
          end;
      end;


    function tpairnode.simplify(forinline : boolean) : tnode;
      begin
        result:=nil;
      end;


    function tpairnode.pass_1 : tnode;
      var
        p : tcallparanode;
      begin
        result:=nil;
        if isnumber then
          expectloc:=LOC_MMREGISTER
        else
          expectloc:=LOC_VOID;
        p:=tcallparanode(left);
        while assigned(p) do
          begin
            firstpass(p.left);
            p:=tcallparanode(p.right);
          end;
      end;

{****************************************************************************
                                 Analysis
****************************************************************************}

    const
      max_statements = 400;
      max_variables = 100;
      { how far apart the assignments to a pair may be }
      max_distance = 16;
      max_depth = 12;
      { operations that have to be saved }
      min_gain = 2;

    type
      tnodearray = array of tnode;

      tvariable = record
        { an access to it }
        ref : tnode;
        { all statements that assign something to it, in this order }
        defs : array of longint;
        writes : longint;
        { may not be part of a pair }
        excluded : boolean;
        { the other variable of the pair, or -1 }
        partner : longint;
        { it is the first of the two }
        isfirst : boolean;
        { combined value }
        temp : ttempcreatenode;
      end;

      tstatementinfo = record
        node : tnode;
        { where the tree refers to it }
        slot : pnode;
        { nothing may be moved to its other side }
        barrier,
        readsmem,
        writesmem : boolean;
        { variable that gets the result, or -1 }
        def : longint;
        { variables that are read }
        uses_ : array of longint;
      end;

      tpaircombiner = object
        root : tnode;
        failed : boolean;
        stmts : array of tstatementinfo;
        stmtcount : longint;
        vars : array of tvariable;
        varcount : longint;
        { variables the condition of the loop reads }
        condition : array of longint;
        { the statements in their new order }
        order : array of longint;
        { the same with the two assignments to a pair as one step }
        steps : array of record
          s1,s2 : longint;
        end;
        stepcount : longint;
        step : longint;
        { of build: saved operations, combinations of two numbers, use of a pair }
        gain,
        combines : longint;
        haspair : boolean;
        { variables of pairs that are read separately }
        separate : array of record
          v,step : longint;
        end;
        separatecount : longint;
        { the node that is being created }
        creating : boolean;
        ops : tpairops;
        params : tnodearray;

        procedure init(n : tnode);
        procedure done;

        function findvar(n : tnode) : longint;
        function addvar(n : tnode) : longint;
        function check(var n : tnode;arg : pointer) : foreachnoderesult;
        function collect(var n : tnode;arg : pointer) : foreachnoderesult;
        procedure addstmt(slot : pnode);
        procedure flatten(slot : pnode);
        procedure scan;

        function depends(s1,s2 : longint) : boolean;
        function arrange : longint;

        procedure addseparate(v : longint);
        function newparam(n : tnode) : longint;
        function newop(kind : tpairopkind;a,b,c : longint) : longint;
        function build(n1,n2 : tnode;depth : longint) : longint;
        function sumofpair(n1,n2 : tnode) : boolean;
        function visitseparate(var n : tnode;arg : pointer) : foreachnoderesult;
        procedure separateuses(n : tnode);
        function right(s : longint) : tnode;

        procedure pair(v1,v2 : longint);
        procedure unpair(v : longint);
        function scoreof(v1,v2 : longint) : longint;
        procedure selectpairs;
        function readlater(v,position : longint) : boolean;
        function total : longint;
        function analyze : boolean;

        procedure startnode(dest : tnode);
        function finishnode : tnode;
        function part(v : longint) : tnode;
        function replacesums(var n : tnode;arg : pointer) : foreachnoderesult;
        function buildloop : tnode;
      end;


    procedure tpaircombiner.init(n : tnode);
      begin
        root:=n;
        failed:=false;
        stmts:=nil;
        stmtcount:=0;
        vars:=nil;
        varcount:=0;
        condition:=nil;
        order:=nil;
        steps:=nil;
        separate:=nil;
        separatecount:=0;
        stepcount:=0;
        step:=0;
        creating:=false;
        ops:=nil;
        params:=nil;
        gain:=0;
        combines:=0;
        haspair:=false;
      end;


    procedure tpaircombiner.done;
      begin
        stmts:=nil;
        vars:=nil;
        condition:=nil;
        order:=nil;
        steps:=nil;
        separate:=nil;
        ops:=nil;
        params:=nil;
      end;


    function isprivate(n : tnode) : boolean;
      begin
        result:=isprivatevar(n) and
          not((n.nodetype=temprefn) and (ti_reference in ttemprefnode(n).tempflags));
      end;


    function tpaircombiner.findvar(n : tnode) : longint;
      var
        i : longint;
      begin
        n:=variableof(n);
        result:=-1;
        if n.nodetype in [loadn,temprefn] then
          for i:=0 to varcount-1 do
            if vars[i].ref.isequal(n) then
              exit(i);
      end;


    function tpaircombiner.addvar(n : tnode) : longint;
      begin
        result:=findvar(n);
        if result>=0 then
          exit;
        if varcount=max_variables then
          begin
            failed:=true;
            exit;
          end;
        if varcount>=length(vars) then
          setlength(vars,varcount*2+16);
        result:=varcount;
        inc(varcount);
        fillchar(vars[result],sizeof(tvariable),0);
        vars[result].ref:=n;
        vars[result].partner:=-1;
        vars[result].excluded:=not is_double(n.resultdef);
      end;


    { Everything in the loop must be known. In particular, it must not call
      anything: that would not preserve the upper halves of the registers. }
    function tpaircombiner.check(var n : tnode;arg : pointer) : foreachnoderesult;
      begin
        result:=fen_false;
        case n.nodetype of
          addn,subn,muln,slashn,unaryminusn,
          andn,orn,xorn,shln,shrn,notn,
          ltn,lten,gtn,gten,equaln,unequaln,
          realconstn,ordconstn,pointerconstn,niln,
          temprefn,derefn,callparan:
            ;
          subscriptn:
            if is_implicit_pointer_object_type(tsubscriptnode(n).left.resultdef) and
               (cs_check_object in current_settings.localswitches) then
              failed:=true;
          vecn:
            if ([cs_check_range,cs_check_overflow]*(n.localswitches+current_settings.localswitches)<>[]) or
               is_managed_type(tvecnode(n).left.resultdef) and
               not is_dynamic_array(tvecnode(n).left.resultdef) then
              failed:=true;
          loadn:
            if not(tloadnode(n).symtableentry.typ in [localvarsym,paravarsym,staticvarsym,absolutevarsym]) or
               (tloadnode(n).left<>nil) or
               ((tloadnode(n).symtableentry.typ<>absolutevarsym) and
                (tabstractvarsym(tloadnode(n).symtableentry).varoptions*[vo_is_thread_var,vo_volatile]<>[])) then
              failed:=true;
          typeconvn:
            if not(n.resultdef.typ in [floatdef,orddef,enumdef,pointerdef,arraydef]) or
               not(ttypeconvnode(n).left.resultdef.typ in [floatdef,orddef,enumdef,pointerdef,arraydef,classrefdef,objectdef]) then
              failed:=true;
          inlinen:
            if not(tinlinenode(n).inlinenumber in [in_sqr_real,in_sqrt_real,in_abs_real,
                 in_fma_single,in_fma_double]) then
              failed:=true;
          else
            failed:=true;
        end;
        if failed then
          begin
{$ifdef DEBUG_OPTPAIR}
            writeln('Loop in line ',root.fileinfo.line,': ',nodetype2str[n.nodetype],' in line ',n.fileinfo.line);
{$endif DEBUG_OPTPAIR}
            result:=fen_norecurse_false;
          end;
      end;


    { notes all accesses of a statement; arg is nil for the condition }
    function tpaircombiner.collect(var n : tnode;arg : pointer) : foreachnoderesult;
      var
        v : longint;
        s : ^tstatementinfo;
      begin
        result:=fen_false;
        s:=arg;
        case n.nodetype of
          loadn,temprefn:
            if isprivate(n) then
              begin
                v:=addvar(n);
                if failed then
                  exit(fen_norecurse_false);
                if n.flags*[nf_write,nf_modify]<>[] then
                  inc(vars[v].writes)
                else if assigned(s) then
                  begin
                    setlength(s^.uses_,length(s^.uses_)+1);
                    s^.uses_[high(s^.uses_)]:=v;
                  end
                else
                  begin
                    setlength(condition,length(condition)+1);
                    condition[high(condition)]:=v;
                  end;
              end
            else if assigned(s) then
              s^.readsmem:=true;
          derefn,vecn,subscriptn:
            if assigned(s) then
              s^.readsmem:=true;
          else
            ;
        end;
      end;


    procedure tpaircombiner.addstmt(slot : pnode);
      var
        n,dest : tnode;
        v : longint;
      begin
        if stmtcount=max_statements then
          begin
            failed:=true;
            exit;
          end;
        if stmtcount>=length(stmts) then
          setlength(stmts,stmtcount*2+16);
        fillchar(stmts[stmtcount],sizeof(tstatementinfo),0);
        n:=slot^;
        stmts[stmtcount].node:=n;
        stmts[stmtcount].slot:=slot;
        stmts[stmtcount].def:=-1;
        if n.nodetype in [tempcreaten,tempdeleten] then
          begin
            stmts[stmtcount].barrier:=true;
            if (n.nodetype=tempcreaten) and
               (assigned(ttempcreatenode(n).tempinfo^.tempinitcode) or
                is_managed_type(ttempcreatenode(n).tempinfo^.typedef)) then
              begin
                failed:=true;
                exit;
              end;
          end
        else
          begin
            if (n.nodetype<>assignn) or
               not(tassignmentnode(n).left.resultdef.typ in [floatdef,orddef,enumdef,pointerdef]) or
               (tassignmentnode(n).left.resultdef.size>sizeof(aint)) or
               (tassignmentnode(n).assigntype<>at_normal) then
              begin
                failed:=true;
                exit;
              end;
            foreachnode(pm_postprocess,tassignmentnode(n).left,@check,nil);
            foreachnode(pm_postprocess,tassignmentnode(n).right,@check,nil);
            if failed then
              exit;
            foreachnode(pm_postprocess,tassignmentnode(n).left,@collect,@stmts[stmtcount]);
            foreachnode(pm_postprocess,tassignmentnode(n).right,@collect,@stmts[stmtcount]);
            if failed then
              exit;
            dest:=variableof(tassignmentnode(n).left);
            v:=-1;
            if (dest.nodetype in [loadn,temprefn]) and isprivate(dest) then
              v:=addvar(dest);
            if failed then
              exit;
            if v>=0 then
              begin
                stmts[stmtcount].def:=v;
                setlength(vars[v].defs,length(vars[v].defs)+1);
                vars[v].defs[high(vars[v].defs)]:=stmtcount;
                if not is_double(tassignmentnode(n).right.resultdef) or
                   not is_double(tassignmentnode(n).left.resultdef) then
                  vars[v].excluded:=true;
              end
            else
              stmts[stmtcount].writesmem:=true;
          end;
        inc(stmtcount);
      end;


    procedure tpaircombiner.flatten(slot : pnode);
      begin
        while assigned(slot^) and not failed do
          case slot^.nodetype of
            blockn:
              begin
                if nf_block_with_exit in slot^.flags then
                  failed:=true;
                slot:=@tblocknode(slot^).left;
              end;
            statementn:
              begin
                flatten(@tstatementnode(slot^).left);
                slot:=@tstatementnode(slot^).right;
              end;
            nothingn:
              exit;
            else
              begin
                addstmt(slot);
                exit;
              end;
          end;
      end;


    procedure tpaircombiner.scan;
      var
        i : longint;
      begin
        if root.nodetype=forn then
          flatten(@tfornode(root).t2)
        else
          begin
            foreachnode(pm_postprocess,twhilerepeatnode(root).left,@check,nil);
            if not failed then
              foreachnode(pm_postprocess,twhilerepeatnode(root).left,@collect,nil);
            if not failed then
              flatten(@twhilerepeatnode(root).right);
          end;
        if failed then
          exit;
        if stmtcount<2 then
          failed:=true;
        for i:=0 to varcount-1 do
          if (length(vars[i].defs)=0) or (length(vars[i].defs)<>vars[i].writes) then
            vars[i].excluded:=true;
      end;

{****************************************************************************
                           Order of the statements
****************************************************************************}

    function tpaircombiner.depends(s1,s2 : longint) : boolean;

      function reads(s,v : longint) : boolean;
        var
          i : longint;
        begin
          result:=false;
          for i:=0 to high(stmts[s].uses_) do
            if stmts[s].uses_[i]=v then
              exit(true);
        end;

      begin
        result:=stmts[s1].barrier or stmts[s2].barrier or
          stmts[s1].writesmem and (stmts[s2].readsmem or stmts[s2].writesmem) or
          stmts[s2].writesmem and stmts[s1].readsmem or
          (stmts[s1].def>=0) and
           ((stmts[s1].def=stmts[s2].def) or reads(s2,stmts[s1].def)) or
          (stmts[s2].def>=0) and reads(s1,stmts[s2].def);
      end;


    { Moves the two assignments to every pair next to each other. If this is
      impossible for a pair, the result is its first variable, otherwise -1. }
    function tpaircombiner.arrange : longint;

      function join(s1,s2 : longint) : boolean;
        var
          p1,p2,i,q : longint;
          possible : boolean;
        begin
          p1:=-1;
          p2:=-1;
          for i:=0 to stmtcount-1 do
            if order[i]=s1 then
              p1:=i
            else if order[i]=s2 then
              p2:=i;
          if p1>p2 then
            begin
              i:=p1;
              p1:=p2;
              p2:=i;
            end;
          s1:=order[p1];
          s2:=order[p2];
          result:=not depends(s1,s2);
          if not result then
            exit;
          { move the second one up }
          possible:=true;
          for q:=p1+1 to p2-1 do
            possible:=possible and not depends(order[q],s2);
          if possible then
            begin
              for q:=p2 downto p1+2 do
                order[q]:=order[q-1];
              order[p1+1]:=s2;
              exit;
            end;
          { move the first one down }
          for q:=p1+1 to p2-1 do
            if depends(s1,order[q]) then
              exit(false);
          for q:=p1 to p2-2 do
            order[q]:=order[q+1];
          order[p2-1]:=s1;
        end;

      var
        i,v,s1,s2 : longint;
      begin
        setlength(order,stmtcount);
        for i:=0 to stmtcount-1 do
          order[i]:=i;
        result:=-1;
        for v:=0 to varcount-1 do
          if vars[v].isfirst then
            for i:=0 to high(vars[v].defs) do
              if not join(vars[v].defs[i],vars[vars[v].partner].defs[i]) then
                exit(v);
        setlength(steps,stmtcount);
        stepcount:=0;
        i:=0;
        while i<stmtcount do
          begin
            s1:=order[i];
            s2:=-1;
            inc(i);
            v:=stmts[s1].def;
            if (v>=0) and (vars[v].partner>=0) then
              begin
                s2:=order[i];
                inc(i);
                if stmts[s2].def<>vars[v].partner then
                  internalerror(2026122903);
                if not vars[v].isfirst then
                  begin
                    s2:=s1;
                    s1:=order[i-1];
                  end;
              end;
            steps[stepcount].s1:=s1;
            steps[stepcount].s2:=s2;
            inc(stepcount);
          end;
      end;

{****************************************************************************
                         Calculations with pairs
****************************************************************************}

    { the variable is needed as a number }
    procedure tpaircombiner.addseparate(v : longint);
      begin
        if vars[v].partner<0 then
          exit;
        if separatecount>=length(separate) then
          setlength(separate,separatecount*2+16);
        separate[separatecount].v:=v;
        separate[separatecount].step:=step;
        inc(separatecount);
      end;


    function tpaircombiner.newparam(n : tnode) : longint;
      begin
        result:=0;
        if not creating then
          exit;
        result:=length(params);
        setlength(params,result+1);
        params[result]:=n;
      end;


    function tpaircombiner.newop(kind : tpairopkind;a,b,c : longint) : longint;
      begin
        result:=0;
        if not creating then
          exit;
        result:=length(ops);
        setlength(ops,result+1);
        ops[result].kind:=kind;
        ops[result].a:=a;
        ops[result].b:=b;
        ops[result].c:=c;
      end;


    { a*b+c: c has number 0, b 1 and a 2 }
    function fmapara(n : tnode;nr : longint) : tnode;
      var
        p : tcallparanode;
      begin
        p:=tcallparanode(tinlinenode(n).left);
        while nr>0 do
          begin
            p:=tcallparanode(p.right);
            dec(nr);
          end;
        result:=p.left;
      end;


    { without signs; neg is changed for each of them }
    function stripneg(n : tnode;var neg : boolean) : tnode;
      begin
        result:=n;
        while (result.nodetype=unaryminusn) and is_double(tunarynode(result).left.resultdef) do
          begin
            result:=tunarynode(result).left;
            neg:=not neg;
          end;
      end;


    { is the product subtracted? }
    function negproduct(n : tnode) : boolean;
      begin
        result:=false;
        stripneg(fmapara(n,1),result);
        stripneg(fmapara(n,2),result);
      end;


    function inlinepara(n : tnode) : tnode;
      begin
        result:=tinlinenode(n).left;
        if result.nodetype=callparan then
          result:=tcallparanode(result).left;
      end;


    { operations of the same kind with operands of the same type }
    function samekind(n1,n2 : tnode) : boolean;
      begin
        result:=false;
        if (n1.nodetype<>n2.nodetype) or not is_double(n1.resultdef) or not is_double(n2.resultdef) then
          exit;
        case n1.nodetype of
          addn,subn,muln,slashn:
            result:=is_double(tbinarynode(n1).left.resultdef) and is_double(tbinarynode(n1).right.resultdef) and
              is_double(tbinarynode(n2).left.resultdef) and is_double(tbinarynode(n2).right.resultdef);
          unaryminusn:
            result:=is_double(tunarynode(n1).left.resultdef) and is_double(tunarynode(n2).left.resultdef);
          inlinen:
            result:=(tinlinenode(n1).inlinenumber=tinlinenode(n2).inlinenumber) and
              (tinlinenode(n1).inlinenumber in [in_sqr_real,in_sqrt_real,in_abs_real,in_fma_double]) and
              ((tinlinenode(n1).inlinenumber=in_fma_double) and (negproduct(n1)=negproduct(n2)) or
               (tinlinenode(n1).inlinenumber<>in_fma_double) and
               is_double(inlinepara(n1).resultdef) and is_double(inlinepara(n2).resultdef));
          else
            ;
        end;
      end;


    { the operations that calculate n1 and n2 together }
    function tpaircombiner.build(n1,n2 : tnode;depth : longint) : longint;

      { which way around do the operands fit better? }
      function better(a1,a2,b1,b2 : tnode) : boolean;

        function fits(n1,n2 : tnode) : longint;
          var
            v : longint;
          begin
            n1:=variableof(n1);
            n2:=variableof(n2);
            v:=findvar(n1);
            if (v>=0) and vars[v].isfirst and (vars[v].partner=findvar(n2)) then
              result:=2
            else if sameexpr(n1,n2) then
              result:=2
            else if samekind(n1,n2) then
              result:=1
            else
              result:=0;
          end;

        begin
          result:=fits(a1,b2)+fits(a2,b1)>fits(a1,b1)+fits(a2,b2);
        end;

      var
        v,a,b,c : longint;
        l1,r1,l2,r2,h : tnode;
        neg : boolean;
      begin
        n1:=variableof(n1);
        n2:=variableof(n2);
        v:=findvar(n1);
        if (v>=0) and vars[v].isfirst and (vars[v].partner=findvar(n2)) then
          begin
            haspair:=true;
            if creating then
              h:=ctemprefnode.create(vars[v].temp)
            else
              h:=nil;
            exit(newop(po_pair,newparam(h),0,0));
          end;
        if sameexpr(n1,n2) then
          begin
            { it is calculated only once }
            separateuses(n1);
            if creating then
              h:=n1.getcopy
            else
              begin
                h:=nil;
                { constants are loaded before the loop }
                if (node_complexity(n1)>1) and
                   (n1.nodetype<>realconstn) then
                  inc(gain);
              end;
            exit(newop(po_splat,newparam(h),0,0));
          end;
        if (depth<max_depth) and samekind(n1,n2) then
          begin
            inc(gain);
            case n1.nodetype of
              addn,subn,muln,slashn:
                begin
                  l2:=tbinarynode(n2).left;
                  r2:=tbinarynode(n2).right;
                  if (n1.nodetype in [addn,muln]) and
                     better(tbinarynode(n1).left,tbinarynode(n1).right,l2,r2) then
                    begin
                      h:=l2;
                      l2:=r2;
                      r2:=h;
                    end;
                  a:=build(tbinarynode(n1).left,l2,depth+1);
                  b:=build(tbinarynode(n1).right,r2,depth+1);
                  case n1.nodetype of
                    addn:
                      result:=newop(po_add,a,b,0);
                    subn:
                      result:=newop(po_sub,a,b,0);
                    muln:
                      result:=newop(po_mul,a,b,0);
                    else
                      result:=newop(po_div,a,b,0);
                  end;
                  exit;
                end;
              unaryminusn:
                exit(newop(po_neg,build(tunarynode(n1).left,tunarynode(n2).left,depth+1),0,0));
              inlinen:
                case tinlinenode(n1).inlinenumber of
                  in_sqr_real:
                    begin
                      a:=build(inlinepara(n1),inlinepara(n2),depth+1);
                      exit(newop(po_mul,a,a,0));
                    end;
                  in_sqrt_real:
                    exit(newop(po_sqrt,build(inlinepara(n1),inlinepara(n2),depth+1),0,0));
                  in_abs_real:
                    exit(newop(po_abs,build(inlinepara(n1),inlinepara(n2),depth+1),0,0));
                  in_fma_double:
                    begin
                      neg:=false;
                      l1:=stripneg(fmapara(n1,2),neg);
                      r1:=stripneg(fmapara(n1,1),neg);
                      l2:=stripneg(fmapara(n2,2),neg);
                      r2:=stripneg(fmapara(n2,1),neg);
                      if better(l1,r1,l2,r2) then
                        begin
                          h:=l2;
                          l2:=r2;
                          r2:=h;
                        end;
                      a:=build(l1,l2,depth+1);
                      b:=build(r1,r2,depth+1);
                      c:=build(fmapara(n1,0),fmapara(n2,0),depth+1);
                      if negproduct(n1) then
                        exit(newop(po_fms,a,b,c))
                      else
                        exit(newop(po_fma,a,b,c));
                    end;
                  else
                    ;
                end;
              else
                ;
            end;
            internalerror(2026122902);
          end;
        dec(gain);
        inc(combines);
        separateuses(n1);
        separateuses(n2);
        if creating then
          begin
            a:=newparam(n1.getcopy);
            b:=newparam(n2.getcopy);
          end
        else
          begin
            a:=0;
            b:=0;
          end;
        result:=newop(po_combine,a,b,0);
      end;


    { Can n1+n2 be calculated from a pair with these numbers, without combining
      anything? The state is only changed if it can. }
    function tpaircombiner.sumofpair(n1,n2 : tnode) : boolean;
      var
        oldgain,oldcombines,oldseparate : longint;
        oldhaspair,oldcreating : boolean;
      begin
        oldgain:=gain;
        oldcombines:=combines;
        oldhaspair:=haspair;
        oldseparate:=separatecount;
        oldcreating:=creating;
        creating:=false;
        combines:=0;
        haspair:=false;
        build(n1,n2,0);
        result:=haspair and (combines=0);
        if not result then
          begin
            gain:=oldgain;
            separatecount:=oldseparate;
          end;
        haspair:=oldhaspair;
        combines:=oldcombines;
        creating:=oldcreating;
      end;


    function issum(n : tnode) : boolean;
      begin
        result:=(n.nodetype=addn) and is_double(n.resultdef) and
          is_double(tbinarynode(n).left.resultdef) and is_double(tbinarynode(n).right.resultdef);
      end;


    function tpaircombiner.visitseparate(var n : tnode;arg : pointer) : foreachnoderesult;
      var
        v : longint;
      begin
        result:=fen_false;
        if issum(n) and
           (sumofpair(tbinarynode(n).left,tbinarynode(n).right) or
            sumofpair(tbinarynode(n).right,tbinarynode(n).left)) then
          result:=fen_norecurse_false
        else if n.nodetype in [loadn,temprefn] then
          begin
            v:=findvar(n);
            if v>=0 then
              addseparate(v);
          end;
      end;


    { everything in n is calculated with numbers, except for sums of pairs }
    procedure tpaircombiner.separateuses(n : tnode);
      begin
        if not creating then
          foreachnode(pm_postprocess,n,@visitseparate,nil);
      end;

{****************************************************************************
                              Choice of the pairs
****************************************************************************}

    function tpaircombiner.right(s : longint) : tnode;
      begin
        result:=tassignmentnode(stmts[s].node).right;
      end;


    procedure tpaircombiner.pair(v1,v2 : longint);
      begin
        vars[v1].partner:=v2;
        vars[v2].partner:=v1;
        vars[v1].isfirst:=true;
        vars[v2].isfirst:=false;
      end;


    procedure tpaircombiner.unpair(v : longint);
      begin
        vars[vars[v].partner].partner:=-1;
        vars[vars[v].partner].isfirst:=false;
        vars[v].partner:=-1;
        vars[v].isfirst:=false;
      end;


    { operations that are saved in the assignments to v1 and v2 if they are a pair }
    function tpaircombiner.scoreof(v1,v2 : longint) : longint;
      var
        i : longint;
      begin
        result:=0;
        if length(vars[v1].defs)<>length(vars[v2].defs) then
          exit;
        for i:=0 to high(vars[v1].defs) do
          if (abs(vars[v1].defs[i]-vars[v2].defs[i])>max_distance) or
             not samekind(right(vars[v1].defs[i]),right(vars[v2].defs[i])) then
            exit;
        pair(v1,v2);
        gain:=0;
        separatecount:=0;
        for i:=0 to high(vars[v1].defs) do
          build(right(vars[v1].defs[i]),right(vars[v2].defs[i]),0);
        result:=gain;
        unpair(v1);
      end;


    { always takes the best pair, the next choices depend on it }
    procedure tpaircombiner.selectpairs;
      var
        v1,v2,best1,best2,score,bestscore,distance,bestdistance : longint;
      begin
        repeat
          best1:=-1;
          best2:=-1;
          bestscore:=0;
          bestdistance:=0;
          for v1:=0 to varcount-1 do
            if not vars[v1].excluded and (vars[v1].partner<0) then
              for v2:=0 to varcount-1 do
                if (v1<>v2) and not vars[v2].excluded and (vars[v2].partner<0) and
                   (vars[v1].defs[0]<vars[v2].defs[0]) then
                  begin
                    score:=scoreof(v1,v2);
                    distance:=vars[v2].defs[0]-vars[v1].defs[0];
                    if (score>bestscore) or
                       (score=bestscore) and (score>0) and
                       ((distance<bestdistance) or
                        (distance=bestdistance) and (vars[v1].defs[0]<vars[best1].defs[0])) then
                      begin
                        bestscore:=score;
                        bestdistance:=distance;
                        best1:=v1;
                        best2:=v2;
                      end;
                  end;
          if best1>=0 then
            pair(best1,best2);
        until best1<0;
      end;


    { is variable v of a pair read separately between step position, which assigns
      something to it, and the next assignment? }
    function tpaircombiner.readlater(v,position : longint) : boolean;
      var
        i,next : longint;
        wrapped : boolean;
      begin
        next:=position;
        wrapped:=false;
        repeat
          inc(next);
          if next=stepcount then
            begin
              for i:=0 to high(condition) do
                if condition[i]=v then
                  exit(true);
              next:=0;
              wrapped:=true;
            end;
          for i:=0 to separatecount-1 do
            if (separate[i].v=v) and (separate[i].step=next) then
              exit(true);
        until (stmts[steps[next].s1].def=v) or
          (steps[next].s2>=0) and (stmts[steps[next].s2].def=v) or
          wrapped and (next=position);
        result:=false;
      end;


    { operations that are saved altogether }
    function tpaircombiner.total : longint;
      var
        i : longint;
      begin
        gain:=0;
        separatecount:=0;
        for i:=0 to stepcount-1 do
          begin
            step:=i;
            if steps[i].s2>=0 then
              build(right(steps[i].s1),right(steps[i].s2),0)
            else if not stmts[steps[i].s1].barrier then
              begin
                separateuses(right(steps[i].s1));
                if stmts[steps[i].s1].def<0 then
                  separateuses(tassignmentnode(stmts[steps[i].s1].node).left);
              end;
          end;
        result:=gain;
        for i:=0 to stepcount-1 do
          if steps[i].s2>=0 then
            begin
              if readlater(stmts[steps[i].s1].def,i) then
                dec(result);
              if readlater(stmts[steps[i].s2].def,i) then
                dec(result);
            end;
      end;


    function tpaircombiner.analyze : boolean;
      var
        v,v2,best,value : longint;
        changed : boolean;
      begin
        result:=false;
        scan;
        if failed then
          exit;
        selectpairs;
        repeat
          v:=arrange;
          if v>=0 then
            unpair(v);
        until v<0;
        best:=total;
        repeat
          changed:=false;
          for v:=0 to varcount-1 do
            if vars[v].isfirst then
              begin
                v2:=vars[v].partner;
                unpair(v);
                if arrange>=0 then
                  value:=low(longint)
                else
                  value:=total;
                { a pair that saves nothing would only make the results available
                  later, because of the time it takes to combine and separate them }
                if value>=best then
                  begin
                    best:=value;
                    changed:=true;
                  end
                else
                  pair(v,v2);
              end;
        until not changed;
        { the order and the separate variables for the final choice }
        if arrange>=0 then
          internalerror(2026122904);
        best:=total;
        result:=best>=min_gain;
{$ifdef DEBUG_OPTPAIR}
        writeln('Loop in line ',root.fileinfo.line,': saves ',best);
        for v:=0 to varcount-1 do
          if vars[v].isfirst then
            begin
              printnode(output,vars[v].ref);
              printnode(output,vars[vars[v].partner].ref);
            end;
{$endif DEBUG_OPTPAIR}
      end;

{****************************************************************************
                                Replacement
****************************************************************************}

    { the following calls of build create operations }
    procedure tpaircombiner.startnode(dest : tnode);
      begin
        creating:=true;
        ops:=nil;
        params:=nil;
        if assigned(dest) then
          newparam(dest);
      end;


    function tpaircombiner.finishnode : tnode;
      var
        i : longint;
        list : tnode;
        nodeops : tpairops;
        nodeparams : tnodearray;
      begin
        creating:=false;
        nodeops:=ops;
        nodeparams:=params;
        ops:=nil;
        params:=nil;
        list:=nil;
        for i:=high(nodeparams) downto 0 do
          begin
            { the numbers might contain sums of pairs }
            foreachnode(pm_postprocess,nodeparams[i],@replacesums,nil);
            list:=ccallparanode.create(nodeparams[i],list);
          end;
        result:=cpairnode.create_ops(nodeops,list);
      end;


    function tpaircombiner.replacesums(var n : tnode;arg : pointer) : foreachnoderesult;
      var
        hp : tnode;
        sum : longint;
        straight : boolean;
      begin
        result:=fen_false;
        if not issum(n) then
          exit;
        straight:=sumofpair(tbinarynode(n).left,tbinarynode(n).right);
        if not straight and not sumofpair(tbinarynode(n).right,tbinarynode(n).left) then
          exit;
        startnode(nil);
        if straight then
          sum:=build(tbinarynode(n).left,tbinarynode(n).right,0)
        else
          sum:=build(tbinarynode(n).right,tbinarynode(n).left,0);
        newop(po_sum,sum,0,0);
        hp:=finishnode;
        hp.fileinfo:=n.fileinfo;
        n.free;
        n:=hp;
        do_firstpass(n);
        result:=fen_norecurse_true;
      end;


    { one of the variables of a pair }
    function tpaircombiner.part(v : longint) : tnode;
      var
        first : longint;
        kind : tpairopkind;
      begin
        if vars[v].isfirst then
          first:=v
        else
          first:=vars[v].partner;
        startnode(nil);
        newop(po_pair,newparam(ctemprefnode.create(vars[first].temp)),0,0);
        if vars[v].isfirst then
          kind:=po_first
        else
          kind:=po_second;
        newop(kind,0,0,0);
        result:=cassignmentnode.create_internal(vars[v].ref.getcopy,finishnode);
        node_reset_flags(tassignmentnode(result).left,[nf_write,nf_modify],[tnf_pass1_done]);
      end;


    { the loop with everything around it that is needed; root becomes part of it }
    function tpaircombiner.buildloop : tnode;
      var
        block,body : tblocknode;
        statements,bodystatements : tstatementnode;
        i,v,op1,op2 : longint;
        n : tnode;

      procedure addseparated(v : longint);
        begin
          if readlater(v,i) then
            begin
              n:=part(v);
              n.fileinfo:=stmts[steps[i].s1].node.fileinfo;
              addstatement(bodystatements,n);
            end;
        end;

      begin
        block:=internalstatements(statements);
        for v:=0 to varcount-1 do
          if vars[v].isfirst then
            begin
              { the tree of the loop will be changed }
              vars[v].ref:=vars[v].ref.getcopy;
              vars[vars[v].partner].ref:=vars[vars[v].partner].ref.getcopy;
              node_reset_flags(vars[v].ref,[nf_write,nf_modify],[tnf_pass1_done]);
              node_reset_flags(vars[vars[v].partner].ref,[nf_write,nf_modify],[tnf_pass1_done]);
              vars[v].temp:=ctempcreatenode.create(carraydef.getreusable_vector(s64floattype,2),16,tt_persistent,false);
              vars[v].temp.includetempflag(ti_may_be_in_reg);
              addstatement(statements,vars[v].temp);
              startnode(ctemprefnode.create(vars[v].temp));
              op1:=newparam(vars[v].ref.getcopy);
              op2:=newparam(vars[vars[v].partner].ref.getcopy);
              newop(po_combine,op1,op2,0);
              addstatement(statements,finishnode);
            end;
        body:=internalstatements(bodystatements);
        for i:=0 to stepcount-1 do
          if steps[i].s2>=0 then
            begin
              v:=stmts[steps[i].s1].def;
              startnode(ctemprefnode.create(vars[v].temp));
              build(right(steps[i].s1),right(steps[i].s2),0);
              n:=finishnode;
              n.fileinfo:=stmts[steps[i].s1].node.fileinfo;
              addstatement(bodystatements,n);
              addseparated(v);
              addseparated(vars[v].partner);
            end
          else
            begin
              n:=stmts[steps[i].s1].node;
              stmts[steps[i].s1].slot^:=nil;
              if n.nodetype=assignn then
                begin
                  foreachnode(pm_postprocess,tassignmentnode(n).right,@replacesums,nil);
                  foreachnode(pm_postprocess,tassignmentnode(n).left,@replacesums,nil);
                end;
              addstatement(bodystatements,n);
            end;
        if root.nodetype=forn then
          begin
            tfornode(root).t2.free;
            tfornode(root).t2:=body;
          end
        else
          begin
            twhilerepeatnode(root).right.free;
            twhilerepeatnode(root).right:=body;
          end;
        exclude(root.transientflags,tnf_pass1_done);
        addstatement(statements,root);
        for v:=0 to varcount-1 do
          if vars[v].isfirst then
            begin
              addstatement(statements,part(v));
              addstatement(statements,part(vars[v].partner));
              addstatement(statements,ctempdeletenode.create(vars[v].temp));
            end;
        for v:=0 to varcount-1 do
          if vars[v].partner>=0 then
            vars[v].ref.free;
        result:=block;
      end;


    function CanUsePairs : boolean;
      begin
        result:=assigned(cpairnode) and
          (cs_opt_vectorize in current_settings.optimizerswitches) and
          not(cs_opt_size in current_settings.optimizerswitches) and
          not(cs_check_fpu_exceptions in current_settings.localswitches) and
          use_vectorfpu(s64floattype) and
          { the variables have to be up to date in a handler }
          not(pi_uses_exceptions in current_procinfo.flags);
      end;


    type
      tpairinfo = record
        beforechange : tbeforepairs;
        changed : boolean;
      end;
      ppairinfo = ^tpairinfo;

    function pairsinloop(var n : tnode;arg : pointer) : foreachnoderesult;
      var
        c : tpaircombiner;
        storefilepos : tfileposinfo;
      begin
        result:=fen_false;
        if not(n.nodetype in [forn,whilerepeatn]) then
          exit;
        storefilepos:=current_filepos;
        current_filepos:=n.fileinfo;
        c.init(n);
        if c.analyze then
          begin
            if not ppairinfo(arg)^.changed and assigned(ppairinfo(arg)^.beforechange) then
              ppairinfo(arg)^.beforechange();
            ppairinfo(arg)^.changed:=true;
            n:=c.buildloop;
            do_firstpass(n);
          end;
        c.done;
        current_filepos:=storefilepos;
      end;


    function CombinePairsInLoops(var node : tnode;beforechange : tbeforepairs) : boolean;
      var
        info : tpairinfo;
      begin
        result:=false;
        if not CanUsePairs then
          exit;
        info.beforechange:=beforechange;
        info.changed:=false;
        { only the innermost loops can be handled, and they come first }
        foreachnodestatic(pm_preprocess,node,@pairsinloop,@info);
        result:=info.changed;
      end;

end.

{
    Loops that search for an item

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
  The end of a loop like

    while a[i]<x do
      inc(i);

  can't be predicted by the cpu. It notices the wrong prediction only after the
  item has been loaded and compared. So it is worthwhile that the address for
  the next load is known as early as possible:

    t:=i;
    inc(t);
    while a[i]<x do
      begin
        i:=t;
        inc(t);
      end;

  The next load doesn't have to wait for the addition. The peephole optimizer
  lets it use t, so that it doesn't wait for the assignment either. The same is done if the condition is at the end of the loop.
}
unit optsearch;

{$i fpcdefs.inc}

  interface

    uses
      node;

    { returns true if something has been changed }
    function PrepareNextIndex(var n: tnode): boolean;

  implementation

    uses
      globtype,globals,compinnr,
      symconst,symtype,symdef,symsym,
      defutil,
      nutils,nbas,nld,nmem,ncal,ncnv,ncon,ninl,nflw,
      optvect,
      pass_1,
      procinfo;

    type
      tconditioninfo = record
        counter: tnode;
        possible,
        found: boolean;
      end;
      pconditioninfo = ^tconditioninfo;


    { the only statement of n, or nil }
    function single_statement(n: tnode): tnode;
      var
        st: tnode;
        hp: tnode;
      begin
        result:=nil;
        while assigned(n) and (n.nodetype=blockn) do
          begin
            hp:=nil;
            st:=tblocknode(n).statements;
            while assigned(st) do
              begin
                if assigned(tstatementnode(st).statement) and
                   (tstatementnode(st).statement.nodetype<>nothingn) then
                  begin
                    if assigned(hp) then
                      exit;
                    hp:=tstatementnode(st).statement;
                  end;
                st:=tstatementnode(st).next;
              end;
            n:=hp;
          end;
        result:=n;
      end;


    function iscounter(var n: tnode; arg: pointer): foreachnoderesult;
      begin
        result:=fen_false;
        if n.isequal(tnode(arg)) then
          result:=fen_norecurse_true;
      end;


    function checkcondition(var n: tnode; arg: pointer): foreachnoderesult;
      var
        info: pconditioninfo;
      begin
        result:=fen_false;
        info:=pconditioninfo(arg);
        case n.nodetype of
          loadn,temprefn:
            if n.flags*[nf_write,nf_modify,nf_address_taken]<>[] then
              info^.possible:=false;
          vecn:
            if foreachnodestatic(pm_postprocess,tvecnode(n).right,@iscounter,info^.counter) or
               { a pointer that is used like an array }
               ((tvecnode(n).left.nodetype=derefn) and
                foreachnodestatic(pm_postprocess,tvecnode(n).left,@iscounter,info^.counter)) then
              info^.found:=true;
          derefn:
            if foreachnodestatic(pm_postprocess,tderefnode(n).left,@iscounter,info^.counter) then
              info^.found:=true;
          typeconvn,subscriptn,ordconstn,realconstn,pointerconstn,niln,
          addn,subn,muln,andn,orn,xorn,shln,shrn,notn,unaryminusn,
          equaln,unequaln,ltn,lten,gtn,gten:
            ;
          else
            info^.possible:=false;
        end;
      end;


    function changeloop(var n: tnode; arg: pointer): foreachnoderesult;
      var
        loop: twhilerepeatnode;
        start, step, counter, hp: tnode;
        info: tconditioninfo;
        temp: ttempcreatenode;
        block, body: tblocknode;
        statements, bodystatements: tstatementnode;
        storefilepos: tfileposinfo;

      function nextstep: tnode;
        var
          v: tnode;
        begin
          result:=step.getcopy;
          v:=ctemprefnode.create(temp);
          do_firstpass(v);
          v.flags:=v.flags+[nf_write,nf_modify];
          tcallparanode(tinlinenode(result).left).left.free;
          tcallparanode(tinlinenode(result).left).left:=v;
        end;

      begin
        result:=fen_false;
        start:=n;
        { a while loop has usually been changed into "if c then repeat .. until not(c)" }
        if (n.nodetype=ifn) and not assigned(tifnode(n).t1) then
          start:=single_statement(tifnode(n).right);
        if not assigned(start) or (start.nodetype<>whilerepeatn) then
          exit;
        loop:=twhilerepeatnode(start);
        step:=single_statement(loop.right);
        if not assigned(step) or
           (step.nodetype<>inlinen) or
           not(tinlinenode(step).inlinenumber in [in_inc_x,in_dec_x]) or
           (step.localswitches*[cs_check_range,cs_check_overflow]<>[]) then
          exit;
        counter:=tcallparanode(tinlinenode(step).left).left;
        if not(counter.nodetype in [loadn,temprefn]) or
           not(is_integer(counter.resultdef) or (counter.resultdef.typ=pointerdef)) or
           not(counter.resultdef.size in [4,8]) or
           not isprivatevar(counter) then
          exit;
        if (counter.nodetype=loadn) and
           (not(tloadnode(counter).symtableentry.typ in [localvarsym,paravarsym]) or
            not tabstractvarsym(tloadnode(counter).symtableentry).is_regvar(false)) then
          exit;
        { the step has to be a constant }
        hp:=tcallparanode(tinlinenode(step).left).right;
        if assigned(hp) and
           not is_constnode(tcallparanode(hp).left) then
          exit;
        info.counter:=counter;
        info.possible:=true;
        info.found:=false;
        foreachnodestatic(pm_postprocess,loop.left,@checkcondition,@info);
        if not info.found then
          exit;
        { the first index is calculated before the first check }
        if n.nodetype=ifn then
          foreachnodestatic(pm_postprocess,tifnode(n).left,@checkcondition,@info);
        if not info.possible then
          exit;

        storefilepos:=current_filepos;
        current_filepos:=n.fileinfo;
        temp:=ctempcreatenode.create(counter.resultdef,counter.resultdef.size,tt_persistent,true);
        block:=internalstatements(statements);
        addstatement(statements,temp);
        hp:=counter.getcopy;
        node_reset_flags(hp,[nf_write,nf_modify],[tnf_pass1_done]);
        addstatement(statements,cassignmentnode.create_internal(ctemprefnode.create(temp),hp));
        addstatement(statements,nextstep);

        body:=internalstatements(bodystatements);
        hp:=counter.getcopy;
        node_reset_flags(hp,[nf_write,nf_modify],[tnf_pass1_done]);
        addstatement(bodystatements,cassignmentnode.create_internal(hp,ctemprefnode.create(temp)));
        addstatement(bodystatements,nextstep);
        loop.right.free;
        loop.right:=body;

        addstatement(statements,n);
        addstatement(statements,ctempdeletenode.create(temp));
        exclude(n.transientflags,tnf_pass1_done);
        n:=block;
        exclude(loop.transientflags,tnf_pass1_done);
        do_firstpass(n);
        current_filepos:=storefilepos;
        pboolean(arg)^:=true;
        result:=fen_norecurse_false;
      end;


    function PrepareNextIndex(var n: tnode): boolean;
      begin
        result:=false;
{$ifdef aarch64}
        if not(cs_opt_regvar in current_settings.optimizerswitches) or
           (cs_opt_size in current_settings.optimizerswitches) or
           (current_procinfo.flags*[pi_has_assembler_block,pi_uses_exceptions,pi_has_interproclabel,
              pi_is_assembler]<>[]) then
          exit;
        foreachnodestatic(pm_postprocess,n,@changeloop,@result);
{$endif aarch64}
      end;

end.

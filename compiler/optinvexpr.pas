{
    Floating point calculations that give the same result in every iteration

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
  Calculations whose operands are not changed in a loop are done before it:

    repeat
      d:=2.0*y/n-1.0;
      s:=s+a[i]*(d/n);
      inc(i);
    until i=m;

  is replaced by

    d:=2.0*y/n-1.0;
    t:=d/n;
    repeat
      s:=s+a[i]*t;
      inc(i);
    until i=m;

  The first statement is only moved as a whole because d is used nowhere else.

  The calculation is then done even if the loop has no iterations at all. So this
  is only possible if it cannot raise an exception, and it is not done for what is
  only calculated under a condition.
}
unit optinvexpr;

{$i fpcdefs.inc}

  interface

    uses
      node;

    { returns true if something has been changed }
    function MoveCalculationsOutOfLoops(var n: tnode): boolean;

  implementation

    uses
      globtype,globals,compinnr,
      cpubase,
      symconst,symtype,symdef,symsym,
      defutil,defcmp,
      nutils,nbas,nld,nmem,ncnv,ncal,ncon,ninl,nflw,
      pass_1,
      procinfo;

    const
{$if defined(aarch64) or defined(wasm)}
      { floating point registers that may be used in a loop afterwards }
      maxrealused = 22;
{$else}
      { either there are too few registers, or exceptions are possible }
      maxrealused = 0;
{$endif}
      { more different variables are not worth the time }
      maxvars = 100;
      { functions that depend only on their parameter }
      purefunctions = [in_abs_real,in_sqr_real,in_sqrt_real];

    type
      tloopdata = object
        root: tnode;
        loop: twhilerepeatnode;
        { variables and temps the loop changes }
        written: array[0..maxvars-1] of pointer;
        writtencount: longint;
        { floating point variables and temps in the loop }
        realregs: array[0..maxrealused] of pointer;
        realregcount: longint;
        possible: boolean;
        { what has to be done before the loop }
        before: tblocknode;
        statements: tstatementnode;
        temps: array[0..maxrealused] of ttempcreatenode;
        { their values }
        tempvalues: array[0..maxrealused] of tnode;
        tempcount: longint;
        procedure init(aroot: tnode; aloop: twhilerepeatnode);
        procedure setwritten(p: pointer);
        function iswritten(p: pointer): boolean;
        procedure userealregister(p: pointer);
        function invariant(n: tnode): boolean;
        procedure addbefore(n: tnode);
        procedure replace(var n: tnode);
        function movable(n: tassignmentnode): boolean;
        procedure statement(var n: tnode);
        procedure run;
      end;
      ploopdata = ^tloopdata;

      tusecount = record
        sym: tsym;
        { stop here }
        last: tnode;
        found: boolean;
        count,
        writes: longint;
      end;
      pusecount = ^tusecount;


    { is n a variable that only this procedure accesses, and that is in a register? }
    function is_register_variable(n: tnode): boolean;
      var
        sym: tabstractnormalvarsym;
      begin
        result:=false;
        if (n.nodetype<>loadn) or
           assigned(tloadnode(n).left) or
           not(tloadnode(n).symtableentry.typ in [localvarsym,paravarsym]) then
          exit;
        sym:=tabstractnormalvarsym(tloadnode(n).symtableentry);
        result:=
          ((sym.owner=current_procinfo.procdef.localst) or
           (sym.owner=current_procinfo.procdef.parast)) and
          not sym.addr_taken and
          not sym.different_scope and
          (sym.varoptions*[vo_is_public,vo_is_external,vo_volatile,vo_is_thread_var,
             vo_is_typed_const,vo_has_local_copy]=[]) and
          sym.is_regvar(false) and
          ((sym.typ=localvarsym) or
           (sym.varspez in [vs_value,vs_const]));
      end;


    { the variable or temp n directly denotes }
    function variable_of(n: tnode): pointer;
      begin
        while n.nodetype in [typeconvn,subscriptn,vecn] do
          if n.nodetype=vecn then
            n:=tvecnode(n).left
          else
            n:=tunarynode(n).left;
        case n.nodetype of
          loadn:
            result:=tloadnode(n).symtableentry;
          temprefn:
            result:=ttemprefnode(n).tempinfo;
          else
            result:=nil;
        end;
      end;


    function markwritten(var n: tnode; arg: pointer): foreachnoderesult;
      begin
        result:=fen_false;
        if n.nodetype in [loadn,temprefn] then
          ploopdata(arg)^.setwritten(variable_of(n));
      end;


    { finds out what the loop changes, and whether it contains something that prevents everything }
    function scanloop(var n: tnode; arg: pointer): foreachnoderesult;
      var
        data: ploopdata;
      begin
        result:=fen_false;
        data:=ploopdata(arg);
        case n.nodetype of
          asmn,
          calln,
          tryexceptn,
          tryfinallyn,
          raisen,
          onn,
          labeln,
          goton:
            data^.possible:=false;
          loadn:
            begin
              if tloadnode(n).symtableentry.typ=absolutevarsym then
                { this can be any variable }
                data^.possible:=false;
              if n.flags*[nf_write,nf_modify,nf_address_taken]<>[] then
                data^.setwritten(tloadnode(n).symtableentry);
              if (n.resultdef.typ=floatdef) and is_register_variable(n) then
                data^.userealregister(tloadnode(n).symtableentry);
            end;
          temprefn:
            begin
              if n.flags*[nf_write,nf_modify,nf_address_taken]<>[] then
                data^.setwritten(ttemprefnode(n).tempinfo);
              if n.resultdef.typ=floatdef then
                data^.userealregister(ttemprefnode(n).tempinfo);
            end;
          tempcreaten:
            { does not exist before the loop }
            data^.setwritten(ttempcreatenode(n).tempinfo);
          assignn:
            data^.setwritten(variable_of(tassignmentnode(n).left));
          inlinen:
            if not(tinlinenode(n).inlinenumber in purefunctions) and
               assigned(tinlinenode(n).left) then
              foreachnodestatic(pm_postprocess,tinlinenode(n).left,@markwritten,arg);
          else
            ;
        end;
        if not data^.possible then
          result:=fen_norecurse_true;
      end;


    { counts how often a variable is used, up to a certain node }
    function countuses(var n: tnode; arg: pointer): foreachnoderesult;
      begin
        result:=fen_false;
        with pusecount(arg)^ do
          if found then
            result:=fen_norecurse_true
          else if n=last then
            begin
              found:=true;
              result:=fen_norecurse_true;
            end
          else if (n.nodetype=loadn) and (tloadnode(n).symtableentry=sym) then
            begin
              inc(count);
              if n.flags*[nf_write,nf_modify,nf_address_taken]<>[] then
                inc(writes);
            end;
      end;


    procedure usecount(var n: tnode; sym: tsym; out info: tusecount);
      begin
        fillchar(info,sizeof(info),0);
        info.sym:=sym;
        foreachnodestatic(pm_postprocess,n,@countuses,@info);
      end;


    { is n more than a value that is already in a register? }
    function is_calculation(n: tnode): boolean;
      begin
        while (n.nodetype=typeconvn) and (ttypeconvnode(n).convtype=tc_equal) do
          n:=ttypeconvnode(n).left;
        result:=(n.nodetype in [addn,subn,muln,slashn,unaryminusn,typeconvn,inlinen]) and
          (n.resultdef.typ=floatdef) and
          (tfloatdef(n.resultdef).floattype in [s32real,s64real]);
      end;


    { ************************** tloopdata ************************** }

    procedure tloopdata.init(aroot: tnode; aloop: twhilerepeatnode);
      begin
        root:=aroot;
        loop:=aloop;
        writtencount:=0;
        realregcount:=0;
        tempcount:=0;
        possible:=true;
        before:=nil;
        statements:=nil;
      end;


    procedure tloopdata.setwritten(p: pointer);
      begin
        if not assigned(p) or iswritten(p) then
          exit;
        if writtencount=maxvars then
          possible:=false
        else
          begin
            written[writtencount]:=p;
            inc(writtencount);
          end;
      end;


    function tloopdata.iswritten(p: pointer): boolean;
      var
        i: longint;
      begin
        for i:=0 to writtencount-1 do
          if written[i]=p then
            exit(true);
        result:=false;
      end;


    procedure tloopdata.userealregister(p: pointer);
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


    { does n have the same value in every iteration? }
    function tloopdata.invariant(n: tnode): boolean;
      begin
        result:=false;
        if n.localswitches*[cs_check_range,cs_check_overflow,cs_check_fpu_exceptions]<>[] then
          exit;
        case n.nodetype of
          realconstn,ordconstn:
            result:=true;
          loadn:
            result:=is_register_variable(n) and
              not iswritten(tloadnode(n).symtableentry);
          temprefn:
            result:=(ti_may_be_in_reg in ttemprefnode(n).tempflags) and
              not(ti_addr_taken in ttemprefnode(n).tempflags) and
              not iswritten(ttemprefnode(n).tempinfo);
          typeconvn:
            result:=
              (((ttypeconvnode(n).convtype in [tc_equal,tc_real_2_real,tc_int_2_real]) and
                (n.resultdef.typ=floatdef)) or
               ((ttypeconvnode(n).convtype in [tc_equal,tc_int_2_int]) and
                is_integer(n.resultdef))) and
              (is_integer(ttypeconvnode(n).left.resultdef) or
               (ttypeconvnode(n).left.resultdef.typ=floatdef)) and
              invariant(ttypeconvnode(n).left);
          addn,subn,muln,slashn:
            result:=((n.resultdef.typ=floatdef) or is_integer(n.resultdef)) and
              invariant(tbinarynode(n).left) and
              invariant(tbinarynode(n).right);
          unaryminusn:
            result:=((n.resultdef.typ=floatdef) or is_integer(n.resultdef)) and
              invariant(tunarynode(n).left);
          inlinen:
            result:=(tinlinenode(n).inlinenumber in purefunctions) and
              invariant(tinlinenode(n).left);
          else
            ;
        end;
      end;


    procedure tloopdata.addbefore(n: tnode);
      begin
        if not assigned(before) then
          before:=internalstatements(statements);
        addstatement(statements,n);
      end;


    { calculates n before the loop }
    procedure tloopdata.replace(var n: tnode);
      var
        temp: ttempcreatenode;
        hp: tnode;
        i: longint;
      begin
        { maybe we have it already }
        for i:=0 to tempcount-1 do
          if (temps[i].tempinfo^.typedef=n.resultdef) and
             tempvalues[i].isequal(n) then
            begin
              hp:=ctemprefnode.create(temps[i]);
              hp.fileinfo:=n.fileinfo;
              n.free;
              n:=hp;
              do_firstpass(n);
              exit;
            end;
        if (realregcount>=maxrealused) or (tempcount>high(temps)) then
          exit;
        temp:=ctempcreatenode.create(n.resultdef,n.resultdef.size,tt_persistent,true);
        temps[tempcount]:=temp;
        tempvalues[tempcount]:=n;
        inc(tempcount);
        userealregister(temp.tempinfo);
        addbefore(temp);
        hp:=ctemprefnode.create(temp);
        hp.fileinfo:=n.fileinfo;
        addbefore(cassignmentnode.create_internal(ctemprefnode.create(temp),n));
        n:=hp;
        do_firstpass(n);
      end;


    { can the whole assignment, which is always executed, be done before the loop? }
    function tloopdata.movable(n: tassignmentnode): boolean;
      var
        sym: tsym;
        info: tusecount;
        node: tnode;
        inloop: longint;
      begin
        result:=false;
        if (n.assigntype<>at_normal) or
           not is_register_variable(n.left) or
           (n.left.resultdef.typ<>floatdef) or
           not(tfloatdef(n.left.resultdef).floattype in [s32real,s64real]) or
           (n.right.resultdef.typ<>floatdef) or
           not invariant(n.right) then
          exit;
        sym:=tloadnode(n.left).symtableentry;
        if (sym.typ<>localvarsym) or
           (vo_is_funcret in tlocalvarsym(sym).varoptions) then
          exit;
        { no other assignment, and nothing may use the value from before it }
        node:=loop.right;
        fillchar(info,sizeof(info),0);
        info.sym:=sym;
        info.last:=n;
        foreachnodestatic(pm_postprocess,node,@countuses,@info);
        if not info.found or (info.count<>0) then
          exit;
        usecount(loop.left,sym,info);
        if info.count<>0 then
          exit;
        usecount(loop.right,sym,info);
        if info.writes<>1 then
          exit;
        inloop:=info.count;
        { statements that have already been moved can't contain the variable }
        usecount(root,sym,info);
        result:=info.count=inloop;
      end;


    function replaceinvariant(var n: tnode; arg: pointer): foreachnoderesult;
      begin
        result:=fen_false;
        if is_calculation(n) and
           (n.flags*[nf_write,nf_modify,nf_address_taken]=[]) and
           ploopdata(arg)^.invariant(n) then
          begin
            ploopdata(arg)^.replace(n);
            result:=fen_norecurse_false;
          end
        else if (n.nodetype in [blockn,statementn,ifn,whilerepeatn,forn,casen]) or
           ((n.nodetype=inlinen) and
            (tinlinenode(n).inlinenumber in [in_pair_x,in_vectorloop_x])) then
          { the operands have a certain form, or might not be calculated }
          result:=fen_norecurse_false;
      end;


    { n is executed in every iteration }
    procedure tloopdata.statement(var n: tnode);
      var
        hp: tstatementnode;
        i: longint;
        sym: tsym;
      begin
        if not assigned(n) then
          exit;
        case n.nodetype of
          blockn:
            statement(tblocknode(n).left);
          statementn:
            begin
              hp:=tstatementnode(n);
              while assigned(hp) do
                begin
                  statement(hp.left);
                  hp:=tstatementnode(hp.right);
                end;
            end;
          assignn:
            if movable(tassignmentnode(n)) then
              begin
                sym:=tloadnode(tassignmentnode(n).left).symtableentry;
                addbefore(n);
                n:=cnothingnode.create;
                do_firstpass(n);
                { from now on it is not changed in the loop }
                for i:=0 to writtencount-1 do
                  if written[i]=pointer(sym) then
                    written[i]:=nil;
              end
            else
              foreachnodestatic(pm_postprocess,n,@replaceinvariant,@self);
          inlinen:
            foreachnodestatic(pm_postprocess,n,@replaceinvariant,@self);
          ifn:
            foreachnodestatic(pm_postprocess,tifnode(n).left,@replaceinvariant,@self);
          else
            ;
        end;
      end;


    procedure tloopdata.run;
      var
        node: tnode;
      begin
        node:=loop;
        foreachnodestatic(pm_postprocess,node,@scanloop,@self);
        if not possible then
          exit;
        statement(loop.right);
        foreachnodestatic(pm_postprocess,loop.left,@replaceinvariant,@self);
      end;


    { ************************* search loops ************************* }

    type
      tsearchinfo = record
        root: tnode;
        changed: boolean;
      end;
      psearchinfo = ^tsearchinfo;

    function changeloop(var n: tnode; arg: pointer): foreachnoderesult;
      var
        data: ^tloopdata;
        storefilepos: tfileposinfo;
        i: longint;
      begin
        result:=fen_false;
        if n.nodetype<>whilerepeatn then
          exit;
        storefilepos:=current_filepos;
        current_filepos:=n.fileinfo;
        new(data);
        data^.init(psearchinfo(arg)^.root,twhilerepeatnode(n));
        data^.run;
        if assigned(data^.before) then
          begin
            data^.addbefore(n);
            for i:=0 to data^.tempcount-1 do
              data^.addbefore(ctempdeletenode.create(data^.temps[i]));
            n:=data^.before;
            do_firstpass(n);
            psearchinfo(arg)^.changed:=true;
          end;
        dispose(data);
        current_filepos:=storefilepos;
      end;


    function MoveCalculationsOutOfLoops(var n: tnode): boolean;
      var
        info: tsearchinfo;
      begin
        result:=false;
        if (maxrealused=0) or
           not(cs_opt_regvar in current_settings.optimizerswitches) or
           { a loop might have more than one entry, or no variables are in registers }
           (current_procinfo.flags*[pi_has_assembler_block,pi_uses_exceptions,pi_has_interproclabel,
              pi_is_assembler]<>[]) or
           ((pi_has_label in current_procinfo.flags) and
            not current_procinfo.only_tail_label) then
          exit;
        info.root:=n;
        info.changed:=false;
        { the innermost loops first, so that something can be moved out of several loops }
        foreachnodestatic(pm_preprocess,n,@changeloop,@info);
        result:=info.changed;
      end;

end.

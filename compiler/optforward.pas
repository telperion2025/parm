{
    Use values in registers instead of reading them back from memory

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
  CSE only looks at one statement at a time. In

    p^.x:=p^.x+p^.dx;
    if p^.x>30 then
      begin
        p^.x:=30;
        p^.dx:=-p^.dx;
      end
    else if p^.x<-30 then
      ...

  p^.x and p^.dx are read again although their values are known. This unit keeps
  them in temps:

    t2:=p^.dx;
    t1:=p^.x+t2;
    p^.x:=t1;
    if t1>30 then
      ...

  A temp always has the same value as the location in memory, as long as it is
  known what the statements do. It is given up

    - if something else is written that might be the same location. Two locations
      are only known to be different if they are different parts of the same record
      or array
    - if a part of the address, e.g. p, is changed
    - at calls, labels and everything else that isn't known
    - at the begin and the end of a loop, so a loop that waits until another
      thread has changed something still works

  Nothing is written later or read earlier than before, except that a value is read
  before the statement that reads it first.
}
unit optforward;

{$i fpcdefs.inc}

  interface

    uses
      node;

    { returns true if something has been changed }
    function KeepValuesInRegisters(var n: tnode): boolean;

  implementation

    uses
      globtype,globals,cclasses,constexp,compinnr,
      symconst,symbase,symtype,symdef,symsym,
      cgbase,cgutils,defutil,defcmp,
      nutils,nbas,nld,nmem,nadd,ncnv,ncon,ninl,nflw,nset,ncal,
      pass_1,
      procinfo;

    const
      { so many values may be kept at the same time }
      maxvalues = 8;
      maxrounds = 3;
      maxdefinitions = 4;

    type
      pnode = ^tnode;

      { how a location is addressed: offset bytes after the address base. If
        whole is true, base is the location itself or an element of an array
        with an unknown index that contains it }
      tlocation = record
        base: tnode;
        whole: boolean;
        offset,
        size: asizeint;
      end;

      pdefinition = ^tdefinition;
      tdefinition = record
        slot: pnode;
        assignment: tassignmentnode;
        { is the value read afterwards? }
        used: boolean;
      end;

      { a location whose value is in a temp }
      pgroup = ^tgroup;
      tgroup = record
        node: tnode;
        location: tlocation;
        { the temp is created before this statement and deleted at the end
          of its block }
        start: tstatementnode;
        { <>nil if the value is read first: the statement before which this is done }
        firstslot: pnode;
        definitions,
        reads: TFPList;
        temp: ttempcreatenode;
      end;

      tentry = record
        group: pgroup;
        { <>nil if group^.start has to be changed if the entry is used again }
        newstart: tstatementnode;
        { the assignments that the value might come from and that are not used yet }
        defcount: longint;
        definitions: array[0..maxdefinitions-1] of pdefinition;
      end;

      tstate = record
        { the code after this isn't reached }
        dead: boolean;
        count: longint;
        entries: array[0..maxvalues-1] of tentry;
      end;

      tforwarder = object
        groups: TFPList;
        state: tstate;
        { the innermost statement of a block }
        statement: tstatementnode;
        exitseen: boolean;
        constructor init;
        destructor done;
        procedure clear;
        procedure remove(i: longint);
        procedure removevariable(n: tnode);
        procedure written(n: tnode);
        function find(n: tnode): longint;
        procedure use(i: longint);
        procedure useddefinitions(var entry: tentry);
        function add(n: tnode; const location: tlocation): pgroup;
        procedure read(var n: tnode; slot: pnode);
        procedure readexpression(var n: tnode; slot: pnode);
        procedure expression(var n: tnode; slot: pnode);
        procedure address(n: tnode; slot: pnode);
        procedure assignment(var n: tnode);
        procedure inlined(var n: tnode);
        procedure branch(var n: tnode; const before: tstate; var after: tstate);
        procedure merge(const before, other: tstate);
        procedure block(n: tblocknode);
        procedure process(var n: tnode);
        function change: boolean;
      end;


    { ************************** locations ************************** }

    { a variable that is only changed by assignments to it }
    function isregistervariable(n: tnode): boolean;
      var
        sym: tsym;
      begin
        result:=false;
        if n.nodetype=temprefn then
          result:=(ttemprefnode(n).tempflags*[ti_may_be_in_reg,ti_addr_taken,ti_executeinitialisation,
            ti_reference,ti_readonly]=[ti_may_be_in_reg])
        else if (n.nodetype=loadn) and
           not assigned(tloadnode(n).left) then
          begin
            sym:=tsym(tloadnode(n).symtableentry);
            if sym.typ in [localvarsym,paravarsym] then
              result:=tabstractvarsym(sym).is_regvar(false) and
                not(vo_volatile in tabstractvarsym(sym).varoptions) and
                not tabstractvarsym(sym).addr_taken and
                not tabstractvarsym(sym).different_scope and
                not((sym.typ=paravarsym) and
                    (tparavarsym(sym).varspez in [vs_var,vs_out,vs_constref]));
          end;
      end;


    { can n be calculated again at any time, with the same result while the
      variables in it don't change? }
    function issimple(n: tnode): boolean;
      begin
        case n.nodetype of
          loadn,
          temprefn:
            result:=isregistervariable(n);
          ordconstn:
            result:=true;
          typeconvn:
            result:=(n.resultdef.typ in [orddef,enumdef,pointerdef,classrefdef,objectdef]) and
              not is_managed_type(n.resultdef) and
              (ttypeconvnode(n).left.resultdef.typ in [orddef,enumdef,pointerdef,classrefdef,objectdef]) and
              (n.localswitches*[cs_check_range,cs_check_overflow]=[]) and
              not(nf_absolute in n.flags) and
              issimple(ttypeconvnode(n).left);
          addn,subn,muln:
            result:=(n.resultdef.typ in [orddef,pointerdef]) and
              (n.localswitches*[cs_check_range,cs_check_overflow]=[]) and
              issimple(tbinarynode(n).left) and
              issimple(tbinarynode(n).right);
          else
            result:=false;
        end;
      end;


    { also used for records and arrays }
    function getlocation(n: tnode; out location: tlocation): boolean;
      var
        vec: tvecnode;
        def: tdef;
        first: tconstexprint;
      begin
        result:=false;
        location.base:=nil;
        location.whole:=false;
        location.offset:=0;
        location.size:=0;
        if (n.resultdef.typ in [formaldef,filedef,variantdef]) or
           is_open_array(n.resultdef) or
           is_managed_type(n.resultdef) then
          exit;
        location.size:=n.resultdef.size;
        repeat
          if is_bitpacked_access(n) then
            exit;
          case n.nodetype of
            subscriptn:
              begin
                inc(location.offset,tsubscriptnode(n).vs.fieldoffset);
                n:=tsubscriptnode(n).left;
                if is_implicit_pointer_object_type(n.resultdef) then
                  begin
                    location.base:=n;
                    break;
                  end;
                if not(n.resultdef.typ in [recorddef,objectdef]) then
                  exit;
              end;
            derefn:
              begin
                location.base:=tderefnode(n).left;
                break;
              end;
            vecn:
              begin
                vec:=tvecnode(n);
                def:=vec.left.resultdef;
                if (vec.localswitches*[cs_check_range,cs_check_overflow]<>[]) or
                   (vec.right.nodetype=rangen) then
                  exit;
                if def.typ=pointerdef then
                  first:=0
                else if (def.typ=arraydef) and
                        not is_special_array(def) and
                        not is_packed_array(def) then
                  first:=tarraydef(def).lowrange
                else
                  exit;
                if (vec.right.nodetype<>ordconstn) or
                   (tordconstnode(vec.right).value-first>int64(high(longint))) or
                   (tordconstnode(vec.right).value-first<int64(low(longint))) or
                   { the product must not overflow }
                   (n.resultdef.size div 2>high(longint) div 2) then
                  begin
                    { the pointer and the index must not change }
                    location.base:=n;
                    location.whole:=true;
                    break;
                  end;
                inc(location.offset,(tordconstnode(vec.right).value-first).svalue*n.resultdef.size);
                n:=vec.left;
                if def.typ=pointerdef then
                  begin
                    location.base:=n;
                    break;
                  end;
              end;
            else
              exit;
          end;
        until false;
        if not location.whole then
          result:=issimple(location.base)
        else
          begin
            { the address of the array }
            vec:=tvecnode(location.base);
            n:=vec.left;
            result:=issimple(vec.right);
            if n.resultdef.typ=pointerdef then
              result:=result and issimple(n)
            else
              begin
                while result and (n.nodetype<>derefn) do
                  case n.nodetype of
                    subscriptn:
                      begin
                        n:=tsubscriptnode(n).left;
                        if is_implicit_pointer_object_type(n.resultdef) then
                          begin
                            result:=issimple(n);
                            exit;
                          end;
                      end;
                    vecn:
                      begin
                        result:=not is_special_array(tvecnode(n).left.resultdef) and
                          (tvecnode(n).left.resultdef.typ=arraydef) and
                          issimple(tvecnode(n).right);
                        n:=tvecnode(n).left;
                      end;
                    else
                      result:=false;
                  end;
                result:=result and issimple(tderefnode(n).left);
              end;
          end;
      end;


    { are they never the same? }
    function different(const a, b: tlocation): boolean;
      begin
        result:=(a.whole=b.whole) and
          ((a.offset+a.size<=b.offset) or (b.offset+b.size<=a.offset)) and
          a.base.isequal(b.base);
      end;


    { can the value of n be in a register? }
    function isvalue(n: tnode): boolean;
      begin
        result:=
          (n.nodetype in [subscriptn,derefn,vecn]) and
          ((n.resultdef.typ in [orddef,enumdef,pointerdef]) or
           ((n.resultdef.typ=floatdef) and
            (tfloatdef(n.resultdef).floattype in [s32real,s64real]))) and
          (n.resultdef.size in [1,2,4,8]) and
          tstoreddef(n.resultdef).is_intregable=(n.resultdef.typ<>floatdef);
      end;


    { only calculates something }
    function checkpure(var n: tnode; arg: pointer): foreachnoderesult;
      begin
        result:=fen_false;
        case n.nodetype of
          addn,muln,subn,divn,modn,slashn,andn,orn,xorn,notn,shln,shrn,unaryminusn,unaryplusn,
          equaln,unequaln,ltn,lten,gtn,gten,
          typeconvn,subscriptn,derefn,addrn,
          ordconstn,realconstn,pointerconstn,niln,setconstn,inn,callparan:
            ;
          vecn:
            if cs_check_range in n.localswitches then
              result:=fen_norecurse_true;
          loadn:
            if assigned(tloadnode(n).left) or
               not(tloadnode(n).symtableentry.typ in [localvarsym,paravarsym,staticvarsym]) or
               (vo_volatile in tabstractvarsym(tloadnode(n).symtableentry).varoptions) then
              result:=fen_norecurse_true;
          temprefn:
            if ti_executeinitialisation in ttemprefnode(n).tempflags then
              result:=fen_norecurse_true;
          inlinen:
            if not(tinlinenode(n).inlinenumber in [in_abs_long,in_abs_real,in_sqr_real,in_sqrt_real,
                 in_fma_single,in_fma_double,in_ord_x,in_chr_byte]) then
              result:=fen_norecurse_true;
          else
            result:=fen_norecurse_true;
        end;
      end;


    function ispure(n: tnode): boolean;
      begin
        result:=not foreachnodestatic(pm_postprocess,n,@checkpure,nil);
      end;


    { is the variable v used in n? }
    function findvariable(var n: tnode; arg: pointer): foreachnoderesult;
      begin
        result:=fen_false;
        if (n.nodetype in [loadn,temprefn]) and
           n.isequal(tnode(arg)) then
          result:=fen_norecurse_true;
      end;


    function findtemp(var n: tnode; arg: pointer): foreachnoderesult;
      begin
        result:=fen_false;
        if (n.nodetype=temprefn) and
           (ttemprefnode(n).tempinfo=ptempinfo(arg)) then
          result:=fen_norecurse_true;
      end;


    { ************************** tforwarder ************************** }

    constructor tforwarder.init;
      begin
        groups:=TFPList.create;
        fillchar(state,sizeof(state),0);
        statement:=nil;
        exitseen:=false;
      end;


    destructor tforwarder.done;
      var
        i, j: longint;
        group: pgroup;
      begin
        for i:=0 to groups.count-1 do
          begin
            group:=pgroup(groups[i]);
            for j:=0 to group^.definitions.count-1 do
              dispose(pdefinition(group^.definitions[j]));
            group^.definitions.free;
            group^.reads.free;
            group^.node.free;
            dispose(group);
          end;
        groups.free;
      end;


    procedure tforwarder.clear;
      begin
        state.count:=0;
      end;


    procedure tforwarder.remove(i: longint);
      begin
        dec(state.count);
        state.entries[i]:=state.entries[state.count];
      end;


    { the variable n gets another value }
    procedure tforwarder.removevariable(n: tnode);
      var
        i: longint;
      begin
        for i:=state.count-1 downto 0 do
          if foreachnodestatic(pm_postprocess,state.entries[i].group^.node,@findvariable,n) then
            remove(i);
      end;


    { the location n gets another value }
    procedure tforwarder.written(n: tnode);
      var
        location: tlocation;
        i: longint;
      begin
        if n.nodetype in [loadn,temprefn] then
          begin
            if isregistervariable(n) then
              removevariable(n)
            else
              clear;
          end
        else if getlocation(n,location) then
          begin
            for i:=state.count-1 downto 0 do
              if not different(state.entries[i].group^.location,location) then
                remove(i);
          end
        else
          clear;
      end;


    function tforwarder.find(n: tnode): longint;
      begin
        for result:=0 to state.count-1 do
          with state.entries[result].group^ do
            if equal_defs(node.resultdef,n.resultdef) and
               node.isequal(n) then
              exit;
        result:=-1;
      end;


    procedure tforwarder.use(i: longint);
      begin
        with state.entries[i] do
          if assigned(newstart) then
            begin
              group^.start:=newstart;
              newstart:=nil;
            end;
      end;


    procedure tforwarder.useddefinitions(var entry: tentry);
      var
        i: longint;
      begin
        for i:=0 to entry.defcount-1 do
          entry.definitions[i]^.used:=true;
        entry.defcount:=0;
      end;


    function tforwarder.add(n: tnode; const location: tlocation): pgroup;
      begin
        result:=nil;
        if state.dead or
           not assigned(statement) or
           (state.count>=maxvalues) then
          exit;
        new(result);
        { the original nodes might be changed }
        result^.node:=n.getcopy;
        getlocation(result^.node,result^.location);
        result^.start:=statement;
        result^.firstslot:=nil;
        result^.definitions:=TFPList.create;
        result^.reads:=TFPList.create;
        result^.temp:=nil;
        groups.add(result);
        state.entries[state.count].group:=result;
        state.entries[state.count].newstart:=nil;
        state.entries[state.count].defcount:=0;
        inc(state.count);
      end;


    { the value of n is read. If slot<>nil, this happens always if the statement
      slot^ is executed }
    procedure tforwarder.read(var n: tnode; slot: pnode);
      var
        i: longint;
        location: tlocation;
        group: pgroup;
      begin
        if state.dead or
           not isvalue(n) then
          exit;
        i:=find(n);
        if i>=0 then
          begin
            use(i);
            useddefinitions(state.entries[i]);
            state.entries[i].group^.reads.add(@n);
          end
        else if assigned(slot) and
           getlocation(n,location) then
          begin
            group:=add(n,location);
            if assigned(group) then
              begin
                group^.firstslot:=slot;
                group^.reads.add(@n);
              end;
          end;
      end;


    { n is a location, look at the values that are needed for its address }
    procedure tforwarder.address(n: tnode; slot: pnode);
      begin
        case n.nodetype of
          subscriptn:
            if is_implicit_pointer_object_type(tsubscriptnode(n).left.resultdef) then
              readexpression(tsubscriptnode(n).left,slot)
            else
              address(tsubscriptnode(n).left,slot);
          derefn:
            readexpression(tderefnode(n).left,slot);
          vecn:
            begin
              if tvecnode(n).left.resultdef.typ=pointerdef then
                readexpression(tvecnode(n).left,slot)
              else
                address(tvecnode(n).left,slot);
              readexpression(tvecnode(n).right,slot);
            end;
          else
            ;
        end;
      end;


    procedure tforwarder.readexpression(var n: tnode; slot: pnode);
      begin
        if not assigned(n) then
          exit;
        case n.nodetype of
          subscriptn,
          derefn,
          vecn:
            { if it is replaced, the address isn't needed any more }
            if isvalue(n) and (find(n)>=0) then
              read(n,slot)
            else
              begin
                address(n,slot);
                read(n,slot);
              end;
          addrn:
            address(tunarynode(n).left,slot);
          typeconvn:
            { the same bytes as another type? }
            if (nf_absolute in n.flags) or
               ((n.resultdef.typ=floatdef)<>(ttypeconvnode(n).left.resultdef.typ=floatdef)) and
               not(ttypeconvnode(n).convtype in [tc_int_2_real]) or
               not(n.resultdef.typ in [orddef,enumdef,pointerdef,floatdef,classrefdef,objectdef]) then
              address(ttypeconvnode(n).left,slot)
            else
              readexpression(ttypeconvnode(n).left,slot);
          andn,
          orn:
            begin
              readexpression(tbinarynode(n).left,slot);
              if is_boolean(n.resultdef) and doshortbooleval(n) then
                readexpression(tbinarynode(n).right,nil)
              else
                readexpression(tbinarynode(n).right,slot);
            end;
          else
            if n is tbinarynode then
              begin
                readexpression(tbinarynode(n).left,slot);
                readexpression(tbinarynode(n).right,slot);
              end
            else if n is tunarynode then
              readexpression(tunarynode(n).left,slot);
        end;
      end;


    { an expression that is part of the statement slot^ }
    procedure tforwarder.expression(var n: tnode; slot: pnode);
      begin
        if not assigned(n) then
          exit;
        if ispure(n) then
          readexpression(n,slot)
        else
          clear;
      end;


    procedure tforwarder.assignment(var n: tnode);
      var
        a: tassignmentnode;
        location: tlocation;
        definition: pdefinition;
        group: pgroup;
        i: longint;
      begin
        a:=tassignmentnode(n);
        if not assigned(a.left.resultdef) or
           not assigned(a.right.resultdef) or
           is_managed_type(a.left.resultdef) or
           not ispure(a.left) or
           not ispure(a.right) then
          begin
            clear;
            exit;
          end;
        { copying records or arrays doesn't need their values }
        if a.right.resultdef.typ in [recorddef,arraydef,setdef,objectdef,procvardef] then
          address(a.right,@n)
        else
          readexpression(a.right,@n);
        address(a.left,@n);

        group:=nil;
        if isvalue(a.left) and
           equal_defs(a.left.resultdef,a.right.resultdef) and
           not(nf_absolute in a.left.flags) and
           getlocation(a.left,location) then
          begin
            i:=find(a.left);
            if i>=0 then
              begin
                { the temp gets the new value as well }
                group:=state.entries[i].group;
                use(i);
                remove(i);
              end;
            written(a.left);
            if assigned(group) then
              begin
                state.entries[state.count].group:=group;
                state.entries[state.count].newstart:=nil;
                state.entries[state.count].defcount:=0;
                inc(state.count);
              end
            else
              group:=add(a.left,location);
            if assigned(group) then
              begin
                new(definition);
                definition^.slot:=@n;
                definition^.assignment:=a;
                definition^.used:=false;
                { the entry is the last one }
                with state.entries[state.count-1] do
                  begin
                    definitions[0]:=definition;
                    defcount:=1;
                  end;
                group^.definitions.add(definition);
              end;
          end
        else
          written(a.left);
      end;


    { inlined routines that change a variable }
    procedure tforwarder.inlined(var n: tnode);
      var
        para, target: tcallparanode;
        p: tnode;
      begin
        if not(tinlinenode(n).inlinenumber in [in_inc_x,in_dec_x]) or
           (n.localswitches*[cs_check_overflow,cs_check_range]<>[]) or
           (tinlinenode(n).left.nodetype<>callparan) then
          begin
            clear;
            exit;
          end;
        target:=tcallparanode(tinlinenode(n).left);
        para:=target;
        while assigned(para) do
          begin
            if not ispure(para.left) then
              begin
                clear;
                exit;
              end;
            para:=tcallparanode(para.right);
          end;
        para:=tcallparanode(target.right);
        while assigned(para) do
          begin
            readexpression(para.left,@n);
            para:=tcallparanode(para.right);
          end;
        p:=target.left;
        address(p,@n);
        written(p);
      end;


    { process the branch n and set after to the state at its end }
    procedure tforwarder.branch(var n: tnode; const before: tstate; var after: tstate);
      begin
        state:=before;
        if assigned(n) then
          process(n);
        after:=state;
      end;


    { two branches meet here. Values that were not known before
      them are of no use, as their temps don't exist here }
    procedure tforwarder.merge(const before, other: tstate);

      function contains(const s: tstate; group: pgroup): boolean;
        var
          i: longint;
        begin
          result:=s.dead;
          for i:=0 to s.count-1 do
            if s.entries[i].group=group then
              exit(true);
        end;

      procedure adddefinitions(const s: tstate; var entry: tentry);
        var
          i, j, k: longint;
          known: boolean;
        begin
          if s.dead then
            exit;
          for i:=0 to s.count-1 do
            if s.entries[i].group=entry.group then
              for j:=0 to s.entries[i].defcount-1 do
                begin
                  known:=false;
                  for k:=0 to entry.defcount-1 do
                    known:=known or (entry.definitions[k]=s.entries[i].definitions[j]);
                  if known then
                    continue;
                  if entry.defcount=maxdefinitions then
                    s.entries[i].definitions[j]^.used:=true
                  else
                    begin
                      entry.definitions[entry.defcount]:=s.entries[i].definitions[j];
                      inc(entry.defcount);
                    end;
                end;
        end;

      var
        i: longint;
        new: tstate;
      begin
        new.dead:=state.dead and other.dead;
        new.count:=0;
        if not new.dead then
          for i:=0 to before.count-1 do
            if contains(state,before.entries[i].group) and
               contains(other,before.entries[i].group) then
              begin
                new.entries[new.count]:=before.entries[i];
                new.entries[new.count].defcount:=0;
                adddefinitions(state,new.entries[new.count]);
                adddefinitions(other,new.entries[new.count]);
                inc(new.count);
              end;
        state:=new;
      end;


    procedure tforwarder.block(n: tblocknode);
      var
        s, outer: tstatementnode;
        oldexitseen: boolean;
        i, oldcount: longint;
        before: tstate;
        j: longint;
        known: boolean;
      begin
        oldexitseen:=exitseen;
        if nf_block_with_exit in n.flags then
          exitseen:=false;
        before:=state;
        outer:=statement;
        s:=tstatementnode(n.statements);
        while assigned(s) do
          begin
            statement:=s;
            if assigned(s.left) then
              process(s.left);
            s:=tstatementnode(s.right);
          end;
        statement:=outer;
        if nf_block_with_exit in n.flags then
          begin
            if exitseen then
              begin
                clear;
                state.dead:=before.dead;
              end;
            exitseen:=oldexitseen;
          end;
        { values that became known in this block }
        oldcount:=state.count;
        for i:=oldcount-1 downto 0 do
          begin
            known:=false;
            for j:=0 to before.count-1 do
              if before.entries[j].group=state.entries[i].group then
                begin
                  known:=true;
                  if not assigned(before.entries[j].newstart) then
                    state.entries[i].newstart:=nil;
                end;
            if not known then
              begin
                if assigned(outer) then
                  state.entries[i].newstart:=outer
                else
                  remove(i);
              end;
          end;
      end;


    procedure tforwarder.process(var n: tnode);
      var
        before, afterthen: tstate;
        i: longint;
      begin
        case n.nodetype of
          blockn:
            block(tblocknode(n));
          nothingn:
            ;
          tempcreaten:
            if assigned(ttempcreatenode(n).tempinfo^.tempinitcode) then
              clear;
          tempdeleten:
            for i:=state.count-1 downto 0 do
              { the nodes that use the temp can't be compared with n }
              if foreachnodestatic(pm_postprocess,state.entries[i].group^.node,@findtemp,ttempdeletenode(n).tempinfo) then
                remove(i);
          assignn:
            assignment(n);
          inlinen:
            inlined(n);
          ifn:
            begin
              expression(tifnode(n).left,@n);
              before:=state;
              branch(tifnode(n).right,before,afterthen);
              state:=before;
              if assigned(tifnode(n).t1) then
                process(tifnode(n).t1);
              merge(before,afterthen);
            end;
          whilerepeatn:
            begin
              clear;
              process(twhilerepeatnode(n).right);
              clear;
              state.dead:=false;
            end;
          casen:
            begin
              clear;
              for i:=0 to tcasenode(n).blocks.count-1 do
                begin
                  process(pcaseblock(tcasenode(n).blocks[i])^.statement);
                  clear;
                  state.dead:=false;
                end;
              if assigned(tcasenode(n).elseblock) then
                process(tcasenode(n).elseblock);
              clear;
              state.dead:=false;
            end;
          exitn:
            begin
              if assigned(texitnode(n).left) then
                clear;
              exitseen:=true;
              state.dead:=true;
            end;
          breakn,
          continuen,
          goton:
            state.dead:=true;
          labeln:
            begin
              clear;
              state.dead:=false;
            end;
          else
            begin
              { it might contain labels }
              clear;
              state.dead:=false;
            end;
        end;
      end;


    { puts s before the statement n }
    procedure putbefore(s: tnode; var n: tnode);
      var
        statements: tstatementnode;
        block: tblocknode;
      begin
        block:=internalstatements(statements);
        addstatement(statements,s);
        addstatement(statements,n);
        n:=block;
      end;


    { a statement for a list that has been processed by firstpass already. Calling
      firstpass could replace statements in the list that are still needed here }
    function newstatement(n, next: tnode): tstatementnode;
      begin
        do_firstpass(n);
        result:=cstatementnode.create(n,next);
        result.resultdef:=voidtype;
        result.expectloc:=LOC_VOID;
        include(result.transientflags,tnf_pass1_done);
      end;


    function tforwarder.change: boolean;
      var
        group: pgroup;
        i, j: longint;
        s: tstatementnode;
        n: tnode;
        slot: pnode;
      begin
        result:=false;
        for i:=0 to groups.count-1 do
          begin
            group:=pgroup(groups[i]);
            { the value has to be used again }
            if group^.reads.count<1+ord(assigned(group^.firstslot)) then
              continue;
            result:=true;
            current_filepos:=group^.node.fileinfo;
            group^.temp:=ctempcreatenode.create(group^.node.resultdef,group^.node.resultdef.size,tt_persistent,true);
            n:=group^.temp;
            do_firstpass(n);
            for j:=0 to group^.definitions.count-1 do
              with pdefinition(group^.definitions[j])^ do
                if used then
                begin
                  current_filepos:=assignment.fileinfo;
                  n:=cassignmentnode.create_internal(ctemprefnode.create(group^.temp),assignment.right);
                  assignment.right:=ctemprefnode.create(group^.temp);
                  do_firstpass(assignment.right);
                  putbefore(n,slot^);
                end;
          end;
        if not result then
          exit;
        for i:=0 to groups.count-1 do
          begin
            group:=pgroup(groups[i]);
            if not assigned(group^.temp) then
              continue;
            for j:=0 to group^.reads.count-1 do
              begin
                slot:=pnode(group^.reads[j]);
                current_filepos:=slot^.fileinfo;
                slot^.free;
                slot^:=ctemprefnode.create(group^.temp);
                do_firstpass(slot^);
              end;
          end;
        { a value that is read first might be needed to calculate another one, so
          this comes before the definitions }
        for i:=0 to groups.count-1 do
          begin
            group:=pgroup(groups[i]);
            if assigned(group^.temp) and
               assigned(group^.firstslot) then
              begin
                current_filepos:=group^.node.fileinfo;
                putbefore(cassignmentnode.create_internal(ctemprefnode.create(group^.temp),group^.node.getcopy),
                  group^.firstslot^);
              end;
          end;
        for i:=0 to groups.count-1 do
          begin
            group:=pgroup(groups[i]);
            if not assigned(group^.temp) then
              continue;
            for j:=0 to group^.definitions.count-1 do
              if pdefinition(group^.definitions[j])^.used then
                do_firstpass(pdefinition(group^.definitions[j])^.slot^);
            if assigned(group^.firstslot) then
              do_firstpass(group^.firstslot^);
          end;
        { this changes the slots }
        for i:=0 to groups.count-1 do
          begin
            group:=pgroup(groups[i]);
            if not assigned(group^.temp) then
              continue;
            current_filepos:=group^.node.fileinfo;
            s:=group^.start;
            s.right:=newstatement(s.left,s.right);
            s.left:=group^.temp;
            repeat
              s:=tstatementnode(s.right);
            until not assigned(s.right);
            s.right:=newstatement(ctempdeletenode.create(group^.temp),nil);
          end;
      end;


    function KeepValuesInRegisters(var n: tnode): boolean;
      var
        forwarder: tforwarder;
        storefilepos: tfileposinfo;
        changed: boolean;
        round: longint;
      begin
        result:=false;
        if not(cs_opt_regvar in current_settings.optimizerswitches) or
           { no variables in registers in these cases, see is_regvar }
           (current_procinfo.flags*[pi_has_assembler_block,pi_uses_exceptions,pi_has_interproclabel,
              pi_is_assembler]<>[]) then
          exit;
        storefilepos:=current_filepos;
        { a pointer that is in a temp now might be used to read other values }
        for round:=1 to maxrounds do
          begin
            forwarder.init;
            forwarder.process(n);
            changed:=forwarder.change;
            forwarder.done;
            if not changed then
              break;
            result:=true;
          end;
        current_filepos:=storefilepos;
      end;

end.

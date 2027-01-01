{
    Scalar replacement: parts of arrays and records in registers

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
  Local arrays and records are always in memory. If a loop uses only certain
  numbers of them, these can be in registers while the loop runs:

    for s:=1 to n do
      b[1].x:=b[1].x+b[0].y;

  is replaced by

    t1:=b[1].x; t2:=b[0].y;
    for s:=1 to n do
      t1:=t1+t2;
    b[1].x:=t1;

  Such a number is called a part here: a place in a variable that is known during
  the compilation. Everything else that is accessed in the loop must be known
  not to overlap with it.

  Often the parts only become known if a short loop inside the loop is written
  out:

    for s:=1 to n do
      for i:=0 to 4 do
        for j:=i+1 to 4 do
          b[i].x:=b[i].x+b[j].y;

  This is done if most accesses are in registers afterwards.
}
unit optscalar;

{$i fpcdefs.inc}

{ $define DEBUG_OPTSCALAR}

  interface

    uses
      node;

    type
      { called before the first change of the tree }
      tbeforescalarreplace = procedure of object;

    { returns true if something has been changed }
    function ReplaceScalarsInLoops(var node : tnode;beforechange : tbeforescalarreplace) : boolean;

  implementation

    uses
      cutils,compinnr,
      globtype,globals,constexp,verbose,
      symconst,symbase,symtype,symdef,symsym,symtable,
      defutil,defcmp,
      nutils,pass_1,
      nbas,ncal,ncnv,ncon,nflw,ninl,nld,nmem,nset,
      paramgr,procinfo,
      optpair;

    const
      { how many parts may be in registers at once }
      max_float_parts = 24;
      { and if two of them might share a register }
      max_paired_float_parts = 40;
      max_int_parts = 12;
      { size of a loop after the loops inside it have been written out }
      max_unrolled_nodes = 2500;
      { more different places are not worth the time }
      max_parts = 200;

      { everything else might leave the loop, or access the variables in an
        unknown way }
      harmless_nodes = [addn,muln,subn,divn,symdifn,modn,assignn,loadn,rangen,
        ltn,lten,gtn,gten,equaln,unequaln,inn,orn,xorn,shrn,shln,slashn,andn,
        subscriptn,derefn,addrn,ordconstn,typeconvn,callparan,realconstn,
        unaryminusn,unaryplusn,vecn,pointerconstn,stringconstn,notn,inlinen,
        niln,setelementn,setconstn,blockn,statementn,ifn,breakn,continuen,
        whilerepeatn,forn,casen,tempcreaten,temprefn,tempdeleten,nothingn];

      harmless_inlines = [in_lo_word,in_hi_word,in_lo_long,in_hi_long,in_ord_x,
        in_length_x,in_chr_byte,in_assigned_x,in_low_x,in_high_x,in_pred_x,
        in_succ_x,in_inc_x,in_dec_x,in_abs_long,in_ror_x,in_ror_x_y,in_rol_x,
        in_rol_x_y,in_sar_x_y,in_sar_x,in_bsf_x,in_bsr_x,in_popcnt_x,
        in_and_assign_x_y,in_or_assign_x_y,in_xor_assign_x_y,in_sar_assign_x_y,
        in_shl_assign_x_y,in_shr_assign_x_y,in_rol_assign_x_y,in_ror_assign_x_y,
        in_neg_assign_x,in_not_assign_x,in_const_sqr,in_const_abs,in_const_odd,
        in_const_swap_word,in_const_swap_long,in_lo_qword,in_hi_qword,
        in_const_swap_qword,in_trunc_real,in_round_real,in_frac_real,in_int_real,
        in_abs_real,in_sqr_real,in_sqrt_real,in_fma_single,in_fma_double,
        in_max_single,in_max_double,in_min_single,in_min_double,in_min_dword,
        in_min_longint,in_max_dword,in_max_longint,in_min_qword,in_min_int64,
        in_max_qword,in_max_int64];

      { the last parameter in the list, which is the first one in the source,
        is changed }
      modifying_inlines = [in_inc_x,in_dec_x,
        in_and_assign_x_y,in_or_assign_x_y,in_xor_assign_x_y,in_sar_assign_x_y,
        in_shl_assign_x_y,in_shr_assign_x_y,in_rol_assign_x_y,in_ror_assign_x_y,
        in_neg_assign_x,in_not_assign_x];

    type
      tpathkind = (
        { nothing that is of interest here }
        pk_other,
        { a part, the place is known }
        pk_known,
        { somewhere in the given range }
        pk_unknown,
        { not to be handled at all }
        pk_bad
      );

      tpart = record
        sym : tabstractvarsym;
        ofs,size : asizeint;
        { nil if the range must stay in memory }
        def : tdef;
        { an access to it }
        ref : tnode;
        isfloat,
        written : boolean;
        { number of accesses that are always and only sometimes executed }
        always,
        sometimes : longint;
        temp : ttempcreatenode;
      end;

      { an access whose place is only known after loops have been written out }
      tpending = record
        sym : tabstractvarsym;
        node : tnode;
        { the loops around it }
        loops : array of tfornode;
      end;

      tscalarreplacer = object
        root : tnode;
        failed,
        built,
        { the loop follows pointers, and there are while loops in it }
        haspointers,
        haswhile : boolean;
        conditional : longint;
        parts : array of tpart;
        partcount : longint;
        { the loops around the current node that might be written out }
        loops : array of tfornode;
        pending : array of tpending;
        pendingcount : longint;
        { size of the loop when the inner loops have been written out, and the
          values of their counters while it is calculated }
        nodecount : longint;
        counters : array of record
          node : tnode;
          value : Tconstexprint;
        end;

        procedure init(n : tnode);
        procedure done;
        procedure fail;
{$ifdef DEBUG_OPTSCALAR}
        procedure dump;
{$endif DEBUG_OPTSCALAR}
        function body : pnode;

        function counterindex(n : tnode) : boolean;
        function parsepath(n : tnode;out sym : tabstractvarsym;out ofs,size : asizeint) : tpathkind;
        procedure addpart(sym : tabstractvarsym;ofs,size : asizeint;def : tdef;n : tnode;written : boolean);
        procedure keep(n : tnode);
        procedure visitindices(n : tnode);
        procedure visitsub(var n : tnode);
        procedure visitcondsub(var n : tnode);
        function visit(var n : tnode;arg : pointer) : foreachnoderesult;
        procedure scan;

        function select(most : boolean;out left : boolean) : boolean;
        function replacepart(var n : tnode;arg : pointer) : foreachnoderesult;
        function build : tnode;

        function evalconst(n : tnode;out value : Tconstexprint) : boolean;
        function measurenode(var n : tnode;arg : pointer) : foreachnoderesult;
        procedure measure(var n : tnode);
        function markloops : boolean;
        procedure keeppending;
      end;


    function canunroll(n : tfornode) : boolean;
      var
        sym : tsym;
      begin
        result:=false;
        if (n.left.nodetype<>loadn) or (tloadnode(n.left).left<>nil) or
           not assigned(n.t2) then
          exit;
        sym:=tsym(tloadnode(n.left).symtableentry);
        if not(sym.typ in [localvarsym,paravarsym]) or
           tabstractvarsym(sym).addr_taken or
           tabstractvarsym(sym).different_scope or
           not(lnf_dont_mind_loopvar_on_exit in n.loopflags) then
          exit;
        result:=not has_node_of_type(n.t2,[breakn,continuen,goton,labeln,exitn,raisen]);
      end;


    { a number that fits into one register }
    function isscalar(def : tdef;out isfloat : boolean) : boolean;
      begin
        isfloat:=false;
        result:=false;
        case def.typ of
          floatdef:
            begin
              isfloat:=true;
              result:=(is_single(def) or is_double(def)) and use_vectorfpu(def);
            end;
          orddef,enumdef:
            result:=(def.size in [1,2,4,8]) and (def.size<=sizeof(aint)) and
              not is_void(def);
          pointerdef:
            result:=def.size=voidpointertype.size;
          else
            ;
        end;
      end;


    procedure tscalarreplacer.init(n : tnode);
      begin
        root:=n;
        failed:=false;
        built:=false;
        haspointers:=false;
        haswhile:=false;
        conditional:=0;
        parts:=nil;
        partcount:=0;
        loops:=nil;
        pending:=nil;
        pendingcount:=0;
        nodecount:=0;
        counters:=nil;
      end;


    procedure tscalarreplacer.done;
      var
        i : longint;
      begin
        if not built then
          for i:=0 to partcount-1 do
            if assigned(parts[i].temp) then
              begin
                parts[i].temp.free;
                parts[i].ref.free;
              end;
        parts:=nil;
        loops:=nil;
        pending:=nil;
        counters:=nil;
      end;


{$ifdef DEBUG_OPTSCALAR}
    procedure tscalarreplacer.dump;
      var
        i : longint;
      begin
        if failed then
          exit;
        writeln('Loop in line ',root.fileinfo.line,' pointers=',haspointers,' while=',haswhile);
        for i:=0 to partcount-1 do
          with parts[i] do
            writeln('  ',sym.realname,'+',ofs,':',size,' usable=',assigned(def),' written=',written,
              ' addr=',sym.addr_taken,' ',always,'/',sometimes);
        for i:=0 to pendingcount-1 do
          writeln('  ',pending[i].sym.realname,' depends on ',length(pending[i].loops),' loops');
      end;
{$endif DEBUG_OPTSCALAR}


    function tscalarreplacer.body : pnode;
      begin
        if root.nodetype=forn then
          result:=@tloopnode(root).t2
        else
          result:=@tloopnode(root).right;
      end;


    procedure tscalarreplacer.fail;
      begin
{$ifdef DEBUG_OPTSCALAR}
        if not failed then
          begin
            writeln('Loop in line ',root.fileinfo.line,' failed:');
            dump_stack(output,get_frame);
          end;
{$endif DEBUG_OPTSCALAR}
        failed:=true;
      end;

{****************************************************************************
                                 Analysis
****************************************************************************}

    { the value is known as soon as the loops around it have been written out }
    function tscalarreplacer.counterindex(n : tnode) : boolean;
      var
        i : longint;
      begin
        result:=false;
        case n.nodetype of
          ordconstn:
            result:=true;
          typeconvn:
            result:=is_ordinal(n.resultdef) and is_ordinal(ttypeconvnode(n).left.resultdef) and
              counterindex(ttypeconvnode(n).left);
          addn,subn,muln:
            result:=is_ordinal(n.resultdef) and
              counterindex(tbinarynode(n).left) and counterindex(tbinarynode(n).right);
          loadn:
            for i:=0 to high(loops) do
              if loops[i].left.isequal(n) then
                exit(true);
          else
            ;
        end;
      end;


    function tscalarreplacer.parsepath(n : tnode;out sym : tabstractvarsym;out ofs,size : asizeint) : tpathkind;
      var
        arr : tarraydef;
        value : Tconstexprint;
        vs : tfieldvarsym;
        s : tsym;
        isfloat : boolean;
      begin
        result:=pk_other;
        sym:=nil;
        ofs:=0;
        size:=0;
        case n.nodetype of
          loadn:
            begin
              s:=tsym(tloadnode(n).symtableentry);
              if (tloadnode(n).left<>nil) or not(s.typ in [localvarsym,paravarsym]) then
                exit;
              { of a parent procedure? }
              if (s.owner<>current_procinfo.procdef.localst) and
                 (s.owner<>current_procinfo.procdef.parast) then
                exit;
              sym:=tabstractvarsym(s);
              if (sym.varoptions*[vo_is_external,vo_is_weak_external,vo_is_thread_var,vo_is_funcret,vo_is_hidden_para]<>[]) then
                exit;
              if (sym.typ=paravarsym) and
                 ((sym.varspez<>vs_value) or
                  paramanager.push_addr_param(sym.varspez,sym.vardef,current_procinfo.procdef.proccalloption)) then
                exit;
              if not equal_defs(sym.vardef,n.resultdef) then
                exit(pk_bad);
              { might it be in a register already? }
              if isscalar(sym.vardef,isfloat) and
                 not sym.addr_taken and not sym.different_scope then
                exit;
              size:=sym.vardef.size;
              result:=pk_known;
            end;
          subscriptn:
            begin
              if tsubscriptnode(n).left.resultdef.typ<>recorddef then
                exit;
              result:=parsepath(tsubscriptnode(n).left,sym,ofs,size);
              if result<>pk_known then
                exit;
              if is_packed_record_or_object(tsubscriptnode(n).left.resultdef) then
                exit(pk_unknown);
              vs:=tsubscriptnode(n).vs;
              if vs.fieldoffset+vs.vardef.size>size then
                exit(pk_bad);
              inc(ofs,vs.fieldoffset);
              size:=vs.vardef.size;
            end;
          vecn:
            begin
              if (tvecnode(n).left.resultdef.typ<>arraydef) or
                 is_special_array(tvecnode(n).left.resultdef) then
                exit;
              result:=parsepath(tvecnode(n).left,sym,ofs,size);
              if result<>pk_known then
                exit;
              arr:=tarraydef(tvecnode(n).left.resultdef);
              if is_packed_array(arr) or (ado_isvector in arr.arrayoptions) or
                 (tvecnode(n).right.nodetype<>ordconstn) then
                exit(pk_unknown);
              value:=tordconstnode(tvecnode(n).right).value;
              if (value<arr.lowrange) or (value>arr.highrange) then
                exit(pk_bad);
              value:=(value-arr.lowrange)*arr.elesize;
              inc(ofs,value.svalue);
              size:=arr.elesize;
            end;
          else
            ;
        end;
      end;


    procedure tscalarreplacer.addpart(sym : tabstractvarsym;ofs,size : asizeint;def : tdef;n : tnode;written : boolean);
      var
        i : longint;
        isfloat : boolean;
      begin
        isfloat:=false;
        if assigned(def) and not isscalar(def,isfloat) then
          def:=nil;
        for i:=0 to partcount-1 do
          if (parts[i].sym=sym) and (parts[i].ofs=ofs) and (parts[i].size=size) then
            begin
              if not assigned(def) or not assigned(parts[i].def) or
                 not equal_defs(def,parts[i].def) then
                parts[i].def:=nil;
              if written then
                parts[i].written:=true;
              if conditional=0 then
                inc(parts[i].always)
              else
                inc(parts[i].sometimes);
              exit;
            end;
        if partcount=max_parts then
          begin
            fail;
            exit;
          end;
        if partcount>=length(parts) then
          setlength(parts,partcount*2+16);
        fillchar(parts[partcount],sizeof(tpart),0);
        parts[partcount].sym:=sym;
        parts[partcount].ofs:=ofs;
        parts[partcount].size:=size;
        parts[partcount].def:=def;
        parts[partcount].ref:=n;
        parts[partcount].isfloat:=isfloat;
        parts[partcount].written:=written;
        if conditional=0 then
          parts[partcount].always:=1
        else
          parts[partcount].sometimes:=1;
        inc(partcount);
      end;


    { what n denotes has to stay in memory }
    procedure tscalarreplacer.keep(n : tnode);
      var
        sym : tabstractvarsym;
        ofs,size : asizeint;
      begin
        while n.nodetype=typeconvn do
          n:=ttypeconvnode(n).left;
        case parsepath(n,sym,ofs,size) of
          pk_known,pk_unknown:
            addpart(sym,ofs,size,nil,n,true);
          pk_bad:
            fail;
          else
            ;
        end;
      end;


    procedure tscalarreplacer.visitsub(var n : tnode);
      begin
        if assigned(n) and not failed then
          foreachnode(pm_postprocess,n,@visit,nil);
      end;


    procedure tscalarreplacer.visitcondsub(var n : tnode);
      begin
        inc(conditional);
        visitsub(n);
        dec(conditional);
      end;


    { the indices in a path; the path itself is already known }
    procedure tscalarreplacer.visitindices(n : tnode);
      begin
        while n.nodetype in [vecn,subscriptn] do
          begin
            if n.nodetype=vecn then
              visitsub(tvecnode(n).right);
            n:=tunarynode(n).left;
          end;
      end;


    function tscalarreplacer.visit(var n : tnode;arg : pointer) : foreachnoderesult;

      { are the indices that are not known yet only calculated from counters? }
      function allcounters(p : tnode) : boolean;
        begin
          result:=true;
          while p.nodetype in [vecn,subscriptn] do
            begin
              if (p.nodetype=vecn) and not counterindex(tvecnode(p).right) then
                exit(false);
              p:=tunarynode(p).left;
            end;
        end;

      procedure addpending(sym : tabstractvarsym;p : tnode);
        begin
          if pendingcount>=length(pending) then
            setlength(pending,pendingcount*2+16);
          pending[pendingcount].sym:=sym;
          pending[pendingcount].node:=p;
          pending[pendingcount].loops:=copy(loops);
          inc(pendingcount);
        end;

      var
        sym : tabstractvarsym;
        ofs,size : asizeint;
        written : boolean;
        p : tnode;
        i : longint;
      begin
        result:=fen_false;
        if failed then
          exit(fen_norecurse_false);
        if not(n.nodetype in harmless_nodes) then
          begin
{$ifdef DEBUG_OPTSCALAR}
            writeln('Loop in line ',root.fileinfo.line,': ',nodetype2str[n.nodetype],' in line ',n.fileinfo.line);
{$endif DEBUG_OPTSCALAR}
            fail;
            exit(fen_norecurse_false);
          end;
        case n.nodetype of
          loadn,subscriptn,vecn:
            begin
              written:=n.flags*[nf_write,nf_modify,nf_address_taken]<>[];
              case parsepath(n,sym,ofs,size) of
                pk_known:
                  if nf_address_taken in n.flags then
                    addpart(sym,ofs,size,nil,n,true)
                  else
                    addpart(sym,ofs,size,n.resultdef,n,written);
                pk_unknown:
                  if allcounters(n) then
                    addpending(sym,n)
                  else
                    addpart(sym,ofs,size,nil,n,true);
                pk_bad:
                  fail;
                pk_other:
                  begin
                    case n.nodetype of
                      vecn:
                        if tvecnode(n).left.resultdef.typ=pointerdef then
                          haspointers:=true;
                      loadn:
                        if (tloadnode(n).symtableentry.typ=absolutevarsym) or
                           ((tloadnode(n).symtableentry.typ=paravarsym) and
                            (tparavarsym(tloadnode(n).symtableentry).varspez<>vs_value)) then
                          haspointers:=true;
                      else
                        ;
                    end;
                    exit;
                  end;
              end;
              visitindices(n);
              result:=fen_norecurse_false;
            end;
          derefn:
            haspointers:=true;
          addrn:
            begin
              keep(taddrnode(n).left);
              haspointers:=true;
            end;
          typeconvn:
            if ttypeconvnode(n).convtype=tc_pointer_2_array then
              haspointers:=true
            { another view of the same place }
            else if ttypeconvnode(n).retains_value_location and
               ((n.flags*[nf_write,nf_modify,nf_address_taken]<>[]) or
                (n.resultdef.typ<>ttypeconvnode(n).left.resultdef.typ) or
                (n.resultdef.size<>ttypeconvnode(n).left.resultdef.size)) then
              keep(ttypeconvnode(n).left);
          assignn:
            begin
              p:=tassignmentnode(n).left;
              if p.flags*[nf_write,nf_modify]=[] then
                keep(p);
            end;
          inlinen:
            begin
              if not(tinlinenode(n).inlinenumber in harmless_inlines) then
                begin
{$ifdef DEBUG_OPTSCALAR}
                  writeln('Loop in line ',root.fileinfo.line,': inline ',tinlinenode(n).inlinenumber,' in line ',n.fileinfo.line);
{$endif DEBUG_OPTSCALAR}
                  fail;
                  exit(fen_norecurse_false);
                end;
              if tinlinenode(n).inlinenumber in modifying_inlines then
                begin
                  p:=tinlinenode(n).left;
                  { which one is changed depends on the intrinsic }
                  while assigned(p) and (p.nodetype=callparan) do
                    begin
                      if tcallparanode(p).left.flags*[nf_write,nf_modify]=[] then
                        keep(tcallparanode(p).left);
                      p:=tcallparanode(p).right;
                    end;
                  if assigned(p) and (p.flags*[nf_write,nf_modify]=[]) then
                    keep(p);
                end;
            end;
          ifn:
            begin
              visitsub(tifnode(n).left);
              visitcondsub(tifnode(n).right);
              visitcondsub(tifnode(n).t1);
              result:=fen_norecurse_false;
            end;
          casen:
            begin
              { a simple estimate: the selection is counted like the branches }
              inc(conditional);
              visitsub(tcasenode(n).left);
              for i:=0 to tcasenode(n).blocks.count-1 do
                if assigned(tcasenode(n).blocks[i]) then
                  visitsub(pcaseblock(tcasenode(n).blocks[i])^.statement);
              visitsub(tnode(tcasenode(n).elseblock));
              dec(conditional);
              result:=fen_norecurse_false;
            end;
          whilerepeatn:
            haswhile:=true;
          forn:
            begin
              { the counter of a loop is handled by the loop }
              keep(tfornode(n).left);
              visitsub(tfornode(n).right);
              visitsub(tfornode(n).t1);
              if (n<>root) and canunroll(tfornode(n)) and
                 counterindex(tfornode(n).right) and counterindex(tfornode(n).t1) then
                begin
                  setlength(loops,length(loops)+1);
                  loops[high(loops)]:=tfornode(n);
                  visitsub(tfornode(n).t2);
                  setlength(loops,length(loops)-1);
                end
              else
                visitsub(tfornode(n).t2);
              result:=fen_norecurse_false;
            end;
          else
            ;
        end;
      end;


    procedure tscalarreplacer.scan;
      begin
        visitsub(root);
      end;

{****************************************************************************
                              Writing out loops
****************************************************************************}

    function samecounter(var n : tnode;arg : pointer) : foreachnoderesult;
      begin
        if n.isequal(tnode(arg)) then
          result:=fen_norecurse_true
        else
          result:=fen_false;
      end;


    { finds out which loops have to be written out and marks them }
    function tscalarreplacer.markloops : boolean;

      function dependson(var n : tnode;counter : tnode) : boolean;
        begin
          result:=foreachnodestatic(pm_postprocess,n,@samecounter,counter);
        end;

      var
        i,j,k : longint;
        possible : boolean;
      begin
        result:=false;
        for i:=0 to pendingcount-1 do
          begin
            { other accesses at unknown places make it useless }
            possible:=true;
            for j:=0 to partcount-1 do
              if (parts[j].sym=pending[i].sym) and not assigned(parts[j].def) then
                possible:=false;
            if not possible then
              continue;
            result:=true;
            for j:=high(pending[i].loops) downto 0 do
              with pending[i] do
                begin
                  if dependson(node,loops[j].left) then
                    include(loops[j].loopflags,lnf_unroll);
                  { do the limits of the loops inside depend on the counter? }
                  for k:=j+1 to high(loops) do
                    if (lnf_unroll in loops[k].loopflags) and
                       (dependson(loops[k].right,loops[j].left) or
                        dependson(loops[k].t1,loops[j].left)) then
                      include(loops[j].loopflags,lnf_unroll);
                end;
          end;
        if result then
          begin
            measure(root);
            result:=nodecount<=max_unrolled_nodes;
{$ifdef DEBUG_OPTSCALAR}
            writeln('Loop in line ',root.fileinfo.line,': ',nodecount,' nodes when written out');
{$endif DEBUG_OPTSCALAR}
          end;
      end;


    function tscalarreplacer.evalconst(n : tnode;out value : Tconstexprint) : boolean;
      var
        r : Tconstexprint;
        i : longint;
      begin
        result:=false;
        value:=0;
        case n.nodetype of
          ordconstn:
            begin
              value:=tordconstnode(n).value;
              result:=true;
            end;
          typeconvn:
            result:=evalconst(ttypeconvnode(n).left,value);
          addn,subn,muln:
            if evalconst(tbinarynode(n).left,value) and evalconst(tbinarynode(n).right,r) then
              begin
                case n.nodetype of
                  addn:
                    value:=value+r;
                  subn:
                    value:=value-r;
                  else
                    value:=value*r;
                end;
                result:=not value.overflow;
              end;
          loadn:
            for i:=high(counters) downto 0 do
              if counters[i].node.isequal(n) then
                begin
                  value:=counters[i].value;
                  exit(true);
                end;
          else
            ;
        end;
      end;


    procedure tscalarreplacer.measure(var n : tnode);
      begin
        foreachnode(pm_postprocess,n,@measurenode,nil);
      end;


    { counts the nodes }
    function tscalarreplacer.measurenode(var n : tnode;arg : pointer) : foreachnoderesult;
      var
        v,last : Tconstexprint;
        i : longint;
      begin
        result:=fen_false;
        if nodecount>max_unrolled_nodes then
          exit(fen_norecurse_false);
        if (n.nodetype=forn) and (lnf_unroll in tfornode(n).loopflags) then
          begin
            result:=fen_norecurse_false;
            if not evalconst(tfornode(n).right,v) or not evalconst(tfornode(n).t1,last) then
              begin
                nodecount:=max_unrolled_nodes+1;
                exit;
              end;
            i:=length(counters);
            setlength(counters,i+1);
            counters[i].node:=tfornode(n).left;
            while (nodecount<=max_unrolled_nodes) and
                  (((lnf_backward in tfornode(n).loopflags) and (v>=last)) or
                   (not(lnf_backward in tfornode(n).loopflags) and (v<=last))) do
              begin
                counters[i].value:=v;
                inc(nodecount);
                measure(tfornode(n).t2);
                if lnf_backward in tfornode(n).loopflags then
                  v:=v-1
                else
                  v:=v+1;
              end;
            setlength(counters,i);
          end
        else if not(n.nodetype in [blockn,statementn,callparan,nothingn]) then
          inc(nodecount);
      end;


    type
      tcountervalue = record
        counter : tnode;
        value : Tconstexprint;
      end;
      pcountervalue = ^tcountervalue;

    function replacecounter(var n : tnode;arg : pointer) : foreachnoderesult;
      var
        hp : tnode;
      begin
        result:=fen_false;
        if n.isequal(pcountervalue(arg)^.counter) then
          begin
            hp:=cordconstnode.create(pcountervalue(arg)^.value,n.resultdef,false);
            hp.fileinfo:=n.fileinfo;
            n.free;
            n:=hp;
            typecheckpass(n);
            result:=fen_norecurse_true;
          end;
      end;


    { arg is a pointer to a boolean that is set if a loop can't be written out }
    function writeoutloop(var n : tnode;arg : pointer) : foreachnoderesult;
      var
        cv : tcountervalue;
        last : Tconstexprint;
        block : tblocknode;
        statements : tstatementnode;
        body : tnode;
        backward : boolean;
      begin
        result:=fen_false;
        if (n.nodetype<>forn) or not(lnf_unroll in tfornode(n).loopflags) then
          exit;
        doinlinesimplify(tfornode(n).right);
        doinlinesimplify(tfornode(n).t1);
        if (tfornode(n).right.nodetype<>ordconstn) or (tfornode(n).t1.nodetype<>ordconstn) then
          begin
            pboolean(arg)^:=true;
            exit(fen_norecurse_false);
          end;
        backward:=lnf_backward in tfornode(n).loopflags;
        cv.counter:=tfornode(n).left;
        cv.value:=tordconstnode(tfornode(n).right).value;
        last:=tordconstnode(tfornode(n).t1).value;
        block:=internalstatements(statements);
        while (backward and (cv.value>=last)) or (not backward and (cv.value<=last)) do
          begin
            body:=tfornode(n).t2.getcopy;
            foreachnodestatic(pm_postprocess,body,@replacecounter,@cv);
            addstatement(statements,body);
            if backward then
              cv.value:=cv.value-1
            else
              cv.value:=cv.value+1;
          end;
        n.free;
        n:=block;
        typecheckpass(n);
        { continue with the loops inside }
        result:=fen_true;
      end;


    function clearunroll(var n : tnode;arg : pointer) : foreachnoderesult;
      begin
        result:=fen_false;
        if n.nodetype=forn then
          exclude(tfornode(n).loopflags,lnf_unroll);
      end;

{****************************************************************************
                                Replacement
****************************************************************************}

    { without writing out loops, their accesses can be everywhere }
    procedure tscalarreplacer.keeppending;
      var
        i : longint;
      begin
        for i:=0 to pendingcount-1 do
          keep(pending[i].node);
        pendingcount:=0;
      end;


    { Decides which parts are replaced. If most is true, it has to be more than half of all
      accesses. left is set if there are more parts than the registers can hold. }
    function tscalarreplacer.select(most : boolean;out left : boolean) : boolean;
      var
        usable : array of boolean;
        i,j,best,bestvalue,value,total,selected : longint;
        available : array[boolean] of longint;
      begin
        result:=false;
        left:=false;
        if failed then
          exit;
        usable:=nil;
        setlength(usable,partcount);
        for i:=0 to partcount-1 do
          usable[i]:=assigned(parts[i].def) and
            (not parts[i].sym.addr_taken or
             { a loop might wait for something that another thread changes }
             not(haspointers or haswhile));
        for i:=0 to partcount-1 do
          for j:=i+1 to partcount-1 do
            if (parts[i].sym=parts[j].sym) and
               (parts[i].ofs<parts[j].ofs+parts[j].size) and
               (parts[j].ofs<parts[i].ofs+parts[i].size) then
              begin
                usable[i]:=false;
                usable[j]:=false;
              end;
        total:=0;
        for i:=0 to partcount-1 do
          inc(total,parts[i].always);
        selected:=0;
        if CanUsePairs then
          available[true]:=max_paired_float_parts
        else
          available[true]:=max_float_parts;
        available[false]:=max_int_parts;
        repeat
          best:=-1;
          bestvalue:=0;
          for i:=0 to partcount-1 do
            if usable[i] and (parts[i].always>0) then
              begin
                value:=parts[i].always*4+parts[i].sometimes;
                { a value that is only read costs less in memory }
                if parts[i].written then
                  inc(value,1 shl 24);
                if value>bestvalue then
                  begin
                    best:=i;
                    bestvalue:=value;
                  end;
              end;
          if best<0 then
            break;
          usable[best]:=false;
          if available[parts[best].isfloat]=0 then
            left:=true
          else
            begin
              inc(selected,parts[best].always);
              dec(available[parts[best].isfloat]);
              with parts[best] do
                begin
                  temp:=ctempcreatenode.create(def,def.size,tt_persistent,true);
                  { build needs it after the loop has been changed }
                  ref:=ref.getcopy;
                  node_reset_flags(ref,[nf_write,nf_modify],[tnf_pass1_done]);
                end;
              result:=true;
            end;
        until false;
        if most and (selected<=total div 2) then
          result:=false;
      end;


    function tscalarreplacer.replacepart(var n : tnode;arg : pointer) : foreachnoderesult;
      var
        sym : tabstractvarsym;
        ofs,size : asizeint;
        i : longint;
        hp : tnode;
      begin
        result:=fen_false;
        exclude(n.transientflags,tnf_pass1_done);
        if (n.nodetype in [loadn,subscriptn,vecn]) and
           (parsepath(n,sym,ofs,size)=pk_known) then
          for i:=0 to partcount-1 do
            if assigned(parts[i].temp) and (parts[i].sym=sym) and
               (parts[i].ofs=ofs) and (parts[i].size=size) then
              begin
                hp:=ctemprefnode.create(parts[i].temp);
                hp.fileinfo:=n.fileinfo;
                hp.flags:=hp.flags+n.flags*[nf_write,nf_modify];
                typecheckpass(hp);
                n.free;
                n:=hp;
                exit(fen_norecurse_true);
              end;
      end;


    { the loop with everything around it that is needed; root becomes part of it }
    function tscalarreplacer.build : tnode;
      var
        block : tblocknode;
        statements : tstatementnode;
        i : longint;
      begin
        built:=true;
        foreachnode(pm_postprocess,root,@replacepart,nil);
        block:=internalstatements(statements);
        for i:=0 to partcount-1 do
          if assigned(parts[i].temp) then
            begin
              addstatement(statements,parts[i].temp);
              addstatement(statements,cassignmentnode.create_internal(
                ctemprefnode.create(parts[i].temp),parts[i].ref.getcopy));
            end;
        addstatement(statements,root);
        for i:=0 to partcount-1 do
          if assigned(parts[i].temp) then
            begin
              if parts[i].written then
                addstatement(statements,cassignmentnode.create_internal(
                  parts[i].ref,ctemprefnode.create(parts[i].temp)))
              else
                parts[i].ref.free;
              addstatement(statements,ctempdeletenode.create(parts[i].temp));
            end;
        result:=block;
      end;


    type
      treplaceinfo = record
        beforechange : tbeforescalarreplace;
        changed : boolean;
      end;
      preplaceinfo = ^treplaceinfo;

    procedure prepareforchange(var info : treplaceinfo);
      begin
        if not info.changed and assigned(info.beforechange) then
          info.beforechange();
        info.changed:=true;
      end;


    procedure replaceinloops(var n : tnode;arg : pointer);forward;

    function replaceinloop(var n : tnode;arg : pointer) : foreachnoderesult;
      var
        r,r2 : tscalarreplacer;
        hp,old : tnode;
        storefilepos : tfileposinfo;
        failed,done,left : boolean;
      begin
        result:=fen_false;
        if not(n.nodetype in [forn,whilerepeatn]) then
          exit;
        storefilepos:=current_filepos;
        current_filepos:=n.fileinfo;
        done:=false;
        left:=false;
        old:=nil;
        r.init(n);
        r.scan;
{$ifdef DEBUG_OPTSCALAR}
        r.dump;
{$endif DEBUG_OPTSCALAR}
        if not r.failed and (r.pendingcount>0) then
          begin
            if not(cs_opt_size in current_settings.optimizerswitches) and
               ([m_tp7,m_mac]*current_settings.modeswitches=[]) and
               r.markloops then
              begin
                hp:=n.getcopy;
                failed:=false;
                foreachnodestatic(pm_postprocess,hp,@writeoutloop,@failed);
                if not failed then
                  begin
                    doinlinesimplify(hp);
                    if hp.nodetype=n.nodetype then
                      begin
                        r2.init(hp);
                        r2.scan;
                        r2.keeppending;
{$ifdef DEBUG_OPTSCALAR}
                        r2.dump;
{$endif DEBUG_OPTSCALAR}
                        done:=r2.select(true,left);
                        if done then
                          begin
                            prepareforchange(preplaceinfo(arg)^);
                            old:=n;
                            hp:=r2.build;
                            { parts that are only known in the loops inside }
                            if not left then
                              replaceinloops(r2.body^,arg);
                          end;
                        r2.done;
                      end;
                  end;
                if not done then
                  hp.free;
              end;
            foreachnodestatic(n,@clearunroll,nil);
          end;
        if not done then
          begin
            r.keeppending;
            done:=r.select(false,left);
            if done then
              begin
                prepareforchange(preplaceinfo(arg)^);
                hp:=r.build;
                if not left then
                  replaceinloops(r.body^,arg);
              end;
          end;
        r.done;
        if done then
          begin
            n:=hp;
            old.free;
            do_firstpass(n);
            result:=fen_norecurse_true;
          end;
        current_filepos:=storefilepos;
      end;


    { the outermost loops first }
    procedure replaceinloops(var n : tnode;arg : pointer);
      begin
        foreachnodestatic(pm_postprocess,n,@replaceinloop,arg);
      end;


    function ReplaceScalarsInLoops(var node : tnode;beforechange : tbeforescalarreplace) : boolean;
      var
        info : treplaceinfo;
      begin
        info.beforechange:=beforechange;
        info.changed:=false;
        replaceinloops(node,@info);
        result:=info.changed;
      end;

end.

{
    Loop vectorisation: several items of an array at once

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
  An innermost for loop whose body consists only of simple assignments

    for i:=a to b do
      body;

  is replaced by

    from:=a; upto:=b;
    if from<=upto then
      begin
        count:=upto-from+1;
        if (count>=threshold) and <no stored array overlaps anything else> then
          begin
            n:=count rounded down;
            <vector loop doing n iterations>
            inc(from,n);
          end;
      end;
    if from<=upto then
      for i:=from to upto do
        body;

  The vector loop is a single node (tvecloopnode). It has a plan: a list of
  operations on vectors, which this unit creates and for which it also assigns
  the registers. The code generator of the cpu only has to translate it. If a cpu
  has no such node (cvecloopnode is nil), nothing is done.

  Every value of a plan has a lane size. A block of N iterations keeps a value in
  max(1,N*size/16) registers, so values of different sizes can be mixed.

  Results never change: sums of floating point numbers are added up in the
  original order, one item after the other, if FASTMATH is not set. Then only
  what is added is calculated for several iterations at once. Everything else
  that might depend on the order of the iterations is left alone.
}
unit optvect;

{$i fpcdefs.inc}

{ $define DEBUG_OPTVECT}

  interface

    uses
      node,ninl;

    const
      { vector registers of 16 bytes a plan may use }
{$if defined(x86_64) or defined(wasm)}
      { WebAssembly code mostly runs on processors with 16 or 32 registers }
      vec_max_regs = 12;
{$else defined(x86_64) or defined(wasm)}
      vec_max_regs = 24;
{$endif defined(x86_64) or defined(wasm)}
      vec_max_regs_per_value = 16;

    type
      tvecop = (
        { values that keep their registers during the whole loop }
        vo_const,          { imm: bit pattern }
        vo_splat,          { imm: number of the parameter }
        vo_index,          { the value of the loop counter }
        vo_phi,            { a reduction; imm: number of the parameter }
        { memory; param: number of the pointer, imm: offset in bytes }
        vo_load,vo_store,
        { integers }
        vo_add,vo_sub,vo_mul,
        vo_mla,vo_mls,     { c+a*b, c-a*b }
        vo_wmul,           { product with twice the lane size }
        vo_neg,vo_abs,vo_min,vo_max,
        vo_shl,vo_shr,     { by imm; signed: copies of the sign are shifted in }
        { bits }
        vo_and,vo_or,vo_xor,vo_not,
        vo_select,         { bits of b where a is set, else those of c }
        { change of the lane size }
        vo_ext,vo_trunc,vo_fext,vo_ftrunc,
        { integer to floating point, same lane size }
        vo_itof,
        { floating point }
        vo_fadd,vo_fsub,vo_fmul,vo_fdiv,vo_fsqrt,vo_fneg,vo_fabs,
        vo_fma,            { c+a*b }
        vo_fmin,vo_fmax,
        { comparisons: all bits of a lane set or clear }
        vo_cmpeq,vo_cmpgt,vo_cmpge,
        vo_fcmpeq,vo_fcmpgt,vo_fcmpge
      );

      tvecvalue = record
        op : tvecop;
        { size of a lane of the result in bytes }
        size : byte;
        { of the operands }
        signed : boolean;
        isfloat : boolean;
        live : boolean;
        { not every iteration needs the result }
        conditional : boolean;
        a,b,c : longint;
        param : longint;
        imm : int64;
        uses_ : longint;
        lastuse : longint;
        { the reduction whose registers this value uses }
        home : longint;
        { vo_phi: vo_add, vo_and, vo_or, vo_xor, vo_min, vo_max, vo_fadd, vo_fmin, vo_fmax }
        redop : tvecop;
        { For vo_phi and the additions and subtractions of its sum: the order of the
          iterations has to be kept. The sum is in lane 0 of a single register. Everything
          is done by the last one (chainend of the vo_phi); its registers after the
          first one are free for items that have to be moved to lane 0. }
        ordered : boolean;
        chainend : longint;
      end;

      tvecregs = array of array[0..vec_max_regs_per_value-1] of byte;

      tvecplan = class
        values : array of tvecvalue;
        count : longint;
        { the loop counts down }
        backward : boolean;
        { all values of the counter fit a signed 32 bit integer }
        smallcounter : boolean;
        { parameters: number of iterations, start value of the counter, pointers, splats, reductions }
        pointercount : longint;
        { bytes a pointer advances per iteration }
        pointersize : array of longint;
        { iterations per round of the main loop and of the one for the rest (0: there is none) }
        mainlanes,
        restlanes : longint;
        function add(op : tvecop;size : byte;a,b,c : longint) : longint;
        function getcopy : tvecplan;
        { number of registers for value v in a loop doing n iterations per round }
        function regcount(v,n : longint) : longint;
        { assigns registers for a loop doing n iterations per round, in which
          values with a permanent register have room for permlanes iterations;
          stepregs are the ones for the increments of vo_index }
        function assignregs(n,permlanes : longint;out regs : tvecregs) : boolean;
        { is there a sum whose order has to be kept? }
        function hasordered : boolean;
        { decides which values are needed, merges multiplications and additions
          and chooses the number of iterations per round }
        function finish : boolean;
       private
        procedure countuses;
        procedure findlastuses;
      end;

      tvecloopnode = class(tinlinenode)
        plan : tvecplan;
        constructor create_plan(aplan : tvecplan;params : tnode);virtual;
        { can the cpu calculate value v? }
        class function supports(aplan : tvecplan;v : longint) : boolean;virtual;
        destructor destroy;override;
        function dogetcopy : tnode;override;
        function docompare(p : tnode) : boolean;override;
        function pass_typecheck : tnode;override;
        function pass_1 : tnode;override;
        function simplify(forinline : boolean) : tnode;override;
      end;
      tvecloopnodeclass = class of tvecloopnode;

    const
      vec_persistent = [vo_const,vo_splat,vo_index,vo_phi];
      { a, b and c have as many registers as the result, and register n of
        the result depends only on their registers n }
      vec_elementwise = [vo_add..vo_mls,vo_neg..vo_select,vo_itof..vo_fcmpge];
      { these overwrite one of their operands }
      vec_overwrite_a = [vo_select];
      vec_overwrite_c = [vo_mla,vo_mls,vo_fma];
      vec_no_register = 255;
      { Work per iteration from which on a loop with a sum whose order has to be kept is
        vectorised, and the number of iterations it needs then. An integer operation
        counts 1, one with floating point numbers 2, a division or square root 10.
        Measured on an Apple M4. }
      vec_min_ordered_work = 21;
      vec_min_ordered_iterations = 16;

    var
      cvecloopnode : tvecloopnodeclass = nil;

    type
      tbeforevectorize = procedure of object;

    { the variable n denotes, without the type conversions result and the name of the function consist of }
    function variableof(n : tnode) : tnode;
    { n1 and n2 calculate the same if nothing is changed in between; type conversions may differ in details }
    function sameexpr(n1,n2 : tnode) : boolean;
    { n is a variable or temp that only this procedure accesses, and only directly }
    function isprivatevar(n : tnode) : boolean;

    { vectorises the innermost loops of node, returns true if something has been changed;
      beforechange is called before the first change }
    function VectorizeLoops(var node : tnode;beforechange : tbeforevectorize) : boolean;

  implementation

    uses
      cutils,compinnr,
      globtype,globals,constexp,verbose,
      cgbase,
      symconst,symtype,symdef,symsym,
      defutil,defcmp,
      nutils,pass_1,
      nadd,nbas,ncal,ncnv,ncon,nflw,nld,nmat,nmem,
      paramgr,procinfo;

{****************************************************************************
                                 TVECPLAN
****************************************************************************}

    function tvecplan.add(op : tvecop;size : byte;a,b,c : longint) : longint;
      begin
        if count>=length(values) then
          setlength(values,count*2+16);
        result:=count;
        inc(count);
        fillchar(values[result],sizeof(tvecvalue),0);
        values[result].op:=op;
        values[result].size:=size;
        values[result].a:=a;
        values[result].b:=b;
        values[result].c:=c;
        values[result].home:=-1;
      end;


    function tvecplan.getcopy : tvecplan;
      begin
        result:=tvecplan.create;
        result.values:=copy(values);
        result.count:=count;
        result.backward:=backward;
        result.smallcounter:=smallcounter;
        result.pointercount:=pointercount;
        result.pointersize:=copy(pointersize);
        result.mainlanes:=mainlanes;
        result.restlanes:=restlanes;
      end;


    function tvecplan.regcount(v,n : longint) : longint;
      begin
        if values[v].ordered then
          result:=1
        else
          result:=max(longint(1),n*values[v].size div 16);
      end;


    procedure tvecplan.countuses;

      procedure use(v : longint);
        begin
          if v>=0 then
            begin
              inc(values[v].uses_);
              values[v].live:=true;
            end;
        end;

      var
        i : longint;
      begin
        for i:=0 to count-1 do
          begin
            values[i].uses_:=0;
            { what is stored and the results of reductions are needed }
            values[i].live:=(values[i].op=vo_store) or (values[i].home>=0);
          end;
        for i:=count-1 downto 0 do
          if values[i].live then
            begin
              use(values[i].a);
              use(values[i].b);
              use(values[i].c);
            end;
      end;


    procedure tvecplan.findlastuses;

      procedure use(v,by : longint);
        begin
          if v>=0 then
            values[v].lastuse:=max(values[v].lastuse,by);
        end;

      var
        i : longint;
      begin
        for i:=0 to count-1 do
          values[i].lastuse:=-1;
        for i:=0 to count-1 do
          if values[i].live then
            if values[i].ordered and (values[i].op<>vo_phi) then
              use(values[i].b,values[values[i].home].chainend)
            else
              begin
                use(values[i].a,i);
                use(values[i].b,i);
                use(values[i].c,i);
              end;
      end;


    function tvecplan.assignregs(n,permlanes : longint;out regs : tvecregs) : boolean;
      var
        available : set of 0..vec_max_regs-1;

      function allocate(v,cnt : longint) : boolean;
        var
          i,r : longint;
        begin
          result:=false;
          if cnt>vec_max_regs_per_value then
            exit;
          r:=0;
          for i:=0 to cnt-1 do
            begin
              while (r<vec_max_regs) and not(r in available) do
                inc(r);
              if r=vec_max_regs then
                exit;
              exclude(available,r);
              regs[v][i]:=r;
            end;
          result:=true;
        end;

      procedure release(v,at,keep : longint);
        var
          i : longint;
        begin
          if (v<0) or (v=keep) or (values[v].lastuse<>at) or
             (values[v].op in vec_persistent) or (values[v].home>=0) then
            exit;
          for i:=0 to regcount(v,n)-1 do
            include(available,regs[v][i]);
        end;

      function dies(v,at : longint) : boolean;
        begin
          result:=(v>=0) and (values[v].lastuse=at) and
            not(values[v].op in vec_persistent) and (values[v].home<0);
        end;

      var
        i,j,reuse : longint;
        v : tvecvalue;
      begin
        result:=false;
        regs:=nil;
        { the last entry is for the increments of the values of the counter }
        setlength(regs,count);
        for i:=0 to count-1 do
          fillchar(regs[i],sizeof(regs[i]),vec_no_register);
        available:=[0..vec_max_regs-1];
        for i:=0 to count-1 do
          if values[i].live then
            case values[i].op of
              { all registers of a constant are the same }
              vo_const,vo_splat:
                begin
                  if not allocate(i,1) then
                    exit;
                  for reuse:=1 to vec_max_regs_per_value-1 do
                    regs[i][reuse]:=regs[i][0];
                end;
              vo_index:
                { one more for the increment }
                if not allocate(i,regcount(i,permlanes)+1) then
                  exit;
              vo_phi:
                if not allocate(i,regcount(i,permlanes)) then
                  exit;
              else
                ;
            end;
        { the reductions need one for the final result }
        if available=[] then
          exit;
        for i:=0 to count-1 do
          begin
            v:=values[i];
            if not v.live or (v.op in vec_persistent) then
              continue;
            reuse:=-1;
            if v.ordered then
              begin
                if values[v.home].chainend<>i then
                  continue;
                regs[i][0]:=regs[v.home][0];
                { at most one for every second item, as items that are in lane 0 need none }
                j:=0;
                for reuse:=0 to vec_max_regs-1 do
                  if (reuse in available) and (j<min(max(n div 2,1),vec_max_regs_per_value-1)) then
                    begin
                      inc(j);
                      regs[i][j]:=reuse;
                    end;
                if j=0 then
                  exit;
                j:=i;
                repeat
                  release(values[j].b,i,-1);
                  j:=values[j].a;
                until j=v.home;
                continue;
              end;
            if v.home>=0 then
              regs[i]:=regs[v.home]
            else if v.op<>vo_store then
              begin
                if v.op in vec_overwrite_a then
                  begin
                    if dies(v.a,i) and (v.a<>v.b) and (v.a<>v.c) then
                      reuse:=v.a;
                  end
                else if v.op in vec_overwrite_c then
                  begin
                    if dies(v.c,i) and (v.c<>v.a) and (v.c<>v.b) then
                      reuse:=v.c;
                  end
                else if v.op in vec_elementwise then
                  begin
                    if dies(v.a,i) then
                      reuse:=v.a
                    else if dies(v.b,i) then
                      reuse:=v.b;
                  end;
                if reuse>=0 then
                  regs[i]:=regs[reuse]
                else if not allocate(i,regcount(i,n)) then
                  exit;
              end;
            release(v.a,i,reuse);
            release(v.b,i,reuse);
            release(v.c,i,reuse);
          end;
        result:=true;
      end;


    function tvecplan.hasordered : boolean;
      var
        i : longint;
      begin
        for i:=0 to count-1 do
          if values[i].live and values[i].ordered then
            exit(true);
        result:=false;
      end;


    function tvecplan.finish : boolean;

      function singleuse(v : longint;op : tvecop) : boolean;
        begin
          result:=(v>=0) and (values[v].op=op) and (values[v].uses_=1);
        end;

      var
        i,h,minmem,maxsize,n,work : longint;
        regs : tvecregs;
      begin
        result:=false;
        countuses;
        { x+a*b and x-a*b }
        for i:=0 to count-1 do
          if values[i].live and (values[i].op in [vo_add,vo_sub]) then
            begin
              if (values[i].op=vo_add) and (values[i].home<0) and
                 not singleuse(values[i].b,vo_mul) and
                 singleuse(values[i].a,vo_mul) then
                begin
                  h:=values[i].a;
                  values[i].a:=values[i].b;
                  values[i].b:=h;
                end;
              if singleuse(values[i].b,vo_mul) and (values[i].a<>values[i].b) then
                begin
                  h:=values[i].b;
                  if values[i].op=vo_add then
                    values[i].op:=vo_mla
                  else
                    values[i].op:=vo_mls;
                  values[i].c:=values[i].a;
                  values[i].a:=values[h].a;
                  values[i].b:=values[h].b;
                end;
            end;
        countuses;
        findlastuses;

        { If the order of the additions has to be kept, they take most of the time of a
          simple loop, and the scalar loop is as fast. Only when there is much to calculate
          for each item it pays to do that for several items at once. }
        if hasordered then
          begin
            work:=0;
            for i:=0 to count-1 do
              if values[i].live and not values[i].ordered then
                case values[i].op of
                  vo_fdiv,vo_fsqrt:
                    inc(work,10);
                  vo_itof,vo_fadd..vo_fmul,vo_fneg..vo_fmax,vo_fcmpeq..vo_fcmpge:
                    inc(work,2);
                  vo_const..vo_store,vo_ext..vo_ftrunc:
                    ;
                  else
                    inc(work);
                end;
            if work<vec_min_ordered_work then
              exit;
          end;

        minmem:=16;
        maxsize:=1;
        restlanes:=1;
        for i:=0 to count-1 do
          if values[i].live then
            begin
              if not cvecloopnode.supports(self,i) then
                exit;
{$ifdef x86_64}
              { operations with lanes that aren't used could raise exceptions }
              if values[i].op in [vo_fadd..vo_fdiv,vo_fmin,vo_fmax,vo_fext,vo_ftrunc,vo_fcmpeq..vo_fcmpge] then
                restlanes:=max(restlanes,16 div min(longint(values[i].size),longint(values[values[i].a].size)));
{$endif x86_64}
              if not(values[i].op in [vo_const,vo_splat]) then
                maxsize:=max(maxsize,longint(values[i].size));
              case values[i].op of
                vo_load,vo_store:
                  begin
                    minmem:=min(minmem,longint(values[i].size));
                    { at least 4 bytes are loaded or stored }
                    restlanes:=max(restlanes,longint(4 div values[i].size));
                  end;
                vo_phi:
                  { the unused lanes have to stay 0, which needs at least half a register }
                  restlanes:=max(restlanes,longint(8 div values[i].size));
                else
                  ;
              end;
            end;
        if minmem=16 then
          exit;
        restlanes:=max(restlanes,16 div maxsize);
        n:=max(64 div maxsize,16 div minmem);
        while n>=restlanes do
          begin
            if assignregs(n,n,regs) and assignregs(restlanes,n,regs) then
              begin
                mainlanes:=n;
                if mainlanes=restlanes then
                  restlanes:=0;
                exit(true);
              end;
            n:=n div 2;
          end;
      end;

{****************************************************************************
                                TVECLOOPNODE
****************************************************************************}

    constructor tvecloopnode.create_plan(aplan : tvecplan;params : tnode);
      begin
        inherited createintern(in_vectorloop_x,false,params);
        plan:=aplan;
      end;


    class function tvecloopnode.supports(aplan : tvecplan;v : longint) : boolean;
      begin
        result:=true;
      end;


    destructor tvecloopnode.destroy;
      begin
        plan.free;
        plan:=nil;
        inherited destroy;
      end;


    function tvecloopnode.dogetcopy : tnode;
      begin
        result:=inherited dogetcopy;
        tvecloopnode(result).plan:=plan.getcopy;
      end;


    function tvecloopnode.docompare(p : tnode) : boolean;
      begin
        { it has side effects, so two of them are never exchangeable }
        result:=false;
      end;


    function tvecloopnode.pass_typecheck : tnode;
      var
        p : tcallparanode;
      begin
        result:=nil;
        resultdef:=voidtype;
        p:=tcallparanode(left);
        while assigned(p) do
          begin
            p.get_paratype;
            p:=tcallparanode(p.right);
          end;
      end;


    function tvecloopnode.simplify(forinline : boolean) : tnode;
      begin
        result:=nil;
      end;


    function tvecloopnode.pass_1 : tnode;
      var
        p : tcallparanode;
      begin
        result:=nil;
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

    type
      { an array that is accessed with the loop counter as index }
      tordrange = record
        low,high : Tconstexprint;
      end;

      tvecarray = record
        { the first access found, part of the loop's tree }
        ref : tvecnode;
        { index = counter + ref's other term + delta }
        inv : tnode;
        invneg : boolean;
        delta : int64;
        elesize : longint;
        minofs,maxofs : int64;
        stored : boolean;
        storedelta : int64;
        lowestload,highestload : int64;
        loaded : boolean;
      end;

      { a value in memory that is already known }
      tveccache = record
        arr : longint;
        delta : int64;
        value : longint;
      end;

      tvecscalar = record
        node : tnode;
        { created inside the body }
        local : boolean;
        phi : longint;
        value : longint;
        { set for reductions }
        reduction : boolean;
        temp : ttempcreatenode;
      end;

      tscalarvalues = array of longint;

      tvectorizer = object
        loop : tfornode;
        { the loops around it, the innermost one last }
        outerloops : array of tfornode;
        { values of the counter in the loop }
        counterrange : tordrange;
        plan : tvecplan;
        failed : boolean;
        inbranch : boolean;
        arrays : array of tvecarray;
        cache : array of tveccache;
        scalars : array of tvecscalar;
        { loop invariant values }
        splats : array of record
          node : tnode;
          def : tdef;
        end;
        { invariant values that are read from memory }
        memreads : array of tnode;

        function fail : longint;
        function newvalue(op : tvecop;size : byte;a : longint;b : longint = -1;c : longint = -1;imm : int64 = 0;
          signed : boolean = false;isfloat : boolean = false) : longint;
        function newconst(value : int64;size : byte;isfloat : boolean) : longint;

        function findscalar(n : tnode) : longint;
        function iscounter(n : tnode) : boolean;
        function valuerange(n : tnode) : tordrange;
        function invariant(n : tnode) : boolean;
        procedure collectreads(n : tnode;value : boolean);
        function splat(n : tnode;size : byte;isfloat : boolean) : longint;

        function parseindex(n : tnode;isstatic : boolean;var inv : tnode;var invneg : boolean;var delta : int64;var hascounter : boolean) : boolean;
        function findarray(n : tvecnode;out arr : longint;out delta : int64) : boolean;
        function load(n : tvecnode) : longint;
        procedure store(n : tvecnode;v : longint);

        function resize(v : longint;signed : boolean;size : byte) : longint;
        function readscalar(nr : longint) : longint;
        function exactsingle(n : tnode) : boolean;
        function evalint(n : tnode;size : byte) : longint;
        function evaldiv(n : tmoddivnode;size : byte) : longint;
        function evalfloat(n : tnode;size : byte) : longint;
        function compare(nt : tnodetype;l,r : tnode) : longint;
        function minmax(n : tinlinenode;ismax : boolean;size : byte) : longint;
        function evalcond(n : tnode) : longint;
        function evalblock(n : tnode) : tnode;
        procedure assign(dest : tnode;v : longint);
        procedure exec(n : tnode);
        procedure execif(n : tifnode);
        function select(mask,t,f : longint;isfloat : boolean) : longint;

        function deadafterloop(n : tnode) : boolean;
        function checkreductions(out needlast : boolean) : boolean;
        function checkoverlaps : boolean;
        function analyze(out needlast : boolean) : boolean;
        function build(needlast : boolean) : tnode;
        procedure init(n : tfornode);
        procedure done;
        function outercounterrange(n : tnode;var r : tordrange) : boolean;
      end;


    function isvecint(def : tdef) : boolean;
      begin
        result:=is_integer(def) and (def.size in [1,2,4,8]);
      end;


    function isvecfloat(def : tdef) : boolean;
      begin
        result:=is_single(def) or is_double(def);
      end;


    { the same expression; typeconversions on the left side of an assignment
      are never equal for isequal, because of their flags }
    function sameexpr(n1,n2 : tnode) : boolean;
      begin
        while (n1.nodetype=typeconvn) and (n2.nodetype=typeconvn) and
              (ttypeconvnode(n1).convtype=ttypeconvnode(n2).convtype) and
              (equal_defs(n1.resultdef,n2.resultdef) or
               { every conversion of a pointer creates a new array type }
               (ttypeconvnode(n1).convtype=tc_pointer_2_array) and
               (n1.resultdef.typ=arraydef) and (n2.resultdef.typ=arraydef) and
               (tarraydef(n1.resultdef).lowrange=tarraydef(n2.resultdef).lowrange) and
               equal_defs(tarraydef(n1.resultdef).elementdef,tarraydef(n2.resultdef).elementdef)) do
          begin
            n1:=ttypeconvnode(n1).left;
            n2:=ttypeconvnode(n2).left;
          end;
        result:=n1.isequal(n2) and equal_defs(n1.resultdef,n2.resultdef);
      end;


    { result and the name of the function are type conversions of the variable for the result }
    function variableof(n : tnode) : tnode;
      begin
        while (n.nodetype=typeconvn) and (nf_absolute in n.flags) and
              equal_defs(n.resultdef,ttypeconvnode(n).left.resultdef) do
          n:=ttypeconvnode(n).left;
        result:=n;
      end;


    { the variable behind one that is declared with absolute }
    function withoutabsolute(n : tnode) : tnode;
      begin
        while (n.nodetype=typeconvn) and (nf_absolute in n.flags) do
          n:=ttypeconvnode(n).left;
        result:=n;
      end;


    type
      tstoragekind = (sk_unknown,
        { variables of the procedure and temps }
        sk_local,
        sk_static,
        { a parameter, or what it refers to }
        sk_para);

    { the variable node denotes, or a part of which it denotes, if no pointer has to be followed to get there }
    function directvar(n : tnode;out kind : tstoragekind) : pointer;
      begin
        result:=nil;
        kind:=sk_unknown;
        repeat
          n:=withoutabsolute(n);
          case n.nodetype of
            vecn:
              begin
                n:=tvecnode(n).left;
                if (n.resultdef.typ<>arraydef) or is_dynamic_array(n.resultdef) then
                  exit;
              end;
            subscriptn:
              begin
                n:=tsubscriptnode(n).left;
                if n.resultdef.typ<>recorddef then
                  exit;
              end;
            temprefn:
              begin
                if ti_reference in ttemprefnode(n).tempflags then
                  exit;
                kind:=sk_local;
                exit(ttemprefnode(n).tempinfo);
              end;
            loadn:
              begin
                if (tloadnode(n).left<>nil) or
                   not(tloadnode(n).symtableentry.typ in [localvarsym,staticvarsym,paravarsym]) or
                   (tabstractvarsym(tloadnode(n).symtableentry).varoptions*[vo_is_external,vo_is_weak_external,vo_is_thread_var,vo_is_funcret]<>[]) then
                  exit;
                case tloadnode(n).symtableentry.typ of
                  localvarsym:
                    kind:=sk_local;
                  staticvarsym:
                    kind:=sk_static;
                  else
                    kind:=sk_para;
                end;
                exit(tloadnode(n).symtableentry);
              end;
            else
              exit;
          end;
        until false;
      end;


    { the innermost field of a record n is a part of, or nil }
    function fieldof(n : tnode) : tsubscriptnode;
      begin
        result:=nil;
        repeat
          n:=withoutabsolute(n);
          case n.nodetype of
            vecn:
              begin
                n:=tvecnode(n).left;
                if (n.resultdef.typ<>arraydef) or is_special_array(n.resultdef) then
                  exit;
              end;
            subscriptn:
              begin
                if (tsubscriptnode(n).left.resultdef.typ=recorddef) and
                   not is_packed_record_or_object(tsubscriptnode(n).left.resultdef) then
                  result:=tsubscriptnode(n);
                exit;
              end;
            else
              exit;
          end;
        until false;
      end;


    { n1 and n2 are parts of fields of the same record that don't overlap }
    function distinctfields(n1,n2 : tnode) : boolean;
      var
        f1,f2 : tsubscriptnode;
      begin
        result:=false;
        f1:=fieldof(n1);
        { the fields can be on different levels }
        while assigned(f1) do
          begin
            f2:=fieldof(n2);
            while assigned(f2) do
              begin
                if (f1.vs<>f2.vs) and
                   sameexpr(withoutabsolute(f1.left),withoutabsolute(f2.left)) then
                  exit((f1.vs.fieldoffset+f1.vs.getsize<=f2.vs.fieldoffset) or
                    (f2.vs.fieldoffset+f2.vs.getsize<=f1.vs.fieldoffset));
                f2:=fieldof(f2.left);
              end;
            f1:=fieldof(f1.left);
          end;
      end;


    { n1 and n2 are parts of different variables or of different fields of a record }
    function distinctvars(n1,n2 : tnode) : boolean;
      var
        v1,v2 : pointer;
        k1,k2 : tstoragekind;
      begin
        v1:=directvar(n1,k1);
        v2:=directvar(n2,k2);
        { a parameter can refer to a global variable or to the same variable as another
          parameter, but not to a variable of this call of the procedure }
        result:=assigned(v1) and assigned(v2) and (v1<>v2) and
          ((k1=sk_local) or (k2=sk_local) or (k1=sk_static) and (k2=sk_static)) or
          distinctfields(n1,n2);
      end;


    { no store through a pointer can change the variable }
    function isprivatevar(n : tnode) : boolean;
      var
        sym : tabstractvarsym;
      begin
        result:=false;
        case n.nodetype of
          temprefn:
            result:=not(ti_addr_taken in ttemprefnode(n).tempflags);
          loadn:
            begin
              if (tloadnode(n).left<>nil) or
                 not(tloadnode(n).symtableentry.typ in [localvarsym,paravarsym,staticvarsym]) then
                exit;
              sym:=tabstractvarsym(tloadnode(n).symtableentry);
              if sym.addr_taken or sym.different_scope then
                exit;
              { a global variable that is used only by the code of the program
                or the initialization of the unit, which are compiled last }
              if (sym.typ=staticvarsym) and
                 ((sym.owner.symtabletype<>staticsymtable) or
                  (sym.varoptions*[vo_is_external,vo_is_public,vo_is_typed_const]<>[]) or
                  not(current_procinfo.procdef.proctypeoption in [potype_proginit,potype_unitinit,potype_unitfinalize])) then
                exit;
              if sym.typ=paravarsym then
                result:=(sym.varspez in [vs_value,vs_const]) and
                  not paramanager.push_addr_param(sym.varspez,sym.vardef,current_procinfo.procdef.proccalloption)
              else
                result:=true;
            end;
          else
            ;
        end;
      end;


    function typerange(size : longint;signed : boolean) : tordrange;
      begin
        case size of
          1:
            if signed then
              begin
                result.low:=low(shortint);
                result.high:=high(shortint);
              end
            else
              begin
                result.low:=0;
                result.high:=high(byte);
              end;
          2:
            if signed then
              begin
                result.low:=low(smallint);
                result.high:=high(smallint);
              end
            else
              begin
                result.low:=0;
                result.high:=high(word);
              end;
          4:
            if signed then
              begin
                result.low:=low(longint);
                result.high:=high(longint);
              end
            else
              begin
                result.low:=0;
                result.high:=high(cardinal);
              end;
          else
            if signed then
              begin
                result.low:=low(int64);
                result.high:=high(int64);
              end
            else
              begin
                result.low:=0;
                result.high:=high(qword);
              end;
        end;
      end;


    { the values of the counter in the loop n }
    function rangeofcounter(n : tfornode) : tordrange;
      begin
        result:=typerange(n.left.resultdef.size,is_signed(n.left.resultdef));
        if n.right.nodetype=ordconstn then
          if lnf_backward in n.loopflags then
            result.high:=tordconstnode(n.right).value
          else
            result.low:=tordconstnode(n.right).value;
        if n.t1.nodetype=ordconstn then
          if lnf_backward in n.loopflags then
            result.low:=tordconstnode(n.t1).value
          else
            result.high:=tordconstnode(n.t1).value;
      end;


    { is n the counter of a loop around this one? }
    function tvectorizer.outercounterrange(n : tnode;var r : tordrange) : boolean;
      var
        i : longint;
      begin
        result:=false;
        { there the counter may be changed in the loop }
        if [m_tp7,m_mac]*current_settings.modeswitches<>[] then
          exit;
        for i:=high(outerloops) downto 0 do
          if (outerloops[i].left.nodetype=n.nodetype) and outerloops[i].left.isequal(n) and
             isvecint(n.resultdef) and isprivatevar(n) then
            begin
              r:=rangeofcounter(outerloops[i]);
              exit(true);
            end;
      end;


    { the values the integer expression n can have }
    function tvectorizer.valuerange(n : tnode) : tordrange;

      { [l,h], if it fits the type of n }
      procedure limit(const l,h : Tconstexprint);
        begin
          if not l.overflow and not h.overflow and (l>=result.low) and (h<=result.high) then
            begin
              result.low:=l;
              result.high:=h;
            end;
        end;

      var
        r,r2 : tordrange;
      begin
        if iscounter(n) then
          exit(counterrange);
        result:=typerange(n.resultdef.size,is_signed(n.resultdef));
        case n.nodetype of
          ordconstn:
            begin
              result.low:=tordconstnode(n).value;
              result.high:=result.low;
            end;
          typeconvn:
            if isvecint(ttypeconvnode(n).left.resultdef) then
              begin
                r:=valuerange(ttypeconvnode(n).left);
                limit(r.low,r.high);
              end;
          loadn,temprefn:
            if outercounterrange(n,r) then
              limit(r.low,r.high);
          addn,subn:
            if isvecint(taddnode(n).left.resultdef) and isvecint(taddnode(n).right.resultdef) then
              begin
                r:=valuerange(taddnode(n).left);
                r2:=valuerange(taddnode(n).right);
                if n.nodetype=addn then
                  limit(r.low+r2.low,r.high+r2.high)
                else
                  limit(r.low-r2.high,r.high-r2.low);
              end;
          divn:
            if isvecint(tmoddivnode(n).left.resultdef) and
               (tmoddivnode(n).right.nodetype=ordconstn) and
               (tordconstnode(tmoddivnode(n).right).value>0) then
              begin
                r:=valuerange(tmoddivnode(n).left);
                limit(r.low div tordconstnode(tmoddivnode(n).right).value,
                  r.high div tordconstnode(tmoddivnode(n).right).value);
              end;
          else
            ;
        end;
      end;


    { smallest lane size in which the values of both ranges can be told apart }
    function commonsize(const r1,r2 : tordrange;out signed : boolean) : longint;
      var
        l,h : Tconstexprint;
        r : tordrange;
        s : boolean;
      begin
        l:=r1.low;
        if r2.low<l then
          l:=r2.low;
        h:=r1.high;
        if r2.high>h then
          h:=r2.high;
        result:=1;
        while result<=8 do
          begin
            for s:=true downto false do
              begin
                r:=typerange(result,s);
                if (l>=r.low) and (h<=r.high) then
                  begin
                    signed:=s;
                    exit;
                  end;
              end;
            result:=result*2;
          end;
        signed:=false;
        result:=0;
      end;


    procedure tvectorizer.init(n : tfornode);
      begin
        loop:=n;
        plan:=tvecplan.create;
        plan.backward:=lnf_backward in n.loopflags;
        counterrange:=rangeofcounter(n);
        plan.smallcounter:=(counterrange.low>=low(longint)) and (counterrange.high<=high(longint));
        failed:=false;
        inbranch:=false;
        arrays:=nil;
        cache:=nil;
        scalars:=nil;
        splats:=nil;
        memreads:=nil;
      end;


    procedure tvectorizer.done;
      begin
        plan.free;
        plan:=nil;
        arrays:=nil;
        cache:=nil;
        scalars:=nil;
        splats:=nil;
        memreads:=nil;
        outerloops:=nil;
      end;


    function tvectorizer.fail : longint;
      begin
{$ifdef DEBUG_OPTVECT}
        if not failed then
          begin
            writeln('Loop in line ',loop.fileinfo.line,' is not vectorised:');
            dump_stack(output,get_frame);
          end;
{$endif DEBUG_OPTVECT}
        failed:=true;
        result:=-1;
      end;


    function tvectorizer.newvalue(op : tvecop;size : byte;a : longint;b : longint;c : longint;imm : int64;
      signed : boolean;isfloat : boolean) : longint;
      var
        i : longint;
      begin
        if failed then
          exit(-1);
        if plan.count>200 then
          exit(fail);
        { do we have it already? }
        if op in [vo_load,vo_store,vo_phi] then
          internalerror(2026122801);
        for i:=0 to plan.count-1 do
          if (plan.values[i].op=op) and (plan.values[i].size=size) and
             (plan.values[i].a=a) and (plan.values[i].b=b) and (plan.values[i].c=c) and
             (plan.values[i].imm=imm) and (plan.values[i].signed=signed) and
             (plan.values[i].isfloat=isfloat) then
            begin
              if not inbranch then
                plan.values[i].conditional:=false;
              exit(i);
            end;
        result:=plan.add(op,size,a,b,c);
        plan.values[result].imm:=imm;
        plan.values[result].signed:=signed;
        plan.values[result].isfloat:=isfloat;
        plan.values[result].conditional:=inbranch;
      end;


    function tvectorizer.newconst(value : int64;size : byte;isfloat : boolean) : longint;
      begin
        case size of
          1:
            value:=byte(value);
          2:
            value:=word(value);
          4:
            value:=cardinal(value);
          else
            ;
        end;
        { all zero is the same in both }
        if value=0 then
          isfloat:=false;
        result:=newvalue(vo_const,size,-1,-1,-1,value,false,isfloat);
      end;


    function tvectorizer.findscalar(n : tnode) : longint;
      begin
        for result:=0 to high(scalars) do
          if scalars[result].node.isequal(n) then
            exit;
        result:=-1;
      end;


    function tvectorizer.iscounter(n : tnode) : boolean;
      begin
        result:=(n.nodetype=loop.left.nodetype) and n.isequal(loop.left);
      end;


    { n has the same value in every iteration, and calculating it before the
      loop has no side effects }
    function tvectorizer.invariant(n : tnode) : boolean;
      begin
        result:=false;
        case n.nodetype of
          ordconstn,realconstn,pointerconstn,niln:
            result:=true;
          loadn:
            result:=(tloadnode(n).left=nil) and
              (tloadnode(n).symtableentry.typ in [localvarsym,paravarsym,staticvarsym]) and
              not(vo_is_thread_var in tabstractvarsym(tloadnode(n).symtableentry).varoptions) and
              not iscounter(n) and
              (findscalar(n)<0);
          temprefn:
            result:=not iscounter(n) and (findscalar(n)<0);
          typeconvn:
            result:=(ttypeconvnode(n).convtype in [tc_equal,tc_int_2_int,tc_int_2_real,tc_real_2_real,
                tc_pointer_2_array]) and
              not is_managed_type(n.resultdef) and
              invariant(ttypeconvnode(n).left);
          addn,subn,muln,andn,orn,xorn,shln,shrn,slashn:
            result:=(isvecint(n.resultdef) or isvecfloat(n.resultdef)) and
              invariant(tbinarynode(n).left) and invariant(tbinarynode(n).right);
          unaryminusn,notn:
            result:=(isvecint(n.resultdef) or isvecfloat(n.resultdef)) and
              invariant(tunarynode(n).left);
          vecn:
            result:=(tvecnode(n).left.resultdef.typ=arraydef) and
              not is_special_array(tvecnode(n).left.resultdef) and
              not is_packed_array(tvecnode(n).left.resultdef) and
              invariant(tvecnode(n).left) and invariant(tvecnode(n).right);
          derefn:
            result:=invariant(tderefnode(n).left);
          subscriptn:
            result:=not is_bitpacked_access(n) and
              ((tsubscriptnode(n).left.resultdef.typ=recorddef) or
               is_implicit_pointer_object_type(tsubscriptnode(n).left.resultdef)) and
              invariant(tsubscriptnode(n).left);
          else
            ;
        end;
      end;


    { adds everything the invariant expression n reads from memory to memreads;
      value: the value of n is needed, not only its address }
    procedure tvectorizer.collectreads(n : tnode;value : boolean);

      procedure add;
        var
          i : longint;
        begin
          for i:=0 to high(memreads) do
            if memreads[i].isequal(n) then
              exit;
          setlength(memreads,length(memreads)+1);
          memreads[high(memreads)]:=n;
        end;

      begin
        case n.nodetype of
          loadn,temprefn:
            if value and not isprivatevar(n) then
              add;
          typeconvn:
            collectreads(ttypeconvnode(n).left,value or (ttypeconvnode(n).convtype=tc_pointer_2_array));
          vecn:
            begin
              if value then
                add;
              collectreads(tvecnode(n).left,is_dynamic_array(tvecnode(n).left.resultdef));
              collectreads(tvecnode(n).right,true);
            end;
          derefn:
            begin
              if value then
                add;
              collectreads(tderefnode(n).left,true);
            end;
          subscriptn:
            begin
              if value then
                add;
              collectreads(tsubscriptnode(n).left,is_implicit_pointer_object_type(tsubscriptnode(n).left.resultdef));
            end;
          else
            begin
              if n is tunarynode then
                collectreads(tunarynode(n).left,true);
              if n is tbinarynode then
                collectreads(tbinarynode(n).right,true);
            end;
        end;
      end;


    function tvectorizer.splat(n : tnode;size : byte;isfloat : boolean) : longint;
      var
        def : tdef;
        i,oldreads : longint;
      begin
        if isfloat then
          if size=4 then
            def:=s32floattype
          else
            def:=s64floattype
        else if size=8 then
          def:=s64inttype
        else
          def:=u32inttype;
        oldreads:=length(memreads);
        collectreads(n,true);
        { it might be read only if the condition is true }
        if inbranch and (length(memreads)<>oldreads) then
          exit(fail);
        i:=0;
        while (i<=high(splats)) and
              not((splats[i].def=def) and sameexpr(splats[i].node,n)) do
          inc(i);
        if i>high(splats) then
          begin
            setlength(splats,i+1);
            splats[i].node:=n;
            splats[i].def:=def;
          end;
        result:=newvalue(vo_splat,size,-1,-1,-1,i,false,isfloat);
      end;


    { index = counter + inv + delta }
    function tvectorizer.parseindex(n : tnode;isstatic : boolean;var inv : tnode;var invneg : boolean;var delta : int64;var hascounter : boolean) : boolean;

      function parse(n : tnode;neg : boolean) : boolean;
        var
          r,r2 : tordrange;
        begin
          result:=false;
          if not isvecint(n.resultdef) then
            exit;
          if n.nodetype=ordconstn then
            begin
              if (tordconstnode(n).value<-1000000000) or (tordconstnode(n).value>1000000000) then
                exit;
              if neg then
                dec(delta,tordconstnode(n).value.svalue)
              else
                inc(delta,tordconstnode(n).value.svalue);
              exit(true);
            end;
          if iscounter(n) then
            begin
              if neg or hascounter then
                exit;
              hascounter:=true;
              exit(true);
            end;
          if (n.nodetype=typeconvn) and isvecint(ttypeconvnode(n).left.resultdef) and
             not invariant(n) then
            begin
              { the value must not change, but addresses are calculated modulo 2^64 }
              if n.resultdef.size<>8 then
                begin
                  r:=valuerange(ttypeconvnode(n).left);
                  r2:=typerange(n.resultdef.size,is_signed(n.resultdef));
                  { negative values that are taken for unsigned ones are always out of the bounds of
                    a static array }
                  if ((r.low<r2.low) or (r.high>r2.high)) and
                     not(isstatic and (n.resultdef.size=4) and not is_signed(n.resultdef) and
                         (r.low>=low(longint)) and (r.high<=high(cardinal))) then
                    exit;
                end;
              exit(parse(ttypeconvnode(n).left,neg));
            end;
          if (n.nodetype in [addn,subn]) and (n.resultdef.size=8) and not invariant(n) then
            exit(parse(taddnode(n).left,neg) and parse(taddnode(n).right,neg xor (n.nodetype=subn)));
          if invariant(n) then
            begin
              if assigned(inv) then
                exit;
              inv:=n;
              invneg:=neg;
              exit(true);
            end;
        end;

      begin
        inv:=nil;
        invneg:=false;
        delta:=0;
        hascounter:=false;
        result:=parse(n,false) and hascounter;
      end;


    function tvectorizer.findarray(n : tvecnode;out arr : longint;out delta : int64) : boolean;
      var
        inv : tnode;
        invneg,hascounter : boolean;
        ofs : int64;
        elesize : longint;
      begin
        result:=false;
        arr:=-1;
        delta:=0;
        if (n.left.resultdef.typ<>arraydef) or
           is_special_array(n.left.resultdef) and not is_open_array(n.left.resultdef) and not is_dynamic_array(n.left.resultdef) or
           is_array_of_const(n.left.resultdef) or
           is_packed_array(n.left.resultdef) or
           not(isvecint(n.resultdef) or isvecfloat(n.resultdef)) then
          exit;
        elesize:=n.resultdef.size;
        if (tarraydef(n.left.resultdef).elesize<>elesize) or
           not parseindex(n.right,
             { an array in memory, not a pointer }
             not is_special_array(n.left.resultdef) and (n.left.nodetype in [loadn,subscriptn,vecn]) and
             (tarraydef(n.left.resultdef).elecount<=high(longint)),inv,invneg,delta,hascounter) or
           not invariant(n.left) then
          exit;
        arr:=0;
        while (arr<=high(arrays)) and
              not((arrays[arr].elesize=elesize) and
                  sameexpr(arrays[arr].ref.left,n.left) and
                  (assigned(arrays[arr].inv)=assigned(inv)) and
                  (not assigned(inv) or
                   (arrays[arr].invneg=invneg) and sameexpr(arrays[arr].inv,inv))) do
          inc(arr);
        if arr>high(arrays) then
          begin
            { evaluating the address reads variables and dereferences pointers }
            if inbranch then
              exit;
            setlength(arrays,arr+1);
            fillchar(arrays[arr],sizeof(tvecarray),0);
            arrays[arr].ref:=n;
            arrays[arr].inv:=inv;
            arrays[arr].invneg:=invneg;
            arrays[arr].delta:=delta;
            arrays[arr].elesize:=elesize;
            collectreads(n.left,is_dynamic_array(n.left.resultdef));
            if assigned(inv) then
              collectreads(inv,true);
          end;
        ofs:=(delta-arrays[arr].delta)*elesize;
        { all accesses have to be in reach of one pointer }
        if abs(ofs)>96 then
          exit;
        arrays[arr].minofs:=min(arrays[arr].minofs,ofs);
        arrays[arr].maxofs:=max(arrays[arr].maxofs,ofs);
        result:=true;
      end;


    function tvectorizer.load(n : tvecnode) : longint;
      var
        arr,i : longint;
        delta : int64;
      begin
        if failed then
          exit(-1);
        if not findarray(n,arr,delta) then
          exit(fail);
        for i:=0 to high(cache) do
          if (cache[i].arr=arr) and (cache[i].delta=delta) then
            exit(cache[i].value);
        { in a branch the item might not exist, and after a store to
          another item of the array the vector loop has already overwritten
          items which this iteration may still have to read }
        if inbranch or arrays[arr].stored then
          exit(fail);
        if arrays[arr].loaded then
          begin
            arrays[arr].lowestload:=min(arrays[arr].lowestload,delta);
            arrays[arr].highestload:=max(arrays[arr].highestload,delta);
          end
        else
          begin
            arrays[arr].loaded:=true;
            arrays[arr].lowestload:=delta;
            arrays[arr].highestload:=delta;
          end;
        result:=plan.add(vo_load,n.resultdef.size,-1,-1,-1);
        plan.values[result].isfloat:=isvecfloat(n.resultdef);
        plan.values[result].param:=arr;
        plan.values[result].imm:=(delta-arrays[arr].delta)*arrays[arr].elesize;
        setlength(cache,length(cache)+1);
        cache[high(cache)].arr:=arr;
        cache[high(cache)].delta:=delta;
        cache[high(cache)].value:=result;
      end;


    procedure tvectorizer.store(n : tvecnode;v : longint);
      var
        arr,i,s : longint;
        delta : int64;
      begin
        if failed then
          exit;
        if inbranch or not findarray(n,arr,delta) then
          begin
            fail;
            exit;
          end;
        { a store to different items of the same array }
        if arrays[arr].stored and (arrays[arr].storedelta<>delta) then
          begin
            fail;
            exit;
          end;
        arrays[arr].stored:=true;
        arrays[arr].storedelta:=delta;
        { an iteration may read what a later one overwrites, but not what an
          earlier one has written }
        if arrays[arr].loaded and
           (not plan.backward and (arrays[arr].lowestload<delta) or
            plan.backward and (arrays[arr].highestload>delta)) then
          begin
            fail;
            exit;
          end;
        s:=plan.add(vo_store,n.resultdef.size,v,-1,-1);
        plan.values[s].isfloat:=isvecfloat(n.resultdef);
        plan.values[s].param:=arr;
        plan.values[s].imm:=(delta-arrays[arr].delta)*arrays[arr].elesize;
        for i:=0 to high(cache) do
          if (cache[i].arr=arr) and (cache[i].delta=delta) then
            begin
              cache[i].value:=v;
              exit;
            end;
        setlength(cache,length(cache)+1);
        cache[high(cache)].arr:=arr;
        cache[high(cache)].delta:=delta;
        cache[high(cache)].value:=v;
      end;


    { changes the lane size of an integer or a mask }
    function tvectorizer.resize(v : longint;signed : boolean;size : byte) : longint;
      begin
        result:=v;
        while not failed and (plan.values[result].size<size) do
          result:=newvalue(vo_ext,plan.values[result].size*2,result,-1,-1,0,signed);
        while not failed and (plan.values[result].size>size) do
          result:=newvalue(vo_trunc,plan.values[result].size div 2,result);
      end;


    function tvectorizer.readscalar(nr : longint) : longint;
      begin
        if failed then
          exit(-1);
        if scalars[nr].value<0 then
          begin
            { the value of the previous iteration }
            if scalars[nr].local then
              exit(fail);
            result:=plan.add(vo_phi,scalars[nr].node.resultdef.size,-1,-1,-1);
            plan.values[result].isfloat:=isvecfloat(scalars[nr].node.resultdef);
            plan.values[result].signed:=is_signed(scalars[nr].node.resultdef);
            scalars[nr].phi:=result;
            scalars[nr].value:=result;
          end;
        result:=scalars[nr].value;
      end;


    { execute an expression that is a block, returns its result }
    function tvectorizer.evalblock(n : tnode) : tnode;
      var
        s : tstatementnode;
      begin
        result:=nil;
        s:=tstatementnode(tblocknode(n).statements);
        while assigned(s) and not failed do
          begin
            { the last one with a value is the result }
            if assigned(s.left) then
              if s.left.nodetype in [assignn,inlinen,ifn,tempcreaten,tempdeleten,nothingn] then
                exec(s.left)
              else if (s.left.nodetype=blockn) and is_void(s.left.resultdef) then
                exec(s.left)
              else if assigned(result) then
                begin
                  fail;
                  exit;
                end
              else
                result:=s.left;
            s:=tstatementnode(s.right);
          end;
        if not assigned(result) then
          fail;
      end;


    { evaluates the lowest size bytes of an integer }
    { division by a power of two }
    function tvectorizer.evaldiv(n : tmoddivnode;size : byte) : longint;
      var
        r : tordrange;
        nsize,s,l : longint;
        power : longint;
        signed : boolean;
      begin
        nsize:=n.resultdef.size;
        if (n.right.nodetype<>ordconstn) or
           not isvecint(n.left.resultdef) or
           (n.left.resultdef.size<>nsize) or
           (is_signed(n.left.resultdef)<>is_signed(n.resultdef)) or
           (tordconstnode(n.right).value<2) or
           not ispowerof2(tordconstnode(n.right).value,power) or
           (power>=nsize*8-1) then
          exit(fail);
        { this needs also the upper bits }
        r:=valuerange(n.left);
        if r.low>=0 then
          begin
            s:=max(longint(size),min(nsize,commonsize(r,typerange(1,false),signed)));
            if power>=s*8 then
              exit(fail);
            exit(resize(newvalue(vo_shr,s,evalint(n.left,s),-1,-1,power),false,size));
          end;
        { negative values are rounded towards zero }
        l:=evalint(n.left,nsize);
        if power=1 then
          s:=l
        else
          s:=newvalue(vo_shr,nsize,l,-1,-1,nsize*8-1,true);
        s:=newvalue(vo_shr,nsize,s,-1,-1,nsize*8-power);
        result:=resize(newvalue(vo_shr,nsize,newvalue(vo_add,nsize,l,s),-1,-1,power,true),false,size);
      end;


    function tvectorizer.evalint(n : tnode;size : byte) : longint;
      var
        r,r2 : tordrange;
        nsize,s : longint;
        signed : boolean;
        op : tvecop;
      begin
        result:=-1;
        if failed then
          exit;
        if not isvecint(n.resultdef) then
          exit(fail);
        nsize:=n.resultdef.size;
        if n.nodetype=ordconstn then
          exit(newconst(tordconstnode(n).value.svalue,size,false));
        if iscounter(n) then
          exit(newvalue(vo_index,size,-1));
        if invariant(n) then
          exit(splat(n,size,false));
        if (n.nodetype=muln) and (size=8) and (nsize=8) then
          begin
            { there is no multiplication of 64 bit lanes, but one of 32 bit lanes with a 64 bit result }
            r:=valuerange(taddnode(n).left);
            r2:=valuerange(taddnode(n).right);
            s:=commonsize(r,r2,signed);
            if (s=0) or (s>4) then
              exit(fail);
            result:=evalint(taddnode(n).left,4);
            exit(newvalue(vo_wmul,8,result,evalint(taddnode(n).right,4),-1,0,signed));
          end;
        if size>nsize then
          exit(resize(evalint(n,nsize),is_signed(n.resultdef),size));
        case n.nodetype of
          vecn:
            result:=resize(load(tvecnode(n)),false,size);
          loadn,temprefn:
            begin
              s:=findscalar(n);
              if s<0 then
                exit(fail);
              result:=resize(readscalar(s),false,size);
            end;
          typeconvn:
            if (ttypeconvnode(n).convtype in [tc_equal,tc_int_2_int]) and
               isvecint(ttypeconvnode(n).left.resultdef) then
              result:=evalint(ttypeconvnode(n).left,size)
            else
              fail;
          addn,subn,muln,andn,orn,xorn:
            begin
              case n.nodetype of
                addn: op:=vo_add;
                subn: op:=vo_sub;
                muln: op:=vo_mul;
                andn: op:=vo_and;
                orn: op:=vo_or;
                else op:=vo_xor;
              end;
              result:=evalint(taddnode(n).left,size);
              result:=newvalue(op,size,result,evalint(taddnode(n).right,size));
            end;
          shln:
            begin
              if (tshlshrnode(n).right.nodetype<>ordconstn) or
                 (tordconstnode(tshlshrnode(n).right).value<0) or
                 (tordconstnode(tshlshrnode(n).right).value>=size*8) then
                exit(fail);
              result:=newvalue(vo_shl,size,evalint(tshlshrnode(n).left,size),-1,-1,
                tordconstnode(tshlshrnode(n).right).value.svalue);
            end;
          shrn:
            begin
              { this needs also the upper bits }
              r:=valuerange(tshlshrnode(n).left);
              s:=nsize;
              if r.low>=0 then
                s:=min(s,commonsize(r,typerange(1,false),signed));
              { a value that is known to be small in a smaller lane, unless it has to be extended again }
              s:=max(s,size);
              if (tshlshrnode(n).right.nodetype<>ordconstn) or
                 (tordconstnode(tshlshrnode(n).right).value<1) or
                 (tordconstnode(tshlshrnode(n).right).value>=s*8) or
                 (tshlshrnode(n).left.resultdef.size<>nsize) then
                exit(fail);
              result:=resize(newvalue(vo_shr,s,evalint(tshlshrnode(n).left,s),-1,-1,
                tordconstnode(tshlshrnode(n).right).value.svalue),false,size);
            end;
          divn:
            result:=evaldiv(tmoddivnode(n),size);
          unaryminusn:
            result:=newvalue(vo_neg,size,evalint(tunarynode(n).left,size));
          notn:
            result:=newvalue(vo_not,size,evalint(tunarynode(n).left,size));
          blockn:
            result:=evalint(evalblock(n),size);
          inlinen:
            case tinlinenode(n).inlinenumber of
              in_abs_long:
                if tinlinenode(n).left.resultdef.size=nsize then
                  result:=resize(newvalue(vo_abs,nsize,evalint(tinlinenode(n).left,nsize)),false,size)
                else
                  fail;
              in_min_longint,in_min_dword,in_min_int64,in_min_qword:
                result:=minmax(tinlinenode(n),false,size);
              in_max_longint,in_max_dword,in_max_int64,in_max_qword:
                result:=minmax(tinlinenode(n),true,size);
              else
                fail;
            end;
          else
            fail;
        end;
      end;


    { the value of the floating point expression n is always one that fits a single }
    function tvectorizer.exactsingle(n : tnode) : boolean;
      var
        s : single;
      begin
        if is_single(n.resultdef) then
          exit(true);
        case n.nodetype of
          typeconvn:
            result:=is_single(ttypeconvnode(n).left.resultdef);
          realconstn:
            begin
              result:=abs(trealconstnode(n).value_real)<1e30;
              if result then
                begin
                  s:=trealconstnode(n).value_real;
                  result:=s=trealconstnode(n).value_real;
                end;
            end;
          else
            result:=false;
        end;
      end;


    function tvectorizer.evalfloat(n : tnode;size : byte) : longint;

      function simpleop : tvecop;
        begin
          result:=vo_const;
          case n.nodetype of
            addn: result:=vo_fadd;
            subn: result:=vo_fsub;
            muln: result:=vo_fmul;
            slashn: result:=vo_fdiv;
            unaryminusn: result:=vo_fneg;
            inlinen:
              case tinlinenode(n).inlinenumber of
                in_abs_real: result:=vo_fabs;
                in_sqr_real: result:=vo_fmul;
                in_sqrt_real: result:=vo_fsqrt;
                else
                  ;
              end;
            else
              ;
          end;
        end;

      var
        nsize,s,b : longint;
        op : tvecop;
        src : tnode;
        sv : single;
        dv : double;
        exact,issigned : boolean;
        r : tordrange;
        p : tcallparanode;
      begin
        result:=-1;
        if failed then
          exit;
        if not isvecfloat(n.resultdef) then
          exit(fail);
        nsize:=n.resultdef.size;
        if n.nodetype=realconstn then
          begin
            if size=4 then
              begin
                if abs(trealconstnode(n).value_real)>1e38 then
                  exit(fail);
                sv:=trealconstnode(n).value_real;
                exit(newconst(plongint(@sv)^,4,true));
              end
            else
              begin
                dv:=trealconstnode(n).value_real;
                exit(newconst(pint64(@dv)^,8,true));
              end;
          end;
        if invariant(n) then
          begin
            { a double is never rounded before it is needed }
            if size>nsize then
              exit(newvalue(vo_fext,8,splat(n,4,true)));
            exit(splat(n,size,true));
          end;
        if size>nsize then
          exit(newvalue(vo_fext,8,evalfloat(n,4)));
        op:=simpleop;
        if size<nsize then
          begin
            if (n.nodetype=typeconvn) and is_single(ttypeconvnode(n).left.resultdef) then
              exit(evalfloat(ttypeconvnode(n).left,4));
            { one operation with singles that is calculated as double and then
              rounded gives the same result as if it is done with singles }
            exact:=false;
            if op<>vo_const then
              begin
                exact:=exactsingle(tunarynode(n).left);
                if n is tbinarynode then
                  exact:=exact and exactsingle(tbinarynode(n).right);
              end;
            if not exact then
              exit(newvalue(vo_ftrunc,4,evalfloat(n,8)));
          end;
        if op<>vo_const then
          begin
            result:=evalfloat(tunarynode(n).left,size);
            b:=-1;
            if n is tbinarynode then
              b:=evalfloat(tbinarynode(n).right,size)
            else if op=vo_fmul then
              b:=result;
            exit(newvalue(op,size,result,b));
          end;
        case n.nodetype of
          vecn:
            result:=load(tvecnode(n));
          loadn,temprefn:
            begin
              s:=findscalar(n);
              if s<0 then
                exit(fail);
              result:=readscalar(s);
            end;
          typeconvn:
            begin
              src:=ttypeconvnode(n).left;
              if ttypeconvnode(n).convtype=tc_int_2_real then
                begin
                  if not isvecint(src.resultdef) then
                    exit(fail);
                  if src.resultdef.size>size then
                    begin
                      r:=valuerange(src);
                      s:=commonsize(r,r,issigned);
                      if (s=0) or (s>size) then
                        exit(fail);
                      if s<size then
                        issigned:=true;
                      exit(newvalue(vo_itof,size,evalint(src,size),-1,-1,0,issigned));
                    end;
                  result:=newvalue(vo_itof,size,evalint(src,size),-1,-1,0,
                    is_signed(src.resultdef) or (src.resultdef.size<size));
                end
              else if (ttypeconvnode(n).convtype in [tc_equal,tc_real_2_real]) and isvecfloat(src.resultdef) then
                result:=evalfloat(src,size)
              else
                fail;
            end;
          blockn:
            result:=evalfloat(evalblock(n),size);
          inlinen:
            case tinlinenode(n).inlinenumber of
              in_fma_single,in_fma_double:
                begin
                  { the parameters are in reverse order }
                  p:=tcallparanode(tinlinenode(n).left);
                  result:=evalfloat(tcallparanode(tcallparanode(p.right).right).left,size);
                  b:=evalfloat(tcallparanode(p.right).left,size);
                  result:=newvalue(vo_fma,size,result,b,evalfloat(p.left,size));
                end;
              in_min_single,in_min_double:
                result:=minmax(tinlinenode(n),false,size);
              in_max_single,in_max_double:
                result:=minmax(tinlinenode(n),true,size);
              else
                fail;
            end;
          else
            fail;
        end;
      end;


    { mask of the lanes for which the comparison nt of l and r is true }
    function tvectorizer.compare(nt : tnodetype;l,r : tnode) : longint;
      var
        h : tnode;
        a,b,size : longint;
        signed : boolean;
      begin
        result:=-1;
        if nt in [ltn,lten] then
          begin
            h:=l;
            l:=r;
            r:=h;
            if nt=ltn then
              nt:=gtn
            else
              nt:=gten;
          end;
        if isvecint(l.resultdef) and isvecint(r.resultdef) then
          begin
            size:=commonsize(valuerange(l),valuerange(r),signed);
            if size=0 then
              exit(fail);
            a:=evalint(l,size);
            b:=evalint(r,size);
            case nt of
              gtn:
                result:=newvalue(vo_cmpgt,size,a,b,-1,0,signed);
              gten:
                result:=newvalue(vo_cmpge,size,a,b,-1,0,signed);
              else
                result:=newvalue(vo_cmpeq,size,a,b);
            end;
          end
        else if isvecfloat(l.resultdef) and isvecfloat(r.resultdef) then
          begin
            size:=8;
            if exactsingle(l) and exactsingle(r) then
              size:=4;
            a:=evalfloat(l,size);
            b:=evalfloat(r,size);
            case nt of
              gtn:
                result:=newvalue(vo_fcmpgt,size,a,b);
              gten:
                result:=newvalue(vo_fcmpge,size,a,b);
              else
                result:=newvalue(vo_fcmpeq,size,a,b);
            end;
          end
        else
          exit(fail);
        if nt=unequaln then
          result:=newvalue(vo_not,size,result);
      end;


    { The one of a and b for which the comparison is true, or b if one of them is a NaN.
      The parameters are in reverse order. }
    function tvectorizer.minmax(n : tinlinenode;ismax : boolean;size : byte) : longint;
      var
        a,b : tnode;
        mask,va : longint;
      begin
        b:=tcallparanode(n.left).left;
        a:=tcallparanode(tcallparanode(n.left).right).left;
        if ismax then
          mask:=compare(gtn,a,b)
        else
          mask:=compare(ltn,a,b);
        if isvecfloat(n.resultdef) then
          begin
            va:=evalfloat(a,size);
            result:=select(mask,va,evalfloat(b,size),true);
          end
        else
          begin
            va:=evalint(a,size);
            result:=select(mask,va,evalint(b,size),false);
          end;
      end;


    function tvectorizer.evalcond(n : tnode) : longint;
      var
        a,b,size : longint;
        oldinbranch : boolean;
      begin
        result:=-1;
        if failed then
          exit;
        case n.nodetype of
          equaln,unequaln,ltn,lten,gtn,gten:
            result:=compare(n.nodetype,taddnode(n).left,taddnode(n).right);
          andn,orn:
            begin
              if not is_boolean(taddnode(n).left.resultdef) or not is_boolean(taddnode(n).right.resultdef) then
                exit(fail);
              a:=evalcond(taddnode(n).left);
              if failed then
                exit;
              { the second part might be evaluated only if the first one does not decide }
              oldinbranch:=inbranch;
              inbranch:=true;
              b:=evalcond(taddnode(n).right);
              inbranch:=oldinbranch;
              if failed then
                exit;
              size:=max(plan.values[a].size,plan.values[b].size);
              a:=resize(a,true,size);
              b:=resize(b,true,size);
              if n.nodetype=andn then
                result:=newvalue(vo_and,size,a,b)
              else
                result:=newvalue(vo_or,size,a,b);
            end;
          notn:
            begin
              if not is_boolean(tnotnode(n).left.resultdef) then
                exit(fail);
              a:=evalcond(tnotnode(n).left);
              if not failed then
                result:=newvalue(vo_not,plan.values[a].size,a);
            end;
          else
            fail;
        end;
      end;


    function tvectorizer.select(mask,t,f : longint;isfloat : boolean) : longint;
      var
        size : byte;
        m : tvecvalue;
        h : longint;
      begin
        result:=-1;
        if failed then
          exit;
        size:=plan.values[t].size;
        m:=plan.values[mask];
        { if a>b then x:=a, x being b }
        if (m.size=size) and
           (not isfloat and (m.op in [vo_cmpgt,vo_cmpge]) and (size<8) or
            isfloat and (m.op in [vo_fcmpgt,vo_fcmpge]) and (cs_opt_fastmath in current_settings.optimizerswitches)) then
          begin
            if (t=m.a) and (f=m.b) then
              if isfloat then
                exit(newvalue(vo_fmax,size,f,t))
              else
                exit(newvalue(vo_max,size,f,t,-1,0,m.signed));
            if (t=m.b) and (f=m.a) then
              if isfloat then
                exit(newvalue(vo_fmin,size,f,t))
              else
                exit(newvalue(vo_min,size,f,t,-1,0,m.signed));
          end;
{$if defined(x86_64) or defined(wasm)}
        { Without FASTMATH, NaNs and signed zeros matter: if the comparison is false, the result is f.
          That is how MINPS and MAXPS (and pmin and pmax of WebAssembly with exchanged operands) work, if f is the second operand and the operands are compared
          in the same way. They also raise the same exceptions as the comparison. }
        if (m.size=size) and isfloat and (m.op=vo_fcmpgt) then
          begin
            if (t=m.a) and (f=m.b) then
              exit(newvalue(vo_fmax,size,t,f));
            if (t=m.b) and (f=m.a) then
              exit(newvalue(vo_fmin,size,t,f));
          end;
{$endif defined(x86_64) or defined(wasm)}
        mask:=resize(mask,true,size);
        if failed then
          exit;
        { x+(y and mask) instead of a selection between x+y and x }
        if plan.values[t].op in [vo_add,vo_sub] then
          begin
            h:=-1;
            if plan.values[t].a=f then
              h:=plan.values[t].b
            else if (plan.values[t].b=f) and (plan.values[t].op=vo_add) then
              h:=plan.values[t].a;
            if h>=0 then
              begin
                size:=plan.values[t].size;
                m:=plan.values[t];
                exit(newvalue(m.op,size,f,newvalue(vo_and,size,h,mask)));
              end;
          end;
        if isfloat and (cs_opt_fastmath in current_settings.optimizerswitches) and
           (plan.values[t].op=vo_fadd) and (plan.values[t].a=f) then
          exit(newvalue(vo_fadd,size,f,newvalue(vo_and,size,plan.values[t].b,mask)));
        result:=newvalue(vo_select,size,mask,t,f);
      end;


    procedure tvectorizer.assign(dest : tnode;v : longint);
      var
        s : longint;
      begin
        if failed then
          exit;
        dest:=variableof(dest);
        if dest.nodetype=vecn then
          store(tvecnode(dest),v)
        else
          begin
            s:=findscalar(dest);
            if s<0 then
              fail
            else
              scalars[s].value:=v;
          end;
      end;


    procedure tvectorizer.execif(n : tifnode);
      var
        i,mask,t,f : longint;
        before,thenvalues : tscalarvalues;
        oldinbranch : boolean;
      begin
        mask:=evalcond(n.left);
        if failed then
          exit;
        { the values of all variables that are changed are needed, otherwise
          the reductions wouldn't be recognised }
        before:=nil;
        thenvalues:=nil;
        setlength(before,length(scalars));
        setlength(thenvalues,length(scalars));
        for i:=0 to high(scalars) do
          before[i]:=scalars[i].value;
        oldinbranch:=inbranch;
        inbranch:=true;
        if assigned(n.right) then
          exec(n.right);
        for i:=0 to high(scalars) do
          begin
            thenvalues[i]:=scalars[i].value;
            { a value from the previous iteration that has been read first in the branch }
            if (before[i]<0) and (scalars[i].phi>=0) then
              before[i]:=scalars[i].phi;
            scalars[i].value:=before[i];
          end;
        if assigned(n.t1) then
          exec(n.t1);
        inbranch:=oldinbranch;
        if failed then
          exit;
        for i:=0 to high(scalars) do
          begin
            t:=thenvalues[i];
            f:=scalars[i].value;
            { read first in the else part }
            if (t<0) and (f>=0) and (scalars[i].phi>=0) then
              t:=scalars[i].phi;
            if t<>f then
              begin
                { variables of the block itself have no value outside }
                if scalars[i].local and ((t<0) or (f<0)) then
                  scalars[i].value:=-1
                else
                  begin
                    if (t<0) or (f<0) then
                      begin
                        scalars[i].value:=-1;
                        if t<0 then
                          t:=readscalar(i)
                        else
                          f:=readscalar(i);
                      end;
                    if failed then
                      exit;
                    scalars[i].value:=select(mask,t,f,isvecfloat(scalars[i].node.resultdef));
                  end;
              end;
          end;
      end;


    procedure tvectorizer.exec(n : tnode);
      var
        v,old : longint;
        dest,value : tnode;
        def : tdef;
      begin
        if failed or not assigned(n) then
          exit;
        case n.nodetype of
          blockn:
            exec(tblocknode(n).left);
          statementn:
            while assigned(n) and not failed do
              begin
                exec(tstatementnode(n).left);
                n:=tstatementnode(n).right;
              end;
          nothingn,tempdeleten:
            ;
          tempcreaten:
            if assigned(ttempcreatenode(n).tempinfo^.tempinitcode) then
              fail;
          assignn:
            begin
              dest:=tassignmentnode(n).left;
              value:=tassignmentnode(n).right;
              def:=dest.resultdef;
              if tassignmentnode(n).assigntype<>at_normal then
                fail
              else if isvecint(def) and isvecint(value.resultdef) then
                assign(dest,evalint(value,def.size))
              else if isvecfloat(def) and isvecfloat(value.resultdef) then
                assign(dest,evalfloat(value,def.size))
              else
                fail;
            end;
          inlinen:
            if tinlinenode(n).inlinenumber in [in_inc_x,in_dec_x] then
              begin
                dest:=tcallparanode(tinlinenode(n).left).left;
                def:=dest.resultdef;
                if not isvecint(def) then
                  begin
                    fail;
                    exit;
                  end;
                old:=evalint(dest,def.size);
                if assigned(tcallparanode(tinlinenode(n).left).right) then
                  v:=evalint(tcallparanode(tcallparanode(tinlinenode(n).left).right).left,def.size)
                else
                  v:=newconst(1,def.size,false);
                if tinlinenode(n).inlinenumber=in_inc_x then
                  v:=newvalue(vo_add,def.size,old,v)
                else
                  v:=newvalue(vo_sub,def.size,old,v);
                assign(dest,v);
              end
            else
              fail;
          ifn:
            execif(tifnode(n));
          else
            fail;
        end;
      end;


    { Nothing reads the value the variable has after the loop. The loops that have already been
      vectorised don't matter: the life information was calculated before, and they read no
      variables that weren't alive. }
    function tvectorizer.deadafterloop(n : tnode) : boolean;
      begin
        result:=assigned(n.optinfo) and assigned(loop.successor) and
          assigned(loop.successor.optinfo) and
          isprivatevar(n) and
          ((n.nodetype=temprefn) or
           (n.nodetype=loadn) and
           (tloadnode(n).symtableentry.typ in [localvarsym,paravarsym]) and
           not(vo_is_funcret in tabstractvarsym(tloadnode(n).symtableentry).varoptions)) and
          not(n.optinfo^.index in loop.successor.optinfo^.life);
      end;


    { a variable whose value depends on the previous iteration has to be a
      sum or something else for which the order doesn't matter }
    function tvectorizer.checkreductions(out needlast : boolean) : boolean;
      var
        i,v,next,other : longint;
        op : tvecop;
      begin
        result:=false;
        needlast:=false;
        for i:=0 to high(scalars) do
          begin
            if scalars[i].phi<0 then
              begin
                { its value after the loop is the one of the last iteration, which is left to the scalar loop }
                if not scalars[i].local and not deadafterloop(scalars[i].node) then
                  needlast:=true;
                continue;
              end;
            v:=scalars[i].value;
            if (v<0) or (v=scalars[i].phi) then
              exit;
            { mark what is a result, so that it counts as used }
            plan.values[v].home:=scalars[i].phi;
            scalars[i].reduction:=true;
          end;
        plan.countuses;
        for i:=0 to high(scalars) do
          if scalars[i].reduction then
            begin
              v:=scalars[i].value;
              op:=plan.values[v].op;
              if op=vo_sub then
                op:=vo_add;
              if (op=vo_fsub) then
                op:=vo_fadd;
              if not(op in [vo_add,vo_and,vo_or,vo_xor,vo_min,vo_max,vo_fadd,vo_fmin,vo_fmax]) then
                exit;
              plan.values[scalars[i].phi].redop:=op;
              if (op in [vo_fadd,vo_fmin,vo_fmax]) and
                 not(cs_opt_fastmath in current_settings.optimizerswitches) then
                begin
                  if op<>vo_fadd then
                    exit;
                  plan.values[scalars[i].phi].ordered:=true;
                  plan.values[scalars[i].phi].chainend:=v;
                end;
              if op in [vo_min,vo_max] then
                plan.values[scalars[i].phi].signed:=plan.values[v].signed;
              { follow the chain of operations back to the value of the previous iteration }
              repeat
                if not(
                     (plan.values[v].op=op) or
                     (op=vo_add) and (plan.values[v].op=vo_sub) or
                     (op=vo_fadd) and (plan.values[v].op=vo_fsub)
                   ) or
                   ((op in [vo_min,vo_max]) and (plan.values[v].signed<>plan.values[scalars[i].phi].signed)) then
                  exit;
                { nothing else may use the values in between }
                if plan.values[v].uses_<>ord(v<>scalars[i].value) then
                  exit;
                if (v<>scalars[i].value) and (plan.values[v].home>=0) then
                  exit;
                plan.values[v].home:=scalars[i].phi;
                plan.values[v].ordered:=plan.values[scalars[i].phi].ordered;
                next:=plan.values[v].a;
                other:=plan.values[v].b;
                { the chain is in the first operand, except if they can be swapped }
                if (next<>scalars[i].phi) and not(plan.values[v].op in [vo_sub,vo_fsub]) and
                   ((other=scalars[i].phi) or
                    (plan.values[next].op<>op) and (plan.values[other].op=op) and not(plan.values[next].op in [vo_sub,vo_fsub])) then
                  begin
                    plan.values[v].a:=other;
                    plan.values[v].b:=next;
                    next:=other;
                  end;
                if plan.values[v].b=scalars[i].phi then
                  exit;
                v:=next;
              until v=scalars[i].phi;
              if plan.values[v].uses_<>1 then
                exit;
            end;
        result:=true;
      end;


    { only a limited number of comparisons is worthwhile }
    function tvectorizer.checkoverlaps : boolean;
      var
        i,j,cnt : longint;
      begin
        cnt:=0;
        for i:=0 to high(arrays) do
          if arrays[i].stored then
            begin
              for j:=0 to high(arrays) do
                if ((j<i) or (j>i) and not arrays[j].stored) and
                   not distinctvars(arrays[i].ref,arrays[j].ref) then
                  inc(cnt);
              for j:=0 to high(memreads) do
                if not distinctvars(arrays[i].ref,memreads[j]) then
                  inc(cnt);
            end;
        for i:=0 to high(scalars) do
          if not isprivatevar(scalars[i].node) then
            begin
              { invariant values and other variables might be the same as this one }
              for j:=0 to high(memreads) do
                if not distinctvars(memreads[j],scalars[i].node) then
                  exit(false);
              for j:=0 to i-1 do
                if not isprivatevar(scalars[j].node) and
                   not distinctvars(scalars[j].node,scalars[i].node) then
                  exit(false);
              inc(cnt,length(arrays));
            end;
        result:=cnt<=16;
      end;


    type
      pvectorizer = ^tvectorizer;

    { finds the variables that are changed, and things that cannot be handled }
    function scanbody(var n : tnode;arg : pointer) : foreachnoderesult;

      procedure add(v : tnode;local : boolean);
        var
          i : longint;
        begin
          with pvectorizer(arg)^ do
            begin
              i:=findscalar(v);
              if i<0 then
                begin
                  i:=length(scalars);
                  setlength(scalars,i+1);
                  fillchar(scalars[i],sizeof(tvecscalar),0);
                  scalars[i].node:=v;
                  scalars[i].phi:=-1;
                  scalars[i].value:=-1;
                end;
              if local then
                scalars[i].local:=true;
            end;
        end;

      procedure changed(v : tnode);
        begin
          v:=variableof(v);
          if v.nodetype=vecn then
            exit;
          if not(v.nodetype in [loadn,temprefn]) or
             pvectorizer(arg)^.iscounter(v) or
             not(isvecint(v.resultdef) or isvecfloat(v.resultdef)) or
             ((v.nodetype=loadn) and
              ((tloadnode(v).left<>nil) or
               not(tloadnode(v).symtableentry.typ in [localvarsym,paravarsym,staticvarsym]) or
               (tabstractvarsym(tloadnode(v).symtableentry).varoptions*[vo_is_external,vo_is_weak_external,vo_is_thread_var]<>[]))) or
             ((v.nodetype=temprefn) and not isprivatevar(v)) then
            pvectorizer(arg)^.fail
          else
            add(v,false);
        end;

      begin
        result:=fen_false;
        if (n.localswitches*[cs_check_range,cs_check_overflow,cs_check_fpu_exceptions]<>[]) or
           not(n.nodetype in [blockn,statementn,nothingn,tempcreaten,tempdeleten,assignn,inlinen,callparan,ifn,
             loadn,temprefn,ordconstn,realconstn,pointerconstn,niln,typeconvn,vecn,derefn,subscriptn,
             addn,subn,muln,divn,slashn,andn,orn,xorn,shln,shrn,notn,unaryminusn,
             equaln,unequaln,ltn,lten,gtn,gten]) then
          pvectorizer(arg)^.fail
        else
          case n.nodetype of
            assignn:
              changed(tassignmentnode(n).left);
            inlinen:
              if tinlinenode(n).inlinenumber in [in_inc_x,in_dec_x] then
                changed(tcallparanode(tinlinenode(n).left).left);
            else
              ;
          end;
        if pvectorizer(arg)^.failed then
          result:=fen_norecurse_true;
      end;


    { marks the temps that are created inside the body }
    function scantemps(var n : tnode;arg : pointer) : foreachnoderesult;
      var
        i : longint;
      begin
        result:=fen_false;
        if n.nodetype=tempcreaten then
          with pvectorizer(arg)^ do
            begin
              for i:=0 to high(scalars) do
                if (scalars[i].node.nodetype=temprefn) and
                   (ttemprefnode(scalars[i].node).tempinfo=ttempcreatenode(n).tempinfo) then
                  begin
                    scalars[i].local:=true;
                    exit;
                  end;
              { never written? }
              fail;
            end;
      end;


    function tvectorizer.analyze(out needlast : boolean) : boolean;
      var
        i : longint;
        hasstore : boolean;
        symdef : tdef;
      begin
        result:=false;
        needlast:=false;
        if not assigned(loop.t2) or
           not(loop.left.nodetype in [loadn,temprefn]) or
           not isvecint(loop.left.resultdef) then
          exit;
        if (loop.left.nodetype=loadn) and
           ((tloadnode(loop.left).left<>nil) or
            not(tloadnode(loop.left).symtableentry.typ in [localvarsym,paravarsym,staticvarsym]) or
            tabstractvarsym(tloadnode(loop.left).symtableentry).addr_taken or
            tabstractvarsym(tloadnode(loop.left).symtableentry).different_scope and
            { nothing is called in the loop }
            (tloadnode(loop.left).symtableentry.typ<>staticvarsym)) then
          exit;
        foreachnodestatic(pm_postprocess,loop.t2,@scanbody,@self);
        if failed then
          exit;
        foreachnodestatic(pm_postprocess,loop.t2,@scantemps,@self);
        exec(loop.t2);
        if failed or (length(arrays)=0) then
          exit;
        { is the value of the counter needed afterwards? }
        if not checkreductions(needlast) then
          exit;
        if not(lnf_dont_mind_loopvar_on_exit in loop.loopflags) then
          needlast:=true;
        hasstore:=false;
        for i:=0 to high(arrays) do
          begin
            hasstore:=hasstore or arrays[i].stored;
            { loops over tiny arrays are not worth the preparations }
            symdef:=arrays[i].ref.left.resultdef;
            if not is_open_array(symdef) and not is_dynamic_array(symdef) and
               (tarraydef(symdef).elecount<=16) then
              exit;
          end;
        for i:=0 to high(scalars) do
          hasstore:=hasstore or scalars[i].reduction;
        if not hasstore or not checkoverlaps then
          exit;
        plan.pointercount:=length(arrays);
        setlength(plan.pointersize,length(arrays));
        for i:=0 to high(arrays) do
          plan.pointersize[i]:=arrays[i].elesize;
        result:=plan.finish;
      end;

{****************************************************************************
                               Transformation
****************************************************************************}

    type
      treplacecounter = record
        counter : tnode;
        { nil: it is value }
        temp : ttempcreatenode;
        value : Tconstexprint;
      end;
      preplacecounter = ^treplacecounter;

    function replacecounter(var n : tnode;arg : pointer) : foreachnoderesult;
      var
        hp : tnode;
      begin
        result:=fen_false;
        if (n.nodetype=preplacecounter(arg)^.counter.nodetype) and
           n.isequal(preplacecounter(arg)^.counter) then
          begin
            if assigned(preplacecounter(arg)^.temp) then
              hp:=ctypeconvnode.create_internal(ctemprefnode.create(preplacecounter(arg)^.temp),n.resultdef)
            else
              hp:=cordconstnode.create(preplacecounter(arg)^.value,n.resultdef,false);
            n.free;
            n:=hp;
            result:=fen_norecurse_true;
          end;
      end;


    function cleancopy(n : tnode) : tnode;
      begin
        result:=n.getcopy;
        node_reset_flags(result,[nf_write,nf_modify],[tnf_pass1_done]);
      end;


    function tvectorizer.build(needlast : boolean) : tnode;
      var
        counterdef : tdef;
        fromtemp,totemp,counttemp,ntemp : ttempcreatenode;
        pointers : array of ttempcreatenode;
        splattemps : array of ttempcreatenode;
        outer,inner,vec,after : tstatementnode;
        outerblock,innerblock,vecblock,afterblock : tblocknode;
        params : tnode;
        paramcount : longint;

      function newtemp(var s : tstatementnode;def : tdef;value : tnode) : ttempcreatenode;
        begin
          result:=ctempcreatenode.create(def,def.size,tt_persistent,true);
          addstatement(s,result);
          { a type conversion of an operation could give a hint about overflows, one of a type conversion doesn't }
          if assigned(value) and assigned(value.resultdef) and (value.nodetype in [addn,subn,muln]) then
            value:=ctypeconvnode.create_internal(value,value.resultdef);
          if assigned(value) then
            addstatement(s,cassignmentnode.create_internal(ctemprefnode.create(result),
              ctypeconvnode.create_internal(value,def)));
        end;

      function temp(t : ttempcreatenode) : tnode;
        begin
          result:=ctemprefnode.create(t);
        end;

      function intconst(i : int64) : tnode;
        begin
          result:=cordconstnode.create(i,s64inttype,false);
        end;

      { uinttype arithmetic }
      function addressof(n : tnode) : tnode;
        begin
          result:=ctypeconvnode.create_internal(caddrnode.create_internal_nomark(n),uinttype);
        end;

      function adduint(l : tnode;i : int64) : tnode;
        begin
          if i=0 then
            result:=l
          else if i<0 then
            result:=caddnode.create_internal(subn,l,cordconstnode.create(-i,uinttype,false))
          else
            result:=caddnode.create_internal(addn,l,cordconstnode.create(i,uinttype,false));
        end;

      function arraylength(arr : longint) : tnode;
        begin
          result:=ctypeconvnode.create_internal(temp(counttemp),uinttype);
          if arrays[arr].elesize<>1 then
            result:=caddnode.create_internal(muln,result,cordconstnode.create(arrays[arr].elesize,uinttype,false));
        end;

      { address of the first byte that is accessed }
      function arraystart(arr : longint) : tnode;
        begin
          if plan.backward then
            result:=adduint(caddnode.create_internal(subn,temp(pointers[arr]),arraylength(arr)),
              arrays[arr].minofs+arrays[arr].elesize)
          else
            result:=adduint(temp(pointers[arr]),arrays[arr].minofs);
        end;

      { address after the last one }
      function arrayend(arr : longint) : tnode;
        begin
          if plan.backward then
            result:=adduint(temp(pointers[arr]),arrays[arr].maxofs+arrays[arr].elesize)
          else
            result:=adduint(caddnode.create_internal(addn,temp(pointers[arr]),arraylength(arr)),
              arrays[arr].maxofs);
        end;

      function overlapcondition : tnode;

        procedure add(start1,end1,start2,end2 : tnode);
          var
            hp : tnode;
          begin
            hp:=caddnode.create_internal(orn,
              caddnode.create_internal(lten,end1,start2),
              caddnode.create_internal(lten,end2,start1));
            if assigned(result) then
              result:=caddnode.create_internal(andn,result,hp)
            else
              result:=hp;
          end;

        var
          i,j : longint;
        begin
          result:=nil;
          for i:=0 to high(arrays) do
            if arrays[i].stored then
              begin
                for j:=0 to high(arrays) do
                  if ((j<i) or (j>i) and not arrays[j].stored) and
                     not distinctvars(arrays[i].ref,arrays[j].ref) then
                    add(arraystart(i),arrayend(i),arraystart(j),arrayend(j));
                for j:=0 to high(memreads) do
                  if not distinctvars(arrays[i].ref,memreads[j]) then
                    add(arraystart(i),arrayend(i),
                      addressof(cleancopy(memreads[j])),
                      adduint(addressof(cleancopy(memreads[j])),memreads[j].resultdef.size));
              end;
          { a variable that is changed must not be a part of an array, not even of one that is only read }
          for i:=0 to high(scalars) do
            if not isprivatevar(scalars[i].node) then
              for j:=0 to high(arrays) do
                if not distinctvars(arrays[j].ref,scalars[i].node) then
                  add(arraystart(j),arrayend(j),
                    addressof(cleancopy(scalars[i].node)),
                    adduint(addressof(cleancopy(scalars[i].node)),scalars[i].node.resultdef.size));
        end;

      { parameters are added in reverse order }
      procedure addparam(n : tnode);
        begin
          params:=ccallparanode.create(n,params);
          inc(paramcount);
        end;

      function fromoverupto : tnode;
        begin
          if plan.backward then
            result:=caddnode.create_internal(gten,temp(fromtemp),temp(totemp))
          else
            result:=caddnode.create_internal(lten,temp(fromtemp),temp(totemp));
        end;

      function firstvalue(redop : tvecop;s : longint) : tnode;
        begin
          case redop of
            vo_min,vo_max,vo_fmin,vo_fmax:
              result:=cleancopy(scalars[s].node);
            else
              result:=nil;
          end;
        end;

      var
        i,j,lanes,threshold : longint;
        info : treplacecounter;
        hp,cond : tnode;
        nt : tnodetype;
        redop : tvecop;
        reddef : tdef;
        newfor : tfornode;
        order : array of longint;
        value : tnode;
        fromconst,toconst : boolean;
        fromvalue,tovalue : Tconstexprint;

      { the start value before the vector loop }
      function firstcounter : tnode;
        begin
          if fromconst then
            result:=cordconstnode.create(fromvalue,counterdef,false)
          else
            result:=temp(fromtemp);
        end;

      function lastcounter : tnode;
        begin
          if toconst then
            result:=cordconstnode.create(tovalue,counterdef,false)
          else
            result:=temp(totemp);
        end;

      begin
        result:=nil;
        lanes:=plan.restlanes;
        if lanes=0 then
          lanes:=plan.mainlanes;
        threshold:=max(lanes*2,8);
        if plan.hasordered then
          threshold:=max(threshold,vec_min_ordered_iterations);
        inc(threshold,ord(needlast));
        fromconst:=loop.right.nodetype=ordconstn;
        if fromconst then
          fromvalue:=tordconstnode(loop.right).value;
        toconst:=loop.t1.nodetype=ordconstn;
        if toconst then
          tovalue:=tordconstnode(loop.t1).value;
        if fromconst and toconst and
           (not plan.backward and (tovalue-fromvalue+1<threshold) or
            plan.backward and (fromvalue-tovalue+1<threshold)) then
          exit;

        if (loop.left.resultdef.size=8) and not is_signed(loop.left.resultdef) then
          counterdef:=u64inttype
        else
          counterdef:=s64inttype;

        outerblock:=internalstatements(outer);
        fromtemp:=newtemp(outer,counterdef,loop.right);
        loop.right:=nil;
        totemp:=newtemp(outer,counterdef,loop.t1);
        loop.t1:=nil;

        { count the iterations }
        innerblock:=internalstatements(inner);
        if plan.backward then
          hp:=caddnode.create_internal(subn,firstcounter,lastcounter)
        else
          hp:=caddnode.create_internal(subn,lastcounter,firstcounter);
        counttemp:=newtemp(inner,s64inttype,caddnode.create_internal(addn,ctypeconvnode.create_internal(hp,s64inttype),intconst(1)));

        { get the addresses of the first items }
        vecblock:=internalstatements(vec);
        pointers:=nil;
        setlength(pointers,length(arrays));
        info.counter:=loop.left;
        if fromconst then
          begin
            info.temp:=nil;
            info.value:=fromvalue;
          end
        else
          info.temp:=fromtemp;
        for i:=0 to high(arrays) do
          begin
            { For the life information, an array that is only stored must not look like it is read,
              else there could be a warning about a variable that is not initialised. }
            if arrays[i].stored and not arrays[i].loaded then
              begin
                hp:=arrays[i].ref.getcopy;
                node_reset_flags(hp,[nf_modify],[tnf_pass1_done]);
              end
            else
              hp:=cleancopy(arrays[i].ref);
            foreachnodestatic(pm_postprocess,tvecnode(hp).right,@replacecounter,@info);
            pointers[i]:=newtemp(vec,uinttype,addressof(hp));
          end;
        cond:=overlapcondition;

        afterblock:=internalstatements(after);
        if needlast then
          hp:=caddnode.create_internal(subn,temp(counttemp),intconst(1))
        else
          hp:=temp(counttemp);
        ntemp:=newtemp(after,s64inttype,caddnode.create_internal(andn,hp,intconst(-lanes)));

        { parameters: iterations, first value of the counter, pointers, splats, reductions }
        splattemps:=nil;
        setlength(splattemps,length(splats));
        for i:=0 to high(splats) do
          splattemps[i]:=newtemp(after,splats[i].def,cleancopy(splats[i].node));
        params:=nil;
        paramcount:=0;
        order:=nil;
        for i:=0 to high(scalars) do
          if scalars[i].reduction then
            begin
              redop:=plan.values[scalars[i].phi].redop;
              reddef:=scalars[i].node.resultdef;
              if not isvecfloat(reddef) then
                if reddef.size=8 then
                  reddef:=s64inttype
                else
                  reddef:=u32inttype;
              if plan.values[scalars[i].phi].ordered then
                scalars[i].temp:=newtemp(after,reddef,cleancopy(scalars[i].node))
              else
                scalars[i].temp:=newtemp(after,reddef,firstvalue(redop,i));
              plan.values[scalars[i].phi].imm:=2+length(arrays)+length(splats)+length(order);
              setlength(order,length(order)+1);
              order[high(order)]:=i;
            end;
        for i:=0 to plan.count-1 do
          if plan.values[i].op=vo_splat then
            plan.values[i].imm:=2+length(arrays)+plan.values[i].imm;
        for i:=high(order) downto 0 do
          begin
            hp:=temp(scalars[order[i]].temp);
            if plan.values[scalars[order[i]].phi].ordered or
               (plan.values[scalars[order[i]].phi].redop in [vo_min,vo_max,vo_fmin,vo_fmax]) then
              include(hp.flags,nf_modify)
            else
              include(hp.flags,nf_write);
            addparam(hp);
          end;
        for i:=high(splats) downto 0 do
          addparam(temp(splattemps[i]));
        for i:=high(pointers) downto 0 do
          addparam(temp(pointers[i]));
        addparam(temp(fromtemp));
        addparam(temp(ntemp));
        addstatement(after,cvecloopnode.create_plan(plan,params));

        { store the results }
        for j:=0 to high(order) do
          begin
            i:=order[j];
            redop:=plan.values[scalars[i].phi].redop;
            reddef:=scalars[i].node.resultdef;
            value:=temp(scalars[i].temp);
            if not plan.values[scalars[i].phi].ordered and not(redop in [vo_min,vo_max,vo_fmin,vo_fmax]) then
              begin
                case redop of
                  vo_and: nt:=andn;
                  vo_or: nt:=orn;
                  vo_xor: nt:=xorn;
                  else nt:=addn;
                end;
                hp:=cleancopy(scalars[i].node);
                if not isvecfloat(reddef) then
                  hp:=ctypeconvnode.create_internal(hp,scalars[i].temp.tempinfo^.typedef);
                value:=caddnode.create_internal(nt,hp,value);
              end;
            addstatement(after,cassignmentnode.create_internal(cleancopy(scalars[i].node),
              ctypeconvnode.create_internal(value,reddef)));
            addstatement(after,ctempdeletenode.create(scalars[i].temp));
          end;
        if plan.backward then
          nt:=subn
        else
          nt:=addn;
        addstatement(after,cassignmentnode.create_internal(temp(fromtemp),
          caddnode.create_internal(nt,temp(fromtemp),ctypeconvnode.create_internal(temp(ntemp),counterdef))));
        for i:=0 to high(splattemps) do
          addstatement(after,ctempdeletenode.create(splattemps[i]));
        { if the last value of the counter is the last one of its type, then the counter has wrapped
          around and only the number of iterations tells that nothing is left }
        if (loop.left.resultdef.size=8) and not needlast and
           (not toconst or
            not plan.backward and (tovalue=torddef(counterdef).high) or
            plan.backward and (tovalue=torddef(counterdef).low)) then
          addstatement(after,cifnode.create_internal(
            caddnode.create_internal(equaln,temp(ntemp),temp(counttemp)),
            cblocknode.create(
              cstatementnode.create(
                cassignmentnode.create_internal(temp(fromtemp),cordconstnode.create(ord(not plan.backward),counterdef,false)),
              cstatementnode.create(
                cassignmentnode.create_internal(temp(totemp),cordconstnode.create(ord(plan.backward),counterdef,false)),
              nil))),
            nil));
        addstatement(after,ctempdeletenode.create(ntemp));

        { put everything together }
        if assigned(cond) then
          addstatement(vec,cifnode.create_internal(cond,afterblock,nil))
        else
          addstatement(vec,afterblock);
        for i:=0 to high(pointers) do
          addstatement(vec,ctempdeletenode.create(pointers[i]));
        addstatement(inner,cifnode.create_internal(caddnode.create_internal(gten,temp(counttemp),intconst(threshold)),vecblock,nil));
        addstatement(inner,ctempdeletenode.create(counttemp));
        { the number of iterations can only be calculated if there are any, or if it can't overflow }
        if loop.left.resultdef.size=8 then
          addstatement(outer,cifnode.create_internal(fromoverupto,innerblock,nil))
        else
          addstatement(outer,innerblock);

        { what is left }
        newfor:=cfornode.create(loop.left,
          ctypeconvnode.create_internal(temp(fromtemp),loop.left.resultdef),
          ctypeconvnode.create_internal(temp(totemp),loop.left.resultdef),
          loop.t2,plan.backward);
        newfor.loopflags:=newfor.loopflags+loop.loopflags*[lnf_dont_mind_loopvar_on_exit];
        loop.left:=nil;
        loop.t2:=nil;
        addstatement(outer,cifnode.create_internal(fromoverupto,newfor,nil));
        addstatement(outer,ctempdeletenode.create(totemp));
        addstatement(outer,ctempdeletenode.create(fromtemp));
        { now it belongs to the node }
        plan:=nil;
        result:=outerblock;
      end;


    type
      tvectorizeinfo = record
        beforechange : tbeforevectorize;
        changed : boolean;
        outerloops : array of tfornode;
        { vectorizeloop }
        handler : staticforeachnodefunction;
      end;
      pvectorizeinfo = ^tvectorizeinfo;

    function vectorizeloop(var n : tnode;arg : pointer) : foreachnoderesult;
      var
        v : tvectorizer;
        needlast : boolean;
        hp : tnode;
        storefilepos : tfileposinfo;
      begin
        result:=fen_false;
        if n.nodetype<>forn then
          exit;
        { the innermost loops first }
        result:=fen_norecurse_false;
        foreachnodestatic(pm_postprocess,tfornode(n).right,pvectorizeinfo(arg)^.handler,arg);
        foreachnodestatic(pm_postprocess,tfornode(n).t1,pvectorizeinfo(arg)^.handler,arg);
        with pvectorizeinfo(arg)^ do
          setlength(outerloops,length(outerloops)+1);
        pvectorizeinfo(arg)^.outerloops[high(pvectorizeinfo(arg)^.outerloops)]:=tfornode(n);
        foreachnodestatic(pm_postprocess,tfornode(n).t2,pvectorizeinfo(arg)^.handler,arg);
        with pvectorizeinfo(arg)^ do
          setlength(outerloops,length(outerloops)-1);
        storefilepos:=current_filepos;
        current_filepos:=n.fileinfo;
        v.init(tfornode(n));
        v.outerloops:=copy(pvectorizeinfo(arg)^.outerloops);
        if v.analyze(needlast) then
          begin
            if not pvectorizeinfo(arg)^.changed and assigned(pvectorizeinfo(arg)^.beforechange) then
              begin
                pvectorizeinfo(arg)^.beforechange();
                pvectorizeinfo(arg)^.beforechange:=nil;
              end;
            hp:=v.build(needlast);
            if assigned(hp) then
              begin
                n.free;
                n:=hp;
                do_firstpass(n);
                pvectorizeinfo(arg)^.changed:=true;
              end;
          end;
        v.done;
        current_filepos:=storefilepos;
      end;


    function VectorizeLoops(var node : tnode;beforechange : tbeforevectorize) : boolean;
      var
        info : tvectorizeinfo;
      begin
        result:=false;
        if not assigned(cvecloopnode) or
           (cs_opt_size in current_settings.optimizerswitches) then
          exit;
        info.beforechange:=beforechange;
        info.changed:=false;
        info.outerloops:=nil;
        info.handler:=@vectorizeloop;
        foreachnodestatic(pm_postprocess,node,@vectorizeloop,@info);
        result:=info.changed;
      end;

end.

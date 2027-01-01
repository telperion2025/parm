{
    Order of additions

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

{ Additions are calculated from left to right:

    x:=a+f(b)+c+d+e;

  If f(b) takes long, c, d and e have to wait for it. A processor that executes
  several instructions at once is faster if the sum of the others is calculated
  in the meantime:

    x:=((a+c)+(d+e))+f(b);

  This does not change the result if there are no overflow checks. The number of
  instructions stays the same. }
unit optassoc;

{$i fpcdefs.inc}

  interface

    uses
      node;

    { does not change anything that the data flow analysis depends on }
    procedure ReorderAdditions(var n: tnode);

    { the extension of an index to 64 bit is part of the instruction that
      accesses the element, so it must not become a common subexpression }
    procedure StripIndexExtensions(var n: tnode);

  implementation

    uses
      globtype,globals,cutils,compinnr,
      symconst,symtype,symdef,
      defutil,defcmp,
      nutils,nadd,ncnv,ncon,ninl,nmem,ncal;

    const
      { with more operands, too many registers are needed }
      maxoperands = 8;
      { cycles }
      loadtime = 4;
      multime = 3;
      othertime = 6;


    function timeof(n: tnode): longint; forward;

    { time until an address is known }
    function addresstime(n: tnode): longint;
      begin
        while n.nodetype=typeconvn do
          n:=ttypeconvnode(n).left;
        if (n.nodetype in [addn,subn]) and
           is_constnode(tbinarynode(n).right) then
          { part of the instruction }
          result:=addresstime(tbinarynode(n).left)
        else
          result:=timeof(n);
      end;


    { estimates how long it takes to calculate n. Variables and elements of
      arrays with a known index are available from the beginning }
    function timeof(n: tnode): longint;
      var
        hp: tnode;
      begin
        result:=0;
        if not assigned(n) then
          exit;
        case n.nodetype of
          loadn,temprefn,ordconstn,realconstn,pointerconstn,niln,stringconstn,setconstn:
            ;
          typeconvn:
            begin
              result:=timeof(ttypeconvnode(n).left);
              if (n.resultdef.typ=floatdef)<>(ttypeconvnode(n).left.resultdef.typ=floatdef) then
                inc(result,othertime);
            end;
          notn:
            { often part of the next instruction }
            result:=timeof(tunarynode(n).left);
          unaryminusn:
            result:=timeof(tunarynode(n).left)+1;
          addn,subn,andn,orn,xorn,shln,shrn:
            result:=max(timeof(tbinarynode(n).left),timeof(tbinarynode(n).right))+1;
          muln:
            result:=max(timeof(tbinarynode(n).left),timeof(tbinarynode(n).right))+multime;
          vecn:
            begin
              result:=max(addresstime(tvecnode(n).left),addresstime(tvecnode(n).right));
              if result>0 then
                inc(result,loadtime);
            end;
          derefn:
            begin
              result:=addresstime(tunarynode(n).left);
              if result>0 then
                inc(result,loadtime);
            end;
          subscriptn:
            result:=timeof(tunarynode(n).left);
          inlinen:
            if tinlinenode(n).inlinenumber in [in_ror_x,in_ror_x_y,in_rol_x,in_rol_x_y,in_sar_x,in_sar_x_y] then
              begin
                hp:=tinlinenode(n).left;
                while assigned(hp) and (hp.nodetype=callparan) do
                  begin
                    result:=max(result,timeof(tcallparanode(hp).left));
                    hp:=tcallparanode(hp).right;
                  end;
                result:=max(result,timeof(hp))+1;
              end
            else
              result:=othertime;
          else
            result:=othertime;
        end;
      end;


    type
      tsum = object
        operands: array[0..maxoperands-1] of tnode;
        times: array[0..maxoperands-1] of longint;
        count: longint;
        additions: array[0..maxoperands-2] of tbinarynode;
        additioncount: longint;
        def: tdef;
        possible: boolean;
        function is_part(n: tnode): boolean;
        procedure collect(n: tnode);
        function combine(change: boolean): longint;
      end;


    function tsum.is_part(n: tnode): boolean;
      begin
        result:=
          (n.nodetype=addn) and
          is_integer(n.resultdef) and
          equal_defs(n.resultdef,def) and
          (n.localswitches*[cs_check_overflow,cs_check_range]=[]) and
          (tbinarynode(n).left.resultdef.size=def.size) and
          (tbinarynode(n).right.resultdef.size=def.size) and
          is_integer(tbinarynode(n).left.resultdef) and
          is_integer(tbinarynode(n).right.resultdef);
      end;


    procedure tsum.collect(n: tnode);
      begin
        if not possible then
          exit;
        if is_part(n) then
          begin
            if additioncount>high(additions) then
              begin
                possible:=false;
                exit;
              end;
            additions[additioncount]:=tbinarynode(n);
            inc(additioncount);
            collect(tbinarynode(n).left);
            collect(tbinarynode(n).right);
          end
        else
          begin
            if count>high(operands) then
              begin
                possible:=false;
                exit;
              end;
            operands[count]:=n;
            times[count]:=timeof(n);
            inc(count);
          end;
      end;


    { always adds the two values that are available first, returns the time needed }
    function tsum.combine(change: boolean): longint;
      var
        ops: array[0..maxoperands-1] of tnode;
        t: array[0..maxoperands-1] of longint;
        i, k, n, a, b: longint;
        hp: tnode;
      begin
        for i:=0 to count-1 do
          begin
            ops[i]:=operands[i];
            t[i]:=times[i];
          end;
        n:=count;
        { the last addition contains all others, it stays where it is }
        k:=additioncount-1;
        while n>1 do
          begin
            a:=0;
            for i:=1 to n-1 do
              if t[i]<t[a] then
                a:=i;
            b:=-1;
            for i:=0 to n-1 do
              if (i<>a) and
                 ((b<0) or (t[i]<t[b])) then
                b:=i;
            if a>b then
              begin
                i:=a;
                a:=b;
                b:=i;
              end;
            if change then
              begin
                { constants have to be on the right side }
                if is_constnode(ops[a]) then
                  begin
                    hp:=ops[a];
                    ops[a]:=ops[b];
                    ops[b]:=hp;
                  end;
                additions[k].left:=ops[a];
                additions[k].right:=ops[b];
                ops[a]:=additions[k];
                dec(k);
              end;
            t[a]:=max(t[a],t[b])+1;
            for i:=b to n-2 do
              begin
                ops[i]:=ops[i+1];
                t[i]:=t[i+1];
              end;
            dec(n);
          end;
        result:=t[0];
      end;


    function reorder(var n: tnode; arg: pointer): foreachnoderesult;
      var
        sum: tsum;
        i, constants: longint;
      begin
        result:=fen_false;
        case n.nodetype of
          vecn,derefn:
            { do not change addresses }
            result:=fen_norecurse_false;
          addn:
            begin
              if not is_integer(n.resultdef) or
                 not(n.resultdef.size in [4,8]) then
                exit;
              sum.def:=n.resultdef;
              sum.count:=0;
              sum.additioncount:=0;
              sum.possible:=true;
              if not sum.is_part(n) then
                exit;
              sum.collect(n);
              if not sum.possible or
                 (sum.count<3) or
                 (sum.combine(false)>=timeof(n)) or
                 might_have_sideeffects(n) then
                exit;
              constants:=0;
              for i:=0 to sum.count-1 do
                if is_constnode(sum.operands[i]) then
                  inc(constants);
              if constants>1 then
                exit;
              sum.combine(true);
            end;
          else
            ;
        end;
      end;


    procedure ReorderAdditions(var n: tnode);
      begin
        foreachnodestatic(pm_postprocess,n,@reorder,nil);
      end;


    { a 32 bit addition or subtraction can wrap around. The code generator moves
      the constant of such an index to the address, so the extension must stay
      visible there }
    function index_can_wrap(n: tnode): boolean;
      begin
        while (n.nodetype=typeconvn) and
              is_integer(n.resultdef) do
          n:=ttypeconvnode(n).left;
        result:=(n.nodetype in [addn,subn]) and
          (n.resultdef.size<8);
      end;


    function stripindex(var n: tnode; arg: pointer): foreachnoderesult;
      begin
        result:=fen_false;
        if (n.nodetype=vecn) and
           (tvecnode(n).left.resultdef.typ=arraydef) and
           not is_packed_array(tvecnode(n).left.resultdef) and
           not(cs_check_range in n.localswitches) and
           (tarraydef(tvecnode(n).left.resultdef).elesize in [1,2,4,8,16]) and
           not index_can_wrap(tvecnode(n).right) then
          strip_index_extension(tvecnode(n).right);
      end;


    procedure StripIndexExtensions(var n: tnode);
      begin
        foreachnodestatic(pm_postprocess,n,@stripindex,nil);
      end;

end.

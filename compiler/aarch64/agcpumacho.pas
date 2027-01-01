{
    Copyright (c) 2026 Andrew Christison

    This unit turns the assembler lists for AArch64 into Mach-O object files
    itself, without an external assembler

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
{ The encoding of the instructions and the object files themselves are in
  pasasm/armcode.pas and pasasm/objfile.pas, which know nothing of the
  compiler and have a license of their own. This unit only translates between
  the two, and has to do the same as aggas and agcpugas do with text: the
  output is meant to be what clang makes of theirs.
}
unit agcpumacho;

{$i fpcdefs.inc}

  interface

    uses
      globtype,systems,
      aasmbase,aasmtai,aasmdata,aasmcpu,
      assemble,aggas,agcpugas,
      cpubase,cgbase,cgutils,
      objfile,armcode;

    type
      { what is the same for all object files; agcpuelf has those for ELF }
      TAArch64ObjectAssembler=class(TAArch64AppleAssembler)
       protected
        obj: TObjectFile;
        { the sections that do not depend on a name, once they exist }
        sections: array[TAsmSectionType] of PSection;
        { alignment that .align would have, a power of two; see aggas }
        last_align: longint;
        function Lookup(const s: TSymStr): PSymbol;
        procedure MakeGlobal(sym: TAsmSymbol; y: PSymbol);
        procedure TranslateRegister(reg: tregister; out o: TOperand);
        procedure TranslateReference(const ref: treference; out o: TOperand; out e: TExpression; out after: TOperand; out hasafter: boolean);
        procedure TranslateInstruction(hp: taicpu);
        procedure TranslateSection(hp: tai_section);virtual;abstract;
        procedure TranslateAlign(hp: tai_align_abstract);virtual;abstract;
        procedure TranslateDataBlock(hp: tai_datablock);virtual;abstract;
        procedure TranslateSymbol(hp: tai_symbol);virtual;
        procedure TranslateSymbolEnd(hp: tai_symbol_end);virtual;
        procedure TranslateConst(hp: tai_const);
        procedure TranslateRealConst(hp: tai_realconst);
        procedure TranslateSymbolPair(hp: tai_symbolpair);virtual;
        procedure TranslateDirective(hp: tai_directive);virtual;abstract;
        procedure TranslateList(p: TAsmList);
        procedure TranslateAll;virtual;
        procedure WriteObject;
        function ObjectFormat: TFormat;virtual;abstract;
       public
        procedure MakeObject;override;
      end;

      TAArch64MachOAssembler=class(TAArch64ObjectAssembler)
       protected
        procedure EnterSection(atype: TAsmSectionType; const aname: string; aorder: TAsmSectionOrder);
        procedure TranslateSection(hp: tai_section);override;
        procedure TranslateAlign(hp: tai_align_abstract);override;
        procedure TranslateDataBlock(hp: tai_datablock);override;
        procedure TranslateDirective(hp: tai_directive);override;
        procedure TranslateAll;override;
        function ObjectFormat: TFormat;override;
      end;

  implementation

    uses
      SysUtils,
      cutils,cclasses,cstreams,versioncmp,globals,comphook,verbose,
      itcpugas;

    const
      NOTYET = -2;

    var
      { the numbers that armcode has for the instructions }
      mnemonics: array[TAsmOp,TOpPostfix] of smallint;
      branchif: longint;


{****************************************************************************}
{                      What the object file calls back                       }
{****************************************************************************}

    { a line and the file that it is in, in one number }
    function pack_position(const pos: tfileposinfo): longint;
      begin
        result:=((pos.fileindex and $7ff) shl 20) or (pos.line and $fffff);
      end;


    procedure complaint(const s: ansistring; line: longint);
      var
        old: tfileposinfo;
      begin
        old:=current_filepos;
        if line<>0 then
          begin
            current_filepos.fileindex:=line shr 20;
            current_filepos.line:=line and $fffff;
            current_filepos.column:=0;
          end;
        Message1(asmw_e_cannot_assemble,s);
        current_filepos:=old;
      end;


    var
      current_object: TObjectFile;

    { padding in code }
    procedure idle(n: longint);
      begin
        while (n and 3)<>0 do
          begin
            current_object.emit(0,1);
            dec(n);
          end;
        while n>0 do
          begin
            current_object.emit(NOP,4);
            dec(n,4);
          end;
      end;


    function distance(kind: longint; at: pbyte; d: int64): boolean;
      var
        how: longint;
      begin
        how:=reach(kind,plongword(at),d);
        if how=2 then
          current_object.error('a branch is too long');
        result:=how<>0;
      end;


{****************************************************************************}
{                             Instructions                                   }
{****************************************************************************}

    function TAArch64ObjectAssembler.Lookup(const s: TSymStr): PSymbol;
      begin
        if s='' then
          internalerror(2026122721);
        { names of Objective-C methods come with quotes, which are for the text }
        if (s[1]='"') and (length(s)>2) then
          result:=obj.lookup(pchar(@s[2]),length(s)-2)
        else
          result:=obj.lookup(pchar(@s[1]),length(s));
      end;


    procedure TAArch64ObjectAssembler.TranslateRegister(reg: tregister; out o: TOperand);

      procedure vector(size: longint; full: boolean; group: longint);
        begin
          o.kind:=oVector;
          o.size:=size;
          o.full:=full;
          o.group:=group;
        end;

      begin
        clear(o);
        o.reg:=getsupreg(reg);
        case getregtype(reg) of
          R_INTREGISTER:
            begin
              o.kind:=oReg;
              case getsubreg(reg) of
                R_SUBD:
                  o.bits:=32;
                R_SUBQ:
                  o.bits:=64;
                else
                  internalerror(2026122701);
              end;
              if o.reg=RS_SP then
                begin
                  o.reg:=31;
                  o.sp:=true;
                end;
            end;
          R_MMREGISTER:
            begin
              o.kind:=oFloatReg;
              case getsubreg(reg) of
                R_SUBL:
                  o.bits:=8;
                R_SUBW:
                  o.bits:=16;
                R_SUBMMS:
                  o.bits:=32;
                R_SUBMMD:
                  o.bits:=64;
                R_SUBMMWHOLE:
                  o.bits:=128;
                R_SUBMM8B:
                  vector(0,false,0);
                R_SUBMM16B:
                  vector(0,true,0);
                R_SUBMM4H:
                  vector(1,false,0);
                R_SUBMM8H:
                  vector(1,true,0);
                R_SUBMM2S:
                  vector(2,false,0);
                R_SUBMM4S:
                  vector(2,true,0);
                R_SUBMM1D:
                  vector(3,false,0);
                R_SUBMM2D:
                  vector(3,true,0);
                R_SUBMM1Q:
                  vector(4,true,0);
                R_SUBMM4B:
                  vector(0,false,4);
                R_SUBMM2H:
                  vector(5,false,2);
                { these need the number of an item }
                R_SUBMMB1:
                  vector(0,false,-1);
                R_SUBMMH1:
                  vector(1,false,-1);
                R_SUBMMS1:
                  vector(2,false,-1);
                R_SUBMMD1:
                  vector(3,false,-1);
                else
                  { nothing that armcode knows }
                  o.kind:=oNone;
              end;
            end;
          else
            begin
              { a system register }
              o.kind:=oName;
              o.name:=lower(gas_regname(reg));
            end;
        end;
      end;


    { after: a post-indexed address is written as two operands }
    procedure TAArch64ObjectAssembler.TranslateReference(const ref: treference; out o: TOperand; out e: TExpression; out after: TOperand; out hasafter: boolean);

      procedure addsymbol;
        begin
          case ref.refaddr of
            addr_page:
              o.modifier:=mPage;
            addr_pageoffset:
              o.modifier:=mLo12;
            addr_gotpage:
              o.modifier:=mGot;
            addr_gotpageoffset:
              o.modifier:=mGotLo12;
            addr_no,
            addr_pic,
            addr_full:
              ;
            else
              internalerror(2026122702);
          end;
          e.symbol:=Lookup(ref.symbol.name);
          e.add:=ref.offset;
          o.symbolic:=true;
          o.number:=ref.offset;
        end;

      var
        r: TOperand;
      begin
        clear(o);
        fillchar(e,sizeof(e),0);
        hasafter:=false;
        if ref.base=NR_NO then
          begin
            if not assigned(ref.symbol) or
               assigned(ref.relsymbol) or
               (ref.index<>NR_NO) or
               (ref.shiftmode<>SM_None) then
              internalerror(2026122703);
            o.kind:=oSymbol;
            addsymbol;
            exit;
          end;
        TranslateRegister(ref.base,r);
        o.kind:=oMemory;
        o.reg:=r.reg;
        if (r.kind<>oReg) or (r.bits<>64) or ((r.reg=31) and not r.sp) then
          begin
            { armcode only sees the number }
            o.kind:=oNone;
            exit;
          end;
        if ref.index<>NR_NO then
          begin
            if (ref.offset<>0) or
               assigned(ref.symbol) then
              internalerror(2026122704);
            if ref.addressmode=AM_POSTINDEXED then
              begin
                TranslateRegister(ref.index,after);
                hasafter:=true;
                exit;
              end;
            TranslateRegister(ref.index,r);
            o.index:=r.reg;
            o.number:=ref.shiftimm;
            o.given:=ref.shiftimm<>0;
            case ref.shiftmode of
              SM_None:
                o.extend:=3;
              SM_LSL:
                begin
                  o.extend:=3;
                  o.given:=true;
                end;
              SM_UXTW:
                o.extend:=2;
              SM_UXTX:
                o.extend:=3;
              SM_SXTW:
                o.extend:=6;
              SM_SXTX:
                o.extend:=7;
              else
                internalerror(2026122705);
            end;
            if (r.kind<>oReg) or r.sp or ((r.bits=64)<>(o.extend and 3=3)) then
              o.kind:=oNone;
          end
        else if assigned(ref.symbol) then
          begin
            if not(ref.refaddr in [addr_pageoffset,addr_gotpageoffset]) then
              internalerror(2026122706);
            addsymbol;
            o.given:=true;
          end
        else
          begin
            if ref.refaddr<>addr_no then
              internalerror(2026122707);
            if ref.addressmode=AM_POSTINDEXED then
              begin
                clear(after);
                after.kind:=oNumber;
                after.number:=ref.offset;
                hasafter:=true;
                exit;
              end;
            o.number:=ref.offset;
            o.given:=(ref.offset<>0) or (ref.addressmode<>AM_OFFSET);
          end;
        o.before:=ref.addressmode=AM_PREINDEXED;
      end;


    procedure TAArch64ObjectAssembler.TranslateInstruction(hp: taicpu);
      var
        ops: array[0..MAXOPERANDS+1] of TOperand;
        values: array[0..MAXOPERANDS+1] of TExpression;
        n,i,m: longint;
        after: boolean;
        c: TCode;
        why: shortstring;
        o: poper;
      begin
        obj.line:=pack_position(hp.fileinfo);
        n:=0;
        if hp.condition<>C_None then
          begin
            if hp.opcode<>A_B then
              internalerror(2026122708);
            m:=branchif;
            clear(ops[0]);
            ops[0].kind:=oName;
            ops[0].name:=cond2str[hp.condition];
            n:=1;
          end
        else
          begin
            m:=mnemonics[hp.opcode,hp.oppostfix];
            if m=NOTYET then
              begin
                m:=mnemonic(gas_op2str[hp.opcode]+oppostfix2str[hp.oppostfix]);
                mnemonics[hp.opcode,hp.oppostfix]:=m;
              end;
          end;
        if m<0 then
          begin
            obj.error('unknown instruction '+gas_op2str[hp.opcode]+oppostfix2str[hp.oppostfix]);
            exit;
          end;
        for i:=0 to hp.ops-1 do
          begin
            if n>=MAXOPERANDS then
              internalerror(2026122709);
            o:=hp.oper[i];
            case o^.typ of
              top_reg:
                TranslateRegister(o^.reg,ops[n]);
              top_const:
                begin
                  clear(ops[n]);
                  ops[n].kind:=oNumber;
                  ops[n].number:=o^.val;
                end;
              top_realconst:
                begin
                  clear(ops[n]);
                  ops[n].kind:=oFloat;
                  ops[n].float:=o^.val_real;
                end;
              top_ref:
                begin
                  TranslateReference(o^.ref^,ops[n],values[n],ops[n+1],after);
                  if after then
                    inc(n);
                end;
              top_shifterop:
                begin
                  clear(ops[n]);
                  ops[n].number:=o^.shifterop^.shiftimm;
                  ops[n].given:=true;
                  case o^.shifterop^.shiftmode of
                    SM_LSL..SM_ROR:
                      begin
                        ops[n].kind:=oShift;
                        ops[n].reg:=ord(o^.shifterop^.shiftmode)-ord(SM_LSL);
                      end;
                    SM_MSL:
                      begin
                        ops[n].kind:=oShift;
                        ops[n].reg:=high(SHIFTS);
                      end;
                    SM_UXTB..SM_SXTX:
                      begin
                        ops[n].kind:=oExtend;
                        ops[n].reg:=ord(o^.shifterop^.shiftmode)-ord(SM_UXTB);
                        ops[n].given:=ops[n].number<>0;
                      end;
                    else
                      internalerror(2026122710);
                  end;
                end;
              top_conditioncode:
                begin
                  clear(ops[n]);
                  ops[n].kind:=oName;
                  ops[n].name:=cond2str[o^.cc];
                end;
              top_regset:
                begin
                  TranslateRegister(o^.basereg,ops[n]);
                  if ops[n].kind=oVector then
                    ops[n].kind:=oList;
                  ops[n].count:=o^.nregs;
                  if o^.regsetindex<>255 then
                    begin
                      ops[n].lane:=o^.regsetindex;
                      if ops[n].group=-1 then
                        ops[n].group:=0;
                    end;
                end;
              top_indexedreg:
                begin
                  TranslateRegister(o^.indexedreg,ops[n]);
                  ops[n].lane:=o^.regindex;
                  if (ops[n].kind<>oVector) or (ops[n].group=0) then
                    ops[n].kind:=oNone
                  else
                    ops[n].kind:=oLane;
                  if ops[n].group=-1 then
                    ops[n].group:=0;
                end;
              top_name:
                begin
                  clear(ops[n]);
                  ops[n].kind:=oName;
                  ops[n].name:=lower(o^.name^);
                end;
              else
                internalerror(2026122711);
            end;
            if (ops[n].kind=oNone) or (ops[n].group=-1) then
              begin
                obj.error('operand '+tostr(i+1)+' of '+gas_op2str[hp.opcode]+oppostfix2str[hp.oppostfix]+' is not possible');
                exit;
              end;
            inc(n);
          end;
        if encode(m,@ops[0],n,c,why) then
          begin
            if c.fixup<>0 then
              obj.fix(c.fixup,values[c.which]);
            obj.code(c.word);
          end
        else
          obj.error(gas_op2str[hp.opcode]+oppostfix2str[hp.oppostfix]+': '+why);
      end;


{****************************************************************************}
{                            Everything else                                 }
{****************************************************************************}

    procedure TAArch64MachOAssembler.EnterSection(atype: TAsmSectionType; const aname: string; aorder: TAsmSectionOrder);
      var
        s: string;
      begin
        LastSecType:=atype;
        if assigned(sections[atype]) then
          begin
            obj.previous:=obj.current;
            obj.current:=sections[atype];
            exit;
          end;
        s:=sectionname(atype,aname,aorder);
        { zeros need no section, .lcomm and .zerofill name theirs }
        if s='' then
          exit;
        if not obj.directive(s) then
          begin
            obj.error('unknown section '+s);
            exit;
          end;
        if atype<>sec_user then
          sections[atype]:=obj.current;
      end;


    procedure TAArch64ObjectAssembler.MakeGlobal(sym: TAsmSymbol; y: PSymbol);
      begin
        y^.global:=true;
        if sym.bind=AB_PRIVATE_EXTERN then
          y^.hidden:=true;
      end;


    procedure TAArch64MachOAssembler.TranslateSection(hp: tai_section);
      begin
        EnterSection(hp.sectype,hp.name^,hp.secorder);
      end;


    procedure TAArch64MachOAssembler.TranslateAlign(hp: tai_align_abstract);
      var
        i: longint;
      begin
        last_align:=hp.aligntype;
        if last_align<=1 then
          exit;
        if not ispowerof2(last_align,i) then
          internalerror(2026122712);
        obj.align(last_align);
        last_align:=i;
      end;


    procedure TAArch64MachOAssembler.TranslateDataBlock(hp: tai_datablock);
      var
        y: PSymbol;
      begin
        y:=Lookup(hp.sym.name);
        if hp.is_global then
          begin
            MakeGlobal(hp.sym,y);
            obj.directive('.data');
            obj.reserve(y,'__DATA','__common',hp.size,1 shl last_align);
            if not(LastSecType in [sec_data,sec_none]) then
              EnterSection(LastSecType,'',secorder_default);
          end
        else
          obj.reserve(y,'__DATA','__bss',hp.size,1 shl last_align);
      end;


    procedure TAArch64ObjectAssembler.TranslateConst(hp: tai_const);
      var
        size,kind: longint;
        e: TExpression;
      begin
        kind:=0;
        case hp.consttype of
          aitconst_64bit,
          aitconst_64bit_unaligned,
          aitconst_darwin_dwarf_delta64:
            begin
              size:=8;
              kind:=obj.absolute64;
            end;
          aitconst_32bit,
          aitconst_32bit_unaligned,
          aitconst_darwin_dwarf_delta32:
            begin
              size:=4;
              kind:=obj.absolute32;
            end;
          aitconst_16bit,
          aitconst_16bit_unaligned:
            begin
              size:=2;
              kind:=obj.absolute16;
            end;
          aitconst_8bit:
            begin
              size:=1;
              kind:=obj.absolute8;
            end;
          aitconst_uleb128bit,
          aitconst_sleb128bit:
            size:=0;
          else
            internalerror(2026122713);
        end;
        fillchar(e,sizeof(e),0);
        e.add:=hp.value;
        if assigned(hp.endsym) then
          begin
            e.symbol:=Lookup(hp.endsym.name);
            e.minus:=Lookup(hp.sym.name);
            { aggas uses .set for these }
            e.fixed:=hp.consttype in [aitconst_darwin_dwarf_delta32,aitconst_darwin_dwarf_delta64];
          end
        else if assigned(hp.sym) then
          e.symbol:=Lookup(hp.sym.name);
        if size=0 then
          begin
            obj.leb(e,hp.consttype=aitconst_sleb128bit);
            exit;
          end;
        obj.settle(e);
        if isnumber(e) then
          obj.emit(e.add,size)
        else
          begin
            obj.fix(kind,e);
            obj.emit(0,size);
          end;
      end;


    procedure TAArch64ObjectAssembler.TranslateRealConst(hp: tai_realconst);
      var
        s: single;
        d: double;
        c: comp;
        size: longint;
      begin
        size:=hp.datasize;
        case hp.realtyp of
          aitrealconst_s32bit:
            begin
              s:=hp.value.s32val;
              if size<>sizeof(s) then
                internalerror(2026122714);
              obj.bytes(s,size);
            end;
          aitrealconst_s64bit:
            begin
              d:=hp.value.s64val;
              if size<>sizeof(d) then
                internalerror(2026122715);
              obj.bytes(d,size);
            end;
          aitrealconst_s64comp:
            begin
              c:=comp(hp.value.s64compval);
              if size<>sizeof(c) then
                internalerror(2026122716);
              obj.bytes(c,size);
            end;
          else
            internalerror(2026122717);
        end;
        if hp.savesize>size then
          obj.space(hp.savesize-size,0);
      end;


    procedure TAArch64ObjectAssembler.TranslateSymbolPair(hp: tai_symbolpair);
      var
        y: PSymbol;
        e: TExpression;
      begin
        if (hp.sym^='') or (hp.value^='') then
          begin
            obj.error('.set needs two names');
            exit;
          end;
        y:=Lookup(hp.sym^);
        fillchar(e,sizeof(e),0);
        case hp.kind of
          spk_set,
          spk_set_global:
            begin
              { always a name, even if it looks like a number }
              e.symbol:=Lookup(hp.value^);
              obj.assign(y,e);
              if hp.kind=spk_set_global then
                y^.global:=true;
            end;
          else
            internalerror(2026122718);
        end;
      end;


    procedure TAArch64MachOAssembler.TranslateDirective(hp: tai_directive);
      begin
        case hp.directive of
          asd_indirect_symbol:
            obj.indirect(Lookup(hp.name));
          asd_reference,
          asd_no_dead_strip:
            Lookup(hp.name)^.kept:=true;
          asd_weak_reference:
            begin
              Lookup(hp.name)^.weak:=true;
              Lookup(hp.name)^.global:=true;
            end;
          asd_weak_definition:
            Lookup(hp.name)^.weak:=true;
          asd_lazy_reference,
          asd_cpu:
            ;
          asd_data_region:
            case hp.name of
              '':
                obj.region(1);
              'jt8':
                obj.region(2);
              'jt16':
                obj.region(3);
              'jt32':
                obj.region(4);
              else
                internalerror(2026122719);
            end;
          asd_end_data_region:
            obj.endregion;
          else
            obj.error('.'+directivestr[hp.directive]+' is not possible in Mach-O files');
        end;
      end;


    procedure TAArch64ObjectAssembler.TranslateSymbol(hp: tai_symbol);
      var
        y: PSymbol;
        e: TExpression;
      begin
        y:=Lookup(hp.sym.name);
        if hp.is_global then
          MakeGlobal(hp.sym,y);
        if hp.has_value then
          begin
            fillchar(e,sizeof(e),0);
            e.add:=hp.value;
            obj.assign(y,e);
          end
        else
          obj.define(y);
      end;


    procedure TAArch64ObjectAssembler.TranslateSymbolEnd(hp: tai_symbol_end);
      begin
        { Mach-O does not say how large something is }
      end;


    procedure TAArch64ObjectAssembler.TranslateList(p: TAsmList);
      var
        hp: tai;
        y: PSymbol;
      begin
        last_align:=2;
        hp:=tai(p.first);
        while assigned(hp) do
          begin
            if not(hp.typ in SkipLineInfo) then
              begin
                current_filepos:=tailineinfo(hp).fileinfo;
                obj.line:=pack_position(current_filepos);
              end;
            case hp.typ of
              ait_instruction:
                TranslateInstruction(taicpu(hp));
              ait_label:
                if tai_label(hp).labsym.is_used then
                  begin
                    y:=Lookup(tai_label(hp).labsym.name);
                    if tai_label(hp).labsym.bind in [AB_GLOBAL,AB_PRIVATE_EXTERN] then
                      MakeGlobal(tai_label(hp).labsym,y);
                    obj.define(y);
                  end;
              ait_symbol:
                TranslateSymbol(tai_symbol(hp));
              ait_const:
                TranslateConst(tai_const(hp));
              ait_realconst:
                TranslateRealConst(tai_realconst(hp));
              ait_string:
                if tai_string(hp).len>0 then
                  obj.bytes(tai_string(hp).str[0],tai_string(hp).len);
              ait_align:
                TranslateAlign(tai_align_abstract(hp));
              ait_section:
                if tai_section(hp).sectype<>sec_none then
                  TranslateSection(tai_section(hp));
              ait_datablock:
                TranslateDataBlock(tai_datablock(hp));
              ait_symbolpair:
                TranslateSymbolPair(tai_symbolpair(hp));
              ait_directive:
                TranslateDirective(tai_directive(hp));
              ait_symbol_end:
                TranslateSymbolEnd(tai_symbol_end(hp));
              { only for the text }
              ait_comment,
              ait_regalloc,
              ait_tempalloc,
              ait_varloc,
              ait_marker,
              ait_force_line,
              ait_function_name:
                ;
              ait_stab:
                if assigned(tai_stab(hp).str) then
                  obj.error('stabs are not possible with the internal assembler');
              else
                { sections are used for smart linking, never several files }
                internalerror(2026122720);
            end;
            hp:=tai(hp.next);
          end;
      end;


    procedure TAArch64ObjectAssembler.TranslateAll;
      var
        hal: tasmlisttype;
        i: longint;
        y: PSymbol;
      begin
        obj.complain:=@complaint;
        obj.idle:=@idle;
        obj.distance:=@distance;
        { there are no relocations with 8 bits; it is only objfile that needs
          a number for them }
        obj.absolute8:=R_ABS16+1000;
        obj.absolute16:=R_ABS16;
        obj.absolute32:=R_ABS32;
        obj.absolute64:=R_ABS64;
        obj.relative32:=R_PREL32;
        obj.relative64:=R_PREL64;
        { where an assembler starts }
        if obj.format=ELF then
          obj.enter('.text',-1,0)
        else
          obj.directive('.text');

        for hal:=low(TasmlistType) to high(TasmlistType) do
          if not current_asmdata.asmlists[hal].empty then
            TranslateList(current_asmdata.asmlists[hal]);

        for i:=0 to current_asmdata.asmsymboldict.count-1 do
          if tasmsymbol(current_asmdata.asmsymboldict[i]).bind=AB_WEAK_EXTERNAL then
            begin
              y:=Lookup(tasmsymbol(current_asmdata.asmsymboldict[i]).name);
              y^.weak:=true;
              y^.global:=true;
            end;
      end;


    procedure TAArch64MachOAssembler.TranslateAll;

      function version(const v: tversion): longint;
        begin
          result:=((v.num shr 24) shl 16) or (v.num and $ffffff);
        end;

      begin
        if target_info.system in systems_macosx then
          begin
            obj.platform:=PLATFORM_MACOS;
            { there is no older one for this processor }
            obj.minimum:=max(version(MacOSXVersionMin),11 shl 16);
          end
        else
          begin
            if target_info.system=system_aarch64_iphonesim then
              obj.platform:=PLATFORM_IOSSIMULATOR
            else
              obj.platform:=PLATFORM_IOS;
            obj.minimum:=version(iPhoneOSVersionMin);
          end;
        inherited;
        obj.subsections:=create_smartlink_sections;
      end;


    function TAArch64MachOAssembler.ObjectFormat: TFormat;
      begin
        result:=MACHO;
      end;


    procedure TAArch64ObjectAssembler.WriteObject;
      var
        f: tcstream;
        good: boolean;
      begin
        { not a file of the RTL, whose names have at most 255 characters }
        f:=CFileStreamClass.Create(ObjFileName,fmCreate);
        good:=CStreamError=0;
        if good then
          good:=f.Write(obj.output.data^,obj.output.size)=obj.output.size;
        f.free;
        if not good then
          begin
            Message2(exec_e_cant_create_objectfile,ObjFileName,tostr(CStreamError));
            { half a file is worse than none }
            DeleteFile(ObjFileName);
          end;
      end;


    procedure TAArch64ObjectAssembler.MakeObject;
      var
        old: tfileposinfo;
        errors: longint;
      begin
        { -s: somebody else will do it }
        if cs_asm_extern in current_settings.globalswitches then
          begin
            inherited MakeObject;
            exit;
          end;
        old:=current_filepos;
        { -a: the text is of interest too }
        if cs_asm_leave in current_settings.globalswitches then
          begin
            writer.AsmCreate(cut_normal);
            ResetSourceLines;
            WriteAsmList;
            writer.AsmClose;
          end;
        errors:=status.errorcount;
        LastSecType:=sec_none;
        fillchar(sections,sizeof(sections),0);
        obj:=TObjectFile.create(ObjectFormat,EM_AARCH64);
        current_object:=obj;
        TranslateAll;
        if status.errorcount=errors then
          obj.finish;
        if status.errorcount=errors then
          WriteObject;
        obj.free;
        obj:=nil;
        current_object:=nil;
        current_filepos:=old;
      end;


    const
      as_aarch64_macho_info : tasminfo =
        (
          id     : as_aarch64_macho;
          idtxt  : 'MACHO';
          { for -s }
          asmbin : 'clang';
          asmcmd : '-x assembler -c -target $TRIPLET -o $OBJ $MARCHOPT $EXTRAOPT -x assembler $ASM';
          supported_targets : [system_aarch64_ios,system_aarch64_darwin,system_aarch64_iphonesim];
          flags : [af_needar,af_smartlink_sections,af_supports_dwarf,af_llvm,af_supports_hlcfi];
          labelprefix : 'L';
          labelmaxlen : -1;
          comment : '# ';
          dollarsign: '$';
        );


begin
  { NOTYET everywhere }
  fillword(mnemonics,sizeof(mnemonics) div 2,word(smallint(NOTYET)));
  branchif:=mnemonic('b.');
  RegisterAssembler(as_aarch64_macho_info,TAArch64MachOAssembler);
end.

{
    Copyright (c) 2026 Andrew Christison

    This unit turns the assembler lists for AArch64 into ELF object files for Linux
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
{ What is not special to ELF is in agcpumacho. This has to do the same as aggas
  does with text for Linux: the output is meant to be what GNU's assembler
  makes of that.
}
unit agcpuelf;

{$i fpcdefs.inc}

  interface

    uses
      aasmbase,aasmtai,
      agcpumacho,
      objfile;

    type
      TAArch64ElfAssembler=class(TAArch64ObjectAssembler)
       protected
        procedure TranslateSection(hp: tai_section);override;
        procedure TranslateAlign(hp: tai_align_abstract);override;
        procedure TranslateDataBlock(hp: tai_datablock);override;
        procedure TranslateSymbol(hp: tai_symbol);override;
        procedure TranslateSymbolEnd(hp: tai_symbol_end);override;
        procedure TranslateSymbolPair(hp: tai_symbolpair);override;
        procedure TranslateDirective(hp: tai_directive);override;
        procedure TranslateAll;override;
        function ObjectFormat: TFormat;override;
      end;

  implementation

    uses
      cutils,globtype,globals,systems,verbose,
      assemble;

    const
      { what a symbol is }
      STT_OBJECT = 1;
      STT_FUNC = 2;


    procedure TAArch64ElfAssembler.TranslateSection(hp: tai_section);
      var
        s: string;
        flags,kind: longint;
      begin
        LastSecType:=hp.sectype;
        s:=sectionname(hp.sectype,hp.name^,hp.secorder);
        if pos(',',s)>0 then
          begin
            obj.error('unknown section '+s);
            exit;
          end;
        { what is usual for this name }
        flags:=-1;
        kind:=0;
        case hp.sectype of
          sec_data,
          sec_rodata,
          sec_rodata_norel:
            ;
          sec_fpc:
            if hp.name^='resptrs' then
              begin
                flags:=SHF_ALLOC;
                kind:=SHT_PROGBITS;
              end;
          sec_note:
            begin
              flags:=0;
              kind:=SHT_NOTE;
            end;
          else
            if (hp.secflags<>[]) or (hp.secprogbits<>SPB_None) then
              begin
                flags:=0;
                if SF_A in hp.secflags then
                  flags:=flags or SHF_ALLOC;
                if SF_W in hp.secflags then
                  flags:=flags or SHF_WRITE;
                if SF_X in hp.secflags then
                  flags:=flags or SHF_EXEC;
                case hp.secprogbits of
                  SPB_None:
                    ;
                  SPB_PROGBITS:
                    kind:=SHT_PROGBITS;
                  SPB_NOBITS:
                    kind:=SHT_NOBITS;
                  SPB_NOTE:
                    kind:=SHT_NOTE;
                  else
                    internalerror(2026122801);
                end;
              end;
        end;
        obj.enter(s,flags,kind);
      end;


    procedure TAArch64ElfAssembler.TranslateAlign(hp: tai_align_abstract);
      var
        i,fill: longint;
      begin
        last_align:=hp.aligntype;
        if last_align<=1 then
          exit;
        fill:=-1;
        if hp.use_op then
          fill:=hp.fillop;
        if (hp.maxbytes<>hp.aligntype) and ispowerof2(last_align,i) then
          begin
            { if that takes too much, at least half of it }
            obj.align(last_align,fill,hp.maxbytes);
            obj.align(last_align div 2,fill);
          end
        else
          obj.align(last_align,fill);
      end;


    procedure TAArch64ElfAssembler.TranslateDataBlock(hp: tai_datablock);
      var
        y: PSymbol;
      begin
        y:=Lookup(hp.sym.name);
        if hp.is_global then
          MakeGlobal(hp.sym,y);
        y^.kind:=STT_OBJECT;
        y^.size:=hp.size;
        obj.define(y);
        obj.space(hp.size,0);
      end;


    procedure TAArch64ElfAssembler.TranslateSymbol(hp: tai_symbol);
      begin
        if (hp.sym.typ in [AT_DATA,AT_METADATA]) or
           (assigned(hp.next) and
            (tai(hp.next).typ in [ait_const,ait_datablock,ait_realconst])) then
          Lookup(hp.sym.name)^.kind:=STT_OBJECT
        else
          Lookup(hp.sym.name)^.kind:=STT_FUNC;
        inherited;
      end;


    procedure TAArch64ElfAssembler.TranslateSymbolEnd(hp: tai_symbol_end);
      var
        y: PSymbol;
      begin
        if not hp.sym.is_used then
          exit;
        y:=Lookup(hp.sym.name);
        if y^.defined and
           (y^.section=obj.current) then
          y^.size:=obj.current^.size-y^.value;
      end;


    procedure TAArch64ElfAssembler.TranslateSymbolPair(hp: tai_symbolpair);
      begin
        inherited;
        if hp.sym^<>'' then
          Lookup(hp.sym^)^.kind:=STT_FUNC;
      end;


    procedure TAArch64ElfAssembler.TranslateDirective(hp: tai_directive);
      begin
        case hp.directive of
          asd_weak_reference,
          asd_weak_definition:
            begin
              Lookup(hp.name)^.weak:=true;
              Lookup(hp.name)^.global:=true;
            end;
          asd_cpu:
            ;
          else
            obj.error('.'+directivestr[hp.directive]+' is not possible in ELF files');
        end;
      end;


    procedure TAArch64ElfAssembler.TranslateAll;
      begin
        inherited;
        { there is nothing to be run on the stack }
        if not(cs_executable_stack in current_settings.moduleswitches) then
          obj.enter('.note.GNU-stack',0,SHT_PROGBITS);
      end;


    function TAArch64ElfAssembler.ObjectFormat: TFormat;
      begin
        result:=ELF;
      end;


    const
      as_aarch64_elf64_info : tasminfo =
        (
          id     : as_aarch64_elf64;
          idtxt  : 'ELF';
          { for -s }
          asmbin : 'as';
          asmcmd : '-o $OBJ $MARCHOPT $EXTRAOPT $ASM';
          supported_targets : [system_aarch64_linux];
          flags : [af_needar,af_smartlink_sections];
          labelprefix : '.L';
          labelmaxlen : -1;
          comment : '// ';
          dollarsign: '$';
        );


begin
  RegisterAssembler(as_aarch64_elf64_info,TAArch64ElfAssembler);
end.

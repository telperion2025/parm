{ as.pas - the assembler: turns a text of instructions into an object file
  for ld: 64-bit ELF or, for macOS, Mach-O.

    as [-m machine] [-f elf|macho] [-e errors] [-o file.o] file.s

  The machine is x86_64 or aarch64; without -m it is the one this runs on.
  After as many errors as -e says, usually 50, it gives up.
  The notation is the GNU assembler's: on Intel, AT&T's. The work is done
  in asmtext.pas, asmintel.pas and asmarm.pas; with ONLYARM defined it
  does without asmintel.

  It also runs on other systems, to build Gioconda itself.

  Copyright (c) 2026 Andrew Christison. MIT licence (see LICENSE). }
program as_;

{$mode objfpc}{$H+}{$R-}{$Q-}

uses {$ifndef ONLYARM} asmintel, {$endif} asmarm, asmtext, objfile;

var
  i, code: LongInt; a: string;
  source: string = '';
  output: string = '';
  format: string = {$ifdef DARWIN} 'macho' {$else} 'elf' {$endif};
  machine: string = {$if defined(CPUAARCH64) or defined(ONLYARM)} 'aarch64' {$else} 'x86_64' {$endif};
begin
  i := 1;
  while i <= ParamCount do
  begin
    a := ParamStr(i);
    if (a = '-o') or (a = '-m') or (a = '-f') or (a = '-e') then
    begin
      Inc(i);
      if a = '-o' then output := ParamStr(i) else if a = '-f' then format := ParamStr(i)
      else if a = '-e' then Val(ParamStr(i), patience, code) else machine := ParamStr(i);
    end
    { the other options of GNU's, as Free Pascal gives them, change nothing }
    else if (a <> '') and (a[1] <> '-') then source := a;
    Inc(i);
  end;
  if source = '' then
  begin
    WriteLn(StdErr, 'usage: as [-m x86_64|aarch64] [-f elf|macho] [-o file.o] file.s');
    Halt(2);
  end;
  if output = '' then
  begin
    output := source;
    if (Copy(output, Length(output) - 1, 2) = '.s') or (Copy(output, Length(output) - 1, 2) = '.S') then
      SetLength(output, Length(output) - 2);
    output := output + '.o';
  end;
  case format of
    'elf': target := ELF;
    'macho': target := MACHO;
  else
    WriteLn(StdErr, 'as: ', format, ' is not a kind of file it knows');
    Halt(2);
  end;
  case machine of
    {$ifndef ONLYARM} 'x86_64', 'amd64': forintel; {$endif}
    'aarch64', 'arm64': forarm;
  else
    WriteLn(StdErr, 'as: ', machine, ' is not a machine it knows');
    Halt(2);
  end;
  if (target = MACHO) and (processor.machine <> EM_AARCH64) then
  begin
    WriteLn(StdErr, 'as: Mach-O files are only for aarch64');
    Halt(2);
  end;
  if assemble(source, output) > 0 then Halt(1);
end.

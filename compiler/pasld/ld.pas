{ ld.pas - the linker: joins the object files (64-bit ELF) that Free
  Pascal and the assembler make into a program.

    ld [-sv] [-o program] [-T script] [-e entry] [-k address] [-Map file]
       file ...
    ld -f linux [options of GNU's linker] file ...
    ld -f macos [options of Apple's linker] file ...

  Without -f, or with -f gioconda, it makes programs for Gioconda (our
  a.out). -k is for a kernel: everything lies from that address on.
  With -f linux it makes programs and shared libraries (-shared) for Linux
  on 64-bit Intel and ARM and understands the usual options of GNU's
  linker; the processor is that of the object files.
  With -f macos it makes programs, shared libraries (-dylib) and bundles for
  macOS, also on 64-bit Intel and ARM, and understands the usual options of
  Apple's linker.

  What a debugger wants to know (fpc -g) goes to the end of the program. -s
  leaves it out.

  -Map writes where every procedure and variable went, sorted by address:
  the way from the address in a runtime error to its place in the source.

  A script is what Free Pascal writes for GNU's linker; the files between
  INPUT( and ) are taken from it and the rest is mostly not needed, since
  the layout is known. Of an archive (.a, see ar) those files are taken that
  have something which is still missing.

  The work is done in linkcore.pas, linkgio.pas, linkelf.pas and
  linkmac.pas. It also runs
  on other systems, to build Gioconda itself.

  Copyright (c) 2026 Andrew Christison. MIT licence (see LICENSE). }
program ld;

{$mode objfpc}{$H+}{$R-}{$Q-}

uses linkcore, linkgio, linkelf, linkmac;

procedure forgioconda(const args: TNames);
var i, n: LongInt; a: string; scripts: TNames;
begin
  linkcore.start;
  try
    scripts := nil;
    i := 0;
    { first of all, as it decides which files are welcome }
    for i := 0 to High(args) - 1 do
      if args[i] = '-k' then
      begin
        Val(args[i + 1], kernelbase, n);
        if (n <> 0) or (kernelbase = 0) then fail(args[i + 1] + ' is not an address');
      end;
    prepare;
    i := 0;
    while i <= High(args) do
    begin
      a := args[i];
      if (a = '-o') or (a = '-T') or (a = '-e') or (a = '-b') or (a = '-m') or (a = '-z') or (a = '-Map') or (a = '-k') then
      begin
        Inc(i);
        if i > High(args) then fail(a + ' needs something behind it');
        case a of
          '-o': output := args[i];
          '-T': begin SetLength(scripts, Length(scripts) + 1); scripts[High(scripts)] := args[i]; end;
          '-e': entry := args[i];
          '-Map': mapfile := args[i];
        end;
      end
      else if a = '-v' then verbose := True
      else if a = '-s' then stripped := True
      else if a = '-shared' then fail('there are no shared libraries')
      else if (a <> '') and (a[1] <> '-') then later(a, False, False, False, False);
      Inc(i);
    end;
    for i := 0 to High(scripts) do readscript(scripts[i]);
    if not anyfiles then
    begin
      WriteLn(StdErr, 'usage: ld [-sv] [-o program] [-T script] [-e entry] [-k address] [-Map file] file ...');
      WriteLn(StdErr, '       ld -f linux [-shared] [-static] [-s] [-o program] [-T script] [-L folder] [-l library] file ...');
      Halt(2);
    end;
    others := not stripped and (kernelbase = 0);
    findname(entry)^.strong := True;
    readall;
    if not bad then linkgioconda;
  except
    on ELinker do ;
  end;
  if bad then Halt(1);
  finish;
end;

var
  i, n: LongInt; args: TNames; format: string = 'gioconda';
begin
  n := 0;
  SetLength(args, ParamCount);
  i := 1;
  while i <= ParamCount do
  begin
    if (ParamStr(i) = '-f') and (i < ParamCount) then begin Inc(i); format := ParamStr(i); end
    else begin args[n] := ParamStr(i); Inc(n); end;
    Inc(i);
  end;
  SetLength(args, n);
  case format of
    'gioconda': forgioconda(args);
    'linux': if not linklinux(args) then Halt(1);
    'macos': if not linkmacos(args) then Halt(1);
  else
    WriteLn(StdErr, 'ld: ', format, ' is not a kind of program it knows');
    Halt(2);
  end;
end.

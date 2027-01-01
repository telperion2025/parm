{ linkgio.pas - programs for Gioconda (our a.out) and its kernels, from what
  linkcore.pas has read.

  Every program is laid out the same way: code and constants from TEXTBASE,
  variables from DATABASE, or behind the code if there is so much. What a
  debugger wants to know (fpc -g) goes to the end of the program, where it
  is no trouble to anybody: see lib/debuginfo.pas.

  A kernel lies from kernelbase on, one thing after the other. For Intel it
  is an ELF program, as GRUB wants it; for ARM just what is to be in memory
  there, as the Raspberry Pi's firmware does.

  Copyright (c) 2026 Andrew Christison. MIT licence (see LICENSE). }
unit linkgio;

{$mode objfpc}{$H+}{$R-}{$Q-}

interface

var
  kernelbase: LongWord = 0;     { -k }

{ before the files are read }
procedure prepare;
procedure linkgioconda;

implementation

uses Strings, linkcore, objfiles;

const
  TEXTBASE = $40000000;
  DATABASE = $50000000;
  AWINDOWS = 1;

type
  { where in the program a section goes }
  TPart = (pStart, pCode, pConst, pData, pTable, pBss, pInfo, pAbbrev, pLines);

var
  first, last: array[TPart] of PSection;
  got: PSection;
  gotsyms: TSymbols;
  at: LongWord;

{ start-up files and libraries of the system Free Pascal thinks it is on; a
  kernel starts in its own way, too }
function foreign(const path: string): Boolean;
var i: LongInt; s: string;
begin
  i := Length(path);
  while (i > 0) and (path[i] <> '/') do Dec(i);
  s := Copy(path, i + 1, Length(path));
  Result := ((kernelbase <> 0) and (s = 'crt0.o')) or (s = 'prt0.o') or (s = 'cprt0.o') or (s = 'crti.o') or (s = 'crtn.o') or
    (s = 'crtbegin.o') or (s = 'crtend.o') or (s = '-lgcc') or (s = '-lc');
end;

procedure prepare;
begin
  unwelcome := @foreign;
end;

function partof(s: PSection): TPart;
begin
  if startswith(s^.name, '.debug_info') then Result := pInfo
  else if startswith(s^.name, '.debug_abbrev') then Result := pAbbrev
  else if startswith(s^.name, '.debug_line') then Result := pLines
  else if startswith(s^.name, '.text.start') then Result := pStart
  else if startswith(s^.name, '.fpc') then Result := pTable
  else if s^.flags and SHF_EXEC <> 0 then Result := pCode
  else if s^.kind = SHT_NOBITS then Result := pBss
  else if s^.flags and SHF_WRITE <> 0 then Result := pData
  else Result := pConst;
end;

procedure append(part: TPart; s: PSection);
begin
  s^.part := Ord(part);
  if last[part] = nil then first[part] := s else last[part]^.next := s;
  last[part] := s;
end;

{ a symbol of the linker's own, if nobody else has it }
function special(name: PChar): PSymbol;
begin
  Result := find(name);
  Result^.defined := True;
end;

function usesgot(kind: LongWord): Boolean;
begin
  if machine = EM_AARCH64 then Result := (kind = 311) or (kind = 312)
  else Result := (kind = 9) or (kind = 41) or (kind = 42);
end;

procedure needsgot(s: PSection; r: PElfRela; y: PSymbol);
begin
  if (y = nil) or not usesgot(r^.kind) or (y^.got >= 0) then Exit;
  y^.got := Length(gotsyms);
  SetLength(gotsyms, y^.got + 1);
  gotsyms[y^.got] := y;
end;

procedure place(part: TPart);
var s: PSection;
begin
  s := first[part];
  while s <> nil do
  begin
    if s^.wanted then
    begin
      at := up(at, s^.align);
      s^.addr := at;
      Inc(at, s^.size);
    end;
    s := s^.next;
  end;
end;

procedure relocate(s: PSection; image: PByte);
var i: LongInt; r: PElfRela; y: PSymbol; target: Int64;
begin
  r := s^.rela;
  for i := 1 to s^.nrela do
  begin
    y := objects[s^.owner].symbols[r^.symbol];
    if y = nil then target := r^.addend
    else if usesgot(r^.kind) then target := Int64(got^.addr) + y^.got * 8 + r^.addend
    else target := Int64(address(y)) + r^.addend;
    patch(r^.kind, image + r^.offset, target, Int64(s^.addr) + Int64(r^.offset), s, y);
    Inc(r);
  end;
end;

{ copy a part into the image that starts at base }
procedure fill(part: TPart; image: PByte; base: LongWord);
var s: PSection; i: LongInt;
begin
  s := first[part];
  while s <> nil do
  begin
    if s^.wanted then
    begin
      if s = got then
        for i := 0 to High(gotsyms) do PQWord(image + (s^.addr - base) + i * 8)^ := address(gotsyms[i])
      else if s^.bytes <> nil then
      begin
        Move(s^.bytes^, image[s^.addr - base], s^.size);
        relocate(s, image + (s^.addr - base));
      end;
    end;
    s := s^.next;
  end;
end;

{ the end of a program made with -g: how long its four parts are, and they:
  .debug_info, .debug_abbrev and .debug_line, as DWARF has them, and the
  symbols, each an address and a name that ends with a zero }
function fordebuggers: AnsiString;
var part: TPart; list: TSymbols; sizes: array[0..3] of LongWord; start, i, n: LongInt; a: LongWord; name: PChar;
begin
  if first[pInfo] = nil then Exit('');
  FillChar(sizes, SizeOf(sizes), 0);
  SetLength(Result, SizeOf(sizes));
  for part := pInfo to pLines do
  begin
    start := Length(Result);
    n := 0;
    if last[part] <> nil then n := last[part]^.addr + LongWord(last[part]^.size);
    sizes[Ord(part) - Ord(pInfo)] := n;
    SetLength(Result, start + n);
    FillChar(Result[start + 1], n, 0);
    fill(part, @Result[start + 1], 0);
  end;
  start := Length(Result);
  list := placed;
  n := 0;
  for i := 0 to High(list) do Inc(n, 5 + StrLen(list[i]^.name));
  SetLength(Result, start + n);
  sizes[3] := n;
  n := start + 1;
  for i := 0 to High(list) do
  begin
    a := address(list[i]);
    Move(a, Result[n], 4);
    name := list[i]^.name;
    Move(name^, Result[n + 4], StrLen(name) + 1);
    Inc(n, 5 + StrLen(name));
  end;
  Move(sizes, Result[1], SizeOf(sizes));
end;

{ text and data are one, from kernelbase on }
procedure savekernel(image: PByte; size, memory: LongInt; start: LongWord);
const
  PAGE = 4096;
  NAMES: string[22] = #0'.kernel'#0'.shstrtab'#0;
var
  h: PElfHeader; segment: PQWord; sections: PElfSection; first: array[0..PAGE - 1] of Byte;
begin
  if machine <> EM_X86_64 then begin save([image], [Int64(size)]); Exit; end;
  FillChar(first, SizeOf(first), 0);
  h := @first;
  h^.ident[0] := $7F;
  h^.ident[1] := Ord('E');
  h^.ident[2] := Ord('L');
  h^.ident[3] := Ord('F');
  h^.ident[4] := 2;             { 64 bits }
  h^.ident[5] := 1;             { the low byte first }
  h^.ident[6] := 1;
  h^.kind := 2;                 { a program }
  h^.machine := machine;
  h^.version := 1;
  h^.entry := start;
  h^.phoff := SizeOf(TElfHeader);
  h^.ehsize := SizeOf(TElfHeader);
  h^.phentsize := 56;
  h^.phnum := 1;
  segment := @first[SizeOf(TElfHeader)];
  segment[0] := 1 or (QWord(7) shl 32);         { to be loaded; read, write, execute }
  segment[1] := PAGE;                           { from here in the file }
  segment[2] := kernelbase;
  segment[3] := kernelbase;
  segment[4] := size;
  segment[5] := memory;
  segment[6] := PAGE;
  { GRUB insists on a table of sections: none, all of this, and their names }
  h^.shoff := 256;
  h^.shentsize := SizeOf(TElfSection);
  h^.shnum := 3;
  h^.shstrndx := 2;
  sections := @first[256];
  sections[1].name := 1;
  sections[1].kind := SHT_PROGBITS;
  sections[1].flags := SHF_WRITE or SHF_ALLOC or SHF_EXEC;
  sections[1].addr := kernelbase;
  sections[1].offset := PAGE;
  sections[1].size := size;
  sections[1].align := 16;
  sections[2].name := 9;
  sections[2].kind := SHT_STRTAB;
  sections[2].offset := 128;
  sections[2].size := Length(NAMES);
  sections[2].align := 1;
  Move(NAMES[1], first[128], Length(NAMES));
  save([@first, image], [Int64(PAGE), Int64(size)]);
end;

procedure linkgioconda;
const
  { in this order, one after the other }
  ORDER: array[0..5] of TPart = (pStart, pCode, pConst, pData, pTable, pBss);
  OWN: array[0..3] of PChar = ('_etext', '_edata', '__bss_start', '_end');
  { so the start-up code of a kernel calls them }
  KERNELS: array[0..2] of PChar = ('_bss_start', '_bss_end', 'kernel_end');
var
  i, k: LongInt; s: PSection; start, y: PSymbol; part: TPart;
  text, data: PByte; textsize, datasize, bsssize: LongInt; header: array[0..7] of LongWord;
  textfrom, datafrom, endat: LongWord; more: AnsiString; mine: array[0..6] of PSymbol;

  procedure put(i: LongInt; value: LongWord);
  begin
    if mine[i] <> nil then mine[i]^.value := value;
  end;

begin
  FillChar(first, SizeOf(first), 0);
  FillChar(last, SizeOf(last), 0);
  got := nil;
  gotsyms := nil;
  if Length(libraries) > 0 then fail('there are no shared libraries');
  for i := 0 to High(mine) do
  begin
    mine[i] := nil;
    if i <= High(OWN) then y := find(OWN[i])
    else if kernelbase <> 0 then y := find(KERNELS[i - Length(OWN)])
    else Continue;
    if y^.defined then Continue;
    y^.defined := True;
    mine[i] := y;
  end;
  for i := 0 to High(objects) do
    for k := 1 to High(objects[i].sections) do
    begin
      s := objects[i].sections[k];
      if (s = nil) or not (s^.kind in [SHT_PROGBITS, SHT_NOBITS]) or startswith(s^.name, '.note') then Continue;
      part := partof(s);
      if part >= pInfo then begin if stripped or (kernelbase <> 0) then Continue; end
      else if s^.flags and SHF_ALLOC = 0 then Continue;
      append(part, s);
    end;
  start := find(PChar(entry));
  if not start^.defined then fail('nothing defines ' + entry);
  onrelocation := @needsgot;
  want(start^.section);
  for part in [pStart, pTable] do
  begin
    s := first[part];
    while s <> nil do begin want(s); s := s^.next; end;
  end;
  mark;
  if bad then Exit;
  if Length(gotsyms) > 0 then
  begin
    got := newsection('.got', Length(gotsyms) * 8, 8, SHT_PROGBITS, SHF_ALLOC or SHF_WRITE);
    got^.wanted := True;
    got^.next := first[pData];
    first[pData] := got;
  end;
  textfrom := TEXTBASE;
  datafrom := DATABASE;
  if kernelbase <> 0 then textfrom := kernelbase;
  at := textfrom;
  for part in ORDER do
  begin
    if part = pData then
    begin
      put(0, at);
      if kernelbase <> 0 then datafrom := (at + 15) and not LongWord(15)
      else if at > DATABASE then datafrom := (at + 4095) and not LongWord(4095);
      textsize := at - textfrom;
      at := datafrom;
    end
    else if part = pBss then
    begin
      at := (at + 7) and not LongWord(7);
      put(1, at);
      datasize := at - datafrom;
      if kernelbase <> 0 then at := (at + 4095) and not LongWord(4095);
      put(2, at);
      put(4, at);
    end;
    place(part);
  end;
  at := (at + 15) and not LongWord(15);
  if kernelbase <> 0 then at := (at + 4095) and not LongWord(4095);
  endat := at;
  put(3, at);
  put(5, at);
  put(6, at);
  for part := pInfo to pLines do
  begin
    s := first[part];
    at := 0;
    while s <> nil do begin s^.wanted := True; s := s^.next; end;
    place(part);
  end;
  if kernelbase <> 0 then textsize := datafrom - textfrom;
  bsssize := LongInt(endat - datafrom) - datasize;
  text := AllocMem(textsize + datasize + 16);
  data := text + textsize;
  for part in ORDER do
    if part in [pStart, pCode, pConst] then fill(part, text, textfrom)
    else if part <> pBss then fill(part, data, datafrom);
  if bad then Exit;
  if kernelbase <> 0 then savekernel(text, textsize + datasize, textsize + datasize + bsssize, address(start))
  else
  begin
    FillChar(header, SizeOf(header), 0);
    header[0] := AOUT_MAGIC;
    header[1] := textsize;
    header[2] := datasize;
    header[3] := bsssize;
    header[4] := address(start);
    { a program that opens windows on the desktop (see desk/appwin.pas) }
    y := known('gioconda_windowed');
    if datafrom <> DATABASE then header[6] := datafrom;
    if (y <> nil) and y^.defined then header[6] := header[6] or AWINDOWS;
    more := fordebuggers;
    header[7] := Length(more);
    save([@header, text, data, PChar(more)], [Int64(SizeOf(header)), Int64(textsize), Int64(datasize), Int64(Length(more))]);
  end;
  FreeMem(text);
  if mapfile <> '' then writemap;
  if verbose then
    WriteLn(output, ': ', textsize, ' of code and constants, ', datasize, ' of data, ', bsssize, ' of zeros');
end;

end.

{ linkcore.pas - what every linker does, whatever the program is for: reads
  object files (64-bit ELF), archives, shared libraries and scripts, knows
  the symbols, finds out what is needed, and fills in addresses.

  linkgio.pas makes programs for Gioconda from that and linkelf.pas makes
  them for Linux. ld.pas is the command; a compiler can also use the units
  directly, see linklinux in linkelf.pas.

  Sections that nothing leads to from the entry can be left out. Of an
  archive those files are taken that have something which is still missing.

  Copyright (c) 2026 Andrew Christison. MIT licence (see LICENSE). }
unit linkcore;

{$mode objfpc}{$H+}{$R-}{$Q-}

interface

const
  EM_X86_64 = 62;
  EM_AARCH64 = 183;

  SHT_PROGBITS = 1; SHT_SYMTAB = 2; SHT_STRTAB = 3; SHT_RELA = 4; SHT_HASH = 5; SHT_DYNAMIC = 6;
  SHT_NOTE = 7; SHT_NOBITS = 8; SHT_DYNSYM = 11; SHT_INIT_ARRAY = 14; SHT_FINI_ARRAY = 15;
  SHT_PREINIT_ARRAY = 16; SHT_GROUP = 17; SHT_SYMTAB_SHNDX = 18;
  SHT_GNU_VERDEF = $6FFFFFFD; SHT_GNU_VERNEED = $6FFFFFFE; SHT_GNU_VERSYM = $6FFFFFFF;
  SHT_X86_64_UNWIND = $70000001;
  SHF_WRITE = 1; SHF_ALLOC = 2; SHF_EXEC = 4; SHF_MERGE = $10; SHF_STRINGS = $20; SHF_TLS = $400;
  SHF_COMPRESSED = $800; SHF_RETAIN = $200000; SHF_EXCLUDE = $80000000;
  SHN_UNDEF = 0; SHN_LORESERVE = $FF00; SHN_ABS = $FFF1; SHN_COMMON = $FFF2; SHN_XINDEX = $FFFF;
  STB_LOCAL = 0; STB_GLOBAL = 1; STB_WEAK = 2;
  STT_NOTYPE = 0; STT_OBJECT = 1; STT_FUNC = 2; STT_SECTION = 3; STT_FILE = 4; STT_TLS = 6; STT_IFUNC = 10;
  STV_DEFAULT = 0; STV_INTERNAL = 1; STV_HIDDEN = 2; STV_PROTECTED = 3;

type
  { ELF's own records }
  TElfHeader = packed record
    ident: array[0..15] of Byte;
    kind, machine: Word;
    version: LongWord;
    entry, phoff, shoff: QWord;
    flags: LongWord;
    ehsize, phentsize, phnum, shentsize, shnum, shstrndx: Word;
  end;
  PElfHeader = ^TElfHeader;
  TElfSection = packed record
    name, kind: LongWord;
    flags, addr, offset, size: QWord;
    link, info: LongWord;
    align, entsize: QWord;
  end;
  PElfSection = ^TElfSection;
  TElfSymbol = packed record
    name: LongWord;
    info, other: Byte;
    section: Word;
    value, size: QWord;
  end;
  PElfSymbol = ^TElfSymbol;
  TElfRela = packed record
    offset: QWord;
    kind, symbol: LongWord;
    addend: Int64;
  end;
  PElfRela = ^TElfRela;

  ELinker = class(TObject);     { raised by fail }

  PSymbol = ^TSymbol;
  PSection = ^TSection;
  PFrame = ^TFrame;
  PLibrary = ^TLibrary;

  TSection = record
    name: PChar;
    bytes: PByte;               { nil for one of zeros }
    size: Int64;
    align: LongInt;
    kind: LongWord;
    flags: QWord;
    addr: QWord;
    part: LongInt;              { which part of the program it goes to }
    wanted: Boolean;
    owner: LongInt;             { the file }
    rela: PElfRela;
    nrela: LongInt;
    next: PSection;             { in its part }
    visit: PSection;            { in the list of those to look through }
    frames: PFrame;             { what .eh_frame says about its code }
  end;

  { a piece of .eh_frame: how to leave one procedure when there is an
    exception (an FDE), or what several of those have in common (a CIE) }
  TFrame = record
    section: PSection;          { the .eh_frame it is in }
    from, size: LongInt;
    addr: QWord;
    common: PFrame;             { nil for a CIE }
    rela: PElfRela;
    nrela: LongInt;
    wanted: Boolean;
    next: PFrame;               { of the same section of code }
    after: PFrame;              { of all }
  end;

  TSymbol = record
    name: PChar;
    section: PSection;          { nil: value is an address }
    value, size: QWord;
    kind, visibility: Byte;
    defined, weak: Boolean;
    strong: Boolean;            { somebody insists on it }
    told: Boolean;
    gone: Boolean;              { it was in a section that another file has, too }
    moves: Boolean;             { section is nil, but the address depends on where the program is }
    lib: PLibrary;              { the shared library that defines it }
    version: Word;              { and the version there }
    libsymbol: LongInt;
    inlibs: Boolean;            { shared libraries mention it }
    { the places it has in the tables of the program, or -1 }
    got, plt, tpoff, tlsgd, tlsdesc: LongInt;
    dynamic: LongInt;           { its number for the dynamic linker, or 0 }
    copied: Boolean;            { a variable of a library that lives in the program }
    direct: Boolean;            { its address is that of its jump in the program }
    next: PSymbol;
  end;

  TObj = record
    name: string;
    sections: array of PSection;
    symbols: array of PSymbol;
    first: LongInt;             { of the symbols that others see }
  end;

  TLibrary = record
    name: string;               { as programs ask for it }
    needed: Boolean;
    symbols: PElfSymbol;
    count: LongInt;
    strings: PChar;
    versions: array of PChar;
    numbers: array of LongInt;  { what they are in the program }
  end;

  TNames = array of string;
  TSymbols = array of PSymbol;

var
  { ---- what is to be done ---- }
  output: string;
  entry: string;
  mapfile: string;
  stripped: Boolean;            { -s: no names, nothing for debuggers }
  verbose: Boolean;
  onlystatic: Boolean;          { no shared libraries from here on }
  { how the messages get out }
  say: procedure(const s: string) = nil;

  { ---- what there is ---- }
  objects: array of TObj;
  libraries: array of PLibrary;
  machine: LongInt;
  bad: Boolean;                 { something was wrong; no program }
  { those of files for debuggers and such are read, too }
  others: Boolean;
  { so is what tells how to leave a procedure when there is an exception }
  unwinding: Boolean;
  { what nobody defines is left to the dynamic linker }
  open: Boolean;
  frames, lastframe: PFrame;
  { is told of every relocation of what is needed, if not nil }
  onrelocation: procedure(s: PSection; r: PElfRela; y: PSymbol);
  { wanted because of its name when somebody asks for __start_name }
  onstart: procedure(y: PSymbol);
  { files that are not to be read although somebody names them }
  unwelcome: function(const name: string): Boolean;

procedure start;                { forget everything }
procedure finish;               { and give the memory back }

{ not again after this: raises ELinker }
procedure fail(const s: string);
{ goes on to find more }
procedure complain(const s: string);
{ memory that finish gives back; filled with zeros }
function memory(size: SizeInt): Pointer;

function startswith(p: PChar; const s: string): Boolean;
function number(n: Int64): string;
function up(n: QWord; align: QWord): QWord;

{ nil if nobody has spoken of it }
function known(name: PChar): PSymbol;
{ makes it if need be. name has to stay }
function find(name: PChar): PSymbol;
function findname(const name: string): PSymbol;

procedure addfile(const name: string);
{ -l: from the folders; '' if there is none }
procedure addlibrary(const name: string; static, asneeded, whole: Boolean);
procedure addfolder(const name: string);
{ once more through all archives, for what is still missing }
procedure completearchives;
{ the files, folders and exports a script names, to be read by readall }
procedure readscript(const name: string);

procedure later(const name: string; lib, static, asneeded, whole: Boolean);
procedure readall;
function anyfiles: Boolean;     { is there something to read? }
function load(const name: string; out s: string): Boolean;

function newsection(name: PChar; size: Int64; align: LongInt; kind: LongWord; flags: QWord): PSection;
procedure want(s: PSection);
{ all that the wanted ones need }
procedure mark;

function address(y: PSymbol): QWord;
{ is it in the program? }
function present(y: PSymbol): Boolean;
{ puts target into the instruction or the word at p, which will be at here }
procedure patch(kind: LongWord; p: PByte; target, here: Int64; s: PSection; y: PSymbol);
procedure toofar(s: PSection; y: PSymbol);

{ symbols by address }
procedure sortsymbols(var list: TSymbols);
{ every symbol others see that has a place in the program, by address }
function placed: TSymbols;
procedure writemap;
{ writes the program: these pieces, one after the other }
procedure save(const pieces: array of Pointer; const sizes: array of Int64);

var
  sysroot: string;              { where the folders of the other system are }
  visibles: TNames;              { VERSION in a script: what a library shows }
  hides: Boolean;               { ... and nothing else }
  discards: TNames;             { sections that a script throws away }

implementation

uses Strings, {$ifdef UNIX} BaseUnix, {$else} {$ifndef WINDOWS} cunix, {$endif} {$endif} objfiles;

const
  BUCKETS_ = 65536;

type
  PBlock = ^TBlock;
  TBlock = record
    next: PBlock;
    fill: Pointer;
  end;

  TEntry = record               { a symbol of an archive }
    name: PChar;
    hash: LongWord;
    member: LongInt;
  end;
  TArchive = record
    name, data: string;
    members: array of TMember;
    taken: array of Boolean;
    entries: array of TEntry;
  end;

  TInput = record
    name: string;
    lib, static, asneeded, whole: Boolean;
  end;

var
  buckets: array[0..BUCKETS_ - 1] of PSymbol;
  blocks: PBlock;
  free: PByte;
  left: SizeInt;
  archives: array of TArchive;
  kept: array of string;        { the files that sections point into }
  folders: TNames;
  inputs: array of TInput;
  seen: TNames;                 { the libraries }
  visits: PSection;

{ ---- memory and messages ---- }

function memory(size: SizeInt): Pointer;
const PIECE = 1 shl 20;
var b: PBlock;
begin
  size := (size + 15) and not SizeInt(15);
  if size > left then
  begin
    if size > PIECE div 4 then
    begin
      { one of its own; the present piece stays in use }
      b := AllocMem(SizeOf(TBlock) + size);
      b^.next := blocks;
      blocks := b;
      Exit(PByte(b) + SizeOf(TBlock));
    end;
    b := AllocMem(SizeOf(TBlock) + PIECE);
    b^.next := blocks;
    blocks := b;
    free := PByte(b) + SizeOf(TBlock);
    left := PIECE;
  end;
  Result := free;
  Inc(free, size);
  Dec(left, size);
end;

procedure finish;
var b: PBlock; i: LongInt;
begin
  while blocks <> nil do
  begin
    b := blocks;
    blocks := b^.next;
    FreeMem(b);
  end;
  free := nil;
  left := 0;
  for i := 0 to High(libraries) do Dispose(libraries[i]);
  objects := nil;
  libraries := nil;
  archives := nil;
  kept := nil;
  folders := nil;
  inputs := nil;
  seen := nil;
  visibles := nil;
  discards := nil;
end;

procedure start;
begin
  finish;
  FillChar(buckets, SizeOf(buckets), 0);
  output := 'a.out';
  entry := '_start';
  mapfile := '';
  sysroot := '';
  stripped := False;
  verbose := False;
  onlystatic := False;
  machine := 0;
  bad := False;
  others := False;
  unwinding := False;
  open := False;
  hides := False;
  frames := nil;
  lastframe := nil;
  visits := nil;
  onrelocation := nil;
  onstart := nil;
  unwelcome := nil;
end;

procedure complain(const s: string);
begin
  if Assigned(say) then say(s) else WriteLn(StdErr, 'ld: ', s);
  bad := True;
end;

procedure fail(const s: string);
begin
  complain(s);
  raise ELinker.Create;
end;

function startswith(p: PChar; const s: string): Boolean;
begin
  Result := StrLComp(p, PChar(s), Length(s)) = 0;
end;

function number(n: Int64): string;
begin
  Str(n, Result);
end;

function up(n: QWord; align: QWord): QWord;
begin
  Result := (n + align - 1) and not (align - 1);
end;

{ ---- symbols ---- }

function hashof(name: PChar): LongWord;
begin
  Result := 5381;
  while name^ <> #0 do
  begin
    Result := Result * 33 + Ord(name^);
    Inc(name);
  end;
end;

function lookup(name: PChar; h: LongWord): PSymbol;
begin
  Result := buckets[(h xor (h shr 15)) and High(buckets)];
  while (Result <> nil) and (StrComp(Result^.name, name) <> 0) do Result := Result^.next;
end;

function known(name: PChar): PSymbol;
begin
  Result := lookup(name, hashof(name));
end;

function newsymbol(name: PChar): PSymbol;
begin
  Result := memory(SizeOf(TSymbol));
  Result^.name := name;
  Result^.got := -1;
  Result^.plt := -1;
  Result^.tpoff := -1;
  Result^.tlsgd := -1;
  Result^.tlsdesc := -1;
end;

function find(name: PChar): PSymbol;
var h: LongWord;
begin
  h := hashof(name);
  Result := lookup(name, h);
  if Result <> nil then Exit;
  Result := newsymbol(name);
  h := (h xor (h shr 15)) and High(buckets);
  Result^.next := buckets[h];
  buckets[h] := Result;
end;

function findname(const name: string): PSymbol;
var p: PChar;
begin
  Result := known(PChar(name));
  if Result <> nil then Exit;
  p := memory(Length(name) + 1);
  if name <> '' then Move(name[1], p^, Length(name));
  Result := find(p);
end;

{ ---- reading object files ---- }

function newsection(name: PChar; size: Int64; align: LongInt; kind: LongWord; flags: QWord): PSection;
begin
  Result := memory(SizeOf(TSection));
  Result^.name := name;
  Result^.size := size;
  if align < 1 then align := 1;
  Result^.align := align;
  Result^.kind := kind;
  Result^.flags := flags;
  Result^.part := -1;
end;

function discarded(name: PChar): Boolean;
var i: LongInt;
begin
  for i := 0 to High(discards) do if discards[i] = name then Exit(True);
  Result := False;
end;

{ takes an .eh_frame apart }
procedure readframes(me: LongInt; s: PSection);
var
  at, next, k, i, n: LongInt; r: PElfRela; swap: TElfRela; f, c: PFrame; y: PSymbol; id: LongWord;
  mine: array of PFrame;
begin
  { their relocations in the order of the places }
  r := s^.rela;
  for i := 1 to s^.nrela - 1 do
  begin
    k := i;
    while (k > 0) and (r[k - 1].offset > r[k].offset) do
    begin
      swap := r[k];
      r[k] := r[k - 1];
      r[k - 1] := swap;
      Dec(k);
    end;
  end;
  at := 0;
  k := 0;
  n := 0;
  mine := nil;
  while at + 8 <= s^.size do
  begin
    id := PLongWord(s^.bytes + at)^;
    { zero is the end, but another file may follow }
    if id = 0 then begin Inc(at, 4); Continue; end;
    if (id >= $FFFFFFF0) or (Int64(at) + 4 + id > s^.size) then
      fail(objects[me].name + ': .eh_frame is damaged');
    next := at + 4 + LongInt(id);
    f := memory(SizeOf(TFrame));
    f^.section := s;
    f^.from := at;
    f^.size := next - at;
    while (k < s^.nrela) and (r[k].offset < at) do Inc(k);
    f^.rela := @r[k];
    while (k < s^.nrela) and (r[k].offset < next) do begin Inc(k); Inc(f^.nrela); end;
    if n = Length(mine) then SetLength(mine, n * 2 + 16);
    mine[n] := f;
    Inc(n);
    id := PLongWord(s^.bytes + at + 4)^;
    if id <> 0 then
    begin
      { an FDE says how far back its CIE is, and then of what procedure it is }
      c := nil;
      for i := n - 2 downto 0 do
        if mine[i]^.from = at + 4 - LongInt(id) then begin c := mine[i]; Break; end;
      if (c = nil) or (c^.common <> nil) then fail(objects[me].name + ': .eh_frame is damaged');
      f^.common := c;
      y := nil;
      if (f^.nrela > 0) and (f^.rela^.offset = at + 8) then y := objects[me].symbols[f^.rela^.symbol];
      if (y <> nil) and (y^.section <> nil) and not y^.gone then
      begin
        f^.next := y^.section^.frames;
        y^.section^.frames := f;
      end;
    end;
    if lastframe = nil then frames := f else lastframe^.after := f;
    lastframe := f;
    at := next;
  end;
end;

procedure addobject(const name: string; image: PByte; size: Int64);
var
  h: PElfHeader; sh: PElfSection; names, strings: PChar; e: PElfSymbol; numbers: PLongWord; r: PElfRela;
  me, i, k, n, count, symtab, namesat: LongInt; s: PSection; y: PSymbol; where: LongWord; dropped: array of Boolean;

  { the first file with a group of sections of that name gives them }
  procedure group(i: LongInt);
  var words: PLongWord; signature: PChar; k: LongInt; old: PSymbol; g: PElfSymbol; key: string;
  begin
    words := PLongWord(image + sh[i].offset);
    if (sh[i].size < 4) or (words^ and 1 = 0) or (LongInt(sh[i].link) >= count) then Exit;
    if QWord(sh[i].info) >= sh[sh[i].link].size div SizeOf(TElfSymbol) then Exit;
    g := PElfSymbol(image + sh[sh[i].link].offset) + sh[i].info;
    if g^.info and 15 = STT_SECTION then signature := names + sh[g^.section].name
    else signature := PChar(image + sh[sh[sh[i].link].link].offset + g^.name);
    key := #1'group ' + StrPas(signature);
    old := findname(key);
    if not old^.defined then begin old^.defined := True; old^.gone := True; Exit; end;
    for k := 1 to sh[i].size div 4 - 1 do
      if LongInt(words[k]) < count then dropped[words[k]] := True;
  end;

begin
  me := Length(objects);
  SetLength(objects, me + 1);
  objects[me].name := name;
  if verbose then WriteLn(name);
  h := PElfHeader(image);
  if (size < SizeOf(TElfHeader)) or (h^.ident[0] <> $7F) or (h^.ident[1] <> Ord('E')) or
     (h^.ident[4] <> 2) or (h^.ident[5] <> 1) or (h^.kind <> 1) then
  begin
    if (size > 4) and (image[0] = Ord('B')) and (image[1] = Ord('C')) then
      fail(name + ' holds code for LLVM that is not yet translated (LTO)');
    fail(name + ' is not an object file');
  end;
  if machine = 0 then machine := h^.machine;
  if h^.machine <> machine then fail(name + ' is for another processor');
  if h^.shoff = 0 then Exit;
  if (h^.shoff + SizeOf(TElfSection) > size) or (h^.shentsize <> SizeOf(TElfSection)) then fail(name + ' is damaged');
  sh := PElfSection(image + h^.shoff);
  count := h^.shnum;
  if count = 0 then count := sh[0].size;
  namesat := h^.shstrndx;
  if namesat = SHN_XINDEX then namesat := sh[0].link;
  if (Int64(h^.shoff) + Int64(count) * SizeOf(TElfSection) > size) or (namesat >= count) then fail(name + ' is damaged');
  for i := 1 to count - 1 do
    if (sh[i].kind <> SHT_NOBITS) and ((sh[i].offset > size) or (sh[i].size > size - Int64(sh[i].offset))) then
      fail(name + ' is damaged');
  names := PChar(image + sh[namesat].offset);
  SetLength(objects[me].sections, count);
  dropped := nil;
  SetLength(dropped, count);
  symtab := 0;
  numbers := nil;
  for i := 1 to count - 1 do
    case sh[i].kind of
      SHT_SYMTAB: symtab := i;
      SHT_SYMTAB_SHNDX: numbers := PLongWord(image + sh[i].offset);
      SHT_GROUP: group(i);
    end;
  for i := 1 to count - 1 do
  begin
    if dropped[i] or (sh[i].flags and SHF_EXCLUDE <> 0) or discarded(names + sh[i].name) then Continue;
    if (sh[i].flags and SHF_ALLOC = 0) and not (others and (sh[i].kind = SHT_PROGBITS)) then Continue;
    if not (sh[i].kind in [SHT_PROGBITS, SHT_NOBITS, SHT_NOTE, SHT_INIT_ARRAY, SHT_FINI_ARRAY, SHT_PREINIT_ARRAY]) and
       (sh[i].kind <> SHT_X86_64_UNWIND) then Continue;
    s := newsection(names + sh[i].name, sh[i].size, sh[i].align, sh[i].kind, sh[i].flags);
    s^.owner := me;
    if sh[i].kind <> SHT_NOBITS then s^.bytes := image + sh[i].offset;
    objects[me].sections[i] := s;
  end;
  if symtab = 0 then Exit;
  if LongInt(sh[symtab].link) >= count then fail(name + ' is damaged');
  e := PElfSymbol(image + sh[symtab].offset);
  strings := PChar(image + sh[sh[symtab].link].offset);
  n := sh[symtab].size div SizeOf(TElfSymbol);
  SetLength(objects[me].symbols, n);
  objects[me].first := n;
  for i := 1 to n - 1 do
  begin
    where := e[i].section;
    if (where = SHN_XINDEX) and (numbers <> nil) then where := numbers[i]
    else if where >= SHN_LORESERVE then where := where or $FFFF0000;
    if e[i].info shr 4 = STB_LOCAL then y := newsymbol(strings + e[i].name)
    else
    begin
      y := find(strings + e[i].name);
      if objects[me].first = n then objects[me].first := i;
      if e[i].other and 3 <> STV_DEFAULT then
        if (y^.visibility = STV_DEFAULT) or (e[i].other and 3 < y^.visibility) then y^.visibility := e[i].other and 3;
    end;
    objects[me].symbols[i] := y;
    if (LongInt(where) > 0) and (LongInt(where) < count) and dropped[where] then
    begin
      { another file has it: this one only asks for it }
      if e[i].info shr 4 = STB_LOCAL then begin y^.gone := True; y^.defined := True; end
      else if e[i].info shr 4 <> STB_WEAK then y^.strong := True;
      Continue;
    end;
    if where = SHN_UNDEF then
    begin
      if e[i].info shr 4 <> STB_WEAK then y^.strong := True;
      if not y^.defined and (y^.kind = STT_NOTYPE) then y^.kind := e[i].info and 15;
      Continue;
    end;
    if y^.defined and (y^.lib = nil) then
    begin
      if (where = LongWord(SHN_COMMON or $FFFF0000)) and (y^.section <> nil) and (y^.section^.owner = -1) then
      begin
        { a variable of several files: the largest counts }
        if e[i].size > y^.section^.size then begin y^.section^.size := e[i].size; y^.size := e[i].size; end;
        if e[i].value > y^.section^.align then y^.section^.align := e[i].value;
        Continue;
      end;
      if (e[i].info shr 4 = STB_WEAK) or (where = LongWord(SHN_COMMON or $FFFF0000)) then Continue;
      if not y^.weak then begin complain(name + ': ' + y^.name + ' is defined twice'); Continue; end;
      if (y^.section <> nil) and (y^.section^.owner = -1) then y^.section^.size := 0;
    end;
    if y^.lib <> nil then begin y^.inlibs := True; y^.lib := nil; end;
    y^.defined := True;
    y^.gone := False;
    y^.weak := e[i].info shr 4 = STB_WEAK;
    y^.value := e[i].value;
    y^.size := e[i].size;
    y^.kind := e[i].info and 15;
    y^.section := nil;
    if where = LongWord(SHN_COMMON or $FFFF0000) then
    begin
      { a variable that several files may share: value is its alignment }
      s := newsection('.bss', e[i].size, e[i].value, SHT_NOBITS, SHF_ALLOC or SHF_WRITE);
      s^.owner := -1;
      k := Length(objects[me].sections);
      SetLength(objects[me].sections, k + 1);
      objects[me].sections[k] := s;
      y^.section := s;
      y^.value := 0;
      y^.weak := True;
      y^.kind := STT_OBJECT;
    end
    else if LongInt(where) > 0 then
    begin
      if LongInt(where) < count then y^.section := objects[me].sections[where];
      { in one that is not read }
      if y^.section = nil then y^.gone := True;
    end;
  end;
  for i := 1 to count - 1 do
    if (sh[i].kind = SHT_RELA) and (LongInt(sh[i].info) < count) and (objects[me].sections[sh[i].info] <> nil) then
    begin
      s := objects[me].sections[sh[i].info];
      r := PElfRela(image + sh[i].offset);
      s^.rela := r;
      s^.nrela := sh[i].size div SizeOf(TElfRela);
      for k := 0 to s^.nrela - 1 do
        if (LongInt(r[k].symbol) >= n) or (LongInt(r[k].symbol) < 0) or (r[k].offset >= s^.size) then fail(name + ' is damaged');
    end
    else if (sh[i].kind = 9) and (LongInt(sh[i].info) < count) and (objects[me].sections[sh[i].info] <> nil) then
      fail(name + ' has relocations of a kind (REL) that is not used on this processor');
  for i := 1 to count - 1 do
  begin
    s := objects[me].sections[i];
    if (s = nil) or (StrComp(s^.name, '.eh_frame') <> 0) then Continue;
    if unwinding then readframes(me, s);
    objects[me].sections[i] := nil;
  end;
end;

{ ---- archives ---- }

procedure take(var a: TArchive; i: LongInt);
var image: PByte; m: ^TMember;
begin
  a.taken[i] := True;
  m := @a.members[i];
  { numbers in it are to be at addresses that suit them }
  image := memory(m^.size + 1);
  if m^.size > 0 then Move(a.data[m^.from + 1], image^, m^.size);
  addobject(a.name + '(' + m^.name + ')', image, m^.size);
end;

{ what is taken may miss something itself, so again until nothing helps }
function pull(var a: TArchive): Boolean;
var i: LongInt; y: PSymbol; more: Boolean;
begin
  Result := False;
  repeat
    more := False;
    for i := 0 to High(a.entries) do
      if not a.taken[a.entries[i].member] then
      begin
        y := lookup(a.entries[i].name, a.entries[i].hash);
        if (y <> nil) and not y^.defined and y^.strong then
        begin
          take(a, a.entries[i].member);
          more := True;
          Result := True;
        end;
      end;
  until not more;
end;

procedure completearchives;
var i: LongInt; more: Boolean;
begin
  repeat
    more := False;
    for i := 0 to High(archives) do if pull(archives[i]) then more := True;
  until not more;
end;

{ what the files of an archive define }
procedure index(var a: TArchive);
var h: PElfHeader; sh: PElfSection; e: PElfSymbol; strings: PChar; i, k, m, n, count: LongInt; image: PByte; size: Int64;
begin
  n := 0;
  for m := 0 to High(a.members) do
  begin
    image := PByte(@a.data[1]) + a.members[m].from;
    size := a.members[m].size;
    h := PElfHeader(image);
    if (size < SizeOf(TElfHeader)) or (h^.ident[0] <> $7F) or (h^.ident[4] <> 2) then Continue;
    if (h^.shoff = 0) or (Int64(h^.shoff) + SizeOf(TElfSection) > size) then Continue;
    sh := PElfSection(image + h^.shoff);
    count := h^.shnum;
    if count = 0 then count := sh[0].size;
    if Int64(h^.shoff) + Int64(count) * SizeOf(TElfSection) > size then Continue;
    for i := 1 to count - 1 do
      if (sh[i].kind = SHT_SYMTAB) and (LongInt(sh[i].link) < count) and (Int64(sh[i].offset + sh[i].size) <= size) then
      begin
        e := PElfSymbol(image + sh[i].offset);
        strings := PChar(image + sh[sh[i].link].offset);
        for k := 1 to LongInt(sh[i].size div SizeOf(TElfSymbol)) - 1 do
          if (e[k].info shr 4 <> STB_LOCAL) and (e[k].section <> SHN_UNDEF) then
          begin
            if n = Length(a.entries) then SetLength(a.entries, n * 2 + 64);
            a.entries[n].name := strings + e[k].name;
            a.entries[n].hash := hashof(a.entries[n].name);
            a.entries[n].member := m;
            Inc(n);
          end;
      end;
  end;
  SetLength(a.entries, n);
end;

{ ---- shared libraries ---- }

procedure addshared(const name: string; image: PByte; size: Int64; asneeded: Boolean);
var
  h: PElfHeader; sh: PElfSection; i, k, n, at, aux: LongInt; l: PLibrary; dynamic: PInt64; versym: PWord;
  y: PSymbol; e: PElfSymbol; v: Word; def: PByte; short: string;
begin
  h := PElfHeader(image);
  if machine = 0 then machine := h^.machine;
  if h^.machine <> machine then fail(name + ' is for another processor');
  if Int64(h^.shoff) + h^.shnum * SizeOf(TElfSection) > size then fail(name + ' is damaged');
  sh := PElfSection(image + h^.shoff);
  for i := 1 to h^.shnum - 1 do
    if (sh[i].kind <> SHT_NOBITS) and ((sh[i].offset > size) or (sh[i].size > size - Int64(sh[i].offset)) or (sh[i].link >= h^.shnum)) then
      fail(name + ' is damaged');
  { without a name of its own it is asked for by that of the file }
  short := name;
  while Pos('/', short) > 0 do Delete(short, 1, Pos('/', short));
  for i := 1 to h^.shnum - 1 do
    if sh[i].kind = SHT_DYNAMIC then
    begin
      dynamic := PInt64(image + sh[i].offset);
      for k := 0 to sh[i].size div 16 - 1 do
      begin
        if dynamic[k * 2] = 0 then Break;
        if dynamic[k * 2] = 14 then short := StrPas(PChar(image + sh[sh[i].link].offset + dynamic[k * 2 + 1]));
      end;
    end;
  for i := 0 to High(libraries) do
    if libraries[i]^.name = short then
    begin
      libraries[i]^.needed := libraries[i]^.needed or not asneeded;
      Exit;
    end;
  New(l);
  l^.name := short;
  l^.needed := not asneeded;
  l^.symbols := nil;
  l^.count := 0;
  l^.versions := nil;
  l^.numbers := nil;
  SetLength(libraries, Length(libraries) + 1);
  libraries[High(libraries)] := l;
  versym := nil;
  for i := 1 to h^.shnum - 1 do
    case sh[i].kind of
      SHT_DYNSYM:
        begin
          l^.symbols := PElfSymbol(image + sh[i].offset);
          l^.count := sh[i].size div SizeOf(TElfSymbol);
          l^.strings := PChar(image + sh[sh[i].link].offset);
        end;
      SHT_GNU_VERSYM: versym := PWord(image + sh[i].offset);
      SHT_GNU_VERDEF:
        begin
          at := 0;
          for k := 1 to sh[i].info do
          begin
            { its number is at 4, where its name is at 12, the next at 16 }
            def := image + sh[i].offset + at;
            n := PWord(def + 4)^ and $7FFF;
            aux := PLongInt(def + 12)^;
            if n >= Length(l^.versions) then SetLength(l^.versions, n + 1);
            l^.versions[n] := PChar(image + sh[sh[i].link].offset + PLongWord(def + aux)^);
            if PLongInt(def + 16)^ = 0 then Break;
            Inc(at, PLongInt(def + 16)^);
          end;
        end;
    end;
  SetLength(l^.numbers, Length(l^.versions));
  e := l^.symbols;
  for i := 1 to l^.count - 1 do
  begin
    if e[i].info shr 4 = STB_LOCAL then Continue;
    if e[i].section = SHN_UNDEF then
    begin
      find(l^.strings + e[i].name)^.inlibs := True;
      Continue;
    end;
    v := 1;
    if versym <> nil then v := versym[i];
    { an old version, only for programs that already have it }
    if v and $8000 <> 0 then Continue;
    { the name of a version is no symbol }
    if (e[i].section = SHN_ABS) and (e[i].size = 0) and (e[i].value = 0) then Continue;
    if (e[i].other and 3) in [STV_HIDDEN, STV_INTERNAL] then Continue;
    y := find(l^.strings + e[i].name);
    y^.inlibs := True;
    if y^.defined or (y^.visibility <> STV_DEFAULT) then Continue;
    y^.defined := True;
    y^.lib := l;
    y^.libsymbol := i;
    y^.version := v;
    y^.kind := e[i].info and 15;
    y^.size := e[i].size;
    y^.value := 0;
  end;
end;

{ ---- files ---- }

function load(const name: string; out s: string): Boolean;
{$ifdef UNIX}
{ files of the RTL have names of at most 255 characters }
var f: LongInt; info: Stat; got, n: Int64;
begin
  s := '';
  f := fpOpen(name, O_RDONLY);
  if f < 0 then Exit(False);
  Result := (fpFStat(f, info) = 0) and fpS_ISREG(info.st_mode);
  if Result then
  begin
    SetLength(s, info.st_size);
    got := 0;
    while got < info.st_size do
    begin
      n := info.st_size - got;
      if n > 1 shl 30 then n := 1 shl 30;
      n := fpRead(f, s[got + 1], n);
      if n <= 0 then Break;
      Inc(got, n);
    end;
    Result := got = info.st_size;
  end;
  fpClose(f);
end;
{$else}
var f: File; size, got: Int64; n: LongInt; mode: Byte;
begin
  Result := False;
  s := '';
  mode := FileMode;
  Assign(f, name);
  FileMode := 0;
  {$I-} Reset(f, 1); {$I+}
  FileMode := mode;
  if IOResult <> 0 then Exit;
  {$I-}
  size := FileSize(f);
  if (IOResult = 0) and (size >= 0) then
  begin
    SetLength(s, size);
    got := 0;
    while got < size do
    begin
      n := 1 shl 30;
      if size - got < n then n := size - got;
      BlockRead(f, s[got + 1], n, n);
      if (IOResult <> 0) or (n <= 0) then Break;
      Inc(got, n);
    end;
    Result := got = size;
  end;
  Close(f);
  if IOResult <> 0 then ;
  {$I+}
end;
{$endif}

{ is s for the processor of the files so far? }
function fits(const s: string): Boolean;
var at: Int64; m: TMember; h: PElfHeader;
begin
  Result := True;
  if machine = 0 then Exit;
  if Copy(s, 1, 4) = #$7F'ELF' then
  begin
    h := PElfHeader(@s[1]);
    Result := (Length(s) >= SizeOf(TElfHeader)) and (h^.ident[4] = 2) and (h^.machine = machine);
  end
  else if Copy(s, 1, Length(ARMAG)) = ARMAG then
  begin
    at := 0;
    while nextmember(s, at, m) do
      if (m.size >= SizeOf(TElfHeader)) and (Copy(s, m.from + 1, 4) = #$7F'ELF') then
      begin
        h := PElfHeader(@s[m.from + 1]);
        Exit((h^.ident[4] = 2) and (h^.machine = machine));
      end;
  end;
end;

procedure script(const text, name: string; asneeded, now: Boolean); forward;

procedure adddata(const name, s: string; asneeded, whole: Boolean);
var i: LongInt; at: Int64; m: TMember; a: ^TArchive; image: PByte;
begin
  if Copy(s, 1, Length(ARMAG)) = ARMAG then
  begin
    SetLength(archives, Length(archives) + 1);
    a := @archives[High(archives)];
    a^.name := name;
    a^.data := s;
    at := 0;
    i := 0;
    while nextmember(s, at, m) do
    begin
      if i = Length(a^.members) then SetLength(a^.members, i * 2 + 16);
      a^.members[i] := m;
      Inc(i);
    end;
    SetLength(a^.members, i);
    SetLength(a^.taken, i);
    index(a^);
    if whole then for i := 0 to High(a^.members) do take(a^, i)
    else pull(a^);
    Exit;
  end;
  if Copy(s, 1, 8) = '!<thin>'#10 then fail(name + ' is a thin archive, which only names its files');
  { an ELF file stays where it is; s is kept for it }
  SetLength(kept, Length(kept) + 1);
  kept[High(kept)] := s;
  image := PByte(PChar(kept[High(kept)]));
  if (Length(s) >= SizeOf(TElfHeader)) and (Copy(s, 1, 4) = #$7F'ELF') then
  begin
    if PElfHeader(image)^.kind = 3 then addshared(name, image, Length(s), asneeded)
    else addobject(name, image, Length(s));
  end
  else if (s <> '') and (Pos(#0, s) = 0) then script(s, name, asneeded, True)
  else addobject(name, image, Length(s));
end;

procedure addfile(const name: string);
var s: string;
begin
  if not load(name, s) then fail('cannot read ' + name);
  adddata(name, s, False, False);
end;

procedure addfolder(const name: string);
var i: LongInt; full: string;
begin
  full := name;
  if (full <> '') and (full[1] = '=') then full := sysroot + Copy(full, 2, Length(full));
  while (Length(full) > 1) and (full[Length(full)] = '/') do SetLength(full, Length(full) - 1);
  if full = '' then Exit;
  for i := 0 to High(folders) do if folders[i] = full then Exit;
  SetLength(folders, Length(folders) + 1);
  folders[High(folders)] := full;
end;

procedure addlibrary(const name: string; static, asneeded, whole: Boolean);
var i, k, n: LongInt; s, path: string; tries: array[0..1] of string; other: Boolean;
begin
  tries[0] := 'lib' + name + '.so';
  tries[1] := 'lib' + name + '.a';
  if static then tries[0] := '';
  if (name <> '') and (name[1] = ':') then
  begin
    tries[0] := Copy(name, 2, Length(name));
    tries[1] := '';
  end;
  other := False;
  for i := 0 to High(folders) do
    for k := 0 to 1 do
    begin
      if tries[k] = '' then Continue;
      path := folders[i] + '/' + tries[k];
      if not load(path, s) then Continue;
      if not fits(s) then begin other := True; Continue; end;
      { the same archive again is of no use: see completearchives }
      for n := 0 to High(seen) do if seen[n] = path then Exit;
      SetLength(seen, Length(seen) + 1);
      seen[High(seen)] := path;
      adddata(path, s, asneeded, whole);
      Exit;
    end;
  if other then complain('there is a library ' + name + ', but for another processor')
  else complain('there is no library ' + name);
end;

procedure later(const name: string; lib, static, asneeded, whole: Boolean);
var i: LongInt;
begin
  if Assigned(unwelcome) then
    if lib and unwelcome('-l' + name) or not lib and unwelcome(name) then Exit;
  i := Length(inputs);
  SetLength(inputs, i + 1);
  inputs[i].name := name;
  inputs[i].lib := lib;
  inputs[i].static := static;
  inputs[i].asneeded := asneeded;
  inputs[i].whole := whole;
end;

function anyfiles: Boolean;
begin
  Result := Length(inputs) > 0;
end;

procedure readall;
var i: LongInt; s: string;
begin
  i := 0;
  while i <= High(inputs) do
  begin
    { also for what a script in place of a library names }
    onlystatic := inputs[i].static;
    if inputs[i].lib then addlibrary(inputs[i].name, inputs[i].static, inputs[i].asneeded, inputs[i].whole)
    else
    begin
      if not load(inputs[i].name, s) then fail('cannot read ' + inputs[i].name);
      adddata(inputs[i].name, s, inputs[i].asneeded, inputs[i].whole);
    end;
    Inc(i);
  end;
  completearchives;
end;

{ ---- scripts ---- }

{ What Free Pascal writes for GNU's linker, and what stands in place of some
  libraries (libc.so). Of these only the names of files and folders and what
  a library shows are of interest; how to lay out the program is known.
  now: read the files at once }
procedure script(const text, name: string; asneeded, now: Boolean);
var at: LongInt; quoted: Boolean; t: string;

  function next: string;
  var from: LongInt;
  begin
    quoted := False;
    repeat
      while (at <= Length(text)) and (text[at] in [#0..' ']) do Inc(at);
      if Copy(text, at, 2) <> '/*' then Break;
      Inc(at, 2);
      while (at <= Length(text)) and (Copy(text, at, 2) <> '*/') do Inc(at);
      Inc(at, 2);
    until False;
    if at > Length(text) then Exit('');
    from := at;
    if text[at] = '"' then
    begin
      Inc(at);
      while (at <= Length(text)) and (text[at] <> '"') do Inc(at);
      quoted := True;
      Result := Copy(text, from + 1, at - from - 1);
      Inc(at);
      Exit;
    end;
    if text[at] in ['(', ')', '{', '}', ';', ','] then begin Inc(at); Exit(text[from]); end;
    while (at <= Length(text)) and not (text[at] in [#0..' ', '(', ')', '{', '}', ';', ',', '"']) do Inc(at);
    Result := Copy(text, from, at - from);
  end;

  { over what is between brackets, which begins now }
  procedure skip(const first, last: string);
  var depth: LongInt;
  begin
    depth := 0;
    repeat
      t := next;
      if t = '' then begin if quoted then Continue; Exit; end;
      if quoted then Continue;
      if t = first then Inc(depth) else if t = last then Dec(depth);
    until depth <= 0;
  end;

  { the layout is known, but not what is to be thrown away }
  procedure layout;
  var depth, k: LongInt; away: Boolean;
  begin
    depth := 0;
    away := False;
    repeat
      t := next;
      if t = '' then Exit;
      if t = '{' then Inc(depth)
      else if t = '}' then begin Dec(depth); if depth <= 1 then away := False; end
      else if t = '/DISCARD/' then away := True
      else if away and (t[1] = '.') then
      begin
        k := Length(discards);
        SetLength(discards, k + 1);
        discards[k] := t;
      end;
    until depth <= 0;
  end;

  procedure files(optional: Boolean);
  var full: string;
  begin
    if next <> '(' then fail(name + ': there should be a (');
    repeat
      t := next;
      if (t = '') and not quoted then fail(name + ': a ) is missing');
      if not quoted then
      begin
        if t = ')' then Exit;
        if t = ',' then Continue;
        if t = 'AS_NEEDED' then begin files(True); Continue; end;
      end;
      if not quoted and (Copy(t, 1, 2) = '-l') then
      begin
        Delete(t, 1, 2);
        if now then addlibrary(t, onlystatic, optional, False) else later(t, True, onlystatic, optional, False);
        Continue;
      end;
      full := t;
      if now then
      begin
        { a library's script may be that of another system }
        if (sysroot <> '') and (full[1] = '/') then full := sysroot + full;
        if not load(full, t) then
        begin
          if full[1] = '/' then
          begin
            while Pos('/', full) > 0 do Delete(full, 1, Pos('/', full));
          end;
          addlibrary(':' + full, onlystatic, optional, False);
        end
        else adddata(full, t, optional, False);
      end
      else later(full, False, False, optional, False);
    until False;
  end;

  { name (global: a; b; local: c; ); }
  procedure shows;
  var local: Boolean; k: LongInt;
  begin
    local := False;
    repeat
      t := next;
      if (t = '') or (t = '}') then Break;
      if t = ';' then Continue;
      if t = 'global:' then local := False
      else if t = 'local:' then local := True
      else if (t = '*') and local then hides := True
      else if not local then
      begin
        k := Length(visibles);
        SetLength(visibles, k + 1);
        visibles[k] := t;
      end;
    until False;
  end;

begin
  at := 1;
  repeat
    t := next;
    if t = '' then Break;
    case t of
      'INPUT', 'GROUP': files(asneeded);
      'SEARCH_DIR':
        begin
          if next <> '(' then fail(name + ': there should be a (');
          addfolder(next);
          next;
        end;
      'ENTRY':
        begin
          next;
          entry := next;
          next;
        end;
      'EXTERN':
        begin
          next;
          repeat
            t := next;
            if (t = '') or (t = ')') then Break;
            findname(t)^.strong := True;
          until False;
        end;
      'VERSION':
        begin
          next;
          repeat
            t := next;
            if (t = '') or (t = '}') then Break;
            if t = '{' then shows;
          until False;
        end;
      'SECTIONS': layout;
      'MEMORY', 'PHDRS': skip('{', '}');
      'INSERT', ';': while (t <> ';') and (t <> '') do t := next;
      'OUTPUT_FORMAT', 'OUTPUT_ARCH', 'OUTPUT', 'TARGET', 'ASSERT', 'PROVIDE': skip('(', ')');
      { only what a library shows }
      '{': shows;
    else
      if (at <= Length(text)) and (Copy(text, at, 1) <> '') and (next = '{') then shows
      else fail(name + ' is neither an object file nor a script that is understood');
    end;
  until False;
end;

procedure readscript(const name: string);
var s: string;
begin
  if not load(name, s) then fail('cannot read ' + name);
  script(s, name, False, False);
end;

{ ---- what is needed ---- }

procedure want(s: PSection);
begin
  if (s = nil) or s^.wanted then Exit;
  s^.wanted := True;
  s^.visit := visits;
  visits := s;
end;

procedure mark;
var s: PSection; f: PFrame;

  procedure follow(owner: PSection; r: PElfRela; n: LongInt);
  var i: LongInt; y: PSymbol; file_: ^TObj;
  begin
    file_ := @objects[owner^.owner];
    for i := 1 to n do
    begin
      y := file_^.symbols[r^.symbol];
      if y <> nil then
      begin
        if y^.defined then
        begin
          want(y^.section);
          if y^.gone and (owner^.flags and SHF_ALLOC <> 0) and not y^.told and (y^.section = nil) then
          begin
            y^.told := True;
            complain(file_^.name + ': ' + owner^.name + ' needs ' + y^.name + ', which is in a part that was left out');
          end;
          if y^.moves and Assigned(onstart) then onstart(y);
        end
        else if y^.strong and not y^.told and not open then
        begin
          y^.told := True;
          complain(file_^.name + ': nothing defines ' + y^.name);
        end;
        if Assigned(onrelocation) then onrelocation(owner, r, y);
      end;
      Inc(r);
    end;
  end;

begin
  while visits <> nil do
  begin
    s := visits;
    visits := s^.visit;
    if s^.flags and SHF_ALLOC <> 0 then follow(s, s^.rela, s^.nrela);
    f := s^.frames;
    while f <> nil do
    begin
      f^.wanted := True;
      follow(f^.section, f^.rela, f^.nrela);
      if not f^.common^.wanted then
      begin
        f^.common^.wanted := True;
        follow(f^.section, f^.common^.rela, f^.common^.nrela);
      end;
      f := f^.next;
    end;
  end;
end;

{ ---- filling in the addresses ---- }

function address(y: PSymbol): QWord;
begin
  Result := y^.value;
  if y^.section <> nil then Inc(Result, y^.section^.addr);
end;

function present(y: PSymbol): Boolean;
begin
  Result := y^.defined and not y^.gone and (y^.lib = nil) and ((y^.section = nil) or y^.section^.wanted);
end;

procedure toofar(s: PSection; y: PSymbol);
var name: string;
begin
  name := 'something';
  if y <> nil then name := y^.name;
  if name = '' then if y^.section <> nil then name := y^.section^.name;
  if s^.owner >= 0 then name := objects[s^.owner].name + ': ' + name;
  complain(name + ' is out of reach');
end;

procedure patch(kind: LongWord; p: PByte; target, here: Int64; s: PSection; y: PSymbol);
var d: Int64; w: LongWord; scale: LongInt;

  procedure bits(value: Int64; count, shift: LongInt);
  var mask: LongWord;
  begin
    if (value < -(Int64(1) shl (count - 1))) or (value >= Int64(1) shl (count - 1)) then toofar(s, y);
    mask := LongWord((QWord(1) shl count) - 1);
    PLongWord(p)^ := (PLongWord(p)^ and not (mask shl shift)) or ((LongWord(value) and mask) shl shift);
  end;

  { the page of target, as ADRP counts }
  procedure page;
  begin
    d := SarInt64(target, 12) - SarInt64(here, 12);
    if (d < -(1 shl 20)) or (d >= 1 shl 20) then toofar(s, y);
    w := PLongWord(p)^ and $9F00001F;
    PLongWord(p)^ := w or ((LongWord(d) and 3) shl 29) or (((LongWord(SarInt64(d, 2))) and $7FFFF) shl 5);
  end;

  { 16 bits for MOVZ and MOVK; with a sign, MOVZ or MOVN as value demands }
  procedure move16(value: Int64; part: LongInt; signed: Boolean);
  begin
    w := PLongWord(p)^ and $FFE0001F;
    if signed then
    begin
      w := w and not LongWord($60000000);
      if value < 0 then value := not value else w := w or $40000000;
    end;
    PLongWord(p)^ := w or (LongWord((QWord(value) shr (part * 16)) and $FFFF) shl 5);
  end;

begin
  d := target - here;
  if machine = EM_X86_64 then
    case kind of
      0: ;
      1: PInt64(p)^ := target;
      2, 4, 9, 26, 41, 42:
        if (d < Low(LongInt)) or (d > High(LongInt)) then toofar(s, y) else PLongInt(p)^ := d;
      10: if (target < 0) or (target > High(LongWord)) then toofar(s, y) else PLongWord(p)^ := LongWord(target);
      11: if (target < Low(LongInt)) or (target > High(LongInt)) then toofar(s, y) else PLongInt(p)^ := target;
      12: if (target < -32768) or (target > 65535) then toofar(s, y) else PWord(p)^ := Word(target);
      13: if (d < -32768) or (d > 32767) then toofar(s, y) else PWord(p)^ := Word(d);
      14: if (target < -128) or (target > 255) then toofar(s, y) else p^ := Byte(target);
      15: if (d < -128) or (d > 127) then toofar(s, y) else p^ := Byte(d);
      24, 28, 29: PInt64(p)^ := d;
    else complain(objects[s^.owner].name + ': relocation ' + number(kind) + ' is not known to this linker');
    end
  else
    case kind of
      0, 256: ;
      257: PInt64(p)^ := target;
      258: if (target < Low(LongInt)) or (target > High(LongWord)) then toofar(s, y) else PLongWord(p)^ := LongWord(target);
      259: if (target < -32768) or (target > 65535) then toofar(s, y) else PWord(p)^ := Word(target);
      260: PInt64(p)^ := d;
      261, 314: if (d < Low(LongInt)) or (d > High(LongInt)) then toofar(s, y) else PLongInt(p)^ := d;
      262: if (d < -32768) or (d > 32767) then toofar(s, y) else PWord(p)^ := Word(d);
      263, 265, 267:
        begin
          if (kind < 267) and (QWord(target) shr (((kind - 263) div 2 + 1) * 16) <> 0) then toofar(s, y);
          move16(target, (kind - 263) div 2, False);
        end;
      264, 266, 268: move16(target, (kind - 264) div 2, False);
      269: move16(target, 3, False);
      270, 271, 272: move16(target, kind - 270, True);
      273, 280, 309: bits(SarInt64(d, 2), 19, 5);
      274: begin
        if (d < -(1 shl 20)) or (d >= 1 shl 20) then toofar(s, y);
        w := PLongWord(p)^ and $9F00001F;
        PLongWord(p)^ := w or ((LongWord(d) and 3) shl 29) or ((LongWord(SarInt64(d, 2)) and $7FFFF) shl 5);
      end;
      275, 276, 311: page;
      277: PLongWord(p)^ := (PLongWord(p)^ and $FFC003FF) or ((LongWord(target) and $FFF) shl 10);
      278, 284, 285, 286, 299, 312:
        begin
          case kind of
            278: scale := 0;
            284: scale := 1;
            285: scale := 2;
            299: scale := 4;
          else scale := 3;
          end;
          if target and ((1 shl scale) - 1) <> 0 then complain(objects[s^.owner].name + ': an address is not a multiple of ' + number(1 shl scale));
          PLongWord(p)^ := (PLongWord(p)^ and $FFC003FF) or (((LongWord(target) and $FFF) shr scale) shl 10);
        end;
      279: bits(SarInt64(d, 2), 14, 5);
      282, 283: bits(SarInt64(d, 2), 26, 0);
      287, 289, 291: move16(d, (kind - 287) div 2, True);
      288, 290, 292: move16(d, (kind - 288) div 2, False);
      293: move16(d, 3, True);
    else complain(objects[s^.owner].name + ': relocation ' + number(kind) + ' is not known to this linker');
    end;
end;

{ ---- names, for people and debuggers ---- }

procedure sortsymbols(var list: TSymbols);
var other: TSymbols; keys, otherkeys: array of QWord; n, width, a, b, c, middle, stop: LongInt;
begin
  { by merging, so that those at the same address stay as they are }
  n := Length(list);
  other := nil;
  keys := nil;
  otherkeys := nil;
  SetLength(other, n);
  SetLength(keys, n);
  SetLength(otherkeys, n);
  for a := 0 to n - 1 do keys[a] := address(list[a]);
  width := 1;
  while width < n do
  begin
    c := 0;
    while c < n do
    begin
      a := c;
      middle := c + width;
      if middle > n then middle := n;
      b := middle;
      stop := c + 2 * width;
      if stop > n then stop := n;
      while c < stop do
      begin
        if (b >= stop) or ((a < middle) and (keys[a] <= keys[b])) then
        begin other[c] := list[a]; otherkeys[c] := keys[a]; Inc(a); end
        else
        begin other[c] := list[b]; otherkeys[c] := keys[b]; Inc(b); end;
        Inc(c);
      end;
    end;
    for a := 0 to n - 1 do begin list[a] := other[a]; keys[a] := otherkeys[a]; end;
    width := width * 2;
  end;
end;

function placed: TSymbols;
var y: PSymbol; i, n: LongInt;
begin
  Result := nil;
  n := 0;
  for i := 0 to High(buckets) do
  begin
    y := buckets[i];
    while y <> nil do
    begin
      if present(y) then
      begin
        if n = Length(Result) then SetLength(Result, n * 2 + 1024);
        Result[n] := y;
        Inc(n);
      end;
      y := y^.next;
    end;
  end;
  SetLength(Result, n);
  sortsymbols(Result);
end;

procedure writemap;
var list: TSymbols; i: LongInt; f: Text;
begin
  list := placed;
  Assign(f, mapfile);
  {$I-}
  Rewrite(f);
  for i := 0 to High(list) do WriteLn(f, HexStr(address(list[i]), 8), ' ', list[i]^.name);
  Close(f);
  {$I+}
  if IOResult <> 0 then fail('cannot write ' + mapfile);
end;

procedure save(const pieces: array of Pointer; const sizes: array of Int64);
{$ifdef UNIX}
var f, i: LongInt; left_, n: Int64; p: PByte;
begin
  fpUnlink(output);             { the old one may be running }
  f := fpOpen(output, O_WRONLY or O_CREAT or O_TRUNC, 493);
  if f < 0 then fail('cannot write ' + output);
  for i := 0 to High(pieces) do
  begin
    p := pieces[i];
    left_ := sizes[i];
    while left_ > 0 do
    begin
      n := 1 shl 30;
      if left_ < n then n := left_;
      n := fpWrite(f, p^, n);
      if n <= 0 then begin fpClose(f); fail('cannot write ' + output); end;
      Inc(p, n);
      Dec(left_, n);
    end;
  end;
  if fpClose(f) <> 0 then fail('cannot write ' + output);
  fpChmod(output, 493);         { rwxr-xr-x }
end;
{$else}
var f: File; i, mode: LongInt; left_, n: Int64; p: PByte;
begin
  Assign(f, output);
  mode := FileMode;
  {$I-}
  Erase(f);                     { the old one may be running }
  if IOResult <> 0 then ;
  FileMode := 2;
  Rewrite(f, 1);
  FileMode := mode;
  if IOResult <> 0 then fail('cannot write ' + output);
  for i := 0 to High(pieces) do
  begin
    p := pieces[i];
    left_ := sizes[i];
    while left_ > 0 do
    begin
      n := 1 shl 30;
      if left_ < n then n := left_;
      BlockWrite(f, p^, n);
      if IOResult <> 0 then fail('cannot write ' + output);
      Inc(p, n);
      Dec(left_, n);
    end;
  end;
  Close(f);
  {$I+}
  if IOResult <> 0 then fail('cannot write ' + output);
  {$ifndef WINDOWS} chmod(output, 493); {$endif}     { rwxr-xr-x }
end;
{$endif}

end.

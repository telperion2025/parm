{ objfile.pas - an object file in the making: sections with their bytes,
  symbols, and what depends on them. It is what an assembler fills, whether
  its input is text (asmtext) or the lists of a compiler, and in the end it
  becomes a file for the linker: 64-bit ELF, as Linux and Gioconda have
  it, or Mach-O, as macOS does.

  Everything is given once, in order: whatever depends on a symbol is noted
  in a list of fixups and settled at the end, when all symbols are known,
  here where that can be done and otherwise by a relocation for the linker.

  Kinds of fixups are the numbers that ELF has for relocations. For Mach-O,
  which this unit knows for ARM only, they are translated.

  A linker for macOS may move or leave out everything that is between one
  symbol and the next, an atom, if the file says that it can (subsections).
  So distances between atoms are for the linker, even within a section.

  Copyright (c) 2026 Andrew Christison. MIT licence (see LICENSE). }
unit objfile;

{$mode objfpc}{$H+}{$R-}{$Q-}

interface

const
  EM_X86_64 = 62; EM_AARCH64 = 183;

  SHF_WRITE = 1; SHF_ALLOC = 2; SHF_EXEC = 4; SHF_TLS = $400;
  SHT_PROGBITS = 1; SHT_SYMTAB = 2; SHT_STRTAB = 3; SHT_RELA = 4; SHT_NOBITS = 8;
  SHT_NOTE = 7; SHT_INIT_ARRAY = 14; SHT_FINI_ARRAY = 15; SHT_PREINIT_ARRAY = 16;

  { Mach-O: types of sections, and attributes }
  S_REGULAR = 0; S_ZEROFILL = 1; S_CSTRING_LITERALS = 2; S_4BYTE_LITERALS = 3; S_8BYTE_LITERALS = 4;
  S_LITERAL_POINTERS = 5; S_NON_LAZY_SYMBOL_POINTERS = 6; S_LAZY_SYMBOL_POINTERS = 7; S_SYMBOL_STUBS = 8;
  S_MOD_INIT_FUNC_POINTERS = 9; S_MOD_TERM_FUNC_POINTERS = 10; S_COALESCED = 11; S_INTERPOSING = 13;
  S_16BYTE_LITERALS = 14; S_THREAD_LOCAL_REGULAR = 17; S_THREAD_LOCAL_ZEROFILL = 18; S_THREAD_LOCAL_VARIABLES = 19;
  S_THREAD_LOCAL_VARIABLE_POINTERS = 20; S_THREAD_LOCAL_INIT_FUNCTION_POINTERS = 21;
  S_ATTR_PURE_INSTRUCTIONS = $80000000; S_ATTR_NO_TOC = $40000000; S_ATTR_STRIP_STATIC_SYMS = $20000000;
  S_ATTR_NO_DEAD_STRIP = $10000000; S_ATTR_LIVE_SUPPORT = $08000000; S_ATTR_SELF_MODIFYING_CODE = $04000000;
  S_ATTR_DEBUG = $02000000; S_ATTR_SOME_INSTRUCTIONS = $00000400;

  { for whom a Mach-O file is }
  PLATFORM_MACOS = 1; PLATFORM_IOS = 2; PLATFORM_IOSSIMULATOR = 7;
  { the others that .build_version can name }
  PLATFORMS: array[0..12] of record name: string[17]; number: LongInt; end = (
    (name: 'macos'; number: PLATFORM_MACOS), (name: 'ios'; number: PLATFORM_IOS), (name: 'tvos'; number: 3),
    (name: 'watchos'; number: 4), (name: 'bridgeos'; number: 5), (name: 'maccatalyst'; number: 6),
    (name: 'iossimulator'; number: PLATFORM_IOSSIMULATOR), (name: 'tvossimulator'; number: 8),
    (name: 'watchossimulator'; number: 9), (name: 'driverkit'; number: 10), (name: 'xros'; number: 11),
    (name: 'xrsimulator'; number: 12), (name: 'xrossimulator'; number: 12));

type
  TFormat = (ELF, MACHO);

  { a stretch of memory that grows }
  TBuffer = object
    data: PByte;
    size, room: LongInt;
    procedure need(n: LongInt);
    procedure add(const what; n: LongInt);
    procedure zero(n: LongInt);
    procedure number(v: Int64; n: LongInt);
    procedure text(const s: string);
    procedure free;
  end;

  PSymbol = ^TSymbol;
  PSection = ^TSection;
  TSection = record
    name, segment: string;      { the segment is for Mach-O }
    kind, flags: LongWord;      { as in ELF; code has SHF_EXEC in both }
    attributes: LongWord;       { of Mach-O: the type, and others }
    align: LongInt;
    size: Int64;
    body, rela: TBuffer;
    index: LongInt;
    address: Int64;             { Mach-O }
    atom: PSymbol;              { the last symbol in here that the linker sees }
    unsure: LongInt;            { one more than where the first number is whose length is not
                                  known yet, see leb; 0: there is none }
    next, same: PSection;       { same: with the same hash }
  end;

  TSymbol = record
    name: PChar;
    section: PSection;          { nil: undefined, or a plain number }
    value, size: Int64;
    defined, global, weak, common, used: Boolean;
    hidden: Boolean;            { not for others than this program }
    kept: Boolean;              { even if nobody uses it }
    secret: Boolean;            { .local said that no other file is to see it }
    itself: Boolean;            { relocations have to name it, not its section }
    description: LongWord;      { what .desc says of it (Mach-O) }
    temporary: Boolean;         { a label that is of no use to the linker }
    kind: Byte;
    index: LongInt;
    alias, minus: PSymbol;      { .set to another one, or a distance }
    atom: PSymbol;              { which it is in, or itself }
    next: PSymbol;              { with the same hash }
    order: PSymbol;             { in the order they came }
  end;

  { symbol - minus + add }
  TExpression = record
    symbol, minus: PSymbol;
    add: Int64;
    fixed: Boolean;             { a distance that nobody will change }
  end;

  TFixup = record
    section: PSection;
    atom: PSymbol;
    offset, kind: LongInt;
    value: TExpression;
    line: LongInt;              { for messages }
  end;

  { a LEB128 number that depends on what comes later. Until the end it is one
    byte long }
  TLeb = record
    section: PSection;
    offset, size: LongInt;
    ahead: LongInt;             { how much longer those before it in this section are }
    value: TExpression;
    signed: Boolean;
    line: LongInt;
  end;

  { numbers amid the code, for programs that show it }
  TRegion = record
    section: PSection;
    offset, size: LongInt;
    kind: Word;                 { 1 data, 2 to 4 a table of 8, 16 or 32 bits }
  end;

  { the slots of a section of pointers that the linker fills }
  TIndirect = record
    section: PSection;
    symbol: PSymbol;
  end;

  TComplaint = procedure(const s: string; line: LongInt);
  TIdle = procedure(n: LongInt);
  TDistance = function(kind: LongInt; at: PByte; d: Int64): Boolean;

  TObjectFile = class
  private
    buckets: array[0..8191] of PSymbol;
    places: array[0..1023] of PSection;
    lebs: array of TLeb;
    nlebs: LongInt;
    fixups: array of TFixup;
    nfixups: LongInt;
    regions: array of TRegion;
    indirects: array of TIndirect;
    procedure resolve(var e: TExpression; how: LongInt);
    function moved(s: PSection; at: Int64): Int64;
    procedure stretch;
    procedure settleelf;
    procedure settlemacho;
    function addressof(y: PSymbol): Int64;
    procedure place;
    procedure writeelf;
    procedure writemacho;
  public
    format: TFormat;
    machine: LongInt;
    subsections: Boolean;
    platform, minimum, sdk: LongInt;    { versions: $000B0000 is 11.0 }
    sections, lastsection, current, previous: PSection;
    sectioncount: LongInt;
    symbols, lastsymbol: PSymbol;
    line: LongInt;                      { where the input is, for messages }
    complain: TComplaint;
    { the processor's: relocations to 1, 2, 4 and 8 bytes, and relative ones;
      n bytes that do nothing; put a distance into an instruction, False if
      this kind has none }
    absolute8, absolute16, absolute32, absolute64, relative32, relative64: LongInt;
    idle: TIdle;
    distance: TDistance;
    output: TBuffer;                    { the file }
    constructor create(aformat: TFormat; amachine: LongInt);
    destructor destroy; override;
    procedure error(const s: string);

    { ---- where things go ---- }
    { to the section with this name, a new one if there is none. ELF:
      flags -1 and kind 0 for what is usual for this name }
    procedure enter(const name: string; flags: LongInt; kind: LongInt);
    procedure entermacho(const segment, name: string; attributes: LongWord);
    { the same with a directive of Apple's assembler: .const, or .section
      segment, name, type, attributes. False if it is none of those }
    function directive(const s: string): Boolean;
    procedure emit(v: Int64; n: LongInt);
    procedure bytes(const what; n: LongInt);
    { an instruction of 32 bits }
    procedure code(w: LongWord);
    { n bytes with this value }
    procedure space(n: Int64; value: Byte);
    { up to a multiple of n. With fill 0 to 255 instead of what is usual; not
      at all if that takes more than most bytes, unless most is 0 }
    procedure align(n: LongInt; fill: LongInt = -1; most: LongInt = 0);
    procedure fix(kind: LongInt; const value: TExpression; ahead: LongInt = 0);
    { a number of as many bytes as it needs, .uleb128 and .sleb128 }
    procedure leb(value: TExpression; signed: Boolean);
    procedure region(kind: Word);
    procedure endregion;
    procedure indirect(y: PSymbol);

    { ---- symbols ---- }
    function lookup(name: PChar; len: LongInt): PSymbol;
    function lookup(const s: string): PSymbol;
    procedure define(y: PSymbol);
    { make y another name for e: a number, a place, or a distance }
    procedure assign(y: PSymbol; const e: TExpression);
    { room for something that begins as zeros, in another section }
    procedure reserve(y: PSymbol; const segment, name: string; size: Int64; alignment: LongInt);
    { make a number of e now if that can be done }
    procedure settle(var e: TExpression);

    { settle all fixups and build the file in output; not after an error }
    procedure finish;
  end;

function isnumber(const e: TExpression): Boolean;

implementation

uses Strings;

{ ---- buffers ---- }

procedure TBuffer.need(n: LongInt);
begin
  if size + n <= room then Exit;
  room := (size + n) * 2 + 32;
  ReallocMem(data, room);
end;

procedure TBuffer.add(const what; n: LongInt);
begin
  need(n);
  Move(what, data[size], n);
  Inc(size, n);
end;

procedure TBuffer.zero(n: LongInt);
begin
  need(n);
  FillChar(data[size], n, 0);
  Inc(size, n);
end;

{ the low n bytes of v }
procedure TBuffer.number(v: Int64; n: LongInt);
begin
  need(8);
  PInt64(data + size)^ := v;
  Inc(size, n);
end;

procedure TBuffer.text(const s: string);
begin
  add(PChar(s)^, Length(s) + 1);
end;

procedure TBuffer.free;
begin
  if data <> nil then FreeMem(data);
  data := nil;
  size := 0;
  room := 0;
end;

{ ---- the file as a whole ---- }

constructor TObjectFile.create(aformat: TFormat; amachine: LongInt);
begin
  inherited create;
  format := aformat;
  machine := amachine;
  platform := PLATFORM_MACOS;
  minimum := $000B0000;
end;

destructor TObjectFile.destroy;
var s, t: PSection; y, z: PSymbol;
begin
  s := sections;
  while s <> nil do
  begin
    t := s^.next;
    s^.body.free;
    s^.rela.free;
    Dispose(s);
    s := t;
  end;
  y := symbols;
  while y <> nil do
  begin
    z := y^.order;
    FreeMem(y);
    y := z;
  end;
  output.free;
  inherited destroy;
end;

procedure TObjectFile.error(const s: string);
begin
  complain(s, line);
end;

{ ---- sections ---- }

procedure TObjectFile.enter(const name: string; flags: LongInt; kind: LongInt);
var s: PSection; h: LongWord; i: LongInt;
begin
  previous := current;
  { a compiler may give every procedure a section }
  h := 5381;
  for i := 1 to Length(name) do h := h * 33 + Ord(name[i]);
  h := (h xor (h shr 15)) and High(places);
  s := places[h];
  while (s <> nil) and (s^.name <> name) do s := s^.same;
  if s = nil then
  begin
    New(s);
    FillChar(s^, SizeOf(TSection), 0);
    s^.name := name;
    s^.align := 1;
    if flags < 0 then
    begin
      { the usual ones need not say what they are }
      flags := 0;
      if (Pos('.text', name) = 1) or (name = '.init') or (name = '.fini') then flags := SHF_ALLOC or SHF_EXEC
      else if Pos('.rodata', name) = 1 then flags := SHF_ALLOC
      else if (Pos('.data', name) = 1) or (Pos('.bss', name) = 1) or
        (Pos('.init_array', name) = 1) or (Pos('.fini_array', name) = 1) then flags := SHF_ALLOC or SHF_WRITE
      else if (Pos('.tdata', name) = 1) or (Pos('.tbss', name) = 1) then flags := SHF_ALLOC or SHF_WRITE or SHF_TLS;
    end;
    if kind = 0 then
      if (Pos('.bss', name) = 1) or (Pos('.tbss', name) = 1) then kind := SHT_NOBITS
      else if Pos('.init_array', name) = 1 then kind := SHT_INIT_ARRAY
      else if Pos('.fini_array', name) = 1 then kind := SHT_FINI_ARRAY
      else kind := SHT_PROGBITS;
    s^.flags := flags;
    s^.kind := kind;
    s^.same := places[h];
    places[h] := s;
    if lastsection = nil then sections := s else lastsection^.next := s;
    lastsection := s;
  end;
  current := s;
end;

procedure TObjectFile.entermacho(const segment, name: string; attributes: LongWord);
var s: PSection; number: string[11];
begin
  previous := current;
  s := sections;
  while (s <> nil) and ((s^.name <> name) or (s^.segment <> segment)) do s := s^.next;
  if s = nil then
  begin
    New(s);
    FillChar(s^, SizeOf(TSection), 0);
    s^.name := name;
    s^.segment := segment;
    s^.align := 1;
    s^.attributes := attributes;
    s^.kind := SHT_PROGBITS;
    if attributes and 255 in [S_ZEROFILL, S_THREAD_LOCAL_ZEROFILL] then s^.kind := SHT_NOBITS;
    if attributes and S_ATTR_PURE_INSTRUCTIONS <> 0 then s^.flags := SHF_EXEC;
    if lastsection = nil then sections := s else lastsection^.next := s;
    lastsection := s;
    current := s;
    if (attributes and S_ATTR_DEBUG = 0) or (segment = '__LD') then
    begin
      { something for the linker to hold on to, even if nothing here has a name }
      Str(sectioncount, number);
      Inc(sectioncount);
      define(lookup('ltmp' + number));
    end;
  end;
  current := s;
end;

function TObjectFile.directive(const s: string): Boolean;
const
  TYPES: array[0..21] of string[35] = ('regular', 'zerofill', 'cstring_literals', '4byte_literals', '8byte_literals',
    'literal_pointers', 'non_lazy_symbol_pointers', 'lazy_symbol_pointers', 'symbol_stubs', 'mod_init_funcs', 'mod_term_funcs',
    'coalesced', '', 'interposing', '16byte_literals', '', '', 'thread_local_regular', 'thread_local_zerofill',
    'thread_local_variables', 'thread_local_variable_pointers', 'thread_local_init_function_pointers');
  ATTRIBUTES: array[0..8] of record name: string[19]; value: LongWord; end = (
    (name: 'none'; value: 0),
    (name: 'pure_instructions'; value: S_ATTR_PURE_INSTRUCTIONS),
    (name: 'some_instructions'; value: S_ATTR_SOME_INSTRUCTIONS),
    (name: 'no_toc'; value: S_ATTR_NO_TOC),
    (name: 'strip_static_syms'; value: S_ATTR_STRIP_STATIC_SYMS),
    (name: 'no_dead_strip'; value: S_ATTR_NO_DEAD_STRIP),
    (name: 'live_support'; value: S_ATTR_LIVE_SUPPORT),
    (name: 'self_modifying_code'; value: S_ATTR_SELF_MODIFYING_CODE),
    (name: 'debug'; value: S_ATTR_DEBUG));
  { what these are does not have to be said, and cannot be changed }
  KNOWN: array[0..14] of record name: string[23]; value: LongWord; end = (
    (name: '__TEXT,__text'; value: S_ATTR_PURE_INSTRUCTIONS),
    (name: '__TEXT,__cstring'; value: S_CSTRING_LITERALS),
    (name: '__TEXT,__literal4'; value: S_4BYTE_LITERALS),
    (name: '__TEXT,__literal8'; value: S_8BYTE_LITERALS),
    (name: '__TEXT,__literal16'; value: S_16BYTE_LITERALS),
    (name: '__TEXT,__eh_frame'; value: S_COALESCED or S_ATTR_NO_TOC or S_ATTR_STRIP_STATIC_SYMS or S_ATTR_LIVE_SUPPORT),
    (name: '__DATA,__bss'; value: S_ZEROFILL),
    (name: '__DATA,__common'; value: S_ZEROFILL),
    (name: '__DATA,__thread_bss'; value: S_THREAD_LOCAL_ZEROFILL),
    (name: '__DATA,__thread_data'; value: S_THREAD_LOCAL_REGULAR),
    (name: '__DATA,__thread_vars'; value: S_THREAD_LOCAL_VARIABLES),
    (name: '__DATA,__thread_init'; value: S_THREAD_LOCAL_INIT_FUNCTION_POINTERS),
    (name: '__DATA,__thread_ptr'; value: S_THREAD_LOCAL_VARIABLE_POINTERS),
    (name: '__DATA,__la_symbol_ptr'; value: S_LAZY_SYMBOL_POINTERS),
    (name: '__DATA,__nl_symbol_ptr'; value: S_NON_LAZY_SYMBOL_POINTERS));
var at: LongInt; segment, name, t: string; flags: LongWord; i: LongInt; found: Boolean;

  function piece: string;
  var i: LongInt;
  begin
    while (at <= Length(s)) and (s[at] in [' ', #9]) do Inc(at);
    i := at;
    while (i <= Length(s)) and not (s[i] in [',', '+']) do Inc(i);
    Result := Copy(s, at, i - at);
    while (Result <> '') and (Result[Length(Result)] in [' ', #9]) do SetLength(Result, Length(Result) - 1);
    at := i + 1;
  end;

begin
  Result := True;
  case s of
    '.text': entermacho('__TEXT', '__text', S_ATTR_PURE_INSTRUCTIONS);
    '.data': entermacho('__DATA', '__data', 0);
    '.bss': entermacho('__DATA', '__bss', S_ZEROFILL);
    '.const': entermacho('__TEXT', '__const', 0);
    '.const_data': entermacho('__DATA', '__const', 0);
    '.cstring': entermacho('__TEXT', '__cstring', S_CSTRING_LITERALS);
    '.literal4': entermacho('__TEXT', '__literal4', S_4BYTE_LITERALS);
    '.literal8': entermacho('__TEXT', '__literal8', S_8BYTE_LITERALS);
    '.literal16': entermacho('__TEXT', '__literal16', S_16BYTE_LITERALS);
    '.mod_init_func': entermacho('__DATA', '__mod_init_func', S_MOD_INIT_FUNC_POINTERS);
    '.mod_term_func': entermacho('__DATA', '__mod_term_func', S_MOD_TERM_FUNC_POINTERS);
    '.non_lazy_symbol_pointer': entermacho('__DATA', '__nl_symbol_ptr', S_NON_LAZY_SYMBOL_POINTERS);
  else
    if Copy(s, 1, 9) <> '.section ' then Exit(False);
    at := 10;
    segment := piece;
    name := piece;
    if (segment = '') or (name = '') then Exit(False);
    flags := 0;
    t := piece;
    if t <> '' then
    begin
      found := False;
      for i := 0 to High(TYPES) do if TYPES[i] = t then begin flags := flags or LongWord(i); found := True; end;
      if not found then error('unknown type of section ' + t);
      { the attributes; a number behind them is the size of a stub }
      t := piece;
      while t <> '' do
      begin
        found := t[1] in ['0'..'9'];
        for i := 0 to High(ATTRIBUTES) do if ATTRIBUTES[i].name = t then begin flags := flags or ATTRIBUTES[i].value; found := True; end;
        if not found then error('unknown attribute ' + t);
        t := piece;
      end;
    end;
    for i := 0 to High(KNOWN) do if KNOWN[i].name = segment + ',' + name then flags := KNOWN[i].value;
    if (segment = '__DWARF') and ((Pos('__debug_', name) = 1) or (Pos('__apple_', name) = 1)) or
      (segment + name = '__LD__compact_unwind') then flags := S_ATTR_DEBUG;
    entermacho(segment, name, flags);
  end;
end;

procedure TObjectFile.emit(v: Int64; n: LongInt);
begin
  if current^.kind = SHT_NOBITS then
  begin
    if v <> 0 then error('only zeros can be in ' + current^.name);
  end
  else current^.body.number(v, n);
  Inc(current^.size, n);
end;

procedure TObjectFile.bytes(const what; n: LongInt);
begin
  if current^.kind = SHT_NOBITS then begin error('only zeros can be in ' + current^.name); Exit; end;
  current^.body.add(what, n);
  Inc(current^.size, n);
end;

procedure TObjectFile.code(w: LongWord);
begin
  if (current^.size and 3) <> 0 then error('an instruction must begin at a multiple of 4');
  if current^.kind = SHT_NOBITS then begin error('only zeros can be in ' + current^.name); Exit; end;
  if current^.align < 4 then current^.align := 4;
  current^.attributes := current^.attributes or S_ATTR_SOME_INSTRUCTIONS;
  current^.body.number(w, 4);
  Inc(current^.size, 4);
end;

procedure TObjectFile.space(n: Int64; value: Byte);
begin
  if n <= 0 then Exit;
  if current^.kind <> SHT_NOBITS then
  begin
    if current^.size + n > MaxInt div 4 then begin error('this is too much for one file'); Exit; end;
    current^.body.zero(n);
    if value <> 0 then FillChar(current^.body.data[current^.size], n, value);
  end;
  Inc(current^.size, n);
end;

procedure TObjectFile.align(n, fill, most: LongInt);
var gap: LongInt;
begin
  if n < 1 then Exit;
  if (n and (n - 1)) <> 0 then
  begin
    error('an alignment must be a power of 2');
    Exit;
  end;
  if n > current^.align then current^.align := n;
  gap := -current^.size and (n - 1);
  if (current^.unsure > 0) and (n > 1) then begin error('nothing can be aligned after a number of unknown length'); Exit; end;
  if (most > 0) and (gap > most) then Exit;
  if fill >= 0 then space(gap, fill and 255)
  else if (current^.flags and SHF_EXEC) <> 0 then idle(gap) else space(gap, 0);
end;

procedure TObjectFile.region(kind: Word);
begin
  SetLength(regions, Length(regions) + 1);
  regions[High(regions)].section := current;
  regions[High(regions)].offset := current^.size;
  regions[High(regions)].size := -1;
  regions[High(regions)].kind := kind;
end;

procedure TObjectFile.endregion;
begin
  if (regions = nil) or (regions[High(regions)].size >= 0) or (regions[High(regions)].section <> current) then
  begin
    error('no region of data has begun here');
    Exit;
  end;
  regions[High(regions)].size := current^.size - regions[High(regions)].offset;
end;

procedure TObjectFile.indirect(y: PSymbol);
begin
  y^.used := True;
  SetLength(indirects, Length(indirects) + 1);
  indirects[High(indirects)].section := current;
  indirects[High(indirects)].symbol := y;
end;

{ ---- symbols ---- }

function TObjectFile.lookup(name: PChar; len: LongInt): PSymbol;
var h: LongWord; i: LongInt;
begin
  h := 5381;
  for i := 0 to len - 1 do h := h * 33 + Ord(name[i]);
  h := (h xor (h shr 15)) and High(buckets);
  Result := buckets[h];
  while Result <> nil do
  begin
    if (CompareByte(Result^.name^, name^, len) = 0) and (Result^.name[len] = #0) then Exit;
    Result := Result^.next;
  end;
  { the name stands behind the record }
  GetMem(Result, SizeOf(TSymbol) + len + 1);
  FillChar(Result^, SizeOf(TSymbol), 0);
  Result^.name := PChar(Result) + SizeOf(TSymbol);
  Move(name^, Result^.name^, len);
  Result^.name[len] := #0;
  if format = ELF then Result^.temporary := (name[0] = '.') and (Result^.name[1] = 'L')
  else Result^.temporary := name[0] = 'L';
  Result^.next := buckets[h];
  buckets[h] := Result;
  if lastsymbol = nil then symbols := Result else lastsymbol^.order := Result;
  lastsymbol := Result;
end;

function TObjectFile.lookup(const s: string): PSymbol;
begin
  Result := lookup(PChar(s), Length(s));
end;

procedure TObjectFile.define(y: PSymbol);
begin
  if y^.defined then
  begin
    error('symbol ''' + y^.name + ''' is already defined');
    Exit;
  end;
  y^.defined := True;
  y^.section := current;
  y^.value := current^.size;
  if not y^.temporary then current^.atom := y;
  y^.atom := current^.atom;
end;

procedure TObjectFile.assign(y: PSymbol; const e: TExpression);
begin
  { another .set may change it, but not if it is a place }
  if y^.defined and (y^.section <> nil) then
  begin
    error('symbol ''' + y^.name + ''' is already defined');
    Exit;
  end;
  y^.defined := True;
  y^.alias := e.symbol;
  y^.minus := e.minus;
  y^.section := nil;
  y^.value := e.add;
end;

procedure TObjectFile.reserve(y: PSymbol; const segment, name: string; size: Int64; alignment: LongInt);
var back, before: PSection;
begin
  back := current;
  before := previous;
  if format = ELF then enter(name, -1, 0) else entermacho(segment, name, S_ZEROFILL);
  align(alignment);
  define(y);
  space(size, 0);
  current := back;
  previous := before;
end;

{ ---- fixups ---- }

function isnumber(const e: TExpression): Boolean;
begin
  Result := (e.symbol = nil) and (e.minus = nil);
end;

procedure TObjectFile.settle(var e: TExpression);

  { nothing before it will get longer }
  function certain(y: PSymbol): Boolean;
  begin
    Result := (y^.section = nil) or (y^.section^.unsure = 0) or (y^.value < y^.section^.unsure);
  end;

begin
  if (e.symbol <> nil) and (e.minus <> nil) and e.symbol^.defined and e.minus^.defined and
     (e.symbol^.section = e.minus^.section) and (e.symbol^.alias = nil) and (e.minus^.alias = nil) and
     (e.symbol^.minus = nil) and (e.minus^.minus = nil) and certain(e.symbol) and certain(e.minus) and
     ((format = ELF) or e.fixed or (e.symbol^.atom = e.minus^.atom)) then
  begin
    Inc(e.add, e.symbol^.value - e.minus^.value);
    e.symbol := nil;
    e.minus := nil;
  end;
end;

procedure TObjectFile.fix(kind: LongInt; const value: TExpression; ahead: LongInt);
begin
  if current^.kind = SHT_NOBITS then begin error('only zeros can be in ' + current^.name); Exit; end;
  if nfixups = Length(fixups) then SetLength(fixups, nfixups * 2 + 256);
  with fixups[nfixups] do
  begin
    section := current;
    atom := current^.atom;
    offset := current^.size + ahead;
  end;
  fixups[nfixups].kind := kind;
  fixups[nfixups].value := value;
  fixups[nfixups].line := line;
  Inc(nfixups);
end;

{ follow .set; how says how deep we are }
procedure TObjectFile.resolve(var e: TExpression; how: LongInt);
var y: PSymbol;
begin
  if how > 50 then begin error('a symbol that is set to itself'); Exit; end;
  y := e.symbol;
  if (y <> nil) and y^.defined and (y^.section = nil) then
  begin
    Inc(e.add, y^.value);
    e.symbol := y^.alias;
    if y^.minus <> nil then
    begin
      if e.minus <> nil then error('this is too hard to work out');
      e.minus := y^.minus;
      e.fixed := True;
    end;
    resolve(e, how + 1);
  end;
  y := e.minus;
  if (y <> nil) and y^.defined and (y^.section = nil) then
  begin
    Dec(e.add, y^.value);
    if y^.minus <> nil then error('this is too hard to work out');
    e.minus := y^.alias;
    resolve(e, how + 1);
  end;
end;

{ ---- numbers of any length ---- }

{ how many bytes v needs }
function lebsize(v: Int64; signed: Boolean): LongInt;
begin
  Result := 1;
  if signed then
    while (v < -64) or (v > 63) do begin v := SarInt64(v, 7); Inc(Result); end
  else
    while QWord(v) > 127 do begin v := Int64(QWord(v) shr 7); Inc(Result); end;
end;

{ write it with n bytes, which can be more than that }
procedure writeleb(at: PByte; v: Int64; signed: Boolean; n: LongInt);
var i: LongInt;
begin
  for i := 1 to n do
  begin
    at^ := v and $7F;
    if i < n then at^ := at^ or $80;
    Inc(at);
    if signed then v := SarInt64(v, 7) else v := Int64(QWord(v) shr 7);
  end;
end;

procedure TObjectFile.leb(value: TExpression; signed: Boolean);
var n: LongInt; b: array[0..15] of Byte;
begin
  settle(value);
  if isnumber(value) then
  begin
    n := lebsize(value.add, signed);
    writeleb(@b, value.add, signed, n);
    bytes(b, n);
    Exit;
  end;
  if nlebs = Length(lebs) then SetLength(lebs, nlebs * 2 + 16);
  lebs[nlebs].section := current;
  lebs[nlebs].offset := current^.size;
  lebs[nlebs].size := 1;
  lebs[nlebs].ahead := 0;
  lebs[nlebs].value := value;
  lebs[nlebs].signed := signed;
  lebs[nlebs].line := line;
  Inc(nlebs);
  if current^.unsure = 0 then current^.unsure := current^.size + 1;
  emit(0, 1);
end;

{ where a place in s will be when those numbers have their lengths. lebs is
  by section here, and within one by offset }
function TObjectFile.moved(s: PSection; at: Int64): Int64;
var a, b, m: LongInt;
begin
  Result := at;
  if s^.unsure = 0 then Exit;
  { the last one before it }
  a := 0;
  b := nlebs;
  while a < b do
  begin
    m := (a + b) div 2;
    if (lebs[m].section^.index < s^.index) or (lebs[m].section = s) and (lebs[m].offset < at) then a := m + 1 else b := m;
  end;
  if (a > 0) and (lebs[a - 1].section = s) then Inc(Result, lebs[a - 1].ahead + lebs[a - 1].size - 1);
end;

{ find the lengths, and make room }
procedure TObjectFile.stretch;
var i, k, n, from: LongInt; again: Boolean; s: PSection; y: PSymbol; body: TBuffer; sorted: array of TLeb;

  function value(var l: TLeb): Int64;
  begin
    Result := l.value.add;
    if l.value.symbol = nil then Exit;
    Inc(Result, moved(l.value.symbol^.section, l.value.symbol^.value) -
      moved(l.value.minus^.section, l.value.minus^.value));
  end;

begin
  if nlebs = 0 then Exit;
  k := 0;
  s := sections;
  sorted := nil;
  SetLength(sorted, nlebs);
  while s <> nil do
  begin
    Inc(k);
    s^.index := k;
    s := s^.next;
  end;
  { usually they are all in one section and it is done at once }
  n := 0;
  s := sections;
  while s <> nil do
  begin
    if s^.unsure > 0 then
      for i := 0 to nlebs - 1 do if lebs[i].section = s then begin sorted[n] := lebs[i]; Inc(n); end;
    s := s^.next;
  end;
  lebs := sorted;
  for i := 0 to nlebs - 1 do
  begin
    line := lebs[i].line;
    resolve(lebs[i].value, 0);
    if isnumber(lebs[i].value) then Continue;
    if (lebs[i].value.symbol = nil) or (lebs[i].value.minus = nil) or not lebs[i].value.symbol^.defined or
      not lebs[i].value.minus^.defined or (lebs[i].value.symbol^.section <> lebs[i].value.minus^.section) then
    begin
      error('a number is expected');
      Exit;
    end;
  end;
  { they only ever get longer, so this ends }
  repeat
    again := False;
    for i := 0 to nlebs - 1 do
    begin
      if (i > 0) and (lebs[i - 1].section = lebs[i].section) then lebs[i].ahead := lebs[i - 1].ahead + lebs[i - 1].size - 1;
      n := lebsize(value(lebs[i]), lebs[i].signed);
      if n > lebs[i].size then
      begin
        lebs[i].size := n;
        again := True;
      end;
    end;
  until not again;
  i := 0;
  while i < nlebs do
  begin
    s := lebs[i].section;
    FillChar(body, SizeOf(body), 0);
    from := 0;
    while (i < nlebs) and (lebs[i].section = s) do
    begin
      body.add(s^.body.data[from], lebs[i].offset - from);
      n := body.size;
      body.zero(lebs[i].size);
      writeleb(body.data + n, value(lebs[i]), lebs[i].signed, lebs[i].size);
      from := lebs[i].offset + 1;
      Inc(i);
    end;
    body.add(s^.body.data[from], s^.body.size - from);
    s^.body.free;
    s^.body := body;
    s^.size := body.size;
  end;
  y := symbols;
  while y <> nil do
  begin
    if y^.section <> nil then y^.value := moved(y^.section, y^.value);
    y := y^.order;
  end;
  for i := 0 to nfixups - 1 do fixups[i].offset := moved(fixups[i].section, fixups[i].offset);
  for i := 0 to High(regions) do
  begin
    n := moved(regions[i].section, regions[i].offset);
    if regions[i].size >= 0 then regions[i].size := moved(regions[i].section, regions[i].offset + regions[i].size) - n;
    regions[i].offset := n;
  end;
  s := sections;
  while s <> nil do begin s^.unsure := 0; s := s^.next; end;
  nlebs := 0;
end;

{ can the assembler itself say where it is? }
function islocal(y: PSymbol): Boolean;
begin
  Result := y^.defined and not y^.global and (y^.section <> nil);
end;

{ in the symbol table: not the compiler's own labels, nor what was only the
  name of a condition }
function listed(y: PSymbol): Boolean;
begin
  Result := y^.itself or not y^.temporary and (((y^.alias = nil) and (y^.defined or y^.used)) or y^.global);
end;

{ the same for Mach-O, where another name for a place is a name like any other }
function listedmacho(y: PSymbol): Boolean;
begin
  Result := listed(y) or not y^.temporary and y^.defined;
end;

{ settle what can be; the rest is for the linker }
procedure TObjectFile.settleelf;
var i, n: LongInt; f: TFixup; at: PByte;
begin
  n := 0;
  for i := 0 to nfixups - 1 do
  begin
    f := fixups[i];
    line := f.line;
    resolve(f.value, 0);
    settle(f.value);
    at := f.section^.body.data + f.offset;
    if f.value.minus <> nil then
    begin
      { from this section to another: relative to where it stands }
      if f.value.minus^.section <> f.section then begin error('this is too hard to work out'); Continue; end;
      Inc(f.value.add, f.offset - f.value.minus^.value);
      f.value.minus := nil;
      if f.kind = absolute64 then f.kind := relative64
      else if f.kind = absolute32 then f.kind := relative32
      else error('this is too hard to work out');
    end;
    if f.value.symbol = nil then
    begin
      if f.kind = absolute64 then PInt64(at)^ := f.value.add
      else if f.kind = absolute32 then PLongInt(at)^ := f.value.add
      else if f.kind = absolute16 then PWord(at)^ := f.value.add
      else if f.kind = absolute8 then at^ := f.value.add
      else error('a label is expected');
      Continue;
    end;
    if islocal(f.value.symbol) and (f.value.symbol^.section = f.section) and
       distance(f.kind, at, f.value.symbol^.value + f.value.add - f.offset) then Continue;
    if not f.value.symbol^.defined and f.value.symbol^.temporary then
      error('nothing defines ' + f.value.symbol^.name);
    if f.kind >= 1000 then error('ELF has nothing for this use of ' + f.value.symbol^.name);
    f.value.symbol^.used := True;
    { a place in the table of addresses belongs to a symbol; the linker does
      not look at what is added }
    if (machine = 183) and ((f.kind = 311) or (f.kind = 312)) or (machine = 62) and ((f.kind = 9) or (f.kind = 41) or (f.kind = 42)) then f.value.symbol^.itself := True;
    fixups[n] := f;
    Inc(n);
  end;
  nfixups := n;
end;

{ ---- ELF ---- }

procedure TObjectFile.writeelf;
var
  names, table, strings_, headers: TBuffer; s: PSection; y: PSymbol; count, i, locals, first: LongInt;
  info: LongInt; sym: LongInt; add: Int64;

  procedure entry(name: LongInt; info, section: LongInt; value, size: Int64);
  begin
    table.number(name, 4);
    table.number(info, 2);
    table.number(section, 2);
    table.number(value, 8);
    table.number(size, 8);
  end;

  procedure symbol(y: PSymbol);
  var section, name: LongInt; value: Int64; t: TExpression;
  begin
    name := strings_.size;
    strings_.add(y^.name^, StrLen(y^.name) + 1);
    section := 0;
    value := 0;
    FillChar(t, SizeOf(t), 0);
    t.symbol := y;
    resolve(t, 0);
    value := t.add;
    if t.minus <> nil then error('the distance ' + y^.name + ' is not a symbol for others')
    else if t.symbol = nil then section := $FFF1
    else if t.symbol^.common then begin section := $FFF2; value := t.symbol^.value; end
    else if t.symbol^.defined then
    begin
      Inc(value, t.symbol^.value);
      section := t.symbol^.section^.index;
    end;
    info := y^.kind;
    { a variable of a thread }
    if (t.symbol <> nil) and (t.symbol^.section <> nil) and (t.symbol^.section^.flags and SHF_TLS <> 0) then info := 6;
    if y^.weak then info := info or $20
    else if y^.global or not y^.defined then info := info or $10;
    if y^.hidden then info := info or $200;
    y^.index := table.size div 24;
    entry(name, info, section, value, y^.size);
  end;

  procedure header(const name: string; kind, flags: LongInt; offset, size: Int64; link, info, align, each: LongInt);
  begin
    headers.number(names.size, 4);
    names.text(name);
    headers.number(kind, 4);
    headers.number(flags, 8);
    headers.number(0, 8);
    headers.number(offset, 8);
    headers.number(size, 8);
    headers.number(link, 4);
    headers.number(info, 4);
    headers.number(align, 8);
    headers.number(each, 8);
  end;

  procedure even(n: LongInt);
  begin
    output.zero(-output.size and (n - 1));
  end;

const
  MAGIC: array[0..15] of Byte = ($7F, Ord('E'), Ord('L'), Ord('F'), 2, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0);
begin
  FillChar(names, SizeOf(names), 0);
  FillChar(table, SizeOf(table), 0);
  FillChar(strings_, SizeOf(strings_), 0);
  FillChar(headers, SizeOf(headers), 0);
  { the numbers of the sections, and a symbol for each }
  names.zero(1);
  strings_.zero(1);
  entry(0, 0, 0, 0, 0);
  count := 0;
  s := sections;
  while s <> nil do
  begin
    Inc(count);
    s^.index := count;
    entry(0, 3, count, 0, 0);
    s := s^.next;
  end;
  y := symbols;
  while y <> nil do
  begin
    if listed(y) and y^.defined and not y^.global then symbol(y);
    y := y^.order;
  end;
  locals := table.size div 24;
  y := symbols;
  while y <> nil do
  begin
    if listed(y) and (y^.global or not y^.defined) then symbol(y);
    y := y^.order;
  end;
  { relocations; what is local is named by its section }
  for i := 0 to nfixups - 1 do
    with fixups[i] do
    begin
      add := value.add;
      if islocal(value.symbol) and not value.symbol^.itself then
      begin
        sym := value.symbol^.section^.index;
        Inc(add, value.symbol^.value);
      end
      else sym := value.symbol^.index;
      section^.rela.number(offset, 8);
      section^.rela.number(kind, 4);
      section^.rela.number(sym, 4);
      section^.rela.number(add, 8);
    end;
  { the file: header, sections, the tables }
  output.zero(64);
  header('', 0, 0, 0, 0, 0, 0, 0, 0);
  s := sections;
  while s <> nil do
  begin
    even(s^.align);
    header(s^.name, s^.kind, s^.flags, output.size, s^.size, 0, 0, s^.align, 0);
    if s^.kind <> SHT_NOBITS then output.add(s^.body.data^, s^.body.size);
    s := s^.next;
  end;
  first := count;
  s := sections;
  while s <> nil do
  begin
    if s^.rela.size > 0 then Inc(first);
    s := s^.next;
  end;
  { first is now the last section of relocations; the symbols follow }
  if first + 4 >= $FF00 then error('there are too many sections for one file');
  s := sections;
  while s <> nil do
  begin
    if s^.rela.size > 0 then
    begin
      even(8);
      header('.rela' + s^.name, SHT_RELA, $40, output.size, s^.rela.size, first + 1, s^.index, 8, 24);
      output.add(s^.rela.data^, s^.rela.size);
    end;
    s := s^.next;
  end;
  even(8);
  header('.symtab', SHT_SYMTAB, 0, output.size, table.size, first + 2, locals, 8, 24);
  output.add(table.data^, table.size);
  header('.strtab', SHT_STRTAB, 0, output.size, strings_.size, 0, 0, 1, 0);
  output.add(strings_.data^, strings_.size);
  header('.shstrtab', SHT_STRTAB, 0, output.size, names.size + Length('.shstrtab') + 1, 0, 0, 1, 0);
  output.add(names.data^, names.size);
  even(8);
  table.size := 0;
  table.add(MAGIC, 16);
  table.number(1, 2);                   { relocatable }
  table.number(machine, 2);
  table.number(1, 4);
  table.number(0, 8);
  table.number(0, 8);
  table.number(output.size, 8);
  table.number(0, 4);
  table.number(64, 2);
  table.number(0, 2);
  table.number(0, 2);
  table.number(64, 2);
  table.number(first + 4, 2);
  table.number(first + 3, 2);
  Move(table.data^, output.data^, 64);
  output.add(headers.data^, headers.size);
  names.free;
  table.free;
  strings_.free;
  headers.free;
end;

{ ---- Mach-O ---- }

const
  { relocations }
  M_UNSIGNED = 0; M_SUBTRACTOR = 1; M_BRANCH26 = 2; M_PAGE21 = 3; M_PAGEOFF12 = 4; M_GOT_PAGE21 = 5;
  M_GOT_PAGEOFF12 = 6; M_TLVP_PAGE21 = 8; M_TLVP_PAGEOFF12 = 9; M_ADDEND = 10;

{ do the symbols in this section tell the linker its parts? Not where each
  item is one }
function byitem(s: PSection): Boolean;
begin
  case s^.attributes and 255 of
    S_CSTRING_LITERALS, S_4BYTE_LITERALS, S_8BYTE_LITERALS, S_16BYTE_LITERALS, S_LITERAL_POINTERS,
    S_NON_LAZY_SYMBOL_POINTERS, S_LAZY_SYMBOL_POINTERS, S_MOD_INIT_FUNC_POINTERS, S_MOD_TERM_FUNC_POINTERS,
    S_INTERPOSING, S_THREAD_LOCAL_VARIABLE_POINTERS: Result := True;
  else
    Result := (s^.segment = '__DATA') and ((s^.name = '__cfstring') or (s^.name = '__objc_classrefs'));
  end;
end;

{ addresses: one section after the other, those without contents last }
procedure TObjectFile.place;
var s: PSection; a: Int64; round, n: LongInt;
begin
  a := 0;
  n := 0;
  for round := 0 to 1 do
  begin
    s := sections;
    while s <> nil do
    begin
      if (s^.kind = SHT_NOBITS) = (round = 1) then
      begin
        a := (a + s^.align - 1) and -Int64(s^.align);
        s^.address := a;
        Inc(a, s^.size);
      end;
      if round = 0 then begin Inc(n); s^.index := n; end;
      s := s^.next;
    end;
  end;
end;

function TObjectFile.addressof(y: PSymbol): Int64;
begin
  Result := y^.value;
  if y^.section <> nil then Inc(Result, y^.section^.address);
end;

{ settle what can be, and make relocations of the rest. While they are
  collected, each takes 16 bytes: the symbol, where, and what }
procedure TObjectFile.settlemacho;
var
  i, kind, len: LongInt; f: TFixup; at: PByte; y, base, other, another: PSymbol; anotheradd: Int64; relative, data: Boolean;

  procedure relocation(symbol: PSymbol; index, kind: LongInt; relative: Boolean; len: LongInt);
  begin
    f.section^.rela.number(PtrUInt(symbol), 8);
    f.section^.rela.number(f.offset, 4);
    f.section^.rela.number((index and $FFFFFF) or (Ord(relative) shl 24) or (len shl 25) or (Ord(symbol <> nil) shl 27) or
      (kind shl 28), 4);
  end;

  procedure store(v: Int64);
  begin
    case len of
      0: at^ := v;
      1: PWord(at)^ := v;
      2: PLongInt(at)^ := v;
      3: PInt64(at)^ := v;
    end;
  end;

  { the symbol that stands for the atom of y }
  function atomof(y: PSymbol): PSymbol;
  begin
    if not y^.temporary or not y^.defined then Result := y
    else if byitem(y^.section) then Result := nil
    else Result := y^.atom;
  end;

begin
  for i := 0 to nfixups - 1 do
  begin
    f := fixups[i];
    line := f.line;
    another := f.value.symbol;
    anotheradd := f.value.add;
    resolve(f.value, 0);
    at := f.section^.body.data + f.offset;
    y := f.value.symbol;
    { another name for a place, if the linker can see it, goes to the linker }
    if (another <> nil) and ((another = y) or another^.temporary or not another^.defined or (y = nil) or not y^.defined) then another := nil;
    { what kind is it here? }
    kind := M_UNSIGNED;
    relative := False;
    data := True;
    len := 2;
    if f.kind = absolute64 then len := 3
    else if f.kind = absolute32 then len := 2
    else if f.kind = absolute16 then len := 1
    else if f.kind = absolute8 then len := 0
    else
    begin
      data := False;
      case f.kind of
        282, 283: begin kind := M_BRANCH26; relative := True; end;
        275: begin kind := M_PAGE21; relative := True; end;
        277, 278, 284, 285, 286, 299: kind := M_PAGEOFF12;
        311: begin kind := M_GOT_PAGE21; relative := True; end;
        312: kind := M_GOT_PAGEOFF12;
        9001: begin kind := M_TLVP_PAGE21; relative := True; end;
        9002: kind := M_TLVP_PAGEOFF12;
      else begin kind := -1; relative := True; end;
      end;
    end;
    if (y <> nil) and not y^.defined and y^.temporary then
    begin
      error('nothing defines ' + y^.name);
      Continue;
    end;
    other := f.value.minus;
    if other <> nil then
    begin
      { a distance }
      if not data or (y = nil) then begin error('this is too hard to work out'); Continue; end;
      if not other^.defined and (other^.temporary or f.value.fixed) or f.value.fixed and not y^.defined then
      begin
        error('nothing defines what this is the distance of');
        Continue;
      end;
      if y^.defined and other^.defined and
         (f.value.fixed or (y^.section = other^.section) and ((y^.atom = other^.atom) or not subsections or (len < 2))) then
      begin
        store(addressof(y) - addressof(other) + f.value.add);
        Continue;
      end;
      base := atomof(y);
      if base = nil then begin error('there must be a symbol for the linker before ' + y^.name); Continue; end;
      if y^.defined then Inc(f.value.add, y^.value - base^.value);
      relocation(base, 0, M_UNSIGNED, False, len);
      base^.used := True;
      base := atomof(other);
      if base = nil then begin error('there must be a symbol for the linker before ' + other^.name); Continue; end;
      if other^.defined then Dec(f.value.add, other^.value - base^.value);
      relocation(base, 0, M_SUBTRACTOR, False, len);
      base^.used := True;
      store(f.value.add);
      Continue;
    end;
    if y = nil then
    begin
      if data then store(f.value.add) else error('a label is expected');
      Continue;
    end;
    { is it near by, where the linker moves nothing? }
    if relative and y^.defined and (y^.section = f.section) and
       (y^.temporary or not subsections or (y^.atom = f.atom)) and
       distance(f.kind, at, y^.value + f.value.add - f.offset) then Continue;
    if kind < 0 then
    begin
      error('only a label of this very part of the program can be reached from here, not ' + y^.name);
      Continue;
    end;
    { a pointer may be to a section and so many bytes, other things not }
    if y^.temporary and byitem(y^.section) and
       ((f.value.add <> 0) or not data or (len <> 3) or (y^.section^.attributes and 255 = S_CSTRING_LITERALS) or
        (y^.section^.segment = '__DATA')) and (f.section^.attributes and S_ATTR_DEBUG = 0) then
    begin
      { then the linker has to see this label }
      y^.temporary := False;
      y^.atom := y;
    end;
    base := atomof(y);
    if y^.defined and (y^.section <> nil) and (f.section^.attributes and S_ATTR_DEBUG <> 0) then base := nil;
    if base = nil then
    begin
      if not data or (len <> 3) and (f.section^.attributes and S_ATTR_DEBUG = 0) then
      begin
        error('there must be a symbol for the linker before ' + y^.name);
        Continue;
      end;
      relocation(nil, y^.section^.index, kind, relative, len);
      store(addressof(y) + f.value.add);
      Continue;
    end;
    if (another <> nil) and (base^.section = y^.section) then
    begin
      base := another;
      f.value.add := anotheradd;
    end
    else if y^.defined then Inc(f.value.add, y^.value - base^.value);
    base^.used := True;
    relocation(base, 0, kind, relative, len);
    if data then store(f.value.add)
    else if f.value.add <> 0 then
    begin
      { what is to be added has an entry of its own }
      if not (kind in [M_BRANCH26, M_PAGE21, M_PAGEOFF12]) then error('nothing can be added here');
      if (f.value.add < -$800000) or (f.value.add > $7FFFFF) then error('the distance from ' + base^.name + ' is too great');
      relocation(nil, f.value.add, M_ADDEND, False, 2);
    end;
  end;
end;

procedure TObjectFile.writemacho;
type TList = array of PSymbol;
var
  kinds: array[0..2] of TList;          { local ones, those for others, and those of others }
  counts: array[0..2] of LongInt;
  s: PSection; y: PSymbol; i, k, n, commands, filled, first: LongInt; start, vmsize: Int64;
  table, strings_: TBuffer;

  { the linker looks for names in their order }
  procedure sort(var a: TList; l, r: LongInt);
  var i, j: LongInt; m, t: PSymbol;
  begin
    while l < r do
    begin
      i := l;
      j := r;
      m := a[(l + r) div 2];
      repeat
        while StrComp(a[i]^.name, m^.name) < 0 do Inc(i);
        while StrComp(a[j]^.name, m^.name) > 0 do Dec(j);
        if i <= j then
        begin
          t := a[i];
          a[i] := a[j];
          a[j] := t;
          Inc(i);
          Dec(j);
        end;
      until i > j;
      if j - l < r - i then begin sort(a, l, j); l := i; end
      else begin sort(a, i, r); r := j; end;
    end;
  end;

  procedure symbol(y: PSymbol);
  var kind, section, more: LongInt; value: Int64; t: TExpression; n: LongInt; other: PSymbol;
  begin
    FillChar(t, SizeOf(t), 0);
    t.symbol := y;
    resolve(t, 0);
    kind := 0;
    section := 0;
    more := 0;
    value := t.add;
    if t.minus <> nil then
    begin
      kind := 2;
      if (t.symbol = nil) or not t.symbol^.defined or not t.minus^.defined then error(y^.name + ' is too hard to work out')
      else Inc(value, addressof(t.symbol) - addressof(t.minus));
    end
    else if t.symbol = nil then kind := 2
    else if t.symbol^.common then
    begin
      value := t.symbol^.size;
      n := t.symbol^.value;
      while n > 1 do begin Inc(more, $100); n := n shr 1; end;
    end
    else if t.symbol^.defined then
    begin
      kind := 14;
      section := t.symbol^.section^.index;
      Inc(value, addressof(t.symbol));
    end
    else if t.symbol <> y then error(y^.name + ' stands for something that is not here');
    if y^.global or (kind = 0) then kind := kind or 1;
    if y^.hidden then kind := kind or 16;
    if y^.weak then if y^.defined then more := more or $80 else more := more or $40;
    { a place at some distance from a symbol does not begin a piece of its own }
    if (kind and 14 = 14) and (t.symbol <> y) and (t.add <> 0) then more := more or $200;
    { another name for a symbol is kept like that }
    other := y;
    while (other^.alias <> nil) and (other^.minus = nil) and (other^.value = 0) do other := other^.alias;
    if y^.kept or other^.kept then more := more or $20;
    more := more or y^.description;
    table.number(strings_.size, 4);
    table.number(kind, 1);
    table.number(section, 1);
    table.number(more, 2);
    table.number(value, 8);
    strings_.add(y^.name^, StrLen(y^.name) + 1);
  end;

  procedure name16(const s: string);
  var b: array[0..15] of Char;
  begin
    FillChar(b, SizeOf(b), 0);
    if Length(s) > 16 then error('the name ' + s + ' is too long') else Move(PChar(s)^, b, Length(s));
    output.add(b, 16);
  end;

begin
  { the symbols }
  y := symbols;
  FillChar(counts, SizeOf(counts), 0);
  for k := 0 to 2 do kinds[k] := nil;
  while y <> nil do
  begin
    if listedmacho(y) then
    begin
      if not y^.defined then k := 2 else if y^.global then k := 1 else k := 0;
      if counts[k] = Length(kinds[k]) then SetLength(kinds[k], counts[k] * 2 + 64);
      kinds[k][counts[k]] := y;
      Inc(counts[k]);
    end;
    y := y^.order;
  end;
  FillChar(table, SizeOf(table), 0);
  FillChar(strings_, SizeOf(strings_), 0);
  strings_.zero(1);
  n := 0;
  for k := 0 to 2 do
  begin
    if k > 0 then sort(kinds[k], 0, counts[k] - 1);
    for i := 0 to counts[k] - 1 do
    begin
      kinds[k][i]^.index := n;
      symbol(kinds[k][i]);
      Inc(n);
    end;
  end;
  strings_.zero(-strings_.size and 7);
  { how big it all is }
  n := 0;
  filled := 0;
  vmsize := 0;
  s := sections;
  while s <> nil do
  begin
    Inc(n);
    if s^.address + s^.size > vmsize then vmsize := s^.address + s^.size;
    if (s^.kind <> SHT_NOBITS) and (s^.address + s^.size > filled) then filled := s^.address + s^.size;
    s := s^.next;
  end;
  commands := 72 + 80 * n + 24 + 24 + 80;
  if regions <> nil then Inc(commands, 16);
  start := 32 + commands;
  { the head }
  output.number(LongInt($FEEDFACF), 4);
  output.number($0100000C, 4);          { ARM64 }
  output.number(0, 4);
  output.number(1, 4);                  { an object file }
  output.number(4 + Ord(regions <> nil), 4);
  output.number(commands, 4);
  output.number(Ord(subsections) * $2000, 4);
  output.number(0, 4);
  { all sections are in one segment }
  output.number($19, 4);
  output.number(72 + 80 * n, 4);
  output.zero(16);
  output.number(0, 8);
  output.number(vmsize, 8);
  output.number(start, 8);
  output.number(filled, 8);
  output.number(7, 4);
  output.number(7, 4);
  output.number(n, 4);
  output.number(0, 4);
  first := start + (filled + 7) and not 7;      { of the relocations }
  s := sections;
  while s <> nil do
  begin
    name16(s^.name);
    name16(s^.segment);
    output.number(s^.address, 8);
    output.number(s^.size, 8);
    if s^.kind = SHT_NOBITS then output.number(0, 4) else output.number(start + s^.address, 4);
    k := 0;
    while (1 shl k) < s^.align do Inc(k);
    output.number(k, 4);
    k := s^.rela.size div 16;
    if k = 0 then output.number(0, 4) else output.number(first, 4);
    output.number(k, 4);
    Inc(first, k * 8);
    output.number(s^.attributes, 4);
    { which of the pointers are its own }
    k := 0;
    for i := High(indirects) downto 0 do if indirects[i].section = s then k := i;
    output.number(k, 4);
    output.number(0, 8);
    s := s^.next;
  end;
  output.number($32, 4);                { what it is made for }
  output.number(24, 4);
  output.number(platform, 4);
  output.number(minimum, 4);
  output.number(sdk, 4);
  output.number(0, 4);
  if regions <> nil then
  begin
    output.number($29, 4);
    output.number(16, 4);
    output.number(first, 4);
    output.number(8 * Length(regions), 4);
    Inc(first, 8 * Length(regions));
  end;
  output.number(2, 4);                  { the symbols }
  output.number(24, 4);
  n := counts[0] + counts[1] + counts[2];
  output.number(first + 4 * Length(indirects), 4);
  output.number(n, 4);
  output.number(first + 4 * Length(indirects) + n * 16, 4);
  output.number(strings_.size, 4);
  output.number(11, 4);
  output.number(80, 4);
  output.number(0, 4);
  output.number(counts[0], 4);
  output.number(counts[0], 4);
  output.number(counts[1], 4);
  output.number(counts[0] + counts[1], 4);
  output.number(counts[2], 4);
  output.zero(6 * 4);
  if indirects = nil then output.number(0, 4) else output.number(first, 4);
  output.number(Length(indirects), 4);
  output.zero(4 * 4);
  { the contents }
  s := sections;
  while s <> nil do
  begin
    if s^.kind <> SHT_NOBITS then
    begin
      output.zero(start + s^.address - output.size);
      if s^.size > 0 then output.add(s^.body.data^, s^.size);
    end;
    s := s^.next;
  end;
  output.zero(-(output.size - start) and 7);
  { relocations stand in reverse; so what belongs to one comes before it }
  s := sections;
  while s <> nil do
  begin
    for i := s^.rela.size div 16 - 1 downto 0 do
    begin
      y := PSymbol(PPtrUInt(s^.rela.data + i * 16)^);
      output.number(PLongInt(s^.rela.data + i * 16 + 8)^, 4);
      k := PLongInt(s^.rela.data + i * 16 + 12)^;
      if y <> nil then k := k or y^.index;
      output.number(k, 4);
    end;
    s := s^.next;
  end;
  for i := 0 to High(regions) do
  begin
    if regions[i].size < 0 then error('a region of data does not end');
    output.number(regions[i].section^.address + regions[i].offset, 4);
    output.number(regions[i].size, 2);
    output.number(regions[i].kind, 2);
  end;
  for i := 0 to High(indirects) do
    if indirects[i].symbol^.temporary then output.number(LongInt($80000000), 4)
    else output.number(indirects[i].symbol^.index, 4);
  output.add(table.data^, table.size);
  output.add(strings_.data^, strings_.size);
  table.free;
  strings_.free;
end;

procedure TObjectFile.finish;
begin
  stretch;
  if format = ELF then
  begin
    settleelf;
    writeelf;
  end
  else
  begin
    place;
    settlemacho;
    writemacho;
  end;
end;

end.

{ maccore.pas - what goes into a program for macOS: reads object files
  (64-bit Mach-O) and archives, knows the symbols, and finds out what is
  needed. linkmac.pas makes the program from that.

  Apple's compilers and PARMA say of most object files that they may be cut
  into pieces, a new one at every symbol. Such a piece is an atom here. It
  can be left out if nobody needs it, or if another file has the same one. A
  file that says nothing of the kind has one atom for each section.

  Copyright (c) 2026 Andrew Christison. MIT licence (see LICENSE). }
unit maccore;

{$mode objfpc}{$H+}{$R-}{$Q-}

interface

uses linkcore, maclibs;

const
  { kinds of sections }
  S_REGULAR = 0; S_ZEROFILL = 1; S_CSTRING = 2; S_LITERAL4 = 3; S_LITERAL8 = 4; S_LITERAL_POINTERS = 5;
  S_POINTERS = 6; S_STUBS = 8; S_INIT = 9; S_TERM = $A; S_COALESCED = $B; S_GB_ZEROFILL = $C; S_LITERAL16 = $E;
  S_THREAD_DATA = $11; S_THREAD_ZEROFILL = $12; S_THREAD_VARIABLES = $13; S_THREAD_POINTERS = $14; S_THREAD_INIT = $15;
  { and what else is said of them }
  A_ONLYCODE = $80000000; A_KEEP = $10000000; A_SUPPORT = $08000000; A_DEBUG = $02000000; A_CODE = $00000400;

  { nlist }
  N_EXT = 1; N_PEXT = $10; N_ABS = 2; N_SECT = $E; N_INDR = $A;
  D_WEAKREF = $40; D_WEAKDEF = $80; D_KEEP = $20; D_ALT = $200;

  { how an address is to be put into its place }
  FIX_PTR = 1;                  { all of it }
  FIX_PTR32 = 2;
  FIX_DIFF = 3;                 { how far it is from another one }
  FIX_DIFF32 = 4;
  FIX_REL32 = 5;                { how far it is from here }
  FIX_CALL32 = 6;               { the same, and a jump will do }
  FIX_GOTREL = 7;               { how far the pointer to it is from here }
  FIX_GOTLOAD = 8;              { the same, in an instruction that loads the pointer }
  FIX_TLVLOAD = 9;              { the same for what describes a variable of threads }
  FIX_CALL26 = 10;              { and now those of ARM }
  FIX_PAGE = 11;
  FIX_LOW = 12;
  FIX_GOTPAGE = 13;
  FIX_GOTLOW = 14;
  FIX_TLVPAGE = 15;
  FIX_TLVLOW = 16;

type
  PSym = ^TSym;
  PAtom = ^TAtom;
  PFix = ^TFix;
  PPart = ^TPart;
  PUnwind = ^TUnwind;
  PFrameRule = ^TFrameRule;
  PSyms = array of PSym;

  TFix = record
    at: LongInt;                { in the atom }
    kind: LongInt;
    target, less: PSym;
    addend: Int64;
  end;

  { a section of the program }
  TPart = record
    segment, name: string;
    kind, attributes: LongWord;
    first, last: PAtom;
    align: LongInt;
    addr, size, offset: QWord;
    number: LongInt;            { 0 if it is not there }
    reserved1, reserved2: LongWord;
    rank: LongInt;
  end;

  TAtom = record
    bytes: PByte;               { nil: zeros }
    size: Int64;
    from: QWord;                { where it was in its section }
    align: LongInt;
    part: PPart;
    addr: QWord;
    fixes: PFix;
    nfix: LongInt;
    owner: LongInt;             { the file, or -1 }
    order: LongInt;             { from a file that says in what order things are to be, or 0 }
    wanted, keep, gone: Boolean;
    owned: LongInt;             { symbols that lead to it and nowhere else }
    instead: PAtom;             { another one is the same }
    lost: PSym;                 { another file has this one }
    self: PSym;
    unwind: PUnwind;
    next, visit: PAtom;
  end;

  { how to leave a procedure when there is an exception }
  TUnwind = record
    at, len: LongInt;
    encoding: LongWord;
    personality: PSym;
    lsda: PSym;                 { what the personality wants to know }
    lsdaadd: Int64;
    rule: PFrameRule;           { the long form, if the short one does not do }
    next: PUnwind;
  end;

  { a piece of .eh_frame }
  TFrameRule = record
    bytes: PByte;
    size: LongInt;
    addr: LongWord;             { in the new section }
    common: PFrameRule;         { nil if it is what several have in common }
    personality: PSym;
    personalityat: LongInt;
    pointers, lsdas: Byte;      { how addresses are written }
    augmented: Boolean;
    lsda: PSym;
    lsdaadd: Int64;
    lsdaat: LongInt;
    target: PSym;
    targetadd: Int64;
    wanted: Boolean;
    same: PFrameRule;           { which has the same in common; that one is written }
    written: PFrameRule;        { the next one that is }
    next: PFrameRule;
  end;

  TState = (stNone, stUndefined, stCommon, stDefined, stAbsolute, stLibrary, stOpen, stSpecial);

  TSym = record
    name: PChar;
    state: TState;
    atom: PAtom;
    value: Int64;               { in the atom, or all of the address, or the size (stCommon) }
    global: Boolean;
    weak: Boolean;              { may be defined elsewhere, too }
    hidden: Boolean;            { nobody outside sees it }
    strong: Boolean;            { somebody insists on it }
    keep: Boolean;
    told, done: Boolean;
    wanted: Boolean;
    needgot: Boolean;           { an instruction that cannot do without the pointer }
    align: LongInt;             { stCommon }
    lib, flags: LongInt;        { stLibrary }
    desc: Word;
    owner: LongInt;
    got, tlv, stub: LongInt;
    index: LongInt;             { in the table of symbols }
    alias: PSym;
    next: PSym;
  end;

  TMacObj = record
    name: string;               { the file; with the member of an archive in brackets }
    time: Int64;
    syms: PSyms;
    atoms: array of record first: PAtom; count: LongInt; end;
    { for debuggers }
    info, abbrev, strings, linestrings, offsets: PByte;
    infosize, abbrevsize, stringssize, linestringssize, offsetssize: LongInt;
  end;

  TMacInput = record
    name: string;
    kind: (inFile, inLibrary, inFramework);
    weak, whole, passed, needed, hidden, optional: Boolean;
  end;

var
  macobjects: array of TMacObj;
  parts: array of PPart;
  deadstrip: Boolean;
  wholearchives, objcarchives: Boolean;
  dynamiclookup: Boolean;       { what nobody has is left to the start of the program }
  lookups: TNames;              { or only these }
  roots: TNames;                { what has to be there }
  rules, lastrule: PFrameRule;
  loader: string;               { the program that a bundle is for }

procedure startmac;
procedure finishmac;

function findsym(const name: string): PSym;
{ nil if nobody has spoken of it }
function knownsym(const name: string): PSym;
{ the symbols that several files know }
function allsyms: PSyms;

function part(const segment, name: string; kind, attributes: LongWord): PPart;
function newatom(p: PPart; bytes: PByte; size: Int64; align: LongInt): PAtom;
procedure define(y: PSym; a: PAtom; value: Int64);

procedure laterinput(const input: TMacInput);
function input(const name: string): TMacInput;
{ reads all, and finds a place for every name }
procedure readinputs;
{ -order_file }
procedure readorder(const name: string);
{ what is needed gets wanted. all: everything is }
procedure markmac;

{ where it is now }
function place(a: PAtom): PAtom;
function symaddress(y: PSym): QWord;
{ behind another name for the same thing }
function real(y: PSym): PSym;
{ in the program itself, or in one of the libraries? }
function here(y: PSym): Boolean;
{ here, but another library may have one that is to be used by all }
function shared(y: PSym): Boolean;
{ the lines of a file }
function linesof(const name: string): TNames;
function filetime(const name: string): Int64;

implementation

uses Strings, {$ifdef UNIX} BaseUnix, {$endif} objfiles;

const
  BUCKETS_ = 65536;

type
  PMacSection = ^TMacSection;
  TMacSection = packed record
    name, segment: array[0..15] of Char;
    addr, size: QWord;
    offset, align, reloff, nreloc, flags, reserved1, reserved2, reserved3: LongWord;
  end;
  PNlist = ^TNlist;
  TNlist = packed record
    name: LongWord;
    kind, section: Byte;
    desc: Word;
    value: QWord;
  end;
  PReloc = ^TReloc;
  TReloc = packed record
    address: LongInt;
    info: LongWord;
  end;

  TMacArchive = record
    name, data: string;
    members: array of TMember;
    taken: array of Boolean;
  end;

var
  buckets: array[0..BUCKETS_ - 1] of PSym;
  literals: array[0..BUCKETS_ - 1] of PAtom;    { chained by visit }
  images: array of string;                      { files that atoms point into }
  archives: array of TMacArchive;
  members: array of record archive, member: LongInt; end;
  inputs: array of TMacInput;
  read_: LongInt;                               { inputs read so far }
  waiting: PSyms;                               { names that somebody asked for }
  nwaiting, looked: LongInt;
  lookedlibs: LongInt;
  imageinfo: Boolean;
  marks: PAtom;

{ ---- symbols ---- }

function hashof(name: PChar): LongWord;
begin
  Result := 5381;
  while name^ <> #0 do begin Result := Result * 33 + Ord(name^); Inc(name); end;
  Result := (Result xor (Result shr 15)) and High(buckets);
end;

function newsym(name: PChar): PSym;
begin
  Result := memory(SizeOf(TSym));
  Result^.name := name;
  Result^.got := -1;
  Result^.tlv := -1;
  Result^.stub := -1;
  Result^.index := -1;
  Result^.owner := -1;
end;

function find(name: PChar): PSym;
var h: LongWord;
begin
  h := hashof(name);
  Result := buckets[h];
  while (Result <> nil) and (StrComp(Result^.name, name) <> 0) do Result := Result^.next;
  if Result <> nil then Exit;
  Result := newsym(name);
  Result^.global := True;
  Result^.next := buckets[h];
  buckets[h] := Result;
end;

function knownsym(const name: string): PSym;
begin
  Result := buckets[hashof(PChar(name))];
  while (Result <> nil) and (StrComp(Result^.name, PChar(name)) <> 0) do Result := Result^.next;
end;

function lasting(const s: string): PChar;
begin
  Result := memory(Length(s) + 1);
  if s <> '' then Move(s[1], Result^, Length(s));
end;

function findsym(const name: string): PSym;
begin
  Result := knownsym(name);
  if Result = nil then Result := find(lasting(name));
end;

function allsyms: PSyms;
var i, n: LongInt; y: PSym;
begin
  Result := nil;
  n := 0;
  for i := 0 to High(buckets) do
  begin
    y := buckets[i];
    while y <> nil do
    begin
      if n = Length(Result) then SetLength(Result, n * 2 + 1024);
      Result[n] := y;
      Inc(n);
      y := y^.next;
    end;
  end;
  SetLength(Result, n);
end;

{ somebody asks for it }
procedure ask(y: PSym; strong: Boolean);
begin
  if strong then y^.strong := True;
  if y^.state <> stNone then Exit;
  y^.state := stUndefined;
  if nwaiting = Length(waiting) then SetLength(waiting, nwaiting * 2 + 1024);
  waiting[nwaiting] := y;
  Inc(nwaiting);
end;

function place(a: PAtom): PAtom;
begin
  Result := a;
  while Result^.instead <> nil do Result := Result^.instead;
end;

function real(y: PSym): PSym;
begin
  while y^.alias <> nil do y := y^.alias;
  Result := y;
end;

function symaddress(y: PSym): QWord;
begin
  y := real(y);
  Result := y^.value;
  if y^.atom <> nil then Inc(Result, place(y^.atom)^.addr);
end;

function here(y: PSym): Boolean;
begin
  Result := y^.state in [stDefined, stAbsolute, stSpecial];
end;

function shared(y: PSym): Boolean;
begin
  Result := (y^.state = stDefined) and y^.global and y^.weak and not y^.hidden;
end;

{ ---- parts and atoms ---- }

function part(const segment, name: string; kind, attributes: LongWord): PPart;
var i: LongInt;
begin
  for i := 0 to High(parts) do
    if (parts[i]^.name = name) and (parts[i]^.segment = segment) then
    begin
      Result := parts[i];
      Result^.attributes := Result^.attributes or attributes;
      { zeros and more than zeros }
      if (Result^.kind <> kind) and (Result^.kind in [S_ZEROFILL, S_THREAD_ZEROFILL]) then Result^.kind := kind
      else if (Result^.kind <> kind) and (Result^.kind in [S_CSTRING, S_LITERAL4, S_LITERAL8, S_LITERAL16, S_COALESCED]) then
        Result^.kind := S_REGULAR;
      Exit;
    end;
  New(Result);
  Result^.segment := segment;
  Result^.name := name;
  Result^.kind := kind;
  Result^.attributes := attributes;
  Result^.first := nil;
  Result^.last := nil;
  Result^.align := 1;
  Result^.addr := 0;
  Result^.size := 0;
  Result^.offset := 0;
  Result^.number := 0;
  Result^.reserved1 := 0;
  Result^.reserved2 := 0;
  Result^.rank := 0;
  SetLength(parts, Length(parts) + 1);
  parts[High(parts)] := Result;
end;

procedure append(p: PPart; a: PAtom);
begin
  a^.part := p;
  if p^.last = nil then p^.first := a else p^.last^.next := a;
  p^.last := a;
end;

function newatom(p: PPart; bytes: PByte; size: Int64; align: LongInt): PAtom;
begin
  Result := memory(SizeOf(TAtom));
  Result^.bytes := bytes;
  Result^.size := size;
  Result^.align := align;
  Result^.owner := -1;
  append(p, Result);
end;

procedure define(y: PSym; a: PAtom; value: Int64);
begin
  y^.state := stDefined;
  y^.atom := a;
  y^.value := value;
  y^.alias := nil;
  if y^.global then Inc(a^.owned);
end;

function selfof(a: PAtom): PSym;
begin
  if a^.self = nil then
  begin
    a^.self := newsym('');
    a^.self^.state := stDefined;
    a^.self^.atom := a;
    a^.self^.owner := a^.owner;
  end;
  Result := a^.self;
end;

{ strings and numbers that are the same need to be there once only }
procedure fold(a: PAtom);
var h: LongWord; i: LongInt; o: PAtom;
begin
  if a^.nfix > 0 then Exit;
  h := 5381;
  for i := 0 to a^.size - 1 do h := h * 33 + a^.bytes[i];
  h := (h xor (h shr 15)) and High(literals);
  o := literals[h];
  while o <> nil do
  begin
    if (o^.part = a^.part) and (o^.size = a^.size) and (CompareByte(o^.bytes^, a^.bytes^, a^.size) = 0) then
    begin
      a^.instead := o;
      a^.gone := True;
      if a^.align > o^.align then o^.align := a^.align;
      Exit;
    end;
    o := o^.visit;
  end;
  a^.visit := literals[h];
  literals[h] := a;
end;

{ ---- object files ---- }

function partname(const s: TMacSection; out segment: string): string;

  function short(const a: array of Char): string;
  var i: LongInt;
  begin
    Result := '';
    for i := 0 to 15 do begin if a[i] = #0 then Break; Result := Result + a[i]; end;
  end;

begin
  Result := short(s.name);
  segment := short(s.segment);
  { names of old compilers for the same thing }
  if segment = '__TEXT' then
    case Result of
      '__textcoal_nt', '__StaticInit': Result := '__text';
      '__const_coal': Result := '__const';
    end
  else if segment = '__DATA' then
    case Result of
      '__datacoal_nt': Result := '__data';
      { only written to while the program starts }
      '__const', '__cfstring', '__objc_classlist', '__objc_nlclslist', '__objc_catlist', '__objc_catlist2', '__objc_nlcatlist',
      '__objc_protolist', '__objc_imageinfo', '__mod_init_func', '__mod_term_func': segment := '__DATA_CONST';
    end;
end;

{ by their places; those at the same one stay as they are }
procedure sortfixes(list: PFix; count: LongInt);
var other: array of TFix; width, a, b, c, middle, stop: LongInt; sorted: Boolean;
begin
  sorted := True;
  for a := 1 to count - 1 do if list[a].at < list[a - 1].at then begin sorted := False; Break; end;
  if sorted then Exit;
  other := nil;
  SetLength(other, count);
  width := 1;
  while width < count do
  begin
    c := 0;
    while c < count do
    begin
      a := c;
      middle := c + width;
      if middle > count then middle := count;
      b := middle;
      stop := c + 2 * width;
      if stop > count then stop := count;
      while c < stop do
      begin
        if (b >= stop) or ((a < middle) and (list[a].at <= list[b].at)) then begin other[c] := list[a]; Inc(a); end
        else begin other[c] := list[b]; Inc(b); end;
        Inc(c);
      end;
    end;
    for a := 0 to count - 1 do list[a] := other[a];
    width := width * 2;
  end;
end;

procedure addobject(const name: string; time: Int64; image: PByte; size: Int64);
type
  TCut = record first: PAtom; count: LongInt; fixes: PFix; nfix: LongInt; end;
var
  me, i, k, n, nsects, nsyms, ncmds: LongInt; at, cmdsize: Int64; kind: LongWord; sects: PMacSection; list: PNlist;
  strings: PChar; nstrings: LongWord; cutting: Boolean; cuts: array of TCut; order_: array of LongInt; firstof: array of LongInt;
  segment, title: string; y: PSym; framesat, unwindat: LongInt;

  procedure damaged;
  begin
    fail(name + ' is damaged');
  end;

  { by address; the numbers of the symbols that are in sections }
  procedure sort(low, high: LongInt);
  var a, b, swap: LongInt; middle: QWord;
  begin
    while low < high do
    begin
      a := low;
      b := high;
      middle := list[order_[(low + high) div 2]].value;
      repeat
        while list[order_[a]].value < middle do Inc(a);
        while list[order_[b]].value > middle do Dec(b);
        if a <= b then begin swap := order_[a]; order_[a] := order_[b]; order_[b] := swap; Inc(a); Dec(b); end;
      until a > b;
      if b - low < high - a then begin sort(low, b); low := a; end
      else begin sort(a, high); high := b; end;
    end;
  end;

  { the atom in which an address of a section is }
  function atomat(s: LongInt; address: QWord): PAtom;
  var low, high, m: LongInt; f: PAtom;
  begin
    f := cuts[s].first;
    if cuts[s].count = 0 then Exit(nil);
    address := address - sects[s].addr;
    low := 0;
    high := cuts[s].count - 1;
    while low < high do
    begin
      m := (low + high + 1) div 2;
      if f[m].from <= address then low := m else high := m - 1;
    end;
    Result := @f[low];
  end;

  function sectionat(address: QWord): LongInt;
  var i: LongInt;
  begin
    for i := 0 to nsects - 1 do
      if (address >= sects[i].addr) and (address < sects[i].addr + sects[i].size) and (cuts[i].count > 0) then Exit(i);
    Result := -1;
  end;

  { somebody's symbol for an address, and how far behind it that is }
  function symat(s: LongInt; address: QWord; out addend: Int64): PSym;
  var a: PAtom;
  begin
    a := nil;
    if (s >= 0) and (s < nsects) then a := atomat(s, address);
    if a = nil then begin damaged; Exit(nil); end;
    addend := address - sects[s].addr - a^.from;
    Result := selfof(a);
  end;

  { makes the atoms of a section }
  procedure cut(s: LongInt);
  var i, k, n, step: LongInt; p: PPart; at, stop: QWord; bytes: PByte; kind: LongWord; a: PAtom; places: array of QWord;

    procedure add(address: QWord);
    begin
      if (n > 0) and (places[n - 1] = address) then Exit;
      if n = Length(places) then SetLength(places, n * 2 + 16);
      places[n] := address;
      Inc(n);
    end;

  begin
    kind := sects[s].flags and 255;
    title := partname(sects[s], segment);
    p := part(segment, title, kind, sects[s].flags and not LongWord(255) and not LongWord($300));
    bytes := nil;
    if not (kind in [S_ZEROFILL, S_GB_ZEROFILL, S_THREAD_ZEROFILL]) then bytes := image + sects[s].offset;
    places := nil;
    n := 0;
    stop := sects[s].size;
    if (stop = 0) and (firstof[s] = firstof[s + 1]) then Exit;
    add(0);
    step := 0;
    case kind of
      S_LITERAL4: step := 4;
      S_LITERAL8, S_LITERAL_POINTERS, S_POINTERS, S_INIT, S_TERM: step := 8;
      S_LITERAL16: step := 16;
      S_CSTRING:
        begin
          at := 0;
          while at < stop do
          begin
            while (at < stop) and (bytes[at] <> 0) do Inc(at);
            Inc(at);
            if at < stop then add(at);
          end;
        end;
    else
      if title = '__cfstring' then step := 32
      else if cutting then
        for i := firstof[s] to firstof[s + 1] - 1 do
          with list[order_[i]] do
            if (desc and D_ALT = 0) and (value > sects[s].addr) and (value < sects[s].addr + stop) and (strings[name] <> 'L') then
              add(value - sects[s].addr);
    end;
    if step > 0 then
    begin
      at := step;
      while at < stop do begin add(at); Inc(at, step); end;
    end;
    a := memory(Int64(n) * SizeOf(TAtom));
    cuts[s].first := a;
    cuts[s].count := n;
    for i := 0 to n - 1 do
    begin
      at := stop;
      if i < n - 1 then at := places[i + 1];
      a[i].from := places[i];
      a[i].size := at - places[i];
      if bytes <> nil then a[i].bytes := bytes + places[i];
      a[i].align := 1 shl (sects[s].align and 31);
      { compilers do not say it of these }
      if (kind = S_THREAD_VARIABLES) and (a[i].align < 8) then a[i].align := 8;
      a[i].owner := me;
      a[i].keep := (sects[s].flags and A_KEEP <> 0) or (kind in [S_INIT, S_TERM]);
      append(p, @a[i]);
    end;
    { those with a symbol others know have to stay }
    if kind in [S_CSTRING, S_LITERAL4, S_LITERAL8, S_LITERAL16] then
    begin
      for i := firstof[s] to firstof[s + 1] - 1 do
        if list[order_[i]].kind and N_EXT <> 0 then atomat(s, list[order_[i]].value)^.keep := True;
      for k := 0 to n - 1 do
        if a[k].keep then a[k].keep := sects[s].flags and A_KEEP <> 0
        else
        begin
          { what is known of its alignment without the rest of the section }
          while a[k].from and QWord(a[k].align - 1) <> 0 do a[k].align := a[k].align shr 1;
          fold(@a[k]);
        end;
    end;
    if title = '__objc_imageinfo' then
    begin
      { one is enough for the program }
      if imageinfo then for k := 0 to n - 1 do a[k].gone := True;
      imageinfo := True;
      for k := 0 to n - 1 do a[k].keep := True;
    end;
  end;

  procedure symbol(i: LongInt);
  var e: PNlist; s: LongInt; a: PAtom; weak: Boolean;
  begin
    e := @list[i];
    if e^.name >= nstrings then damaged;
    if e^.kind and $E0 <> 0 then Exit;
    if e^.kind and N_EXT = 0 then
    begin
      y := newsym(strings + e^.name);
      y^.hidden := True;
    end
    else y := find(strings + e^.name);
    macobjects[me].syms[i] := y;
    if e^.kind and N_EXT = 0 then begin y^.desc := e^.desc; y^.owner := me; end;
    s := e^.section - 1;
    case e^.kind and $E of
      0:
        begin
          if (e^.value = 0) or (e^.kind and N_EXT = 0) then
          begin
            ask(y, e^.desc and D_WEAKREF = 0);
            Exit;
          end;
          { a variable that several files may share: the largest counts }
          y^.strong := True;
          k := (e^.desc shr 8) and 15;
          if y^.state in [stNone, stUndefined] then
          begin
            y^.state := stCommon;
            y^.value := e^.value;
            y^.align := 1 shl k;
            y^.owner := me;
            y^.hidden := e^.kind and N_PEXT <> 0;
          end
          else if y^.state = stCommon then
          begin
            if Int64(e^.value) > y^.value then y^.value := e^.value;
            if 1 shl k > y^.align then y^.align := 1 shl k;
          end;
          Exit;
        end;
      N_INDR:
        begin
          if e^.value >= nstrings then damaged;
          y^.alias := find(strings + e^.value);
          ask(y^.alias, True);
          y^.state := stSpecial;
          Exit;
        end;
      N_ABS, N_SECT: ;
    else damaged;
    end;
    a := nil;
    if e^.kind and $E = N_SECT then
    begin
      if (s < 0) or (s >= nsects) then damaged;
      { nobody reads the section }
      if cuts[s].count = 0 then Exit;
      if (e^.value < sects[s].addr) or (e^.value > sects[s].addr + sects[s].size) then damaged;
      a := atomat(s, e^.value);
      if e^.desc and D_KEEP <> 0 then a^.keep := True;
    end;
    weak := (e^.desc and D_WEAKDEF <> 0) and (e^.kind and N_EXT <> 0);
    if y^.state in [stDefined, stAbsolute] then
    begin
      if weak or y^.weak then
        { seen by others if one of them is }
        if e^.kind and N_PEXT = 0 then y^.hidden := y^.hidden and (e^.desc and D_WEAKREF <> 0);
      if weak then begin if a <> nil then a^.lost := y; Exit; end;
      if not y^.weak then
      begin
        complain(name + ': ' + y^.name + ' is defined twice, also in ' + macobjects[y^.owner].name);
        Exit;
      end;
      Dec(y^.atom^.owned);
      y^.atom^.lost := y;
    end;
    y^.weak := weak;
    if e^.kind and N_EXT <> 0 then
      y^.hidden := (e^.kind and N_PEXT <> 0) or weak and (e^.desc and D_WEAKREF <> 0);
    y^.desc := e^.desc;
    y^.owner := me;
    y^.keep := y^.keep or (e^.desc and D_KEEP <> 0);
    if a = nil then
    begin
      y^.state := stAbsolute;
      y^.atom := nil;
      y^.value := e^.value;
    end
    else define(y, a, Int64(e^.value - sects[s].addr) - Int64(a^.from));
  end;

  { all relocations of a section, sorted by their places }
  procedure relocations(s: LongInt; out list_: PFix; out count: LongInt);
  var
    r: PReloc; i, k, n, num, kind, len: LongInt; f: PFix; bytes: PByte; pending: Int64; less: PSym; value: Int64;
    ext, pcrel: Boolean; swap: TFix; falling: Boolean;

    function content(at, len: LongInt): Int64;
    begin
      case len of
        3: Result := PInt64(bytes + at)^;
        2: Result := PLongInt(bytes + at)^;
        1: Result := PSmallInt(bytes + at)^;
      else Result := PShortInt(bytes + at)^;
      end;
    end;

    procedure unknown;
    begin
      fail(name + ': relocation ' + number(kind) + ' is not known to this linker');
    end;

    { of the symbol, or of the address that stands there }
    procedure towards(address: QWord);
    begin
      if ext then
      begin
        if (num >= nsyms) or (macobjects[me].syms[num] = nil) then damaged;
        f^.target := macobjects[me].syms[num];
      end
      else f^.target := symat(num - 1, address, f^.addend);
    end;

  begin
    n := sects[s].nreloc;
    list_ := nil;
    count := 0;
    if n = 0 then Exit;
    if (n < 0) or (Int64(sects[s].reloff) + Int64(n) * 8 > size) then damaged;
    r := PReloc(image + sects[s].reloff);
    bytes := image + sects[s].offset;
    list_ := memory(Int64(n) * SizeOf(TFix));
    pending := 0;
    less := nil;
    f := list_;
    for i := 0 to n - 1 do
    begin
      num := r[i].info and $FFFFFF;
      pcrel := r[i].info and $1000000 <> 0;
      len := r[i].info shr 25 and 3;
      ext := r[i].info and $8000000 <> 0;
      kind := r[i].info shr 28;
      if (r[i].address < 0) or (r[i].address + (1 shl len) > Int64(sects[s].size)) then damaged;
      if (cpu = CPU_ARM64) and (kind = 10) then
      begin
        { comes before the one it belongs to }
        pending := num;
        if num >= $800000 then pending := num - $1000000;
        Continue;
      end;
      f^.at := r[i].address;
      f^.addend := 0;
      f^.less := nil;
      { these two are the same for both processors but for their numbers }
      if (cpu = CPU_X86_64) and (kind = 5) or (cpu = CPU_ARM64) and (kind = 1) then
      begin
        if not ext then unknown;
        towards(0);
        less := f^.target;
        Continue;
      end;
      if kind = 0 then
      begin
        if len < 2 then unknown;
        value := content(r[i].address, len);
        if pcrel then unknown;
        if (len = 2) and not ext then value := LongWord(value);
        towards(value);
        if ext then f^.addend := value;
        Inc(f^.addend, pending);
        if less <> nil then
        begin
          f^.less := less;
          if len = 3 then f^.kind := FIX_DIFF else f^.kind := FIX_DIFF32;
        end
        else if len = 3 then f^.kind := FIX_PTR
        else f^.kind := FIX_PTR32;
      end
      else if less <> nil then damaged
      else if cpu = CPU_X86_64 then
      begin
        if len <> 2 then unknown;
        case kind of
          1, 6, 7, 8: f^.kind := FIX_REL32;
          2: f^.kind := FIX_CALL32;
          3: f^.kind := FIX_GOTLOAD;
          4: f^.kind := FIX_GOTREL;
          9: f^.kind := FIX_TLVLOAD;
        else unknown;
        end;
        value := content(r[i].address, 2);
        k := 0;
        if kind >= 6 then k := 1 shl (kind - 6);
        if kind = 9 then k := 0;
        if ext then begin towards(0); f^.addend := value - 4; end
        else
        begin
          towards(sects[s].addr + r[i].address + 4 + k + value);
          Dec(f^.addend, 4 + k);
        end;
      end
      else
      begin
        case kind of
          2: f^.kind := FIX_CALL26;
          3: f^.kind := FIX_PAGE;
          4: f^.kind := FIX_LOW;
          5: f^.kind := FIX_GOTPAGE;
          6: f^.kind := FIX_GOTLOW;
          7: f^.kind := FIX_GOTREL;
          8: f^.kind := FIX_TLVPAGE;
          9: f^.kind := FIX_TLVLOW;
        else unknown;
        end;
        if (len <> 2) or not ext or (kind = 7) and not pcrel then unknown;
        towards(0);
        f^.addend := pending;
      end;
      pending := 0;
      less := nil;
      if (f^.kind = FIX_GOTLOAD) and ((f^.at < 2) or (bytes[f^.at - 2] <> $8B)) or
         (f^.kind = FIX_GOTLOW) and (PLongWord(bytes + f^.at)^ and $FFC00000 <> $F9400000) or (f^.kind = FIX_GOTREL) then
        f^.target^.needgot := True;
      Inc(f);
      Inc(count);
    end;
    { most compilers write them from the end to the beginning }
    falling := True;
    for i := 1 to count - 1 do if list_[i].at > list_[i - 1].at then begin falling := False; Break; end;
    if falling then
      for i := 0 to count div 2 - 1 do begin swap := list_[i]; list_[i] := list_[count - 1 - i]; list_[count - 1 - i] := swap; end;
    sortfixes(list_, count);
  end;

  { what a section of pointers to symbols points to stands in another table }
  procedure pointers(s: LongInt; indirect: PLongWord; count: LongInt);
  var i, k: LongInt; a: PAtom;
  begin
    a := cuts[s].first;
    for i := 0 to cuts[s].count - 1 do
    begin
      k := LongInt(sects[s].reserved1) + i;
      if (k >= count) or (indirect[k] and $C0000000 <> 0) or (a[i].nfix > 0) then Continue;
      if LongInt(indirect[k]) >= nsyms then damaged;
      a[i].fixes := memory(SizeOf(TFix));
      a[i].nfix := 1;
      a[i].fixes^.kind := FIX_PTR;
      a[i].fixes^.target := macobjects[me].syms[indirect[k]];
    end;
  end;

  procedure addunwind(y: PSym; at: Int64; u: PUnwind);
  var a: PAtom; w: ^PUnwind;
  begin
    if y^.atom = nil then Exit;
    a := y^.atom;
    { a symbol that others know may lead to that of another file, which has its own }
    if a^.owner <> me then Exit;
    u^.at := y^.value + at;
    w := @a^.unwind;
    while (w^ <> nil) and (w^^.at < u^.at) do w := @w^^.next;
    u^.next := w^;
    w^ := u;
  end;

  { the short form: 32 bytes for each procedure }
  procedure shortunwind(s: LongInt);
  var f: PFix; n, i, k: LongInt; u: PUnwind; bytes: PByte; y: PSym; at: Int64;
  begin
    relocations(s, f, n);
    bytes := image + sects[s].offset;
    k := 0;
    for i := 0 to LongInt(sects[s].size div 32) - 1 do
    begin
      u := memory(SizeOf(TUnwind));
      u^.len := PLongInt(bytes + i * 32 + 8)^;
      u^.encoding := PLongWord(bytes + i * 32 + 12)^;
      y := nil;
      at := 0;
      while (k < n) and (f[k].at < (i + 1) * 32) do
      begin
        case f[k].at and 31 of
          0: begin y := f[k].target; at := f[k].addend; end;
          16: u^.personality := f[k].target;
          24: begin u^.lsda := f[k].target; u^.lsdaadd := f[k].addend; end;
        end;
        Inc(k);
      end;
      if y <> nil then addunwind(y, at, u);
    end;
  end;

  { the long form }
  procedure longunwind(s: LongInt);
  var
    f: PFix; n, at, next, here_, i: LongInt; bytes: PByte; base: QWord; r, c: PFrameRule; mine: array of record at: LongInt; r: PFrameRule; end;
    id: LongWord; letters: PChar; u, old: PUnwind; len: Int64; count: LongInt; b: Byte; mode: LongWord;

    function uleb: QWord;
    var shift: LongInt; b: Byte;
    begin
      Result := 0;
      shift := 0;
      repeat
        if here_ >= next then begin damaged; Exit; end;
        b := bytes[here_];
        Inc(here_);
        if shift < 64 then Result := Result or QWord(b and 127) shl shift;
        Inc(shift, 7);
      until b < 128;
    end;

    function sizeof_(encoding: Byte): LongInt;
    begin
      case encoding and 15 of
        0, 4, 12: Result := 8;
        3, 11: Result := 4;
      else begin Result := 8; fail(name + ': __eh_frame has addresses of a kind that is not known to this linker'); end;
      end;
    end;

    { the address that is written at here_, how far it is from there }
    function towards(encoding: Byte; out addend: Int64): PSym;
    var value: Int64; k: LongInt;
    begin
      Result := nil;
      addend := 0;
      for k := 0 to n - 1 do
        if f[k].at = here_ then
        begin
          addend := f[k].addend;
          { the difference to this place, or to one before it }
          if f[k].less <> nil then Inc(addend, here_ - f[k].less^.value);
          if (f[k].less <> nil) or (f[k].kind in [FIX_PTR, FIX_GOTREL]) then Exit(f[k].target);
          damaged;
        end
        else if f[k].at > here_ then Break;
      if sizeof_(encoding) = 8 then value := PInt64(bytes + here_)^ else value := PLongInt(bytes + here_)^;
      if value = 0 then Exit;
      if encoding and $70 = $10 then Inc(value, base + here_);
      k := sectionat(value);
      if k >= 0 then Result := symat(k, value, addend);
    end;

  begin
    { for the differences between places in it }
    cuts[s].first := memory(SizeOf(TAtom));
    cuts[s].count := 1;
    cuts[s].first^.owner := me;
    cuts[s].first^.gone := True;
    for i := firstof[s] to firstof[s + 1] - 1 do
      if list[order_[i]].kind and N_EXT = 0 then
      with macobjects[me].syms[order_[i]]^ do begin atom := cuts[s].first; value := list[order_[i]].value - sects[s].addr; state := stDefined; end;
    relocations(s, f, n);
    bytes := image + sects[s].offset;
    base := sects[s].addr;
    at := 0;
    count := 0;
    mine := nil;
    while Int64(at) + 8 <= Int64(sects[s].size) do
    begin
      { where this one's relocations begin }
      while (n > 0) and (f^.at < at) do begin Inc(f); Dec(n); end;
      id := PLongWord(bytes + at)^;
      if id = 0 then begin Inc(at, 4); Continue; end;
      if (id >= $FFFFFFF0) or (Int64(at) + 4 + id > Int64(sects[s].size)) then damaged;
      next := at + 4 + LongInt(id);
      r := memory(SizeOf(TFrameRule));
      r^.bytes := bytes + at;
      r^.size := next - at;
      id := PLongWord(bytes + at + 4)^;
      if (n > 0) and (f^.at = at + 4) and (f^.less <> nil) then
        id := LongWord(f^.less^.value - f^.target^.value - f^.addend);
      here_ := at + 8;
      if id = 0 then
      begin
        Inc(here_);
        letters := PChar(bytes + here_);
        while (here_ < next) and (bytes[here_] <> 0) do Inc(here_);
        Inc(here_);
        uleb;
        uleb;
        uleb;
        r^.lsdas := $FF;
        if letters^ = 'z' then
        begin
          r^.augmented := True;
          uleb;
          Inc(letters);
          while letters^ <> #0 do
          begin
            case letters^ of
              'R': begin r^.pointers := bytes[here_]; Inc(here_); end;
              'L': begin r^.lsdas := bytes[here_]; Inc(here_); end;
              'P':
                begin
                  b := bytes[here_];
                  Inc(here_);
                  r^.personalityat := here_ - at;
                  r^.personality := towards(b, len);
                  if (sizeof_(b) <> 4) or (b and $90 <> $90) then
                    fail(name + ': __eh_frame has addresses of a kind that is not known to this linker');
                  Inc(here_, 4);
                end;
            end;
            Inc(letters);
          end;
        end
        else if letters^ <> #0 then fail(name + ': __eh_frame is of a kind that is not known to this linker');
      end
      else
      begin
        c := nil;
        for i := count - 1 downto 0 do
          if mine[i].at = at + 4 - LongInt(id) then begin c := mine[i].r; Break; end;
        if (c = nil) or (c^.common <> nil) then damaged;
        r^.common := c;
        r^.target := towards(c^.pointers, r^.targetadd);
        Inc(here_, sizeof_(c^.pointers));
        if sizeof_(c^.pointers) = 8 then len := PInt64(bytes + here_)^ else len := PLongInt(bytes + here_)^;
        Inc(here_, sizeof_(c^.pointers));
        if c^.augmented then
        begin
          i := uleb;
          if (i > 0) and (c^.lsdas <> $FF) then
          begin
            r^.lsdaat := here_ - at;
            r^.lsda := towards(c^.lsdas, r^.lsdaadd);
          end;
        end;
        if (r^.target <> nil) and (r^.target^.atom <> nil) then
        begin
          if cpu = CPU_ARM64 then mode := $03000000 else mode := $04000000;
          { is there a short form that will do? }
          old := r^.target^.atom^.unwind;
          while (old <> nil) and (old^.at <> r^.target^.value + r^.targetadd) do old := old^.next;
          if old = nil then
          begin
            u := memory(SizeOf(TUnwind));
            u^.len := len;
            u^.encoding := mode;
            u^.rule := r;
            addunwind(r^.target, r^.targetadd, u);
          end
          else if old^.encoding and $0F000000 = mode then
          begin
            old^.rule := r;
            old^.personality := nil;
            old^.lsda := nil;
            old^.encoding := mode;
          end;
        end;
      end;
      if lastrule = nil then rules := r else lastrule^.next := r;
      lastrule := r;
      if count = Length(mine) then SetLength(mine, count * 2 + 16);
      mine[count].at := at;
      mine[count].r := r;
      Inc(count);
      at := next;
    end;
    cuts[s].count := 0;
  end;

  { a file may say what libraries it needs }
  procedure option(at: Int64);
  var words: TNames; i, n: LongInt; q, stop: PChar; one: TMacInput;
  begin
    n := PLongInt(image + at + 8)^;
    q := PChar(image + at + 12);
    stop := PChar(image + at + PLongWord(image + at + 4)^);
    words := nil;
    for i := 1 to n do
    begin
      if q >= stop then Break;
      SetLength(words, i);
      words[i - 1] := q;
      Inc(q, StrLen(q) + 1);
    end;
    one := input('');
    if (Length(words) = 2) and (words[0] = '-framework') then
    begin
      one.kind := inFramework;
      one.name := words[1];
    end
    else if (Length(words) = 1) and (Copy(words[0], 1, 2) = '-l') then
    begin
      one.kind := inLibrary;
      one.name := Copy(words[0], 3, Length(words[0]));
    end
    else Exit;
    one.optional := True;
    laterinput(one);
  end;

  procedure debugsection(s: LongInt);
  var p: PByte; n: LongInt;
  begin
    p := image + sects[s].offset;
    n := sects[s].size;
    with macobjects[me] do
      case title of
        '__debug_info': begin info := p; infosize := n; end;
        '__debug_abbrev': begin abbrev := p; abbrevsize := n; end;
        '__debug_str': begin strings := p; stringssize := n; end;
        '__debug_line_str': begin linestrings := p; linestringssize := n; end;
        '__debug_str_offs': begin offsets := p; offsetssize := n; end;
      end;
  end;

var
  f: PFix; a: PAtom; indirect: PLongWord; nindirect: LongInt; b: LongInt;
begin
  if verbose then WriteLn(name);
  if (size < 32) or (PLongWord(image)^ <> $FEEDFACF) then
  begin
    if (size > 4) and ((PLongWord(image)^ = $0B17C0DE) or (PLongWord(image)^ = $DEC04342)) then
      fail(name + ' holds code for LLVM that is not yet translated (LTO)');
    fail(name + ' is not an object file for macOS');
  end;
  if cpu = 0 then cpu := PLongWord(image + 4)^;
  if PLongWord(image + 4)^ <> cpu then fail(name + ' is for another processor');
  if (cpu <> CPU_X86_64) and (cpu <> CPU_ARM64) then fail(name + ' is for a processor that is not known to this linker');
  if PLongWord(image + 12)^ <> 1 then fail(name + ' is not an object file');
  me := Length(macobjects);
  SetLength(macobjects, me + 1);
  macobjects[me].name := name;
  macobjects[me].time := time;
  cutting := PLongWord(image + 24)^ and $2000 <> 0;
  ncmds := PLongInt(image + 16)^;
  at := 32;
  sects := nil;
  nsects := 0;
  list := nil;
  nsyms := 0;
  strings := nil;
  nstrings := 0;
  indirect := nil;
  nindirect := 0;
  for i := 1 to ncmds do
  begin
    if at + 8 > size then damaged;
    kind := PLongWord(image + at)^;
    cmdsize := PLongWord(image + at + 4)^;
    if (cmdsize < 8) or (at + cmdsize > size) then damaged;
    case kind of
      $19:
        begin
          if sects <> nil then damaged;
          nsects := PLongInt(image + at + 64)^;
          if (nsects < 0) or (72 + Int64(nsects) * SizeOf(TMacSection) > cmdsize) then damaged;
          sects := PMacSection(image + at + 72);
        end;
      2:
        begin
          nsyms := PLongInt(image + at + 12)^;
          nstrings := PLongWord(image + at + 20)^;
          if (nsyms < 0) or (Int64(PLongWord(image + at + 8)^) + Int64(nsyms) * SizeOf(TNlist) > size) or
             (Int64(PLongWord(image + at + 16)^) + nstrings > size) then damaged;
          list := PNlist(image + PLongWord(image + at + 8)^);
          strings := PChar(image + PLongWord(image + at + 16)^);
        end;
      $B:
        begin
          indirect := PLongWord(image + PLongWord(image + at + 56)^);
          nindirect := PLongInt(image + at + 60)^;
          if (nindirect < 0) or (Int64(PLongWord(image + at + 56)^) + Int64(nindirect) * 4 > size) then damaged;
        end;
      $2D: option(at);
    end;
    Inc(at, cmdsize);
  end;
  for i := 0 to nsects - 1 do
    if not (sects[i].flags and 255 in [S_ZEROFILL, S_GB_ZEROFILL, S_THREAD_ZEROFILL]) and
       ((sects[i].size > size) or (Int64(sects[i].offset) + Int64(sects[i].size) > size)) then damaged;
  { the symbols of each section by address }
  cuts := nil;
  order_ := nil;
  firstof := nil;
  SetLength(cuts, nsects);
  SetLength(firstof, nsects + 2);
  SetLength(order_, nsyms);
  for i := 0 to nsyms - 1 do
  begin
    if list[i].name >= nstrings then damaged;
    if (list[i].kind and $E0 = 0) and (list[i].kind and $E = N_SECT) then
    begin
      if (list[i].section = 0) or (list[i].section > nsects) then damaged;
      Inc(firstof[list[i].section + 1]);
    end;
  end;
  for i := 1 to nsects + 1 do Inc(firstof[i], firstof[i - 1]);
  for i := 0 to nsyms - 1 do
    if (list[i].kind and $E0 = 0) and (list[i].kind and $E = N_SECT) then
    begin
      order_[firstof[list[i].section]] := i;
      Inc(firstof[list[i].section]);
    end;
  { now each entry is where the next section begins: firstof[s] for s from 0 }
  framesat := -1;
  unwindat := -1;
  for i := 0 to nsects - 1 do sort(firstof[i], firstof[i + 1] - 1);
  for i := 0 to nsects - 1 do
  begin
    title := partname(sects[i], segment);
    if segment = '__LD' then begin if title = '__compact_unwind' then unwindat := i; end
    else if (sects[i].flags and A_DEBUG <> 0) or (segment = '__DWARF') then debugsection(i)
    else if (segment = '__TEXT') and (title = '__eh_frame') then framesat := i
    else if segment <> '__LLVM' then cut(i);
  end;
  SetLength(macobjects[me].syms, nsyms);
  for i := 0 to nsyms - 1 do symbol(i);
  for i := 0 to nsects - 1 do
    if cuts[i].count > 0 then
    begin
      relocations(i, f, n);
      a := cuts[i].first;
      k := 0;
      for b := 0 to cuts[i].count - 1 do
      begin
        a[b].fixes := f + k;
        while (k < n) and ((b = cuts[i].count - 1) or (f[k].at < Int64(a[b + 1].from))) do
        begin
          Dec(f[k].at, a[b].from);
          Inc(a[b].nfix);
          Inc(k);
        end;
      end;
      if sects[i].flags and 255 = S_POINTERS then pointers(i, indirect, nindirect);
    end;
  if unwindat >= 0 then shortunwind(unwindat);
  if framesat >= 0 then longunwind(framesat);
  SetLength(macobjects[me].atoms, nsects);
  for i := 0 to nsects - 1 do
  begin
    macobjects[me].atoms[i].first := cuts[i].first;
    macobjects[me].atoms[i].count := cuts[i].count;
  end;
end;

{ ---- files ---- }

function input(const name: string): TMacInput;
begin
  Result.name := name;
  Result.kind := inFile;
  Result.weak := False;
  Result.whole := False;
  Result.passed := False;
  Result.needed := False;
  Result.hidden := False;
  Result.optional := False;
end;

procedure laterinput(const input: TMacInput);
var i: LongInt;
begin
  if input.kind <> inFile then
    for i := 0 to High(inputs) do
      if (inputs[i].kind = input.kind) and (inputs[i].name = input.name) then
      begin
        if input.optional then Exit;
        if not inputs[i].optional then
        begin
          { said twice }
          inputs[i].weak := inputs[i].weak and input.weak;
          inputs[i].passed := inputs[i].passed or input.passed;
          inputs[i].needed := inputs[i].needed or input.needed;
          if i >= read_ then Exit;
        end;
      end;
  SetLength(inputs, Length(inputs) + 1);
  inputs[High(inputs)] := input;
end;

function filetime(const name: string): Int64;
{$ifdef UNIX}
var s: stat;
begin
  Result := 0;
  if fpStat(name, s) = 0 then Result := s.st_mtime;
end;
{$else}
begin
  Result := 0;
end;
{$endif}

function linesof(const name: string): TNames;
var s: string; i, from, n: LongInt;
begin
  Result := nil;
  if not load(name, s) then fail('cannot read ' + name);
  s := s + #10;
  n := 0;
  from := 1;
  for i := 1 to Length(s) do
    if s[i] in [#10, #13] then
    begin
      if i > from then
      begin
        if n = Length(Result) then SetLength(Result, n * 2 + 64);
        Result[n] := Copy(s, from, i - from);
        Inc(n);
      end;
      from := i + 1;
    end;
  SetLength(Result, n);
end;

{ takes a file out of an archive }
procedure take(m: LongInt);
var a: ^TMacArchive; e: ^TMember; image: PByte;
begin
  a := @archives[members[m].archive];
  if a^.taken[members[m].member] then Exit;
  a^.taken[members[m].member] := True;
  e := @a^.members[members[m].member];
  { numbers in it are to be at addresses that suit them }
  image := memory(e^.size + 1);
  if e^.size > 0 then Move(a^.data[e^.from + 1], image^, e^.size);
  addobject(a^.name + '(' + e^.name + ')', e^.time, image, e^.size);
end;

{ does it have a class or a category? }
function hasobjc(p: PByte; size: Int64): Boolean;
var i, k, n: LongInt; at: Int64; s: PMacSection; segment, title: string;
begin
  Result := False;
  at := 32;
  for i := 1 to PLongInt(p + 16)^ do
  begin
    if (at + 8 > size) or (at + PLongWord(p + at + 4)^ > size) or (PLongWord(p + at + 4)^ < 8) then Exit;
    if PLongWord(p + at)^ = $19 then
    begin
      n := PLongInt(p + at + 64)^;
      if 72 + Int64(n) * SizeOf(TMacSection) > PLongWord(p + at + 4)^ then Exit;
      s := PMacSection(p + at + 72);
      for k := 0 to n - 1 do
      begin
        title := partname(s[k], segment);
        if (title = '__objc_classlist') or (title = '__objc_catlist') or (title = '__swift5_types') then Exit(True);
      end;
    end;
    Inc(at, PLongWord(p + at + 4)^);
  end;
end;

procedure addarchive(const name, data: string; whole: Boolean);
var
  a: ^TMacArchive; at: Int64; m: TMember; i, k, n, first, count: LongInt; p: PByte; list: PNlist; strings: PChar; nstrings: LongWord;
  c, size: Int64; some: Boolean;
begin
  SetLength(archives, Length(archives) + 1);
  a := @archives[High(archives)];
  a^.name := name;
  a^.data := data;
  at := 0;
  n := 0;
  while nextmember(data, at, m) do
  begin
    if Copy(m.name, 1, 9) = '__.SYMDEF' then Continue;
    if n = Length(a^.members) then SetLength(a^.members, n * 2 + 16);
    a^.members[n] := m;
    Inc(n);
  end;
  SetLength(a^.members, n);
  SetLength(a^.taken, n);
  first := Length(members);
  SetLength(members, first + n);
  some := n = 0;
  for i := 0 to n - 1 do
  begin
    members[first + i].archive := High(archives);
    members[first + i].member := i;
    p := PByte(@a^.data[1]) + a^.members[i].from;
    size := a^.members[i].size;
    if (size < 32) or (PLongWord(p)^ <> $FEEDFACF) then begin a^.taken[i] := not whole; Continue; end;
    if (cpu <> 0) and (PLongWord(p + 4)^ <> cpu) then begin a^.taken[i] := True; Continue; end;
    some := True;
    c := 32;
    for k := 1 to PLongInt(p + 16)^ do
    begin
      if (c + 24 > size) or (PLongWord(p + c + 4)^ < 8) then Break;
      if PLongWord(p + c)^ = 2 then
      begin
        count := PLongInt(p + c + 12)^;
        nstrings := PLongWord(p + c + 20)^;
        if (Int64(PLongWord(p + c + 8)^) + Int64(count) * SizeOf(TNlist) > size) or (Int64(PLongWord(p + c + 16)^) + nstrings > size) then Break;
        list := PNlist(p + PLongWord(p + c + 8)^);
        strings := PChar(p + PLongWord(p + c + 16)^);
        while count > 0 do
        begin
          if (list^.kind and $E0 = 0) and (list^.kind and N_EXT <> 0) and ((list^.kind and $E <> 0) or (list^.value <> 0)) and
             (list^.name < nstrings) then
            offer(strings + list^.name, StrLen(strings + list^.name), -1 - (first + i), 0);
          Inc(list);
          Dec(count);
        end;
        Break;
      end;
      Inc(c, PLongWord(p + c + 4)^);
    end;
  end;
  if not some then complain(name + ' has nothing for this processor');
  for i := 0 to n - 1 do
    { not through a, as another one may be added }
    if not archives[members[first + i].archive].taken[i] and
       (whole or wholearchives or objcarchives and
        hasobjc(PByte(@archives[members[first + i].archive].data[1]) + archives[members[first + i].archive].members[i].from,
          archives[members[first + i].archive].members[i].size)) then
      take(first + i);
end;

procedure addinput(const one: TMacInput);
var path, s: string; lib, i: LongInt;
begin
  path := one.name;
  lib := -1;
  case one.kind of
    inLibrary: path := librarypath(one.name);
    inFramework:
      begin
        { -framework name,suffix }
        path := one.name;
        if Pos(',', path) > 0 then SetLength(path, Pos(',', path) - 1);
        path := frameworkpath(path);
      end;
  else ;
  end;
  s := '';
  if path = '' then
  begin
    lib := systemlibrary(one.name, one.kind = inFramework);
    if lib < 0 then
    begin
      if one.optional then Exit;
      if one.kind = inFramework then complain('there is no framework ' + one.name)
      else complain('there is no library ' + one.name);
      Exit;
    end;
  end
  else
  begin
    if not load(path, s) then fail('cannot read ' + path);
    if not thin(s) then
    begin
      complain(path + ' has nothing for this processor');
      Exit;
    end;
    if Copy(s, 1, Length(ARMAG)) = ARMAG then begin addarchive(path, s, one.whole); Exit; end;
    if not islibrary(s) and (path <> loader) then
    begin
      SetLength(images, Length(images) + 1);
      images[High(images)] := s;
      addobject(path, filetime(path), PByte(PChar(images[High(images)])), Length(s));
      Exit;
    end;
    lib := addmaclibrary(path, s);
    if lib < 0 then Exit;
  end;
  for i := 0 to lib - 1 do
    if maclibraries[i].name = maclibraries[lib].name then
    begin
      { the same one by another name: its names were offered before }
      maclibraries[i].needed := maclibraries[i].needed or one.needed or not one.optional;
      maclibraries[i].passed := maclibraries[i].passed or one.passed;
      Exit;
    end;
  maclibraries[lib].weak := one.weak;
  maclibraries[lib].needed := one.needed or not one.optional;
  maclibraries[lib].passed := one.passed;
end;

{ clang calls _objc_msgSend$name for short; this makes such a procedure }
procedure messenger(y: PSym);
const
  ARM: array[0..7] of LongWord = ($90000001, $F9400021, $90000010, $F9400210, $D61F0200, $D4200020, $D4200020, $D4200020);
  INTEL: array[0..12] of Byte = ($48, $8B, $35, 0, 0, 0, 0, $FF, $25, 0, 0, 0, 0);
var name, pointer_, code: PAtom; send: PSym; f: PFix;

  procedure fix(at, kind: LongInt; target: PSym; addend: Int64);
  begin
    f^.at := at;
    f^.kind := kind;
    f^.target := target;
    f^.addend := addend;
    Inc(f);
  end;

begin
  name := newatom(part('__TEXT', '__objc_methname', S_CSTRING, 0), PByte(y^.name + 14), StrLen(y^.name + 14) + 1, 1);
  fold(name);
  pointer_ := newatom(part('__DATA', '__objc_selrefs', S_LITERAL_POINTERS, A_KEEP), memory(8), 8, 8);
  f := memory(SizeOf(TFix));
  pointer_^.fixes := f;
  pointer_^.nfix := 1;
  fix(0, FIX_PTR, selfof(name), 0);
  send := find('_objc_msgSend');
  ask(send, True);
  send^.needgot := True;
  f := memory(4 * SizeOf(TFix));
  if cpu = CPU_ARM64 then
  begin
    code := newatom(part('__TEXT', '__objc_stubs', S_REGULAR, A_ONLYCODE or A_CODE), memory(32), 32, 32);
    Move(ARM, code^.bytes^, 32);
    code^.fixes := f;
    code^.nfix := 4;
    fix(0, FIX_PAGE, selfof(pointer_), 0);
    fix(4, FIX_LOW, selfof(pointer_), 0);
    fix(8, FIX_GOTPAGE, send, 0);
    fix(12, FIX_GOTLOW, send, 0);
  end
  else
  begin
    code := newatom(part('__TEXT', '__objc_stubs', S_REGULAR, A_ONLYCODE or A_CODE), memory(16), 13, 16);
    Move(INTEL, code^.bytes^, 13);
    code^.fixes := f;
    code^.nfix := 2;
    fix(3, FIX_REL32, selfof(pointer_), -4);
    fix(9, FIX_GOTREL, send, -4);
  end;
  define(y, code, 0);
  y^.hidden := True;
end;

{ symbols that only the linker knows: where a section or a segment begins and ends }
function special(name: PChar): Boolean;
begin
  Result := startswith(name, 'section$start$') or startswith(name, 'section$end$') or startswith(name, 'segment$start$') or
    startswith(name, 'segment$end$') or (StrComp(name, '__mh_execute_header') = 0) or (StrComp(name, '__mh_dylib_header') = 0) or
    (StrComp(name, '__mh_bundle_header') = 0) or (StrComp(name, '___dso_handle') = 0);
end;

procedure readinputs;
var y: PSym; o: POffer; i: LongInt; list: PSyms; a: PAtom; p, libs: LongInt; one: TMacInput;
begin
  for i := 0 to High(roots) do ask(findsym(roots[i]), True);
  repeat
    { not in the array, which grows meanwhile }
    while read_ < Length(inputs) do
    begin
      Inc(read_);
      one := inputs[read_ - 1];
      addinput(one);
    end;
    libs := Length(maclibraries);
    { new libraries may have what was not found before }
    if libs <> lookedlibs then looked := 0;
    lookedlibs := libs;
    while looked < nwaiting do
    begin
      y := waiting[looked];
      Inc(looked);
      if y^.state <> stUndefined then Continue;
      if special(y^.name) then begin y^.state := stSpecial; y^.hidden := True; Continue; end;
      o := offered(y^.name);
      if (o = nil) or (o^.from = Low(LongInt)) then
      begin
        if startswith(y^.name, '_objc_msgSend$') then messenger(y);
        Continue;
      end;
      if o^.from < 0 then begin take(-1 - o^.from); Continue; end;
      y^.state := stLibrary;
      y^.lib := o^.from;
      y^.flags := o^.flags;
    end;
  until read_ = Length(inputs);
  { variables that several files share and nobody gave a value }
  list := allsyms;
  for i := 0 to High(list) do
    if list[i]^.state = stCommon then
    begin
      a := newatom(part('__DATA', '__common', S_ZEROFILL, 0), nil, list[i]^.value, list[i]^.align);
      a^.owner := list[i]^.owner;
      define(list[i], a, 0);
    end
    else if list[i]^.state = stUndefined then
    begin
      if dynamiclookup or guessing then list[i]^.state := stOpen
      else for p := 0 to High(lookups) do if lookups[p] = list[i]^.name then list[i]^.state := stOpen;
    end;
  { those another file has }
  for i := 0 to High(parts) do
  begin
    a := parts[i]^.first;
    while a <> nil do
    begin
      if (a^.lost <> nil) and (a^.owned = 0) and (a^.instead = nil) and (a^.lost^.atom <> nil) and (a^.lost^.atom <> a) then
      begin
        a^.instead := a^.lost^.atom;
        a^.gone := True;
      end;
      a := a^.next;
    end;
  end;
end;

{ ---- order ---- }

procedure readorder(const name: string);
var lines: TNames; i, n, k: LongInt; y: PSym; s: string; a: PAtom;
begin
  lines := linesof(name);
  n := 0;
  for i := 0 to High(lines) do
  begin
    s := lines[i];
    k := Pos('#', s);
    if k > 0 then SetLength(s, k - 1);
    while (s <> '') and (s[Length(s)] in [' ', #9]) do SetLength(s, Length(s) - 1);
    while (s <> '') and (s[1] in [' ', #9]) do Delete(s, 1, 1);
    if s = '' then Continue;
    y := knownsym(s);
    if y = nil then
    begin
      { arm64:file.o:name }
      while Pos(':', s) > 0 do Delete(s, 1, Pos(':', s));
      y := knownsym(s);
    end;
    if (y = nil) or (y^.state <> stDefined) or (y^.atom = nil) then Continue;
    a := place(y^.atom);
    if a^.order > 0 then Continue;
    Inc(n);
    a^.order := n;
  end;
end;

{ ---- what is needed ---- }

procedure want(a: PAtom);
begin
  a := place(a);
  if a^.wanted or a^.gone then Exit;
  a^.wanted := True;
  a^.visit := marks;
  marks := a;
end;

procedure wantsym(y: PSym; by: PAtom);
var name: string; a: PAtom; i, k: LongInt; start_: string;
begin
  while y^.alias <> nil do begin y^.wanted := True; y := y^.alias; end;
  if y^.atom <> nil then begin y^.wanted := True; want(y^.atom); Exit; end;
  if y^.wanted then Exit;
  y^.wanted := True;
  if (y^.state = stUndefined) and not y^.told then
  begin
    y^.told := True;
    name := '';
    if (by <> nil) and (by^.owner >= 0) then name := macobjects[by^.owner].name + ': ';
    complain(name + 'nothing defines ' + y^.name);
  end;
  if (y^.state = stSpecial) and startswith(y^.name, 'section$') then
  begin
    { who asks where a section begins wants all of it }
    name := y^.name;
    for i := 1 to 2 do Delete(name, 1, Pos('$', name));
    for i := 0 to High(parts) do
    begin
      start_ := parts[i]^.segment + '$' + parts[i]^.name;
      { some segments have been divided since }
      k := Pos('_CONST$', start_);
      if (start_ <> name) and (k > 0) then Delete(start_, k, 6);
      if start_ <> name then Continue;
      a := parts[i]^.first;
      while a <> nil do begin want(a); a := a^.next; end;
    end;
  end;
end;

procedure markmac;
var i, k: LongInt; a: PAtom; list: PSyms; more: Boolean;

  procedure follow;
  var a: PAtom; i: LongInt; u: PUnwind;
  begin
    while marks <> nil do
    begin
      a := marks;
      marks := a^.visit;
      for i := 0 to a^.nfix - 1 do
      begin
        wantsym(a^.fixes[i].target, a);
        if a^.fixes[i].less <> nil then wantsym(a^.fixes[i].less, a);
      end;
      u := a^.unwind;
      while u <> nil do
      begin
        if u^.personality <> nil then wantsym(u^.personality, a);
        if u^.lsda <> nil then wantsym(u^.lsda, a);
        if u^.rule <> nil then
        begin
          u^.rule^.wanted := True;
          u^.rule^.common^.wanted := True;
          if u^.rule^.lsda <> nil then wantsym(u^.rule^.lsda, a);
          if u^.rule^.common^.personality <> nil then wantsym(u^.rule^.common^.personality, a);
        end;
        u := u^.next;
      end;
    end;
  end;

begin
  { visit is no longer needed for the literals }
  marks := nil;
  for i := 0 to High(roots) do wantsym(findsym(roots[i]), nil);
  list := allsyms;
  for i := 0 to High(list) do
    if list[i]^.keep and here(list[i]) then wantsym(list[i], nil);
  for i := 0 to High(parts) do
  begin
    a := parts[i]^.first;
    while a <> nil do
    begin
      if a^.keep or not deadstrip then want(a);
      a := a^.next;
    end;
  end;
  follow;
  { some things are of use only if what they speak of is there }
  repeat
    more := False;
    for i := 0 to High(parts) do
      if parts[i]^.attributes and A_SUPPORT <> 0 then
      begin
        a := parts[i]^.first;
        while a <> nil do
        begin
          if not a^.wanted and not a^.gone then
            for k := 0 to a^.nfix - 1 do
              if (a^.fixes[k].target^.atom <> nil) and place(a^.fixes[k].target^.atom)^.wanted then
              begin
                want(a);
                more := True;
                Break;
              end;
          a := a^.next;
        end;
      end;
    follow;
  until not more;
end;

{ ---- beginning and end ---- }

procedure startmac;
begin
  finishmac;
  FillChar(buckets, SizeOf(buckets), 0);
  FillChar(literals, SizeOf(literals), 0);
  startlibraries;
  read_ := 0;
  nwaiting := 0;
  looked := 0;
  lookedlibs := 0;
  imageinfo := False;
  marks := nil;
  rules := nil;
  lastrule := nil;
  deadstrip := False;
  wholearchives := False;
  objcarchives := False;
  dynamiclookup := False;
  loader := '';
end;

procedure finishmac;
var i: LongInt;
begin
  for i := 0 to High(parts) do Dispose(parts[i]);
  parts := nil;
  macobjects := nil;
  images := nil;
  archives := nil;
  members := nil;
  inputs := nil;
  waiting := nil;
  lookups := nil;
  roots := nil;
  finishlibraries;
end;

end.

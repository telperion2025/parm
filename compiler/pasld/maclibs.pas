{ maclibs.pas - what the shared libraries of a Mac offer to a program.

  Apple describes its libraries in text files (.tbd), which come with the
  developer tools. Without them the libraries themselves are of use: those of
  others are files, and those of macOS are all in one large cache, of which
  only what is asked for is read. And if there is neither, as on another
  system, the libraries of macOS are known by their names only; then it is
  left to the start of the program to find out whether they have what it
  wants.

  Everything that a library or an archive offers goes to one table. Who
  comes first in it, counts.

  Copyright (c) 2026 Andrew Christison. MIT licence (see LICENSE). }
unit maclibs;

{$mode objfpc}{$H+}{$R-}{$Q-}

interface

uses linkcore;

const
  CPU_X86_64 = $01000007;
  CPU_ARM64 = $0100000C;

  { what is said of a name }
  OFFER_WEAK = 1;               { a program may have its own, for all }
  OFFER_THREAD = 2;             { a variable of each thread }

type
  TMacLibrary = record
    name: string;               { as the program asks for it }
    current, compatible: LongWord;
    weak: Boolean;              { it may be missing }
    needed: Boolean;            { even if nothing of it is used }
    passed: Boolean;            { who links with the output gets this one, too }
    used, strong: Boolean;
    guessed: Boolean;           { nobody knows what is in it }
    ordinal: LongInt;           { its number in the program }
  end;

  POffer = ^TOffer;
  TOffer = record
    name: PChar;                { without a zero at the end }
    len: LongInt;
    hash: LongWord;
    from: LongInt;              { a library, or -1 and less: a file in an archive }
    flags: LongInt;
    next: POffer;
  end;

var
  cpu: LongWord;
  maclibraries: array of TMacLibrary;
  minimum, sdkversion: LongWord;        { of macOS: 10.15.2 is $0A0F02 }
  librarypaths, frameworkpaths: TNames;
  guessing: Boolean;            { a library was not found, but is known by name }

procedure startlibraries;
procedure finishlibraries;

procedure offer(name: PChar; len, from, flags: LongInt);
{ nil if nobody has it }
function offered(name: PChar): POffer;

{ 10.15.2 to $0A0F02 }
function version(const s: string): LongWord;
{ the part of a universal file that is for this processor }
function thin(var s: string): Boolean;
{ up to the zero; StrPas gives no more than 255 letters }
function textof(p: PChar): string;
{ a string that stays until the end }
function keep(const s: string): string;

{ s is the file name: a library or its description. False if it is neither }
function islibrary(const s: string): Boolean;
{ the number of the library; its names are offered }
function addmaclibrary(const name, s: string): LongInt;
{ -l and -framework: where is it? '' if there is no such file }
function librarypath(const name: string): string;
function frameworkpath(const name: string): string;
{ from what macOS has at hand; or by its name only. -1 if there is none }
function systemlibrary(const name: string; framework: Boolean): LongInt;

implementation

uses Strings;

const
  BUCKETS_ = 65536;

type
  TRead = function(at: QWord; size: SizeInt; out s: string): Boolean;

var
  buckets: array[0..BUCKETS_ - 1] of POffer;
  texts: array of string;
  visited: TNames;              { while the libraries behind a library are read }
  folder: string;               { of the file that names them }

function textof(p: PChar): string;
begin
  Result := p;
end;

{ ---- the table ---- }

function hashof(name: PChar; len: LongInt): LongWord;
var i: LongInt;
begin
  Result := 5381;
  for i := 0 to len - 1 do Result := Result * 33 + Ord(name[i]);
  Result := Result xor (Result shr 15);
end;

procedure offer(name: PChar; len, from, flags: LongInt);
var h: LongWord; o: POffer;
begin
  h := hashof(name, len);
  o := buckets[h and High(buckets)];
  while o <> nil do
  begin
    if (o^.hash = h) and (o^.len = len) and (CompareByte(o^.name^, name^, len) = 0) then Exit;
    o := o^.next;
  end;
  o := memory(SizeOf(TOffer));
  o^.name := name;
  o^.len := len;
  o^.hash := h;
  o^.from := from;
  o^.flags := flags;
  o^.next := buckets[h and High(buckets)];
  buckets[h and High(buckets)] := o;
end;

function offered(name: PChar): POffer;
var h: LongWord; len: LongInt;
begin
  len := StrLen(name);
  h := hashof(name, len);
  Result := buckets[h and High(buckets)];
  while (Result <> nil) and ((Result^.hash <> h) or (Result^.len <> len) or (CompareByte(Result^.name^, name^, len) <> 0)) do
    Result := Result^.next;
end;

{ offers a name that is not in a file as it is }
procedure offermade(const name: string; from, flags: LongInt);
var p: PChar;
begin
  if name = '' then Exit;
  p := memory(Length(name) + 1);
  Move(name[1], p^, Length(name));
  offer(p, Length(name), from, flags);
end;

{ ---- small things ---- }

function keep(const s: string): string;
begin
  SetLength(texts, Length(texts) + 1);
  texts[High(texts)] := s;
  Result := s;
end;

function version(const s: string): LongWord;
var i, n, part: LongInt; parts: array[0..2] of LongWord;
begin
  FillChar(parts, SizeOf(parts), 0);
  part := 0;
  n := 0;
  for i := 1 to Length(s) do
    case s[i] of
      '0'..'9': begin n := n * 10 + Ord(s[i]) - 48; parts[part] := n; end;
      '.': begin Inc(part); n := 0; if part > 2 then Break; end;
    else Break;
    end;
  if parts[0] > $FFFF then parts[0] := $FFFF;
  if parts[1] > 255 then parts[1] := 255;
  if parts[2] > 255 then parts[2] := 255;
  Result := parts[0] shl 16 or parts[1] shl 8 or parts[2];
end;

function big(const s: string; at: SizeInt): LongWord;
begin
  Result := LongWord(Ord(s[at + 1])) shl 24 or LongWord(Ord(s[at + 2])) shl 16 or LongWord(Ord(s[at + 3])) shl 8 or Ord(s[at + 4]);
end;

function thin(var s: string): Boolean;
var i, n, step, at: LongInt; from, size: QWord;
begin
  Result := True;
  if (Length(s) < 8) or ((big(s, 0) <> $CAFEBABE) and (big(s, 0) <> $CAFEBABF)) then Exit;
  step := 20;
  if big(s, 0) = $CAFEBABF then step := 32;
  n := big(s, 4);
  if (n < 0) or (n > 64) then Exit;
  for i := 0 to n - 1 do
  begin
    at := 8 + i * step;
    if at + step > Length(s) then Break;
    if (big(s, at) <> cpu) or ((cpu = CPU_ARM64) and (big(s, at + 4) and $FF = 2)) then Continue;
    if step = 20 then begin from := big(s, at + 8); size := big(s, at + 12); end
    else
    begin
      from := QWord(big(s, at + 8)) shl 32 or big(s, at + 12);
      size := QWord(big(s, at + 16)) shl 32 or big(s, at + 20);
    end;
    if (from > QWord(Length(s))) or (size > QWord(Length(s)) - from) then Break;
    s := Copy(s, from + 1, size);
    Exit;
  end;
  Result := False;
end;

function newlibrary: LongInt;
begin
  Result := Length(maclibraries);
  SetLength(maclibraries, Result + 1);
  with maclibraries[Result] do
  begin
    name := '';
    current := $10000;
    compatible := $10000;
    weak := False;
    needed := False;
    passed := False;
    used := False;
    strong := False;
    guessed := False;
    ordinal := 0;
  end;
end;

function visit(const name: string): Boolean;
var i: LongInt;
begin
  for i := 0 to High(visited) do if visited[i] = name then Exit(False);
  SetLength(visited, Length(visited) + 1);
  visited[High(visited)] := name;
  Result := True;
end;

{ ---- a library that is a file, or in the cache ---- }

{ the names stand in a tree, whose branches have parts of names }
procedure readtree(const s: string; from: LongInt);
var name: array[0..4095] of Char;

  procedure node(at: SizeInt; len, depth: LongInt);
  var size, flags, child: QWord; n, i, start: LongInt; next: SizeInt; ok: Boolean;

    function uleb: QWord;
    var shift: LongInt; b: Byte;
    begin
      Result := 0;
      shift := 0;
      repeat
        if at >= Length(s) then begin ok := False; Exit; end;
        b := Ord(s[at + 1]);
        Inc(at);
        if shift < 64 then Result := Result or QWord(b and 127) shl shift;
        Inc(shift, 7);
      until b < 128;
    end;

  begin
    ok := True;
    size := uleb;
    if not ok or (size > QWord(Length(s) - at)) or (depth > 512) then Exit;
    next := at + SizeInt(size);
    if size > 0 then
    begin
      flags := uleb;
      n := 0;
      if flags and 4 <> 0 then n := OFFER_WEAK;
      if flags and 3 = 1 then n := n or OFFER_THREAD;
      name[len] := #0;
      offermade(textof(name), from, n);
    end;
    at := next;
    if at >= Length(s) then Exit;
    n := Ord(s[at + 1]);
    Inc(at);
    start := len;
    for i := 1 to n do
    begin
      len := start;
      while (at < Length(s)) and (s[at + 1] <> #0) and (len < High(name)) do
      begin
        name[len] := s[at + 1];
        Inc(len);
        Inc(at);
      end;
      Inc(at);
      child := uleb;
      if not ok or (child >= QWord(Length(s))) then Exit;
      node(child, len, depth + 1);
    end;
  end;

begin
  if s <> '' then node(0, 0, 0);
end;

function u32(const s: string; at: SizeInt): LongWord;
begin
  if (at < 0) or (at + 4 > Length(s)) then Exit(0);
  Result := PLongWord(@s[at + 1])^;
end;

function u64(const s: string; at: SizeInt): QWord;
begin
  if (at < 0) or (at + 8 > Length(s)) then Exit(0);
  Result := PQWord(@s[at + 1])^;
end;

procedure behind(const name: string; from: LongInt); forward;

{ head: header and commands. lib = -1: this is a library behind another one,
  and what it has counts as that one's. bytes gives the tree and the symbols }
function readdylib(const head: string; var lib: LongInt; bytes: TRead; const file_: string): Boolean;
var
  i, k, n, count: LongInt; at, cmd, size: SizeInt; kind: LongWord; base: QWord; tree, symbols, strings: string;
  others: TNames; hidden: Boolean;

  function text(offset: LongWord): string;
  begin
    if (offset >= size) then Exit('');
    Result := textof(PChar(Copy(head, cmd + SizeInt(offset) + 1, size - SizeInt(offset)) + #0));
  end;

  { file offsets in the cache are those of the last part }
  function get(offset, len: QWord; out s: string): Boolean;
  begin
    s := '';
    Result := (len < 1 shl 30) and bytes(base + offset, len, s);
  end;

begin
  Result := False;
  others := nil;
  count := u32(head, 16);
  at := 32;
  base := 0;
  tree := '';
  hidden := True;
  if lib < 0 then begin lib := newlibrary; hidden := False; end;
  if not hidden then maclibraries[lib].name := file_;
  { a first time for where the names are }
  for i := 1 to count do
  begin
    size := u32(head, at + 4);
    if (size < 8) or (at + size > Length(head)) then Exit;
    if (u32(head, at) = $19) and (Copy(head, at + 9, 11) = '__LINKEDIT'#0) and (file_ = '') then
      base := u64(head, at + 24) - u64(head, at + 40);
    Inc(at, size);
  end;
  at := 32;
  for i := 1 to count do
  begin
    cmd := at;
    kind := u32(head, at);
    size := u32(head, at + 4);
    case kind of
      $D:
        if not hidden then
        begin
          maclibraries[lib].name := text(u32(head, at + 8));
          maclibraries[lib].current := u32(head, at + 16);
          maclibraries[lib].compatible := u32(head, at + 20);
        end;
      $8000001F:
        begin
          SetLength(others, Length(others) + 1);
          others[High(others)] := text(u32(head, at + 8));
        end;
      $22, $80000022:
        if u32(head, at + 44) > 0 then get(u32(head, at + 40), u32(head, at + 44), tree);
      $80000033:
        if u32(head, at + 12) > 0 then get(u32(head, at + 8), u32(head, at + 12), tree);
    end;
    Inc(at, size);
  end;
  if tree <> '' then readtree(tree, lib)
  else
  begin
    { an old one, or only a stub: from its symbols }
    at := 32;
    for i := 1 to count do
    begin
      if (u32(head, at) = 2) and get(u32(head, at + 8), QWord(u32(head, at + 12)) * 16, symbols) and
         get(u32(head, at + 16), u32(head, at + 20), strings) then
      begin
        strings := strings + #0;
        n := Length(symbols) div 16;
        for k := 0 to n - 1 do
          if (Ord(symbols[k * 16 + 5]) and $F1 = 1) and (Ord(symbols[k * 16 + 5]) and $E <> 0) and
             (u32(symbols, k * 16) < LongWord(Length(strings))) then
            offermade(textof(@strings[u32(symbols, k * 16) + 1]), lib, Ord(symbols[k * 16 + 7]) shr 7 and OFFER_WEAK);
      end;
      Inc(at, u32(head, at + 4));
    end;
  end;
  for i := 0 to High(others) do behind(others[i], lib);
  Result := True;
end;

var
  current: string;              { the library file that is being read }

function fromfile(at: QWord; size: SizeInt; out s: string): Boolean;
begin
  s := '';
  Result := (at <= QWord(Length(current))) and (QWord(size) <= QWord(Length(current)) - at);
  if Result then s := Copy(current, at + 1, size);
end;

function headof(const s: string): string;
begin
  Result := Copy(s, 1, 32 + SizeInt(u32(s, 20)));
end;

{ ---- the cache of macOS ---- }

type
  TMapping = record
    addr, size, offset: QWord;
    part: LongInt;
  end;

var
  looked: Boolean;              { for the cache }
  parts: array of File;
  mappings: array of TMapping;
  images: TNames;
  imageat: array of QWord;

function readpart(part: LongInt; offset: QWord; size: SizeInt; out s: string): Boolean;
var got: LongInt;
begin
  s := '';
  SetLength(s, size);
  {$I-}
  Seek(parts[part], offset);
  got := 0;
  if (IOResult = 0) and (size > 0) then BlockRead(parts[part], s[1], size, got);
  Result := (IOResult = 0) and (got = size);
  {$I+}
end;

function fromcache(at: QWord; size: SizeInt; out s: string): Boolean;
var i: LongInt;
begin
  s := '';
  for i := 0 to High(mappings) do
    if (at >= mappings[i].addr) and (at - mappings[i].addr < mappings[i].size) and
       (QWord(size) <= mappings[i].size - (at - mappings[i].addr)) then
      Exit(readpart(mappings[i].part, mappings[i].offset + (at - mappings[i].addr), size, s));
  Result := False;
end;

function addpart(const name: string; out head: string): Boolean;
var n, i, k: LongInt; mode: Byte; list, first: string;
begin
  Result := False;
  head := '';
  n := Length(parts);
  SetLength(parts, n + 1);
  mode := FileMode;
  FileMode := 0;
  Assign(parts[n], name);
  {$I-} Reset(parts[n], 1); {$I+}
  FileMode := mode;
  if IOResult <> 0 then begin SetLength(parts, n); Exit; end;
  { not into head twice: what an out parameter was is gone before the others are worked out }
  if not readpart(n, 0, 32, first) or (Copy(first, 1, 6) <> 'dyld_v') or (u32(first, 16) < 32) or (u32(first, 16) > 65536) or
     not readpart(n, 0, u32(first, 16), head) or (u32(head, 20) > 1000) or
     not readpart(n, u32(head, 16), u32(head, 20) * 32, list) then
  begin
    Close(parts[n]);
    SetLength(parts, n);
    Exit;
  end;
  for i := 0 to LongInt(u32(head, 20)) - 1 do
  begin
    k := Length(mappings);
    SetLength(mappings, k + 1);
    mappings[k].addr := u64(list, i * 32);
    mappings[k].size := u64(list, i * 32 + 8);
    mappings[k].offset := u64(list, i * 32 + 16);
    mappings[k].part := n;
  end;
  Result := True;
end;

procedure opencache;
const
  PLACES: array[0..2] of string = ('/System/Volumes/Preboot/Cryptexes/OS/System/Library/dyld/', '/System/Cryptexes/OS/System/Library/dyld/',
    '/System/Library/dyld/');
  ARM: array[0..1] of string = ('arm64e', 'arm64');
  INTEL: array[0..1] of string = ('x86_64', 'x86_64h');
var i, k, n, at: LongInt; name, head, list, other, paths: string; first: LongWord;
begin
  if looked then Exit;
  looked := True;
  name := '';
  head := '';
  for i := 0 to 5 do
  begin
    name := sysroot + PLACES[i div 2] + 'dyld_shared_cache_';
    if cpu = CPU_ARM64 then name := name + ARM[i and 1] else name := name + INTEL[i and 1];
    if addpart(name, head) then Break;
  end;
  if Length(parts) = 0 then Exit;
  if sdkversion = 0 then sdkversion := u32(head, $16C);
  { its other files }
  n := u32(head, $18C);
  if (Length(head) >= $190) and (n > 0) and (n < 1000) then
  begin
    at := u32(head, $188);
    if Length(head) >= $1D0 then
    begin
      if readpart(0, at, n * 56, list) then
        for i := 0 to n - 1 do addpart(name + textof(PChar(Copy(list, i * 56 + 25, 32) + #0)), other);
    end
    else for i := 1 to n do addpart(name + '.' + number(i), other);
  end;
  { its libraries }
  at := u32(head, $18);
  n := u32(head, $1C);
  if (n = 0) and (Length(head) >= $1C8) then begin at := u32(head, $1C0); n := u32(head, $1C4); end;
  if (n <= 0) or (n > 100000) or not readpart(0, at, n * 32, list) then Exit;
  { the names stand close together }
  first := u32(list, 24);
  k := High(LongInt);
  at := 0;
  for i := 0 to n - 1 do
  begin
    if u32(list, i * 32 + 24) < first then first := u32(list, i * 32 + 24);
    if LongInt(u32(list, i * 32 + 24)) > at then at := u32(list, i * 32 + 24);
  end;
  paths := '';
  k := at - LongInt(first) + 1024;
  while (k > 0) and not readpart(0, first, k, paths) do Dec(k, 64);
  if k <= 0 then Exit;
  paths := paths + #0;
  SetLength(images, n);
  SetLength(imageat, n);
  for i := 0 to n - 1 do
  begin
    imageat[i] := u64(list, i * 32);
    images[i] := textof(@paths[u32(list, i * 32 + 24) - first + 1]);
  end;
end;

function readcached(const name: string; var lib: LongInt): Boolean;
var i: LongInt; first, head: string;
begin
  opencache;
  Result := False;
  for i := 0 to High(images) do
    if images[i] = name then
    begin
      if not fromcache(imageat[i], 32, first) then Exit;
      if (u32(first, 0) <> $FEEDFACF) or (u32(first, 20) > 1 shl 20) or
         not fromcache(imageat[i], 32 + u32(first, 20), head) then Exit;
      Exit(readdylib(head, lib, @fromcache, ''));
    end;
end;

{ ---- descriptions ---- }

{ A description has several documents: the library, and then often those that
  stand behind it. This reads the one for name, or the first if name is ''.
  A document is

    install-name: '...'
    exports:
      - targets: [ x86_64-macos, arm64-macos ]
        symbols: [ ... ]

  In older versions the word is archs instead of targets. }
function readtext(const s, name: string; var lib: LongInt): Boolean;
var
  p, stop, value: PChar; len, form, k: LongInt; section, key, processor, t: string; outside, inlist, fits, foreign, ok: Boolean;
  others: TNames; q, linestart: PChar;

  { the next word; False at the end of the list or the line }
  function word: Boolean;
  begin
    Result := False;
    repeat
      while (p < stop) and (p^ in [' ', #9, #13, ',']) do Inc(p);
      if p >= stop then Exit;
      if p^ = '#' then begin while (p < stop) and (p^ <> #10) do Inc(p); Continue; end;
      if p^ = #10 then begin if not inlist then Exit; Inc(p); Continue; end;
      if p^ = '[' then begin inlist := True; Inc(p); Continue; end;
      if p^ = ']' then begin inlist := False; Inc(p); Exit; end;
      Break;
    until False;
    if p^ in ['''', '"'] then
    begin
      value := p + 1;
      Inc(p);
      while (p < stop) and (p^ <> (value - 1)^) do Inc(p);
      len := p - value;
      Inc(p);
    end
    else
    begin
      value := p;
      while (p < stop) and not (p^ in [',', ']', #10, #13]) do Inc(p);
      len := p - value;
      while (len > 0) and (value[len - 1] = ' ') do Dec(len);
    end;
    Result := True;
  end;

  function text: string;
  begin
    SetString(Result, value, len);
  end;

  { is this list for the processor? }
  function suits: Boolean;
  var one: string;
  begin
    Result := False;
    while word do
    begin
      one := text;
      if (one = processor) or (one = processor + '-macos') then Result := True;
    end;
  end;

  { names with a $ld$ in front tell the linker something about versions }
  procedure order(const one: string);
  var parts_: array[0..7] of string; n, i: LongInt; rest: string; other: LongInt;
  begin
    rest := Copy(one, 5, Length(one));
    n := 0;
    for i := 0 to High(parts_) do parts_[i] := '';
    for i := 1 to Length(rest) do
      if (rest[i] = '$') and (n < 2 + 5 * Ord(parts_[0] = 'previous')) and ((n < 6) or (parts_[0] <> 'previous')) then Inc(n)
      else parts_[n] := parts_[n] + rest[i];
    if parts_[0] = 'previous' then
    begin
      { the library, its version, the system, from, until, the name }
      if (parts_[3] <> '1') or (minimum < version(parts_[4])) or (minimum >= version(parts_[5])) then Exit;
      t := parts_[6];
      while (t <> '') and (t[Length(t)] = '$') do SetLength(t, Length(t) - 1);
      if t = '' then begin maclibraries[lib].name := parts_[1]; Exit; end;
      other := -1;
      for i := 0 to High(maclibraries) do
        if maclibraries[i].name = parts_[1] then other := i;
      if other < 0 then
      begin
        other := newlibrary;
        maclibraries[other].name := parts_[1];
        maclibraries[other].weak := maclibraries[lib].weak;
        if parts_[2] <> '' then maclibraries[other].compatible := version(parts_[2]);
        maclibraries[other].current := maclibraries[other].compatible;
      end;
      offermade(t, other, 0);
      Exit;
    end;
    if (Copy(parts_[1], 1, 2) <> 'os') or (version(Copy(parts_[1], 3, 20)) and $FFFF00 <> minimum and $FFFF00) then Exit;
    if parts_[0] = 'install_name' then maclibraries[lib].name := parts_[2]
    { a name nobody can define }
    else if parts_[0] = 'hide' then offermade(parts_[2], Low(LongInt), 0)
    else if parts_[0] = 'add' then offermade(parts_[2], lib, 0);
  end;

  procedure names;
  var flags: LongInt; one: string; class_: LongInt;
  begin
    flags := 0;
    class_ := 0;
    case key of
      'symbols': ;
      'weak-symbols', 'weak-def-symbols': flags := OFFER_WEAK;
      'thread-local-symbols': flags := OFFER_THREAD;
      'objc-classes': class_ := 1;
      'objc-eh-types': class_ := 2;
      'objc-ivars': class_ := 3;
      're-exports':
        begin
          while word do
            if fits then begin SetLength(others, Length(others) + 1); others[High(others)] := text; end;
          Exit;
        end;
    else
      while word do ;
      Exit;
    end;
    while word do
    begin
      if not fits or (len = 0) then Continue;
      if class_ = 0 then
      begin
        if (len > 4) and (value[0] = '$') and startswith(value, '$ld$') then Continue;
        offer(value, len, lib, flags);
        Continue;
      end;
      one := text;
      if (form < 3) and (one[1] = '_') then Delete(one, 1, 1);
      case class_ of
        1:
          begin
            offermade('_OBJC_CLASS_$_' + one, lib, 0);
            offermade('_OBJC_METACLASS_$_' + one, lib, 0);
          end;
        2: offermade('_OBJC_EHTYPE_$_' + one, lib, 0);
        3: offermade('_OBJC_IVAR_$_' + one, lib, 0);
      end;
    end;
  end;

  { these come first, wherever they stand }
  procedure orders;
  var mine: Boolean;
  begin
    mine := fits;
    while word do
      if mine and (len > 4) and (value[0] = '$') and startswith(value, '$ld$') then order(text);
  end;

  { the lines of one document. pass 0: does it fit, and what is it called?
    1: the orders; 2: the names }
  procedure document(from: PChar; pass: LongInt);
  begin
    p := from;
    section := '';
    fits := False;
    while p < stop do
    begin
      linestart := p;
      outside := not (p^ in [' ', '-']);
      if startswith(p, '---') or startswith(p, '...') then Exit;
      while (p < stop) and (p^ in [' ', '-']) do Inc(p);
      q := p;
      while (p < stop) and (p^ in ['a'..'z', 'A'..'Z', '0'..'9', '-', '_']) do Inc(p);
      if (p = q) or (p >= stop) or (p^ <> ':') then
      begin
        while (p < stop) and (p^ <> #10) do Inc(p);
        Inc(p);
        Continue;
      end;
      SetString(key, q, p - q);
      Inc(p);
      if outside then section := key;
      inlist := False;
      if outside then
        case key of
          'tbd-version': if word then form := version(text) shr 16;
          'targets', 'archs':
            if pass = 0 then
            begin
              q := p;
              if cpu = CPU_ARM64 then processor := 'arm64' else processor := 'x86_64';
              foreign := not suits;
              if foreign then
              begin
                { libraries of the system may be for this kind only; the names are the same }
                p := q;
                inlist := False;
                if cpu = CPU_ARM64 then processor := 'arm64e' else processor := 'x86_64h';
                foreign := not suits;
              end;
            end;
          'install-name': if (pass = 0) and word then t := text;
          'current-version': if (pass = 1) and word and (name = '') then maclibraries[lib].current := version(text);
          'compatibility-version': if (pass = 1) and word and (name = '') then maclibraries[lib].compatible := version(text);
        end
      else if (key = 'targets') or (key = 'archs') then fits := suits
      else if (section = 'exports') or (section = 'reexports') then
      begin
        if pass = 1 then begin if key = 'symbols' then orders; end
        else if pass = 2 then names;
      end
      else if (section = 'reexported-libraries') and (key = 'libraries') and (pass = 2) then
        while word do
          if fits then begin SetLength(others, Length(others) + 1); others[High(others)] := text; end;
      { to the end of a list that is of no interest }
      if not inlist then
        while (p < stop) and (p^ <> #10) do
        begin
          if p^ = '[' then inlist := True;
          if p^ = ']' then inlist := False;
          Inc(p);
        end;
      while inlist and (p < stop) do begin if p^ = ']' then inlist := False; Inc(p); end;
      while (p < stop) and (p^ <> #10) do Inc(p);
      Inc(p);
    end;
  end;

var from: PChar;
begin
  Result := False;
  others := nil;
  from := PChar(s);
  stop := from + Length(s);
  ok := False;
  form := 1;
  repeat
    { behind the line that begins a document }
    if startswith(from, '---') then
    begin
      if startswith(from, '--- !tapi-tbd-v2') then form := 2;
      if startswith(from, '--- !tapi-tbd-v3') then form := 3;
      while (from < stop) and (from^ <> #10) do Inc(from);
      Inc(from);
    end;
    if from >= stop then Break;
    t := '';
    foreign := True;
    document(from, 0);
    if (name = '') or (t = name) then
    begin
      if foreign then Exit;
      ok := True;
      Break;
    end;
    from := linestart;
    if not startswith(from, '---') then Break;
  until False;
  if not ok then Exit;
  if lib < 0 then
  begin
    lib := newlibrary;
    maclibraries[lib].name := t;
  end;
  document(from, 1);
  document(from, 2);
  for k := 0 to High(others) do
  begin
    { it is often in the same file }
    if not visit(others[k]) then Continue;
    if not readtext(s, others[k], lib) then
    begin
      SetLength(visited, Length(visited) - 1);
      behind(others[k], lib);
    end;
  end;
  Result := True;
end;

{ ---- files ---- }

function istext(const s: string): Boolean;
begin
  Result := (Copy(s, 1, 13) = '--- !tapi-tbd') or (Copy(s, 1, 7) = '---'#10'arc');
end;

function islibrary(const s: string): Boolean;
begin
  Result := istext(s) or (Length(s) >= 32) and (u32(s, 0) = $FEEDFACF) and (u32(s, 12) in [6, 9]);
end;

function withoutending(const name: string): string;
var i: LongInt;
begin
  Result := name;
  for i := Length(name) downto 1 do
  begin
    if name[i] = '/' then Exit;
    if name[i] = '.' then Exit(Copy(name, 1, i - 1));
  end;
end;

function open_(const s, file_: string; var lib: LongInt): Boolean;
var before, folderbefore: string;
begin
  folderbefore := folder;
  folder := file_;
  while (folder <> '') and (folder[Length(folder)] <> '/') do SetLength(folder, Length(folder) - 1);
  if istext(s) then Result := readtext(keep(s), '', lib)
  else if u32(s, 4) <> cpu then Result := False
  else
  begin
    before := current;
    current := s;
    Result := readdylib(headof(s), lib, @fromfile, file_);
    current := before;
  end;
  folder := folderbefore;
end;

{ a library that stands behind another one: what it has is taken for that }
procedure behind(const name: string; from: LongInt);
var s, path, base: string; i, k, lib: LongInt; tries: TNames;
begin
  if not visit(name) then Exit;
  lib := from;
  tries := nil;
  base := name;
  while Pos('/', base) > 0 do Delete(base, 1, Pos('/', base));
  SetLength(tries, 2 + Length(librarypaths));
  tries[0] := sysroot + name;
  tries[1] := folder + base;
  for i := 0 to High(librarypaths) do tries[i + 2] := librarypaths[i] + '/' + base;
  for i := 0 to High(tries) do
    for k := 0 to 1 do
    begin
      if k = 0 then
      begin
        path := withoutending(tries[i]);
        if Copy(name, Length(name) - 5, 6) <> '.dylib' then path := tries[i];
        path := path + '.tbd';
      end
      else path := tries[i];
      if load(path, s) and thin(s) and islibrary(s) and open_(s, path, lib) then Exit;
    end;
  if readcached(name, lib) then Exit;
  { what is missing now will be told by name }
end;

function addmaclibrary(const name, s: string): LongInt;
begin
  Result := -1;
  visited := nil;
  if not open_(s, name, Result) then
  begin
    complain(name + ' is a library for another processor');
    Exit(-1);
  end;
  visit(maclibraries[Result].name);
end;

function exists(const name: string): Boolean;
var f: File; mode: Byte;
begin
  mode := FileMode;
  FileMode := 0;
  Assign(f, name);
  {$I-} Reset(f, 1); {$I+}
  FileMode := mode;
  Result := IOResult = 0;
  if Result then Close(f);
end;

function librarypath(const name: string): string;
var i, k: LongInt;
begin
  for i := 0 to High(librarypaths) do
    for k := 0 to 2 do
    begin
      Result := librarypaths[i] + '/lib' + name;
      case k of
        0: Result := Result + '.tbd';
        1: Result := Result + '.dylib';
        2: Result := Result + '.a';
      end;
      if (Length(name) > 2) and (Copy(name, Length(name) - 1, 2) = '.o') then Result := librarypaths[i] + '/' + name;
      if exists(Result) then Exit;
    end;
  Result := '';
end;

function frameworkpath(const name: string): string;
var i: LongInt;
begin
  for i := 0 to High(frameworkpaths) do
  begin
    Result := frameworkpaths[i] + '/' + name + '.framework/' + name;
    if exists(Result + '.tbd') then Exit(Result + '.tbd');
    if exists(Result) then Exit;
  end;
  Result := '';
end;

function systemlibrary(const name: string; framework: Boolean): LongInt;
const
  { what C's own libraries were once divided into }
  SYSTEM_ = ' c m pthread dl info proc poll dbm rpcsvc mx System System.B ';
  { what lies somewhere else than its name says: frameworks, then libraries }
  FRAMEWORKSAT: array[0..13] of string = (
    'AppKit', '/System/Library/Frameworks/AppKit.framework/Versions/C/AppKit',
    'Foundation', '/System/Library/Frameworks/Foundation.framework/Versions/C/Foundation',
    'DockKit', '/System/Library/Frameworks/DockKit.framework/DockKit',
    'ExternalAccessory', '/System/Library/Frameworks/ExternalAccessory.framework/ExternalAccessory',
    'Tcl', '/System/Library/Frameworks/Tcl.framework/Versions/8.5/Tcl',
    'Tk', '/System/Library/Frameworks/Tk.framework/Versions/8.5/Tk',
    'vecLib', '/System/Library/Frameworks/Accelerate.framework/Versions/A/Frameworks/vecLib.framework/Versions/A/vecLib');
  LIBRARIESAT: array[0..7] of string = (
    'readline', '/usr/lib/libedit.3.dylib',
    'termcap', '/usr/lib/libncurses.5.4.dylib',
    'gssapi_krb5', '/System/Library/Frameworks/Kerberos.framework/Versions/A/Kerberos',
    'ldap', '/System/Library/Frameworks/LDAP.framework/Versions/A/LDAP');
  KNOWN: array[0..28] of string = ('objc.A', 'c++.1', 'c++abi', 'iconv.2', 'z.1', 'bz2.1.0', 'xml2.2', 'curl.4', 'sqlite3', 'ncurses.5.4',
    'edit.3', 'resolv.9', 'cups.2', 'icucore.A', 'xslt.1', 'pcap.A', 'util', 'ffi', 'compression',
    'archive.2', 'expat.1', 'lzma.5', 'tidy.A', 'form.5.4', 'panel.5.4', 'menu.5.4', 'sasl2.2', 'charset.1', 'exslt.0');
var i, best: LongInt; full, start_, ending, elsewhere: string;

  function placeof(const table: array of string): string;
  var k: LongInt;
  begin
    for k := 0 to High(table) div 2 do
      if table[2 * k] = name then Exit(table[2 * k + 1]);
    Result := '';
  end;

begin
  Result := -1;
  visited := nil;
  opencache;
  if framework then
  begin
    start_ := '/System/Library/Frameworks/' + name + '.framework/';
    ending := '/' + name;
    full := start_ + 'Versions/A' + ending;
    elsewhere := placeof(FRAMEWORKSAT);
  end
  else
  begin
    start_ := '/usr/lib/lib' + name + '.';
    ending := '.dylib';
    if Pos(' ' + name + ' ', SYSTEM_) > 0 then full := '/usr/lib/libSystem.B.dylib'
    else full := '/usr/lib/lib' + name + ending;
    elsewhere := placeof(LIBRARIESAT);
  end;
  if elsewhere <> '' then full := elsewhere;
  if Length(images) > 0 then
  begin
    best := -1;
    for i := 0 to High(images) do
    begin
      if images[i] = full then begin best := i; Break; end;
      { libz.1.dylib for z; of several the last }
      if (Copy(images[i], 1, Length(start_)) = start_) and (Length(images[i]) > Length(start_) + Length(ending) - 1) and
         (Copy(images[i], Length(images[i]) - Length(ending) + 1, Length(ending)) = ending) and
         ((best < 0) or (images[i] > images[best])) then
        best := i;
    end;
    if best < 0 then Exit;
    visit(images[best]);
    if not readcached(images[best], Result) then Result := -1;
    Exit;
  end;
  if sysroot <> '' then Exit;
  if not framework and (elsewhere = '') and (full <> '/usr/lib/libSystem.B.dylib') then
  begin
    best := -1;
    for i := 0 to High(KNOWN) do
      if (KNOWN[i] = name) or (Copy(KNOWN[i], 1, Length(name) + 1) = name + '.') then best := i;
    if best < 0 then Exit;
    full := '/usr/lib/lib' + KNOWN[best] + ending;
  end;
  Result := newlibrary;
  maclibraries[Result].name := full;
  maclibraries[Result].guessed := True;
  guessing := True;
end;

procedure startlibraries;
begin
  finishlibraries;
  FillChar(buckets, SizeOf(buckets), 0);
  cpu := 0;
  minimum := 0;
  sdkversion := 0;
  guessing := False;
end;

procedure finishlibraries;
var i: LongInt;
begin
  for i := 0 to High(parts) do begin {$I-} Close(parts[i]); {$I+} if IOResult <> 0 then ; end;
  parts := nil;
  mappings := nil;
  images := nil;
  imageat := nil;
  looked := False;
  maclibraries := nil;
  texts := nil;
  visited := nil;
  librarypaths := nil;
  frameworkpaths := nil;
  current := '';
  folder := '';
end;

end.

{ linkmac.pas - makes programs, libraries and bundles for macOS, on 64-bit
  Intel and 64-bit ARM. It understands the usual options of Apple's linker.
  maccore.pas has read the files before; here everything gets its place.

  A program is made of segments, which are what is loaded as one, and these
  of sections. At the end comes __LINKEDIT with what is for the dynamic
  linker, dyld: which addresses change if the program is not where it was
  meant to be, which names are wanted from which library, and which names it
  has itself. The last of it is a signature. It says only what the pages of
  the program were when it was made, not by whom; but without one nothing
  runs on Apple's processors.

  Copyright (c) 2026 Andrew Christison. MIT licence (see LICENSE). }
unit linkmac;

{$mode objfpc}{$H+}{$R-}{$Q-}

interface

uses linkcore;

{ args is what Apple's linker would get. False if something was wrong }
function linkmacos(const args: TNames): Boolean;
{ after that: some libraries were known by their names only }
function maclibrariesguessed: Boolean;

implementation

uses Strings, maclibs, maccore, sha256;

type
  TOutput = (outProgram, outLibrary, outBundle);

  TBuffer = record
    p: PByte;
    n, room: Int64;
  end;

  TSegment = record
    name: string;
    addr, size, offset, filesize: QWord;
    protection, flags: LongWord;
    first, count: LongInt;      { of the sections, in sorted }
  end;

  TBind = record
    addr: QWord;
    sym: PSym;
    addend: Int64;
  end;
  TBinds = record
    list: array of TBind;
    n: LongInt;
  end;

  TUnwindEntry = record
    addr: QWord;
    encoding: LongWord;
    lsda: PSym;
    lsdaadd: Int64;
    personality: PSym;
  end;

var
  kind: TOutput;
  installname, initial: string;
  current, compatible: LongWord;
  rpaths, shown, notshown, orderfiles: TNames;
  onlyshown: Boolean;
  headerpad, zeropage, stacksize: QWord;
  nolocals, nodebug, nothing, sign, nosign, dropunused: Boolean;
  sectcreates: array of record segment, name, path: string; end;
  created: array of string;
  wasguessed: Boolean;

  segments: array of TSegment;
  sorted: array of PPart;       { the sections, as they come }
  base, page, linkedit: QWord;
  image: PByte;
  imagesize: QWord;
  headersize: QWord;

  got, tlvs, stubs: PSyms;
  gotpart, tlvpart, stubpart, framepart, unwindpart: PPart;
  personalities: PSyms;
  template: QWord;              { where the variables of threads begin }

  entries: array of TUnwindEntry;
  nentries, npages, nlsdas: LongInt;

  rebases: array of QWord;
  nrebases: LongInt;
  binds, weakbinds: TBinds;
  weakdefines, bindsweak: Boolean;

  commands: TBuffer;
  ncommands: LongInt;
  bRebase, bBind, bWeak, bExport, bStarts, bSymbols, bIndirect, bStrings, bSignature: TBuffer;
  oRebase, oBind, oWeak, oExport, oStarts, oSymbols, oIndirect, oStrings, oSignature: QWord;
  nlocal, nexternal, nundefined: LongInt;
  uuidat: Int64;                { in the commands }

function maclibrariesguessed: Boolean;
begin
  Result := wasguessed;
end;

{ ---- buffers ---- }

procedure room(var b: TBuffer; size: Int64);
begin
  if b.n + size <= b.room then Exit;
  b.room := (b.n + size) * 2 + 256;
  ReallocMem(b.p, b.room);
end;

procedure bytes(var b: TBuffer; const data; size: Int64);
begin
  if size <= 0 then Exit;
  room(b, size);
  Move(data, b.p[b.n], size);
  Inc(b.n, size);
end;

procedure b8(var b: TBuffer; v: Byte);
begin
  room(b, 1);
  b.p[b.n] := v;
  Inc(b.n);
end;

procedure b16(var b: TBuffer; v: Word);
begin
  bytes(b, v, 2);
end;

procedure b32(var b: TBuffer; v: LongWord);
begin
  bytes(b, v, 4);
end;

procedure b64(var b: TBuffer; v: QWord);
begin
  bytes(b, v, 8);
end;

procedure uleb(var b: TBuffer; v: QWord);
begin
  while v > 127 do begin b8(b, v and 127 or 128); v := v shr 7; end;
  b8(b, v);
end;

procedure sleb(var b: TBuffer; v: Int64);
var c: Byte;
begin
  repeat
    c := v and 127;
    v := SarInt64(v, 7);
    if (v = 0) and (c and 64 = 0) or (v = -1) and (c and 64 <> 0) then begin b8(b, c); Exit; end;
    b8(b, c or 128);
  until False;
end;

{ with the zero at the end }
procedure text(var b: TBuffer; p: PChar);
begin
  bytes(b, p^, StrLen(p) + 1);
end;

procedure fill(var b: TBuffer; align: LongInt);
begin
  while b.n and (align - 1) <> 0 do b8(b, 0);
end;

procedure done(var b: TBuffer);
begin
  FreeMem(b.p);
  b.p := nil;
  b.n := 0;
  b.room := 0;
end;

function ulebsize(v: QWord): LongInt;
begin
  Result := 1;
  while v > 127 do begin Inc(Result); v := v shr 7; end;
end;

{ ---- what else is needed ---- }

function newentry(var list: PSyms; var n: LongInt; y: PSym): LongInt;
begin
  if n = Length(list) then SetLength(list, n * 2 + 64);
  list[n] := y;
  Result := n;
  Inc(n);
end;

{ goes through a pointer that dyld fills in }
function far(y: PSym): Boolean;
begin
  Result := not here(y) or shared(y);
end;

function viagot(y: PSym): Boolean;
begin
  Result := far(y) or y^.needgot or (y^.state = stAbsolute);
end;

{ the segments of the program; first those that everyone has }
function rankof(p: PPart): LongInt;
begin
  Result := 100;
  if p^.segment = '__TEXT' then
  begin
    if p^.name = '__text' then Result := 0
    else if p = stubpart then Result := 20
    else if p^.name = '__objc_stubs' then Result := 21
    else if p^.attributes and (A_CODE or A_ONLYCODE) <> 0 then Result := 10
    else if p = framepart then Result := 200
    else if p = unwindpart then Result := 201;
  end
  else if p = gotpart then Result := 0
  else
    case p^.kind of
      S_THREAD_VARIABLES: Result := 200;
      S_THREAD_POINTERS: Result := 201;
      S_THREAD_DATA: Result := 202;
      S_THREAD_ZEROFILL: Result := 203;
      S_ZEROFILL, S_GB_ZEROFILL: Result := 204;
    end;
end;

procedure sortparts;
var i, k, n, s: LongInt; p: PPart; names: TNames; known_: Boolean; list: array of PPart; atoms: PAtom;
begin
  { only those that have something }
  list := nil;
  for i := 0 to High(parts) do
  begin
    p := parts[i];
    if (p^.first = nil) and (p <> unwindpart) then Continue;
    p^.rank := rankof(p);
    p^.align := 1;
    atoms := p^.first;
    while atoms <> nil do
    begin
      if atoms^.align > p^.align then p^.align := atoms^.align;
      atoms := atoms^.next;
    end;
    k := Length(list);
    SetLength(list, k + 1);
    while (k > 0) and (list[k - 1]^.rank > p^.rank) do begin list[k] := list[k - 1]; Dec(k); end;
    list[k] := p;
  end;
  names := nil;
  SetLength(names, 3);
  names[0] := '__TEXT';
  names[1] := '__DATA_CONST';
  names[2] := '__DATA';
  for i := 0 to High(list) do
  begin
    known_ := False;
    for k := 0 to High(names) do if names[k] = list[i]^.segment then known_ := True;
    if known_ then Continue;
    SetLength(names, Length(names) + 1);
    names[High(names)] := list[i]^.segment;
  end;
  SetLength(sorted, Length(list));
  n := 0;
  for i := 0 to High(names) do
  begin
    s := Length(segments);
    SetLength(segments, s + 1);
    segments[s].name := names[i];
    segments[s].first := n;
    segments[s].protection := 3;
    segments[s].flags := 0;
    if i = 0 then segments[s].protection := 5;
    if i = 1 then segments[s].flags := $10;
    for k := 0 to High(list) do
      if list[k]^.segment = names[i] then
      begin
        if (i > 2) and (list[k]^.attributes and (A_CODE or A_ONLYCODE) <> 0) then segments[s].protection := 5;
        sorted[n] := list[k];
        Inc(n);
        list[k]^.number := n;
      end;
    segments[s].count := n - segments[s].first;
    { a program without any code has its header still }
    if (segments[s].count = 0) and (i > 0) then SetLength(segments, s);
  end;
  if n > 255 then fail('there are more than 255 sections');
end;

{ only what is wanted, and in the order that was asked for }
procedure sweep;
var i, k, n: LongInt; a, next: PAtom; first: array of PAtom; p: PPart;

  procedure sort(low, high: LongInt);
  var a, b, middle: LongInt; swap: PAtom;
  begin
    while low < high do
    begin
      a := low;
      b := high;
      middle := first[(low + high) div 2]^.order;
      repeat
        while first[a]^.order < middle do Inc(a);
        while first[b]^.order > middle do Dec(b);
        if a <= b then begin swap := first[a]; first[a] := first[b]; first[b] := swap; Inc(a); Dec(b); end;
      until a > b;
      if b - low < high - a then begin sort(low, b); low := a; end
      else begin sort(a, high); high := b; end;
    end;
  end;

begin
  first := nil;
  for i := 0 to High(parts) do
  begin
    p := parts[i];
    a := p^.first;
    p^.first := nil;
    p^.last := nil;
    n := 0;
    while a <> nil do
    begin
      next := a^.next;
      a^.next := nil;
      if a^.wanted then
        if a^.order > 0 then
        begin
          if n = Length(first) then SetLength(first, n * 2 + 256);
          first[n] := a;
          Inc(n);
        end
        else
        begin
          if p^.last = nil then p^.first := a else p^.last^.next := a;
          p^.last := a;
        end;
      a := next;
    end;
    if n = 0 then Continue;
    sort(0, n - 1);
    for k := 0 to n - 2 do first[k]^.next := first[k + 1];
    first[n - 1]^.next := p^.first;
    p^.first := first[0];
    if p^.last = nil then p^.last := first[n - 1];
  end;
end;

{ the pointers, the jumps, and which libraries are of use }
procedure scan;
var i, k, ngot, ntlv, nstub: LongInt; a: PAtom; y: PSym; u: PUnwind; r: PFrameRule;

  procedure use(y: PSym);
  begin
    if y^.state <> stLibrary then Exit;
    maclibraries[y^.lib].used := True;
    if y^.strong then maclibraries[y^.lib].strong := True;
  end;

  procedure pointer_(y: PSym);
  begin
    if y^.got < 0 then y^.got := newentry(got, ngot, y);
  end;

  procedure direct(y: PSym);
  begin
    if here(y) or y^.told then Exit;
    y^.told := True;
    complain(macobjects[a^.owner].name + ' takes ' + y^.name + ' to be in the program, but it is in a library');
  end;

begin
  ngot := 0;
  ntlv := 0;
  nstub := 0;
  for i := 0 to High(parts) do
  begin
    a := parts[i]^.first;
    while a <> nil do
    begin
      for k := 0 to a^.nfix - 1 do
      begin
        y := real(a^.fixes[k].target);
        use(y);
        case a^.fixes[k].kind of
          FIX_CALL32, FIX_CALL26: if far(y) and (y^.stub < 0) then y^.stub := newentry(stubs, nstub, y);
          FIX_GOTREL: pointer_(y);
          FIX_GOTLOAD, FIX_GOTPAGE, FIX_GOTLOW: if viagot(y) then pointer_(y);
          FIX_TLVLOAD, FIX_TLVPAGE, FIX_TLVLOW: if far(y) and (y^.tlv < 0) then y^.tlv := newentry(tlvs, ntlv, y);
          FIX_REL32, FIX_PAGE, FIX_LOW, FIX_PTR32, FIX_DIFF, FIX_DIFF32: direct(y);
        end;
      end;
      u := a^.unwind;
      while u <> nil do
      begin
        if u^.personality <> nil then begin use(real(u^.personality)); pointer_(real(u^.personality)); end;
        u := u^.next;
      end;
      a := a^.next;
    end;
  end;
  r := rules;
  while r <> nil do
  begin
    if r^.wanted and (r^.common = nil) and (r^.personality <> nil) then
    begin
      use(real(r^.personality));
      pointer_(real(r^.personality));
    end;
    r := r^.next;
  end;
  for i := 0 to nstub - 1 do pointer_(stubs[i]);
  SetLength(got, ngot);
  SetLength(tlvs, ntlv);
  SetLength(stubs, nstub);
  gotpart := nil;
  tlvpart := nil;
  stubpart := nil;
  if ngot > 0 then
  begin
    gotpart := part('__DATA_CONST', '__got', S_POINTERS, 0);
    newatom(gotpart, memory(Int64(ngot) * 8), Int64(ngot) * 8, 8);
  end;
  if ntlv > 0 then
  begin
    tlvpart := part('__DATA', '__thread_ptrs', S_THREAD_POINTERS, 0);
    newatom(tlvpart, memory(Int64(ntlv) * 8), Int64(ntlv) * 8, 8);
  end;
  if nstub > 0 then
  begin
    stubpart := part('__TEXT', '__stubs', S_STUBS, A_ONLYCODE or A_CODE);
    stubpart^.reserved2 := 6;
    if cpu = CPU_ARM64 then stubpart^.reserved2 := 12;
    newatom(stubpart, memory(Int64(nstub) * stubpart^.reserved2), Int64(nstub) * stubpart^.reserved2, 4);
  end;
end;

{ ---- exceptions ---- }

{ the long form: which pieces, and where }
procedure frames;

  { but for the address of the personality, which differs from place to place }
  function alike(a, b: PFrameRule): Boolean;
  var i: LongInt;
  begin
    Result := False;
    if (a^.size <> b^.size) or (a^.personality <> b^.personality) or (a^.personalityat <> b^.personalityat) then Exit;
    for i := 0 to a^.size - 1 do
      if (a^.bytes[i] <> b^.bytes[i]) and ((a^.personality = nil) or (i < a^.personalityat) or (i > a^.personalityat + 3)) then Exit;
    Result := True;
  end;

var r, c, commons: PFrameRule; size: LongWord; any: Boolean;
begin
  framepart := nil;
  size := 0;
  commons := nil;
  any := False;
  r := rules;
  while r <> nil do
  begin
    if r^.wanted and (r^.common <> nil) then
    begin
      any := True;
      c := r^.common;
      if c^.same = nil then
      begin
        c^.same := commons;
        while (c^.same <> nil) and not alike(c^.same, c) do c^.same := c^.same^.written;
        if c^.same = nil then
        begin
          c^.same := c;
          c^.written := commons;
          commons := c;
          c^.addr := size;
          Inc(size, c^.size);
        end;
      end;
      r^.addr := size;
      Inc(size, r^.size);
    end;
    r := r^.next;
  end;
  if not any then Exit;
  framepart := part('__TEXT', '__eh_frame', S_COALESCED, $68000000);
  newatom(framepart, memory(size), size, 8);
end;

{ the short form, in which every address of code can be looked up. Its size is
  known only when the code has its place }
procedure unwinding_;
var i, k: LongInt; a: PAtom; u: PUnwind; at: QWord; e: TUnwindEntry;

  procedure add(addr: QWord; encoding: LongWord);
  begin
    if nentries > 0 then
    begin
      { it goes on as before }
      with entries[nentries - 1] do
        if (encoding = e.encoding) and (personality = e.personality) and (lsda = nil) and (e.lsda = nil) then
        begin
          if cpu = CPU_ARM64 then
          begin
            if encoding and $0F000000 <> $03000000 then Exit;
          end
          else if (encoding and $0F000000 <> $04000000) and (encoding and $0F000000 <> $03000000) then Exit;
        end;
    end
    else if encoding = 0 then Exit;
    e.addr := addr;
    if nentries = Length(entries) then SetLength(entries, nentries * 2 + 256);
    entries[nentries] := e;
    Inc(nentries);
    if e.lsda <> nil then Inc(nlsdas);
  end;

  procedure gap(addr: QWord);
  begin
    e.encoding := 0;
    e.lsda := nil;
    e.lsdaadd := 0;
    e.personality := nil;
    add(addr, 0);
  end;

  function numberof(y: PSym): LongInt;
  var i: LongInt;
  begin
    for i := 0 to High(personalities) do if personalities[i] = y then Exit(i + 1);
    SetLength(personalities, Length(personalities) + 1);
    personalities[High(personalities)] := y;
    Result := Length(personalities);
    if Result = 4 then complain('there are more than three kinds of procedures that handle exceptions');
  end;

begin
  nentries := 0;
  nlsdas := 0;
  for i := 0 to High(sorted) do
  begin
    if sorted[i]^.segment <> '__TEXT' then Break;
    if sorted[i]^.attributes and (A_CODE or A_ONLYCODE) = 0 then Continue;
    a := sorted[i]^.first;
    at := sorted[i]^.addr;
    while a <> nil do
    begin
      at := a^.addr;
      u := a^.unwind;
      while u <> nil do
      begin
        if a^.addr + u^.at > at then gap(at);
        e.encoding := u^.encoding;
        e.lsda := nil;
        e.lsdaadd := 0;
        e.personality := nil;
        if u^.rule <> nil then
        begin
          if u^.rule^.addr < $1000000 then e.encoding := u^.encoding and $FF000000 or u^.rule^.addr;
        end
        else
        begin
          e.encoding := e.encoding and not LongWord($70000000);
          if u^.personality <> nil then
          begin
            e.personality := real(u^.personality);
            k := numberof(e.personality);
            e.encoding := e.encoding or LongWord(k and 3) shl 28;
          end;
          if u^.lsda <> nil then
          begin
            e.lsda := u^.lsda;
            e.lsdaadd := u^.lsdaadd;
            e.encoding := e.encoding or $40000000;
          end;
        end;
        add(a^.addr + u^.at, e.encoding);
        at := a^.addr + u^.at + u^.len;
        u := u^.next;
      end;
      if at < a^.addr + a^.size then gap(at);
      a := a^.next;
    end;
    { behind the last one there is nothing }
    if sorted[i]^.size > 0 then gap(sorted[i]^.addr + sorted[i]^.size);
  end;
  npages := (nentries + 510) div 511;
  unwindpart^.size := 28 + 4 * Length(personalities) + 12 * (npages + 1) + 8 * nlsdas + 8 * npages + 8 * nentries;
end;

{ ---- places ---- }

procedure setpart(p: PPart; var addr: QWord);
var a: PAtom; from: QWord;
begin
  addr := up(addr, p^.align);
  p^.addr := addr;
  a := p^.first;
  while a <> nil do
  begin
    { as far from a multiple of its alignment as it was }
    from := a^.from and QWord(a^.align - 1);
    addr := up(addr - from, a^.align) + from;
    a^.addr := addr;
    Inc(addr, a^.size);
    a := a^.next;
  end;
  p^.size := addr - p^.addr;
end;

procedure places;
var i, k: LongInt; addr, offset, start_: QWord; p: PPart; threads: LongInt;
begin
  addr := base;
  offset := 0;
  template := 0;
  threads := 1;
  for k := 0 to High(sorted) do
    if (sorted[k]^.kind in [S_THREAD_DATA, S_THREAD_ZEROFILL]) and (sorted[k]^.align > threads) then threads := sorted[k]^.align;
  for i := 0 to High(segments) do
  begin
    segments[i].addr := addr;
    segments[i].offset := offset;
    start_ := addr;
    if i = 0 then Inc(addr, headersize);
    segments[i].filesize := addr - start_;
    for k := segments[i].first to segments[i].first + segments[i].count - 1 do
    begin
      p := sorted[k];
      { the variables of a new thread are a copy of all this }
      if (p^.kind in [S_THREAD_DATA, S_THREAD_ZEROFILL]) and (template = 0) then
      begin
        p^.align := threads;
        template := up(addr, threads);
      end;
      if p = unwindpart then
      begin
        addr := up(addr, 4);
        p^.align := 4;
        p^.addr := addr;
        unwinding_;
        Inc(addr, p^.size);
      end
      else setpart(p, addr);
      if p^.kind in [S_ZEROFILL, S_GB_ZEROFILL, S_THREAD_ZEROFILL] then p^.offset := 0
      else
      begin
        p^.offset := offset + (p^.addr - start_);
        segments[i].filesize := addr - start_;
      end;
    end;
    segments[i].size := up(addr - start_, page);
    segments[i].filesize := up(segments[i].filesize, page);
    if segments[i].size = 0 then segments[i].size := page;
    addr := start_ + segments[i].size;
    Inc(offset, segments[i].filesize);
  end;
  linkedit := offset;
end;

function partaddress(const segment, name: string; ending: Boolean): QWord;
var i, k: LongInt; found: Boolean; s: string;
begin
  Result := base;
  found := False;
  for i := 0 to High(sorted) do
  begin
    s := sorted[i]^.segment;
    k := Pos('_CONST', s);
    if (sorted[i]^.name <> name) or (s <> segment) and ((k = 0) or (Copy(s, 1, k - 1) <> segment)) then Continue;
    if found and (s <> segment) then Continue;
    found := True;
    Result := sorted[i]^.addr;
    if ending then Inc(Result, sorted[i]^.size);
  end;
end;

procedure specials;
var list: PSyms; i, k: LongInt; s, segment: string; ending: Boolean;
begin
  list := allsyms;
  for i := 0 to High(list) do
    if (list[i]^.state = stSpecial) and (list[i]^.alias = nil) then
    begin
      list[i]^.value := base;
      s := list[i]^.name;
      if s[1] <> 's' then Continue;
      ending := Pos('$end$', s) > 0;
      k := Pos('$', s);
      segment := Copy(s, 1, k - 1);
      Delete(s, 1, k);
      Delete(s, 1, Pos('$', s));
      if segment = 'section' then
      begin
        k := Pos('$', s);
        list[i]^.value := partaddress(Copy(s, 1, k - 1), Copy(s, k + 1, Length(s)), ending);
      end
      else
        for k := 0 to High(segments) do
          if segments[k].name = s then
          begin
            list[i]^.value := segments[k].addr;
            if ending then Inc(list[i]^.value, segments[k].size);
          end;
    end;
end;

{ ---- what dyld is to do ---- }

procedure addbind(var b: TBinds; addr: QWord; y: PSym; addend: Int64);
begin
  if b.n = Length(b.list) then SetLength(b.list, b.n * 2 + 256);
  b.list[b.n].addr := addr;
  b.list[b.n].sym := y;
  b.list[b.n].addend := addend;
  Inc(b.n);
end;

{ puts the address of y into the 8 bytes at p, which will be at addr }
procedure pointer_(p: PByte; addr: QWord; y: PSym; addend: Int64);
begin
  y := real(y);
  if here(y) then
  begin
    PInt64(p)^ := Int64(symaddress(y)) + addend;
    if y^.state <> stAbsolute then
    begin
      if nrebases = Length(rebases) then SetLength(rebases, nrebases * 2 + 1024);
      rebases[nrebases] := addr;
      Inc(nrebases);
    end;
    if shared(y) then begin addbind(weakbinds, addr, y, addend); weakdefines := True; end;
  end
  else
  begin
    PInt64(p)^ := 0;
    addbind(binds, addr, y, addend);
    if (y^.state = stLibrary) and (y^.flags and OFFER_WEAK <> 0) then
    begin
      addbind(weakbinds, addr, y, addend);
      bindsweak := True;
    end;
  end;
end;

function symname(y: PSym): string;
begin
  Result := y^.name;
  if (Result = '') and (y^.atom <> nil) then Result := y^.atom^.part^.name;
end;

procedure outofreach(a: PAtom; y: PSym);
begin
  complain(macobjects[a^.owner].name + ': ' + symname(y) + ' is out of reach');
end;

{ fills in the addresses of one atom, whose bytes are at p }
procedure fix(a: PAtom; p: PByte);
var f: PFix; i, scale: LongInt; y: PSym; q: PByte; here_, target, d: Int64; w: LongWord; direct: Boolean;

  procedure into32(value: Int64);
  begin
    if (value < Low(LongInt)) or (value > High(LongInt)) then outofreach(a, y);
    PLongInt(q)^ := value;
  end;

begin
  for i := 0 to a^.nfix - 1 do
  begin
    f := @a^.fixes[i];
    q := p + f^.at;
    here_ := a^.addr + f^.at;
    y := real(f^.target);
    target := 0;
    if here(y) then target := Int64(symaddress(y)) + f^.addend;
    direct := True;
    case f^.kind of
      FIX_CALL32, FIX_CALL26:
        if far(y) then target := Int64(stubpart^.addr) + y^.stub * stubpart^.reserved2 + f^.addend;
      FIX_GOTREL, FIX_GOTLOAD, FIX_GOTPAGE, FIX_GOTLOW:
        if (f^.kind = FIX_GOTREL) or viagot(y) then
        begin
          target := Int64(gotpart^.addr) + y^.got * 8 + f^.addend;
          direct := False;
        end;
      FIX_TLVLOAD, FIX_TLVPAGE, FIX_TLVLOW:
        if far(y) then
        begin
          target := Int64(tlvpart^.addr) + y^.tlv * 8 + f^.addend;
          direct := False;
        end;
    end;
    d := target - here_;
    case f^.kind of
      FIX_PTR:
        if (a^.part^.kind = S_THREAD_VARIABLES) and (y^.atom <> nil) and (place(y^.atom)^.part^.kind in [S_THREAD_DATA, S_THREAD_ZEROFILL]) then
          PInt64(q)^ := target - Int64(template)
        else if (a^.part^.segment = '__TEXT') and (y^.state <> stAbsolute) then
          complain(macobjects[a^.owner].name + ': the address of ' + symname(y) + ' stands in ' + a^.part^.name + ', where it cannot be changed')
        else pointer_(q, here_, y, f^.addend);
      FIX_PTR32:
        if (y^.state = stAbsolute) and (target >= Low(LongInt)) and (target <= High(LongWord)) then PLongWord(q)^ := LongWord(target)
        else outofreach(a, y);
      FIX_DIFF: PInt64(q)^ := target - Int64(symaddress(f^.less));
      FIX_DIFF32: into32(target - Int64(symaddress(f^.less)));
      FIX_REL32, FIX_CALL32, FIX_GOTREL: into32(d);
      FIX_GOTLOAD, FIX_TLVLOAD:
        begin
          { the address itself instead of loading it: MOV becomes LEA }
          if direct then (q - 2)^ := $8D;
          into32(d);
        end;
      FIX_CALL26:
        begin
          if (d < -(1 shl 27)) or (d >= 1 shl 27) then outofreach(a, y);
          if d and 3 <> 0 then complain(macobjects[a^.owner].name + ': ' + symname(y) + ' is no place for code');
          PLongWord(q)^ := PLongWord(q)^ and $FC000000 or LongWord(SarInt64(d, 2)) and $3FFFFFF;
        end;
      FIX_PAGE, FIX_GOTPAGE, FIX_TLVPAGE:
        begin
          d := SarInt64(target, 12) - SarInt64(here_, 12);
          if (d < -(1 shl 20)) or (d >= 1 shl 20) then outofreach(a, y);
          PLongWord(q)^ := PLongWord(q)^ and $9F00001F or (LongWord(d) and 3) shl 29 or (LongWord(SarInt64(d, 2)) and $7FFFF) shl 5;
        end;
      FIX_LOW, FIX_GOTLOW, FIX_TLVLOW:
        begin
          w := PLongWord(q)^;
          { ADD instead of LDR }
          if direct and (f^.kind <> FIX_LOW) then w := $91000000 or w and $3FF;
          scale := 0;
          if w and $3B000000 = $39000000 then
          begin
            scale := w shr 30;
            if (scale = 0) and (w and $04800000 = $04800000) then scale := 4;
          end;
          if target and ((1 shl scale) - 1) <> 0 then
            complain(macobjects[a^.owner].name + ': the address of ' + symname(y) + ' is not a multiple of ' + number(1 shl scale));
          PLongWord(q)^ := w and $FFC003FF or ((LongWord(target) and $FFF) shr scale) shl 10;
        end;
    end;
  end;
end;

procedure contents;
var i, k: LongInt; a: PAtom; p: PByte; here_, d: Int64; list: PSyms; o: POffer;

  procedure arm(at: LongInt; w: LongWord);
  begin
    PLongWord(p + at)^ := w;
  end;

begin
  for i := 0 to High(sorted) do
  begin
    if sorted[i]^.kind in [S_ZEROFILL, S_GB_ZEROFILL, S_THREAD_ZEROFILL] then Continue;
    a := sorted[i]^.first;
    while a <> nil do
    begin
      p := image + sorted[i]^.offset + (a^.addr - sorted[i]^.addr);
      if (a^.bytes <> nil) and (a^.size > 0) then Move(a^.bytes^, p^, a^.size);
      if a^.nfix > 0 then fix(a, p);
      a := a^.next;
    end;
    { these lie between the others, and the places dyld changes are to be in order }
    if sorted[i] = gotpart then
      for k := 0 to High(got) do pointer_(image + gotpart^.offset + k * 8, gotpart^.addr + k * 8, got[k], 0);
    if sorted[i] = tlvpart then
      for k := 0 to High(tlvs) do pointer_(image + tlvpart^.offset + k * 8, tlvpart^.addr + k * 8, tlvs[k], 0);
  end;
  for k := 0 to High(stubs) do
  begin
    p := image + stubpart^.offset + k * LongInt(stubpart^.reserved2);
    here_ := stubpart^.addr + k * LongInt(stubpart^.reserved2);
    d := Int64(gotpart^.addr) + stubs[k]^.got * 8;
    if cpu = CPU_ARM64 then
    begin
      arm(4, $F9400210 or (LongWord(d) and $FFF) shr 3 shl 10);
      arm(8, $D61F0200);
      d := SarInt64(d, 12) - SarInt64(here_, 12);
      arm(0, $90000010 or (LongWord(d) and 3) shl 29 or (LongWord(SarInt64(d, 2)) and $7FFFF) shl 5);
    end
    else
    begin
      PWord(p)^ := $25FF;
      PLongInt(p + 2)^ := d - (here_ + 6);
    end;
  end;
  { a definition in the program takes the place of one in a library, if that allows it }
  list := allsyms;
  for i := 0 to High(list) do
    if (list[i]^.state = stDefined) and not list[i]^.weak and not list[i]^.hidden and place(list[i]^.atom)^.wanted then
    begin
      o := offered(list[i]^.name);
      if (o <> nil) and (o^.from >= 0) and (o^.flags and OFFER_WEAK <> 0) then
      begin
        addbind(weakbinds, 0, list[i], 0);
        weakdefines := True;
      end;
    end
    else if shared(list[i]) and place(list[i]^.atom)^.wanted then weakdefines := True;
end;

procedure frametables;
var r, c: PFrameRule; p: PByte; here_: QWord;

  procedure put(at: LongInt; encoding: Byte; target: Int64);
  begin
    if encoding and $70 = $10 then Dec(target, here_ + at);
    if encoding and 15 in [3, 11] then PLongInt(p + at)^ := target else PInt64(p + at)^ := target;
  end;

begin
  if framepart = nil then Exit;
  r := rules;
  while r <> nil do
  begin
    p := image + framepart^.offset + r^.addr;
    here_ := framepart^.addr + r^.addr;
    if r^.common = nil then
    begin
      if r^.same = r then
      begin
        Move(r^.bytes^, p^, r^.size);
        if r^.personality <> nil then
          PLongInt(p + r^.personalityat)^ := Int64(gotpart^.addr) + real(r^.personality)^.got * 8 - Int64(here_ + r^.personalityat);
      end;
    end
    else if r^.wanted then
    begin
      Move(r^.bytes^, p^, r^.size);
      c := r^.common^.same;
      PLongWord(p + 4)^ := r^.addr + 4 - c^.addr;
      put(8, r^.common^.pointers, Int64(symaddress(r^.target)) + r^.targetadd);
      if r^.lsda <> nil then put(r^.lsdaat, r^.common^.lsdas, Int64(symaddress(r^.lsda)) + r^.lsdaadd);
    end;
    r := r^.next;
  end;
end;

procedure unwindtable;
var p: PByte; at, i, k, n, index, lsda: LongInt;

  procedure put(at: LongInt; v: LongWord);
  begin
    PLongWord(p + at)^ := v;
  end;

begin
  if unwindpart = nil then Exit;
  p := image + unwindpart^.offset;
  put(0, 1);
  put(4, 28);
  put(8, 0);
  put(12, 28);
  put(16, Length(personalities));
  index := 28 + 4 * Length(personalities);
  put(20, index);
  put(24, npages + 1);
  for i := 0 to High(personalities) do put(28 + i * 4, gotpart^.addr + QWord(personalities[i]^.got) * 8 - base);
  lsda := index + 12 * (npages + 1);
  at := lsda + 8 * nlsdas;
  k := 0;
  for i := 0 to npages - 1 do
  begin
    put(index + i * 12, entries[k].addr - base);
    put(index + i * 12 + 4, at);
    put(index + i * 12 + 8, lsda);
    n := nentries - k;
    if n > 511 then n := 511;
    put(at, 2);
    PWord(p + at + 4)^ := 8;
    PWord(p + at + 6)^ := n;
    Inc(at, 8);
    while n > 0 do
    begin
      put(at, entries[k].addr - base);
      put(at + 4, entries[k].encoding);
      if entries[k].lsda <> nil then
      begin
        put(lsda, entries[k].addr - base);
        put(lsda + 4, Int64(symaddress(entries[k].lsda)) + entries[k].lsdaadd - Int64(base));
        Inc(lsda, 8);
      end;
      Inc(at, 8);
      Inc(k);
      Dec(n);
    end;
  end;
  { the end of it }
  put(index + npages * 12, entries[nentries - 1].addr - base + 1);
  put(index + npages * 12 + 4, 0);
  put(index + npages * 12 + 8, lsda);
end;

{ ---- __LINKEDIT ---- }

function before(a, b: PChar): Boolean;
begin
  Result := StrComp(a, b) < 0;
end;

procedure sortnames(var list: PSyms);

  procedure sort(low, high: LongInt);
  var a, b: LongInt; middle: PChar; swap: PSym;
  begin
    while low < high do
    begin
      a := low;
      b := high;
      middle := list[(low + high) div 2]^.name;
      repeat
        while before(list[a]^.name, middle) do Inc(a);
        while before(middle, list[b]^.name) do Dec(b);
        if a <= b then begin swap := list[a]; list[a] := list[b]; list[b] := swap; Inc(a); Dec(b); end;
      until a > b;
      if b - low < high - a then begin sort(low, b); low := a; end
      else begin sort(a, high); high := b; end;
    end;
  end;

begin
  sort(0, High(list));
end;

function segmentof(addr: QWord): LongInt;
begin
  Result := High(segments);
  while (Result > 0) and (segments[Result].addr > addr) do Dec(Result);
end;

{ the number dyld knows it by }
function segmentnumber(i: LongInt): LongInt;
begin
  Result := i + Ord(zeropage > 0);
end;

procedure rebaseinfo;
var i, k, s, last, times: LongInt; at, here_: QWord;
begin
  if nrebases = 0 then Exit;
  b8(bRebase, $11);
  last := -1;
  at := 0;
  i := 0;
  s := 0;
  while i < nrebases do
  begin
    here_ := rebases[i];
    if (last < 0) or (here_ >= segments[s].addr + segments[s].size) then
    begin
      s := segmentof(here_);
      last := s;
      b8(bRebase, $20 or segmentnumber(s));
      uleb(bRebase, here_ - segments[s].addr);
    end
    else if here_ <> at then
    begin
      if (here_ - at) and 7 = 0 then
        if (here_ - at) shr 3 < 16 then b8(bRebase, $40 or (here_ - at) shr 3) else begin b8(bRebase, $30); uleb(bRebase, here_ - at); end
      else begin b8(bRebase, $30); uleb(bRebase, here_ - at); end;
    end;
    times := 1;
    k := i + 1;
    while (k < nrebases) and (rebases[k] = rebases[k - 1] + 8) and (rebases[k] < segments[s].addr + segments[s].size) do begin Inc(k); Inc(times); end;
    if times < 16 then b8(bRebase, $50 or times) else begin b8(bRebase, $60); uleb(bRebase, times); end;
    at := here_ + QWord(times) * 8;
    i := k;
  end;
  b8(bRebase, 0);
  fill(bRebase, 8);
end;

procedure sortbinds(var b: TBinds);

  function less(const a, c: TBind): Boolean;
  var k: LongInt;
  begin
    if a.sym <> c.sym then
    begin
      k := StrComp(a.sym^.name, c.sym^.name);
      if k <> 0 then Exit(k < 0);
    end;
    Result := a.addr < c.addr;
  end;

  procedure sort(low, high: LongInt);
  var i, k: LongInt; middle, swap: TBind;
  begin
    while low < high do
    begin
      i := low;
      k := high;
      middle := b.list[(low + high) div 2];
      repeat
        while less(b.list[i], middle) do Inc(i);
        while less(middle, b.list[k]) do Dec(k);
        if i <= k then begin swap := b.list[i]; b.list[i] := b.list[k]; b.list[k] := swap; Inc(i); Dec(k); end;
      until i > k;
      if k - low < high - i then begin sort(low, k); low := i; end
      else begin sort(i, high); high := k; end;
    end;
  end;

begin
  sort(0, b.n - 1);
end;

{ -2: any library that has it }
function ordinalof(y: PSym): LongInt;
begin
  if y^.state = stLibrary then Result := maclibraries[y^.lib].ordinal else Result := -2;
end;

function maybemissing(y: PSym): Boolean;
begin
  Result := not y^.strong or (y^.state = stLibrary) and maclibraries[y^.lib].weak;
end;

procedure bindinfo(var out_: TBuffer; var b: TBinds; weak: Boolean);
var i, s, ordinal, last: LongInt; y: PSym; addend: Int64; at: QWord; flags: LongInt; inside: Boolean;
begin
  if b.n = 0 then Exit;
  sortbinds(b);
  y := nil;
  addend := 0;
  last := Low(LongInt);
  s := 0;
  at := 0;
  inside := False;
  for i := 0 to b.n - 1 do
  begin
    if b.list[i].sym <> y then
    begin
      y := b.list[i].sym;
      flags := 0;
      if not weak then
      begin
        ordinal := ordinalof(y);
        if ordinal <> last then
        begin
          if ordinal < 0 then b8(out_, $30 or ordinal and 15)
          else if ordinal < 16 then b8(out_, $10 or ordinal)
          else begin b8(out_, $20); uleb(out_, ordinal); end;
          last := ordinal;
        end;
        if maybemissing(y) then flags := 1;
      end
      else if b.list[i].addr = 0 then flags := 8;
      b8(out_, $40 or flags);
      text(out_, y^.name);
      b8(out_, $51);
      if b.list[i].addr = 0 then Continue;
    end;
    if b.list[i].addend <> addend then begin addend := b.list[i].addend; b8(out_, $60); sleb(out_, addend); end;
    if not inside or (b.list[i].addr < at) or (b.list[i].addr >= segments[s].addr + segments[s].size) then
    begin
      s := segmentof(b.list[i].addr);
      b8(out_, $70 or segmentnumber(s));
      uleb(out_, b.list[i].addr - segments[s].addr);
      inside := True;
    end
    else if b.list[i].addr > at then begin b8(out_, $80); uleb(out_, b.list[i].addr - at); end;
    b8(out_, $90);
    at := b.list[i].addr + 8;
  end;
  b8(out_, 0);
  fill(out_, 8);
end;

{ the names others can ask for, as a tree: common beginnings stand there once }
procedure exporttree(const list: PSyms);
type
  TNode = record
    first, last, depth: LongInt;        { the names it is for, and how many letters are behind us }
    own: PSym;
    edges: LongInt;
    child, brother: LongInt;
    len: LongInt;                       { of the letters that lead to it }
    offset: LongInt;
  end;
var
  nodes: array of TNode; n, i, at: LongInt; changed: Boolean;

  function new_(first, last, depth, len: LongInt): LongInt;
  begin
    if n = Length(nodes) then SetLength(nodes, n * 2 + 256);
    Result := n;
    nodes[n].first := first;
    nodes[n].last := last;
    nodes[n].depth := depth;
    nodes[n].own := nil;
    nodes[n].edges := 0;
    nodes[n].child := -1;
    nodes[n].brother := -1;
    nodes[n].len := len;
    nodes[n].offset := 0;
    Inc(n);
  end;

  procedure split(node: LongInt);
  var i, k, d, last, child, previous, len: LongInt; c: Char;
  begin
    i := nodes[node].first;
    last := nodes[node].last;
    d := nodes[node].depth;
    if list[i]^.name[d] = #0 then begin nodes[node].own := list[i]; Inc(i); end;
    previous := -1;
    while i <= last do
    begin
      c := list[i]^.name[d];
      k := i;
      while (k < last) and (list[k + 1]^.name[d] = c) do Inc(k);
      { as the names are sorted, what the first and the last share, all share }
      len := 1;
      while (list[i]^.name[d + len] <> #0) and (list[i]^.name[d + len] = list[k]^.name[d + len]) do Inc(len);
      child := new_(i, k, d + len, len);
      if previous < 0 then nodes[node].child := child else nodes[previous].brother := child;
      previous := child;
      Inc(nodes[node].edges);
      i := k + 1;
    end;
  end;

  function flagsof(y: PSym): LongInt;
  begin
    y := real(y);
    Result := 0;
    if y^.state = stAbsolute then Result := 2
    else if (y^.atom <> nil) and (place(y^.atom)^.part^.kind = S_THREAD_VARIABLES) then Result := 1;
    if y^.weak then Result := Result or 4;
  end;

  function valueof(y: PSym): QWord;
  begin
    Result := symaddress(y);
    if real(y)^.state <> stAbsolute then Dec(Result, base);
  end;

  function own(y: PSym): LongInt;
  begin
    Result := 0;
    if y <> nil then Result := ulebsize(flagsof(y)) + ulebsize(valueof(y));
  end;

  function size(node: LongInt): LongInt;
  var k: LongInt;
  begin
    k := own(nodes[node].own);
    Result := ulebsize(k) + k + 1;
    k := nodes[node].child;
    while k >= 0 do
    begin
      Inc(Result, nodes[k].len + 1 + ulebsize(nodes[k].offset));
      k := nodes[k].brother;
    end;
  end;

  procedure put(node: LongInt);
  var k, i: LongInt; y: PSym;
  begin
    y := nodes[node].own;
    uleb(bExport, own(y));
    if y <> nil then begin uleb(bExport, flagsof(y)); uleb(bExport, valueof(y)); end;
    b8(bExport, nodes[node].edges);
    k := nodes[node].child;
    while k >= 0 do
    begin
      for i := nodes[k].depth - nodes[k].len to nodes[k].depth - 1 do b8(bExport, Ord(list[nodes[k].first]^.name[i]));
      b8(bExport, 0);
      uleb(bExport, nodes[k].offset);
      k := nodes[k].brother;
    end;
  end;

begin
  if Length(list) = 0 then Exit;
  nodes := nil;
  n := 0;
  new_(0, High(list), 0, 0);
  i := 0;
  while i < n do begin split(i); Inc(i); end;
  { the size of a node depends on where the others are }
  repeat
    changed := False;
    at := 0;
    for i := 0 to n - 1 do
    begin
      if nodes[i].offset <> at then begin nodes[i].offset := at; changed := True; end;
      Inc(at, size(i));
    end;
  until not changed;
  for i := 0 to n - 1 do put(i);
  fill(bExport, 8);
end;

procedure starts;
var i: LongInt; a: PAtom; at: QWord;
begin
  at := base;
  for i := 0 to High(sorted) do
    if (sorted[i]^.segment = '__TEXT') and (sorted[i]^.name = '__text') then
    begin
      a := sorted[i]^.first;
      while a <> nil do
      begin
        if a^.addr > at then begin uleb(bStarts, a^.addr - at); at := a^.addr; end;
        a := a^.next;
      end;
    end;
  b8(bStarts, 0);
  fill(bStarts, 8);
end;

{ ---- names ---- }

procedure nlist(const name: string; kind, section: Byte; desc: Word; value: QWord);
begin
  { an empty one is behind the first, see symbols }
  if name = '' then b32(bSymbols, 1)
  else begin b32(bSymbols, bStrings.n); text(bStrings, PChar(name)); end;
  b8(bSymbols, kind);
  b8(bSymbols, section);
  b16(bSymbols, desc);
  b64(bSymbols, value);
end;

procedure namedsym(y: PSym; kind, section: Byte; desc: Word; value: QWord);
begin
  y^.index := bSymbols.n div 16;
  b32(bSymbols, bStrings.n);
  text(bStrings, y^.name);
  b8(bSymbols, kind);
  b8(bSymbols, section);
  b16(bSymbols, desc);
  b64(bSymbols, value);
end;

function sectionof(y: PSym): Byte;
begin
  y := real(y);
  Result := 1;
  if y^.atom <> nil then Result := place(y^.atom)^.part^.number;
end;

{ the name and the folder of the source, from the beginning of what a
  compiler wrote for debuggers }
procedure sourceof(const o: TMacObj; out name, folder: string);
var
  p, stop, q, qstop: PByte; form, tag, attribute, kind, offsetsize, code, version_, addresssize: LongInt; base_: QWord; s: string; long: Boolean;
  number_: QWord;

  function u(var p: PByte; stop: PByte): QWord;
  var shift: LongInt; b: Byte;
  begin
    Result := 0;
    shift := 0;
    repeat
      if p >= stop then Exit;
      b := p^;
      Inc(p);
      if shift < 64 then Result := Result or QWord(b and 127) shl shift;
      Inc(shift, 7);
    until b < 128;
  end;

  function n(size: LongInt): QWord;
  begin
    Result := 0;
    if p + size <= stop then Move(p^, Result, size);
    Inc(p, size);
  end;

  function from(table: PByte; size: LongInt; at: QWord): string;
  begin
    Result := '';
    while (table <> nil) and (at < QWord(size)) and (table[at] <> 0) do begin Result := Result + Chr(table[at]); Inc(at); end;
  end;

begin
  name := '';
  folder := '';
  if (o.info = nil) or (o.abbrev = nil) or (o.infosize < 16) then Exit;
  p := o.info;
  stop := p + o.infosize;
  offsetsize := 4;
  if n(4) = $FFFFFFFF then begin offsetsize := 8; n(8); end;
  version_ := n(2);
  if version_ >= 5 then
  begin
    kind := n(1);
    addresssize := n(1);
    number_ := n(offsetsize);
    if kind in [4, 5] then n(8);
  end
  else begin number_ := n(offsetsize); addresssize := n(1); end;
  if number_ >= QWord(o.abbrevsize) then Exit;
  q := o.abbrev + number_;
  qstop := o.abbrev + o.abbrevsize;
  code := u(p, stop);
  if LongInt(u(q, qstop)) <> code then Exit;
  tag := u(q, qstop);
  if (tag <> $11) and (tag <> $4A) then Exit;
  Inc(q);
  { strings may be numbered from the place that another entry gives }
  base_ := offsetsize * 2;
  repeat
    attribute := u(q, qstop);
    form := u(q, qstop);
    if (form = 0) or (p >= stop) then Exit;
    if form = $21 then begin u(q, qstop); Continue; end;
    s := '';
    long := False;
    number_ := 0;
    case form of
      $01: n(addresssize);
      $0B, $11, $0C: number_ := n(1);
      $05, $12: n(2);
      $06, $13: n(4);
      $07, $14, $20: n(8);
      $1E: begin n(8); n(8); end;
      $0D, $0F, $15, $1B, $22, $23: u(p, stop);
      $17, $10, $1F, $0E:
        begin
          number_ := n(offsetsize);
          if form = $0E then s := from(o.strings, o.stringssize, number_);
          if form = $1F then s := from(o.linestrings, o.linestringssize, number_);
        end;
      $08: begin while (p < stop) and (p^ <> 0) do begin s := s + Chr(p^); Inc(p); end; Inc(p); end;
      $19: ;
      $1A: begin number_ := u(p, stop); long := True; end;
      $25: begin number_ := n(1); long := True; end;
      $26: begin number_ := n(2); long := True; end;
      $27: begin number_ := n(3); long := True; end;
      $28: begin number_ := n(4); long := True; end;
      $29: n(1);
      $2A: n(2);
      $2B: n(3);
      $2C: n(4);
      $0A: Inc(p, n(1));
      $03: Inc(p, n(2));
      $04: Inc(p, n(4));
      $09, $18: Inc(p, u(p, stop));
    else Exit;
    end;
    if long and (o.offsets <> nil) and (base_ + (number_ + 1) * QWord(offsetsize) <= QWord(o.offsetssize)) then
    begin
      code := PLongInt(o.offsets + base_ + number_ * QWord(offsetsize))^;
      s := from(o.strings, o.stringssize, code);
    end;
    if attribute = $03 then name := s
    else if attribute = $1B then folder := s;
  until (name <> '') and (folder <> '');
end;

{ What debuggers want to know stays in the object files. This tells them
  which files these are, and where the things in them went }
procedure debugmap(const o: TMacObj; me: LongInt);
var name, folder, path: string; i: LongInt; y: PSym; a: PAtom; s: Byte; any: Boolean;
begin
  if o.info = nil then Exit;
  any := False;
  for i := 0 to High(o.syms) do
  begin
    y := o.syms[i];
    if (y = nil) or (y^.owner <> me) or (y^.state <> stDefined) or (y^.name^ in [#0, 'L', 'l']) and not y^.global then Continue;
    a := y^.atom;
    { of several names for one thing the one with a beginning of its own }
    if (a = nil) or a^.gone or not a^.wanted or (a^.instead <> nil) then Continue;
    if not any then
    begin
      any := True;
      sourceof(o, name, folder);
      if name = '' then name := o.name;
      if (folder <> '') and (folder[Length(folder)] <> '/') then folder := folder + '/';
      if name[1] <> '/' then nlist(folder, $64, 0, 0, 0);
      nlist(name, $64, 0, 0, 0);
      path := o.name;
      if path[1] <> '/' then
      begin
        GetDir(0, folder);
        while Copy(path, 1, 2) = './' do Delete(path, 1, 2);
        path := folder + '/' + path;
      end;
      nlist(path, $66, LongInt(cpu = CPU_X86_64) * 3, 1, o.time);
    end;
    s := a^.part^.number;
    if a^.part^.attributes and (A_CODE or A_ONLYCODE) <> 0 then
    begin
      if y^.value <> 0 then Continue;
      nlist('', $2E, s, 0, a^.addr);
      nlist(y^.name, $24, s, 0, a^.addr);
      nlist('', $24, 0, 0, a^.size);
      nlist('', $4E, s, 0, a^.addr);
    end
    else if y^.global then nlist(y^.name, $20, 0, 0, 0)
    else nlist(y^.name, $26, s, 0, a^.addr + y^.value);
  end;
  if any then nlist('', $64, 1, 0, 0);
end;

{ does a name fit a pattern with * and ? }
function fits(p, s: PChar): Boolean;
begin
  while p^ <> #0 do
  begin
    if p^ = '*' then
    begin
      while p^ = '*' do Inc(p);
      if p^ = #0 then Exit(True);
      while s^ <> #0 do begin if fits(p, s) then Exit(True); Inc(s); end;
      Exit(False);
    end;
    if (s^ = #0) or (p^ <> '?') and (p^ <> s^) then Exit(False);
    Inc(p);
    Inc(s);
  end;
  Result := s^ = #0;
end;

{ what others may see }
procedure visibility;
var i, k: LongInt; list: PSyms; y: PSym; found: Boolean;
begin
  for i := 0 to High(shown) do
    if (Pos('*', shown[i]) = 0) and (Pos('?', shown[i]) = 0) then
    begin
      y := knownsym(shown[i]);
      if (y <> nil) and here(real(y)) then Continue;
      complain('nothing defines ' + shown[i] + ', which others are to see');
    end;
  if not onlyshown and (Length(notshown) = 0) then Exit;
  list := allsyms;
  for i := 0 to High(list) do
  begin
    y := list[i];
    if not here(y) or y^.hidden then Continue;
    if onlyshown then
    begin
      found := False;
      for k := 0 to High(shown) do if fits(PChar(shown[k]), y^.name) then begin found := True; Break; end;
      if not found then y^.hidden := True;
    end;
    for k := 0 to High(notshown) do if fits(PChar(notshown[k]), y^.name) then y^.hidden := True;
  end;
end;

procedure symbols;
var i, k, n, m: LongInt; y, r: PSym; all, outside, undefined: PSyms; kind_: Byte; desc: Word;

  function present(y: PSym): Boolean;
  begin
    y := real(y);
    Result := here(y);
    if Result and (y^.atom <> nil) then Result := place(y^.atom)^.wanted;
  end;

  procedure indirect(const list: PSyms; p: PPart);
  var i: LongInt;
  begin
    if p = nil then Exit;
    p^.reserved1 := bIndirect.n div 4;
    for i := 0 to High(list) do
      if list[i]^.index >= 0 then b32(bIndirect, list[i]^.index)
      else if list[i]^.state = stAbsolute then b32(bIndirect, $C0000000)
      else b32(bIndirect, $80000000);
  end;

begin
  { nobody's name is at 0; at 1 is the empty one }
  b8(bStrings, Ord(' '));
  b8(bStrings, 0);
  if not nodebug and not nothing then
    for i := 0 to High(macobjects) do debugmap(macobjects[i], i);
  if not nolocals and not nothing then
    for i := 0 to High(macobjects) do
      for k := 0 to High(macobjects[i].syms) do
      begin
        y := macobjects[i].syms[k];
        if (y = nil) or y^.done or (y^.owner <> i) or y^.global and not y^.hidden then Continue;
        y^.done := True;
        if not present(y) or (y^.name^ in [#0, 'L', 'l']) and not y^.global then Continue;
        if (y^.atom <> nil) and (y^.atom^.instead <> nil) then Continue;
        kind_ := N_SECT;
        if y^.state = stAbsolute then kind_ := N_ABS;
        if y^.global then kind_ := kind_ or N_PEXT;
        n := 0;
        if kind_ and $E = N_SECT then n := sectionof(y);
        namedsym(y, kind_, n, y^.desc and D_KEEP, symaddress(y));
      end;
  nlocal := bSymbols.n div 16;
  all := allsyms;
  outside := nil;
  undefined := nil;
  SetLength(outside, Length(all));
  SetLength(undefined, Length(all));
  n := 0;
  m := 0;
  for i := 0 to High(all) do
  begin
    y := all[i];
    if present(y) then begin if not y^.hidden then begin outside[n] := y; Inc(n); end; end
    else if (y^.state in [stLibrary, stOpen]) and y^.wanted then begin undefined[m] := y; Inc(m); end;
  end;
  SetLength(outside, n);
  SetLength(undefined, m);
  sortnames(outside);
  sortnames(undefined);
  for i := 0 to n - 1 do
  begin
    y := outside[i];
    r := real(y);
    desc := 0;
    if r^.weak then desc := D_WEAKDEF;
    if StrComp(y^.name, '__mh_execute_header') = 0 then desc := $10;
    if r^.state = stAbsolute then namedsym(y, N_ABS or N_EXT, 0, desc, symaddress(y))
    else namedsym(y, N_SECT or N_EXT, sectionof(y), desc, symaddress(y));
  end;
  nexternal := n;
  for i := 0 to m - 1 do
  begin
    y := undefined[i];
    k := ordinalof(y);
    if (k < 0) or (k > 253) then k := k and 255;
    desc := k shl 8;
    if maybemissing(y) then desc := desc or D_WEAKREF;
    if (y^.state = stLibrary) and (y^.flags and OFFER_WEAK <> 0) then desc := desc or D_WEAKDEF;
    namedsym(y, N_EXT, 0, desc, 0);
  end;
  nundefined := m;
  indirect(stubs, stubpart);
  indirect(got, gotpart);
  indirect(tlvs, tlvpart);
  fill(bIndirect, 8);
  fill(bStrings, 8);
  exporttree(outside);
end;

{ ---- the commands at the beginning ---- }

procedure name16(var b: TBuffer; const s: string);
var i: LongInt;
begin
  for i := 1 to 16 do if i <= Length(s) then b8(b, Ord(s[i])) else b8(b, 0);
end;

procedure makecommands;
var i, k: LongInt; at: Int64;

  procedure command(kind: LongWord);
  begin
    at := commands.n;
    b32(commands, kind);
    b32(commands, 0);
    Inc(ncommands);
  end;

  procedure finished;
  begin
    fill(commands, 8);
    PLongWord(commands.p + at + 4)^ := commands.n - at;
  end;

  procedure segment(const name: string; addr, size, offset, filesize: QWord; protection, flags: LongWord; first, count: LongInt);
  var i, align: LongInt; p: PPart;
  begin
    command($19);
    name16(commands, name);
    b64(commands, addr);
    b64(commands, size);
    b64(commands, offset);
    b64(commands, filesize);
    b32(commands, protection);
    b32(commands, protection);
    b32(commands, count);
    b32(commands, flags);
    for i := first to first + count - 1 do
    begin
      p := sorted[i];
      name16(commands, p^.name);
      name16(commands, name);
      b64(commands, p^.addr);
      b64(commands, p^.size);
      b32(commands, p^.offset);
      align := 0;
      while 1 shl align < p^.align do Inc(align);
      b32(commands, align);
      b32(commands, 0);
      b32(commands, 0);
      b32(commands, p^.kind or p^.attributes);
      b32(commands, p^.reserved1);
      b32(commands, p^.reserved2);
      b32(commands, 0);
    end;
    finished;
  end;

  { a name behind a few numbers }
  procedure named(kind: LongWord; const name: string; const numbers: array of LongWord);
  var i: LongInt;
  begin
    command(kind);
    b32(commands, 12 + 4 * Length(numbers));
    for i := 0 to High(numbers) do b32(commands, numbers[i]);
    text(commands, PChar(name));
    finished;
  end;

  procedure piece(kind: LongWord; offset, size: QWord);
  begin
    command(kind);
    b32(commands, offset);
    b32(commands, size);
    finished;
  end;

begin
  commands.n := 0;
  ncommands := 0;
  if zeropage > 0 then segment('__PAGEZERO', 0, zeropage, 0, 0, 0, 0, 0, 0);
  for i := 0 to High(segments) do
    with segments[i] do segment(name, addr, size, offset, filesize, protection, flags, first, count);
  with segments[High(segments)] do
    segment('__LINKEDIT', addr + size, up(imagesize - linkedit, page), linkedit, imagesize - linkedit, 1, 0, 0, 0);
  if kind = outLibrary then named($D, installname, [1, current, compatible]);
  command($80000022);
  b32(commands, oRebase); b32(commands, bRebase.n);
  b32(commands, oBind); b32(commands, bBind.n);
  b32(commands, oWeak); b32(commands, bWeak.n);
  b32(commands, 0); b32(commands, 0);
  b32(commands, oExport); b32(commands, bExport.n);
  finished;
  command(2);
  b32(commands, oSymbols); b32(commands, nlocal + nexternal + nundefined);
  b32(commands, oStrings); b32(commands, bStrings.n);
  finished;
  command($B);
  b32(commands, 0); b32(commands, nlocal);
  b32(commands, nlocal); b32(commands, nexternal);
  b32(commands, nlocal + nexternal); b32(commands, nundefined);
  for i := 1 to 6 do b32(commands, 0);
  k := Length(stubs) + Length(got) + Length(tlvs);
  if k > 0 then b32(commands, oIndirect) else b32(commands, 0);
  b32(commands, k);
  for i := 1 to 4 do b32(commands, 0);
  finished;
  if kind = outProgram then named($E, '/usr/lib/dyld', []);
  command($1B);
  uuidat := commands.n;
  b64(commands, 0);
  b64(commands, 0);
  finished;
  if minimum >= $0A0E00 then
  begin
    command($32);
    b32(commands, 1);
    b32(commands, minimum);
    b32(commands, sdkversion);
    b32(commands, 0);
  end
  else
  begin
    command($24);
    b32(commands, minimum);
    b32(commands, sdkversion);
  end;
  finished;
  command($2A);
  b64(commands, 0);
  finished;
  if kind = outProgram then
  begin
    command($80000028);
    b64(commands, symaddress(findsym(entry)) - base);
    b64(commands, stacksize);
    finished;
  end;
  if initial <> '' then
  begin
    command($1A);
    b64(commands, symaddress(findsym(initial)));
    for i := 1 to 7 do b64(commands, 0);
    finished;
  end;
  for i := 0 to High(maclibraries) do
    with maclibraries[i] do
      if ordinal > 0 then
      begin
        if passed then named($8000001F, name, [2, current, compatible])
        else if weak or used and not strong then named($80000018, name, [2, current, compatible])
        else named($C, name, [2, current, compatible]);
      end;
  for i := 0 to High(rpaths) do named($8000001C, rpaths[i], []);
  piece($26, oStarts, bStarts.n);
  piece($29, oStarts + QWord(bStarts.n), 0);
  if sign then piece($1D, oSignature, bSignature.n);
end;

procedure header;
var b: TBuffer; flags: LongWord; i: LongInt; known_: Boolean;
begin
  FillChar(b, SizeOf(b), 0);
  flags := $84;
  { nothing is left open }
  known_ := True;
  for i := 0 to binds.n - 1 do if binds.list[i].sym^.state = stOpen then known_ := False;
  if known_ then flags := flags or 1;
  if weakdefines then flags := flags or $8000;
  if bindsweak then flags := flags or $10000;
  if template <> 0 then flags := flags or $800000;
  for i := 0 to High(sorted) do if sorted[i]^.kind = S_THREAD_VARIABLES then flags := flags or $800000;
  b32(b, $FEEDFACF);
  b32(b, cpu);
  if cpu = CPU_X86_64 then b32(b, 3) else b32(b, 0);
  case kind of
    outProgram: begin b32(b, 2); flags := flags or $200000; end;
    outLibrary:
      begin
        b32(b, 6);
        flags := flags or $100000;
        for i := 0 to High(maclibraries) do if maclibraries[i].passed then flags := flags and not LongWord($100000);
      end;
    outBundle: b32(b, 8);
  end;
  b32(b, ncommands);
  b32(b, commands.n);
  b32(b, flags);
  b32(b, 0);
  Move(b.p^, image^, b.n);
  Move(commands.p^, image[b.n], commands.n);
  done(b);
end;

{ ---- signature ---- }

function identity: string;
begin
  Result := output;
  while Pos('/', Result) > 0 do Delete(Result, 1, Pos('/', Result));
end;

function hashes: LongInt;
begin
  Result := (oSignature + 4095) div 4096;
end;

procedure signaturesize;
begin
  bSignature.n := up(20 + 88 + Length(identity) + 1 + 32 * Int64(hashes), 16);
end;

{ a number for this very program, and the signature }
procedure seal;
var b: TBuffer; i, n: LongInt; name: string; sums: array of TSha256; sum: TSha256; limit: QWord;

  procedure big(v: LongWord);
  begin
    b32(b, NtoBE(v));
  end;

  procedure big64(v: QWord);
  begin
    b64(b, NtoBE(v));
  end;

  procedure hash(i: LongInt);
  var size: Int64;
  begin
    size := 4096;
    if Int64(limit) - Int64(i) * 4096 < size then size := Int64(limit) - Int64(i) * 4096;
    sha256of(image + Int64(i) * 4096, size, sums[i]);
  end;

begin
  if sign then limit := oSignature else limit := imagesize;
  n := (limit + 4095) div 4096;
  sums := nil;
  SetLength(sums, n);
  for i := 0 to n - 1 do hash(i);
  sha256of(@sums[0], Int64(n) * 32, sum);
  { it says of itself of which kind it is }
  sum[6] := sum[6] and 15 or $30;
  sum[8] := sum[8] and 63 or 128;
  Move(sum, image[32 + uuidat], 16);
  if not sign then Exit;
  i := (32 + uuidat) div 4096;
  hash(i);
  if (32 + uuidat + 15) div 4096 <> i then hash(i + 1);
  name := identity;
  FillChar(b, SizeOf(b), 0);
  big($FADE0CC0);
  big(20 + 88 + Length(name) + 1 + 32 * n);
  big(1);
  big(0);
  big(20);
  big($FADE0C02);
  big(88 + Length(name) + 1 + 32 * n);
  big($20400);
  big($20002);
  big(88 + Length(name) + 1);
  big(88);
  big(0);
  big(n);
  big(limit);
  b8(b, 32);
  b8(b, 2);
  b8(b, 0);
  b8(b, 12);
  big(0);
  big(0);
  big(0);
  big(0);
  big64(0);
  big64(segments[0].offset);
  big64(segments[0].filesize);
  if kind = outProgram then big64(1) else big64(0);
  text(b, PChar(name));
  bytes(b, sums[0], Int64(n) * 32);
  Move(b.p^, image[limit], b.n);
  done(b);
end;

{ ---- a list of what is where ---- }

procedure macmap;
var f: System.Text; i, k: LongInt; a: PAtom; y: PSym;
begin
  Assign(f, mapfile);
  {$I-}
  Rewrite(f);
  WriteLn(f, '# Path: ', output);
  if cpu = CPU_ARM64 then WriteLn(f, '# Arch: arm64') else WriteLn(f, '# Arch: x86_64');
  WriteLn(f, '# Object files:');
  WriteLn(f, '[  0] linker synthesized');
  for i := 0 to High(macobjects) do WriteLn(f, '[', i + 1: 3, '] ', macobjects[i].name);
  WriteLn(f, '# Sections:');
  WriteLn(f, '# Address'#9'Size    '#9'Segment'#9'Section');
  for i := 0 to High(sorted) do
    WriteLn(f, '0x', HexStr(sorted[i]^.addr, 9), #9'0x', HexStr(sorted[i]^.size, 8), #9, sorted[i]^.segment, #9, sorted[i]^.name);
  WriteLn(f, '# Symbols:');
  WriteLn(f, '# Address'#9'Size    '#9'File  Name');
  { the names of every atom }
  for i := 0 to High(macobjects) do
    for k := 0 to High(macobjects[i].syms) do
    begin
      y := macobjects[i].syms[k];
      if (y = nil) or (y^.owner <> i) or (y^.atom = nil) or (y^.name^ = #0) or (y^.value <> 0) then Continue;
      if (y^.atom^.self = nil) or (y^.atom^.self^.name^ = #0) then y^.atom^.self := y;
    end;
  for i := 0 to High(sorted) do
  begin
    a := sorted[i]^.first;
    while a <> nil do
    begin
      Write(f, '0x', HexStr(a^.addr, 9), #9'0x', HexStr(a^.size, 8), #9'[', a^.owner + 1: 3, '] ');
      if (a^.self <> nil) and (a^.self^.name^ <> #0) then WriteLn(f, a^.self^.name) else WriteLn(f, sorted[i]^.name);
      a := a^.next;
    end;
  end;
  Close(f);
  {$I+}
  if IOResult <> 0 then fail('cannot write ' + mapfile);
end;

{ ---- all of it ---- }

procedure addname(var list: TNames; const s: string);
begin
  SetLength(list, Length(list) + 1);
  list[High(list)] := s;
end;

procedure make;
var i, n: LongInt; at: QWord; y: PSym; p: PPart; a: PAtom;

  procedure lay(var offset: QWord; const b: TBuffer);
  begin
    at := up(at, 8);
    offset := at;
    Inc(at, b.n);
  end;

  procedure put(offset: QWord; const b: TBuffer);
  begin
    if b.n > 0 then Move(b.p^, image[offset], b.n);
  end;

begin
  if kind = outProgram then
  begin
    addname(roots, entry);
    { others may want to look at it }
    findsym('__mh_execute_header');
  end;
  if initial <> '' then addname(roots, initial);
  for i := 0 to High(shown) do if (Pos('*', shown[i]) = 0) and (Pos('?', shown[i]) = 0) then addname(roots, shown[i]);
  readinputs;
  if bad then Exit;
  if minimum = 0 then minimum := $0B0000;
  if sdkversion < minimum then sdkversion := minimum;
  SetLength(created, Length(sectcreates));
  for i := 0 to High(sectcreates) do
  begin
    if not load(sectcreates[i].path, created[i]) then fail('cannot read ' + sectcreates[i].path);
    p := part(sectcreates[i].segment, sectcreates[i].name, S_REGULAR, 0);
    a := newatom(p, PByte(PChar(created[i])), Length(created[i]), 1);
    a^.keep := True;
  end;
  if kind = outProgram then
  begin
    y := findsym('__mh_execute_header');
    if y^.state in [stNone, stSpecial] then begin y^.state := stSpecial; y^.hidden := False; y^.keep := True; end;
  end;
  for i := 0 to High(orderfiles) do readorder(orderfiles[i]);
  visibility;
  { whatever others can ask for is needed }
  if deadstrip and (kind <> outProgram) then
  begin
    got := allsyms;
    for i := 0 to High(got) do if here(got[i]) and not got[i]^.hidden then got[i]^.keep := True;
    got := nil;
  end;
  markmac;
  if bad then Exit;
  if kind = outProgram then
    if not here(real(findsym(entry))) then fail(entry + ', where the program begins, is in a library');
  sweep;
  scan;
  frames;
  unwindpart := nil;
  for i := 0 to High(parts) do
  begin
    a := parts[i]^.first;
    while (a <> nil) and (unwindpart = nil) do
    begin
      if a^.unwind <> nil then unwindpart := part('__TEXT', '__unwind_info', S_REGULAR, 0);
      a := a^.next;
    end;
    if unwindpart <> nil then Break;
  end;
  sortparts;
  if bad then Exit;
  n := 0;
  for i := 0 to High(maclibraries) do
    with maclibraries[i] do
    begin
      if (loader <> '') and (name = loader) then begin ordinal := -1; Continue; end;
      if used or needed and not dropunused or passed then begin Inc(n); ordinal := n; end;
    end;
  { how long the commands are does not depend on what is in them }
  imagesize := 0;
  linkedit := 0;
  makecommands;
  headersize := up(32 + QWord(commands.n) + headerpad, 16);
  places;
  specials;
  if linkedit > High(LongInt) then fail('the program is larger than 2 GB');
  image := AllocMem(linkedit + 1);
  contents;
  frametables;
  unwindtable;
  if bad then Exit;
  rebaseinfo;
  bindinfo(bBind, binds, False);
  bindinfo(bWeak, weakbinds, True);
  symbols;
  starts;
  at := linkedit;
  lay(oRebase, bRebase);
  lay(oBind, bBind);
  lay(oWeak, bWeak);
  lay(oExport, bExport);
  lay(oStarts, bStarts);
  lay(oSymbols, bSymbols);
  lay(oIndirect, bIndirect);
  lay(oStrings, bStrings);
  imagesize := at;
  if sign then
  begin
    oSignature := up(at, 16);
    signaturesize;
    imagesize := oSignature + QWord(bSignature.n);
  end;
  if imagesize > High(LongInt) then fail('the program is larger than 2 GB');
  ReallocMem(image, imagesize);
  FillChar(image[linkedit], imagesize - linkedit, 0);
  put(oRebase, bRebase);
  put(oBind, bBind);
  put(oWeak, bWeak);
  put(oExport, bExport);
  put(oStarts, bStarts);
  put(oSymbols, bSymbols);
  put(oIndirect, bIndirect);
  put(oStrings, bStrings);
  makecommands;
  header;
  seal;
  save([image], [imagesize]);
  if mapfile <> '' then macmap;
end;

{ ---- options ---- }

procedure sdk;
var s: string; k: LongInt;
begin
  if (sdkversion <> 0) or (sysroot = '') or not load(sysroot + '/SDKSettings.json', s) then Exit;
  k := Pos('"Version":"', s);
  if k > 0 then sdkversion := version(Copy(s, k + 11, 16));
end;

function isfolder(const name: string): Boolean;
var before_: string;
begin
  GetDir(0, before_);
  {$I-}
  ChDir(name);
  Result := IOResult = 0;
  ChDir(before_);
  if IOResult <> 0 then ;
  {$I+}
end;

{ also below the place where the other system is }
procedure addpath(var list: TNames; const path: string; ours: Boolean);
begin
  if (sysroot <> '') and (path <> '') and (path[1] = '/') and (Copy(path, 1, Length(sysroot)) <> sysroot) and isfolder(sysroot + path) then
  begin
    addname(list, sysroot + path);
    Exit;
  end;
  {$ifndef DARWIN}
  { these are not those of a Mac }
  if (path = '/usr/lib') or (path = '/usr/lib/') or (path = '/lib') or (path = '/usr/local/lib') then Exit;
  {$endif}
  if ours or (sysroot = '') then addname(list, path);
end;

procedure options(const args: TNames);
var
  i: LongInt; a, s: string; nodefaults: Boolean; ownlibs, ownframeworks: TNames; one: TMacInput; k: LongInt;

  function next: string;
  begin
    Inc(i);
    if i > High(args) then fail(a + ' needs something behind it');
    Result := args[i];
  end;

  function hex(const s: string): QWord;
  var code: LongInt;
  begin
    if (Copy(s, 1, 2) = '0x') or (Copy(s, 1, 2) = '0X') then Val('$' + Copy(s, 3, Length(s)), Result, code)
    else Val('$' + s, Result, code);
    if code <> 0 then fail(s + ' is not a number');
  end;

  procedure lines(var list: TNames; const name: string);
  var all: TNames; k: LongInt; s: string;
  begin
    all := linesof(name);
    for k := 0 to High(all) do
    begin
      s := all[k];
      if Pos('#', s) > 0 then SetLength(s, Pos('#', s) - 1);
      while (s <> '') and (s[Length(s)] in [' ', #9]) do SetLength(s, Length(s) - 1);
      while (s <> '') and (s[1] in [' ', #9]) do Delete(s, 1, 1);
      if s <> '' then addname(list, s);
    end;
  end;

  procedure files(const list_: string);
  var all: TNames; k: LongInt; list, folder: string;
  begin
    list := list_;
    folder := '';
    k := Pos(',', list);
    if k > 0 then begin folder := Copy(list, k + 1, Length(list)) + '/'; SetLength(list, k - 1); end;
    all := linesof(list);
    for k := 0 to High(all) do laterinput(input(folder + all[k]));
  end;

begin
  nodefaults := False;
  ownlibs := nil;
  ownframeworks := nil;
  { these first, as others depend on them }
  for i := 0 to High(args) - 1 do
    if args[i] = '-syslibroot' then
    begin
      sysroot := args[i + 1];
      while (sysroot <> '') and (sysroot[Length(sysroot)] = '/') do SetLength(sysroot, Length(sysroot) - 1);
    end;
  i := 0;
  while i <= High(args) do
  begin
    a := args[i];
    one := input('');
    if a = '' then
    else if a[1] <> '-' then laterinput(input(a))
    else
      case a of
        '-o': output := next;
        '-e': entry := next;
        '-u': addname(roots, next);
        '-arch':
          begin
            s := next;
            if s = 'arm64' then cpu := CPU_ARM64
            else if s = 'x86_64' then cpu := CPU_X86_64
            else fail('programs for ' + s + ' cannot be made');
          end;
        '-syslibroot': next;
        '-execute', '-dynamic', '-demangle', '-pie', '-ld_classic', '-ld_new', '-ld64', '-no_deduplicate', '-no_uuid', '-search_paths_first',
        '-headerpad_max_install_names', '-twolevel_namespace', '-bind_at_load', '-no_compact_unwind', '-t', '-w', '-no_fixup_chains', '-fixup_chains',
        '-data_in_code_info', '-function_starts', '-no_function_starts', '-export_dynamic', '-no_objc_category_merging', '-single_module',
        '-no_dead_strip_inits_and_terms', '-dead_strip_duplicates', '-application_extension', '-no_warn_duplicate_libraries', '-merge_zero_fill_sections',
        '-no_implicit_dylibs', '-mark_dead_strippable_dylib', '-fatal_warnings', '-reproducible', '-source_version_none', '-no_exported_symbols', '-prebind',
        '-no_order_data', '-objc_stubs_fast', '-objc_stubs_small', '-no_data_const', '-data_const', '-no_warn_inits', '-warn_compact_unwind',
        '-no_source_version', '-no_keep_dwarf_unwind', '-keep_dwarf_unwind', '-no_encryption', '-no_version_load_command':
          if a = '-headerpad_max_install_names' then headerpad := headerpad + 32 * 1024
          else if a = '-no_exported_symbols' then onlyshown := True;
        '-dylib': kind := outLibrary;
        '-bundle': kind := outBundle;
        '-bundle_loader': begin loader := next; one.name := loader; one.optional := True; laterinput(one); end;
        '-dylib_install_name', '-install_name', '-dylinker_install_name': installname := next;
        '-current_version', '-dylib_current_version': current := version(next);
        '-compatibility_version', '-dylib_compatibility_version': compatible := version(next);
        '-macos_version_min', '-macosx_version_min': minimum := version(next);
        '-platform_version':
          begin
            s := next;
            if (s <> 'macos') and (s <> '1') then fail('programs for ' + s + ' cannot be made');
            minimum := version(next);
            sdkversion := version(next);
          end;
        '-ios_version_min', '-iphoneos_version_min', '-ios_simulator_version_min': fail('programs for iOS cannot be made');
        '-sdk_version': sdkversion := version(next);
        '-filelist': files(next);
        '-framework', '-weak_framework', '-reexport_framework', '-needed_framework':
          begin
            one.kind := inFramework;
            one.name := next;
            one.weak := a = '-weak_framework';
            one.passed := a = '-reexport_framework';
            one.needed := a = '-needed_framework';
            laterinput(one);
          end;
        '-weak_library', '-reexport_library', '-needed_library', '-force_load', '-load_hidden':
          begin
            one.name := next;
            one.weak := a = '-weak_library';
            one.passed := a = '-reexport_library';
            one.needed := a = '-needed_library';
            one.whole := a = '-force_load';
            laterinput(one);
          end;
        '-all_load': wholearchives := True;
        '-noall_load': wholearchives := False;
        '-ObjC': objcarchives := True;
        '-dead_strip': deadstrip := True;
        '-dead_strip_dylibs': dropunused := True;
        '-Z': nodefaults := True;
        '-rpath': addname(rpaths, next);
        '-headerpad': headerpad := hex(next);
        '-pagezero_size': zeropage := hex(next);
        '-stack_size': stacksize := hex(next);
        '-image_base', '-seg1addr': base := hex(next);
        '-init': initial := next;
        '-x', '-non_global_symbols_no_strip_list': nolocals := True;
        '-S': nodebug := True;
        '-s': nothing := True;
        '-map': mapfile := next;
        '-v': verbose := True;
        '-exported_symbol': begin addname(shown, next); onlyshown := True; end;
        '-exported_symbols_list': begin lines(shown, next); onlyshown := True; end;
        '-unexported_symbol': addname(notshown, next);
        '-unexported_symbols_list': lines(notshown, next);
        '-order_file': addname(orderfiles, next);
        '-undefined':
          begin
            s := next;
            if s = 'dynamic_lookup' then dynamiclookup := True
            else if s <> 'error' then fail('-undefined ' + s + ' is not known to this linker');
          end;
        '-U': addname(lookups, next);
        '-sectcreate':
          begin
            SetLength(sectcreates, Length(sectcreates) + 1);
            sectcreates[High(sectcreates)].segment := next;
            sectcreates[High(sectcreates)].name := next;
            sectcreates[High(sectcreates)].path := next;
          end;
        '-adhoc_codesign': sign := True;
        '-no_adhoc_codesign': nosign := True;
        { these have something behind them that is of no interest here }
        '-lto_library', '-object_path_lto', '-oso_prefix', '-source_version', '-umbrella', '-allowable_client', '-client_name', '-final_output',
        '-dependency_info', '-max_default_common_align', '-cache_path_lto', '-mllvm', '-multiply_defined', '-dirty_data_list', '-commons':
          next;
        '-static', '-r', '-kext', '-preload', '-dylinker', '-no_new_main', '-flat_namespace', '-force_flat_namespace', '-alias', '-alias_list':
          fail(a + ' is not known to this linker');
      else
        if Copy(a, 1, 2) = '-L' then
        begin
          s := Copy(a, 3, Length(a));
          if s = '' then s := next;
          addname(ownlibs, s);
        end
        else if Copy(a, 1, 2) = '-F' then
        begin
          s := Copy(a, 3, Length(a));
          if s = '' then s := next;
          addname(ownframeworks, s);
        end
        else if (Copy(a, 1, 2) = '-O') then
        else if (Copy(a, 1, 2) = '-l') or (Copy(a, 1, 7) = '-weak-l') or (Copy(a, 1, 11) = '-reexport-l') or (Copy(a, 1, 9) = '-needed-l') or
                (Copy(a, 1, 9) = '-hidden-l') then
        begin
          one.kind := inLibrary;
          one.name := Copy(a, Pos('-l', a) + 2, Length(a));
          one.weak := Copy(a, 1, 7) = '-weak-l';
          one.passed := Copy(a, 1, 11) = '-reexport-l';
          one.needed := Copy(a, 1, 9) = '-needed-l';
          laterinput(one);
        end
        else fail(a + ' is not known to this linker');
      end;
    Inc(i);
  end;
  for k := 0 to High(ownlibs) do addpath(librarypaths, ownlibs[k], True);
  for k := 0 to High(ownframeworks) do addpath(frameworkpaths, ownframeworks[k], True);
  if not nodefaults then
  begin
    addpath(librarypaths, '/usr/lib', False);
    addpath(librarypaths, '/usr/local/lib', False);
    addpath(frameworkpaths, '/Library/Frameworks', False);
    addpath(frameworkpaths, '/System/Library/Frameworks', False);
  end;
  if cpu = 0 then fail('it has to be said with -arch whether this is for arm64 or x86_64');
  if (cpu = CPU_ARM64) and (minimum < $0B0000) then minimum := $0B0000;
  if minimum = 0 then minimum := $0A0D00;
  if (minimum < $0A0800) and (kind = outProgram) then fail('programs for macOS before 10.8 cannot be made');
  sdk;
  { the processor of ARM insists on it }
  sign := (sign or (cpu = CPU_ARM64)) and not nosign;
  page := $1000;
  if cpu = CPU_ARM64 then page := $4000;
  if kind <> outProgram then zeropage := 0
  else if zeropage = QWord(-1) then zeropage := QWord(1) shl 32;
  zeropage := up(zeropage, page);
  if base = 0 then base := zeropage;
  if installname = '' then installname := output;
end;

procedure reset;
begin
  kind := outProgram;
  entry := '_main';
  installname := '';
  initial := '';
  current := 0;
  compatible := 0;
  rpaths := nil;
  shown := nil;
  notshown := nil;
  orderfiles := nil;
  sectcreates := nil;
  created := nil;
  onlyshown := False;
  headerpad := 256;
  zeropage := QWord(-1);
  stacksize := 0;
  nolocals := False;
  nodebug := False;
  nothing := False;
  sign := False;
  nosign := False;
  dropunused := False;
  segments := nil;
  sorted := nil;
  base := 0;
  image := nil;
  imagesize := 0;
  got := nil;
  tlvs := nil;
  stubs := nil;
  gotpart := nil;
  tlvpart := nil;
  stubpart := nil;
  framepart := nil;
  unwindpart := nil;
  personalities := nil;
  entries := nil;
  nentries := 0;
  rebases := nil;
  nrebases := 0;
  binds.list := nil;
  binds.n := 0;
  weakbinds.list := nil;
  weakbinds.n := 0;
  weakdefines := False;
  bindsweak := False;
  nlocal := 0;
  nexternal := 0;
  nundefined := 0;
  template := 0;
end;

procedure clean;
begin
  if image <> nil then FreeMem(image);
  bSignature.p := nil;
  reset;
  done(commands);
  done(bRebase);
  done(bBind);
  done(bWeak);
  done(bExport);
  done(bStarts);
  done(bSymbols);
  done(bIndirect);
  done(bStrings);
  done(bSignature);
  finishmac;
  finish;
end;

function linkmacos(const args: TNames): Boolean;
begin
  start;
  startmac;
  reset;
  wasguessed := False;
  try
    options(args);
    make;
  except
    on ELinker do ;
  end;
  wasguessed := guessing;
  Result := not bad;
  clean;
end;

end.

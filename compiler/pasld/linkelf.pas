{ linkelf.pas - programs and shared libraries for Linux, on 64-bit Intel and
  ARM, from what linkcore.pas has read.

  A program is laid out in this order, each part with its own rights:

    read         names for the dynamic linker, constants, .eh_frame
    execute      .init .plt .text .fini
    write once   what the dynamic linker fills in, and is read-only then
    write        variables

  and after them, not in memory, what debuggers want and the symbols.

  On ARM the parts are 64K apart, since Linux may have pages of 4, 16 or 64K
  there (the Raspberry Pi 5 has 16K).

  What needs a shared library works like this. A procedure of a library is
  called by way of a small jump in .plt, through an address in .got.plt that
  the dynamic linker finds out at the first call (at the start with -z now).
  Other addresses it writes into .got, or directly where they are needed. If
  code that is not made for that uses a variable of a library, the variable
  moves to the program (a copy relocation), and the library uses it there.

  Copyright (c) 2026 Andrew Christison. MIT licence (see LICENSE). }
unit linkelf;

{$mode objfpc}{$H+}{$R-}{$Q-}

interface

uses linkcore;

type
  TElfOptions = record
    shared: Boolean;            { make a library }
    static: Boolean;            { use none }
    collect: Boolean;           { leave out what nothing leads to }
    now: Boolean;               { find all procedures at the start }
    all: Boolean;               { show libraries all symbols of the program }
    symbolic: Boolean;          { a library uses its own symbols itself }
    complete: Boolean;          { a library may not leave anything undefined }
    norelro, execstack, oldrpath, norelax: Boolean;
    loader: string;             { the dynamic linker }
    soname, rpath, init, fini: string;
    needed: TNames;             { undefined symbols to begin with: -u }
    buildid: string;            { its bytes; empty for none. If hashid, those of a hash go there }
    hashid: Boolean;
  end;

{ makes a program as the command line of GNU's linker would. False if that
  failed; say has told why }
function linklinux(const args: TNames): Boolean;

{ the program from what is read already }
procedure linkprogram(var o: TElfOptions);
procedure defaults(out o: TElfOptions);

implementation

uses Strings;

const
  { parts of the program, in this order; a hundred for each kind of rights }
  P_INTERP = 0; P_NOTE = 1; P_HASH = 2; P_DYNSYM = 3; P_DYNSTR = 4; P_VERSYM = 5; P_VERNEED = 6; P_RELA = 7;
  P_RELAPLT = 8; P_CONST = 10; P_FRAMEHDR = 11; P_FRAMES = 12; P_EXCEPT = 13;
  P_INIT = 100; P_PLT = 101; P_CODE = 102; P_OTHERCODE = 103; P_FINI = 104;
  P_TDATA = 200; P_TBSS = 201; P_PREINITS = 202; P_INITS = 203; P_FINIS = 204; P_CTORS = 205; P_RELRO = 206;
  P_DYNAMIC = 207; P_GOT = 208; P_GOTPLTNOW = 209;
  P_GOTPLT = 300; P_DATA = 301; P_OTHERDATA = 302; P_OTHERBSS = 303; P_BSS = 304;
  P_INFO = 400; P_SYMTAB = 401; P_STRTAB = 402; P_SHSTRTAB = 403;

  SHT_GNU_HASH_NONE = 0;
  WORD_ = 8;

  { what a relocation asks for }
  cNone = 0; cAddress = 1; cSmall = 2; cRelative = 3; cCall = 4; cGot = 5; cGotBase = 6; cGotSelf = 7;
  cGd = 8; cLd = 9; cDtpoff = 10; cIe = 11; cLe = 12; cDesc = 13; cDescCall = 14; cSize = 15; cGdNext = 16; cUnknown = 17;

  { places in .got }
  gAddress = 0; gTpoff = 1; gGd = 2; gLd = 3; gDesc = 4;

type
  POut = ^TOut;
  TOut = record                 { a section of the program }
    name: string;
    part: LongInt;
    kind: LongWord;
    flags: QWord;
    align: QWord;
    addr, offset, size: QWord;
    entsize: QWord;
    link, info: POut;
    infonumber: LongInt;
    first, last: PSection;
    index, nameat: LongInt;
  end;

  TPlace = record               { in .got }
    kind: LongInt;
    y: PSymbol;
    at: LongInt;
  end;

  TMark = record                { a symbol of the linker's own }
    y: PSymbol;
    what: LongInt;
  end;

  TText = record                { names, each ended by a zero }
    s: string;
    used: LongInt;
  end;

  TSegment = record
    kind, flags: LongWord;
    offset, addr, filesize, size, align: QWord;
  end;

const
  { the linker's own symbols }
  mBase = 0; mEtext = 1; mEdata = 2; mBss = 3; mEnd = 4; mInits = 5; mInitsEnd = 6; mFinis = 7; mFinisEnd = 8;
  mPreinits = 9; mPreinitsEnd = 10; mIplt = 11; mIpltEnd = 12; mDynamic = 13; mGot = 14; mTls = 15; mFrames = 16;
  mStart = 17; mStop = 18;
  MARKS_: array[0..21] of record name: string; what: LongInt end = (
    (name: '__executable_start'; what: mBase), (name: '__ehdr_start'; what: mBase),
    (name: 'etext'; what: mEtext), (name: '_etext'; what: mEtext), (name: '__etext'; what: mEtext),
    (name: 'edata'; what: mEdata), (name: '_edata'; what: mEdata), (name: '__bss_start'; what: mBss),
    (name: 'end'; what: mEnd), (name: '_end'; what: mEnd),
    (name: '__init_array_start'; what: mInits), (name: '__init_array_end'; what: mInitsEnd),
    (name: '__fini_array_start'; what: mFinis), (name: '__fini_array_end'; what: mFinisEnd),
    (name: '__preinit_array_start'; what: mPreinits), (name: '__preinit_array_end'; what: mPreinitsEnd),
    (name: '__rela_iplt_start'; what: mIplt), (name: '__rela_iplt_end'; what: mIpltEnd),
    (name: '_DYNAMIC'; what: mDynamic), (name: '_GLOBAL_OFFSET_TABLE_'; what: mGot),
    (name: '_TLS_MODULE_BASE_'; what: mTls), (name: '__GNU_EH_FRAME_HDR'; what: mFrames));

  { the first part of the name says where a section goes }
  PLACES: array[0..19] of record name, whole: string; part: LongInt end = (
    (name: '.text'; whole: '.text'; part: P_CODE), (name: '.gnu.linkonce.t'; whole: '.text'; part: P_CODE),
    (name: '.init'; whole: '.init'; part: P_INIT), (name: '.fini'; whole: '.fini'; part: P_FINI),
    (name: '.rodata'; whole: '.rodata'; part: P_CONST), (name: '.gnu.linkonce.r'; whole: '.rodata'; part: P_CONST),
    (name: '.gcc_except_table'; whole: '.gcc_except_table'; part: P_EXCEPT),
    (name: '.tdata'; whole: '.tdata'; part: P_TDATA), (name: '.tbss'; whole: '.tbss'; part: P_TBSS),
    (name: '.preinit_array'; whole: '.preinit_array'; part: P_PREINITS),
    (name: '.init_array'; whole: '.init_array'; part: P_INITS), (name: '.fini_array'; whole: '.fini_array'; part: P_FINIS),
    (name: '.ctors'; whole: '.ctors'; part: P_CTORS), (name: '.dtors'; whole: '.dtors'; part: P_CTORS),
    (name: '.data.rel.ro'; whole: '.data.rel.ro'; part: P_RELRO), (name: '.gnu.linkonce.d'; whole: '.data'; part: P_DATA),
    (name: '.data'; whole: '.data'; part: P_DATA), (name: '.fpc'; whole: '.fpcdata'; part: P_OTHERDATA),
    (name: '.threadvar'; whole: '.threadvar'; part: P_OTHERBSS), (name: '.bss'; whole: '.bss'; part: P_BSS));

var
  opt: TElfOptions;
  dynamic: Boolean;             { there is something for the dynamic linker }
  outs: array of POut;
  marks: array of TMark;
  places_: array of TPlace;
  gotwords: LongInt;
  ldplace: LongInt;
  plts: array of PSymbol;       { with a jump in .plt }
  copies: array of PSymbol;
  dyns: array of PSymbol;       { those the dynamic linker sees }
  dynnames: TText;
  relas: PElfRela;
  nrelas, countrelas: LongInt;
  textrel, statictls: Boolean;
  image: PByte;
  filesize: QWord;
  base: QWord;
  maxpage: QWord;
  tlsaddr, tlssize, tlsfile, tlsalign, tlsoffset: QWord;
  relroend: QWord;
  sInterp, sHash, sDynsym, sDynstr, sVersym, sVerneed, sRela, sRelaplt, sFramehdr, sFrames, sPlt, sGot, sGotplt, sDynamic, sCopies, sBuildid: PSection;
  nframes: LongInt;
  verneed: string;
  verneeds: LongInt;
  R_COPY, R_GLOB, R_JUMP, R_RELATIVE, R_ADDRESS, R_MODULE, R_OFFSET, R_TPOFF, R_DESC, R_IRELATIVE: LongWord;
  headersize: QWord;

procedure defaults(out o: TElfOptions);
begin
  o.shared := False;
  o.static := False;
  o.collect := False;
  o.now := False;
  o.all := False;
  o.symbolic := False;
  o.complete := False;
  o.norelro := False;
  o.execstack := False;
  o.oldrpath := False;
  o.norelax := False;
  o.buildid := '';
  o.hashid := False;
  o.loader := '';
  o.soname := '';
  o.rpath := '';
  o.init := '_init';
  o.fini := '_fini';
  o.needed := nil;
end;

{ ---- names ---- }

procedure clear(out t: TText);
begin
  t.s := #0;
  t.used := 1;
end;

function add(var t: TText; const s: string): LongInt;
begin
  Result := t.used;
  if t.used + Length(s) + 1 > Length(t.s) then SetLength(t.s, (t.used + Length(s)) * 2 + 1024);
  if s <> '' then Move(s[1], t.s[t.used + 1], Length(s));
  Inc(t.used, Length(s) + 1);
  t.s[t.used] := #0;
end;

{ ---- what a symbol is ---- }

{ somebody else has it: a library }
function imported(y: PSymbol): Boolean;
begin
  Result := (y <> nil) and ((y^.lib <> nil) or (opt.shared and not y^.defined and (y^.visibility = STV_DEFAULT)));
end;

{ a pattern with * }
function matches(p, s: PChar): Boolean;
begin
  while p^ <> #0 do
  begin
    if p^ = '*' then
    begin
      Inc(p);
      if p^ = #0 then Exit(True);
      while s^ <> #0 do
      begin
        if matches(p, s) then Exit(True);
        Inc(s);
      end;
      Exit(False);
    end;
    if (s^ = #0) or ((p^ <> '?') and (p^ <> s^)) then Exit(False);
    Inc(p);
    Inc(s);
  end;
  Result := s^ = #0;
end;

{ will the library show it? }
function shown(y: PSymbol): Boolean;
var i: LongInt;
begin
  if not y^.defined or y^.gone or y^.moves and (y^.section = nil) or (y^.lib <> nil) or
     not (y^.visibility in [STV_DEFAULT, STV_PROTECTED]) then Exit(False);
  if not opt.shared then Exit(opt.all or y^.inlibs);
  if not hides then Exit(True);
  for i := 0 to High(visibles) do
    if visibles[i] = y^.name then Exit(True);
  for i := 0 to High(visibles) do
    if (Pos('*', visibles[i]) > 0) and matches(PChar(visibles[i]), y^.name) then Exit(True);
  Result := False;
end;

{ may another library have one that comes first? then ask the dynamic linker }
function elsewhere(y: PSymbol): Boolean;
begin
  if y = nil then Exit(False);
  Result := imported(y) or (opt.shared and (y^.dynamic <> 0) and (y^.visibility = STV_DEFAULT) and not opt.symbolic);
end;

function procedural(y: PSymbol): Boolean;
begin
  Result := (y^.kind in [STT_FUNC, STT_IFUNC]) or ((y^.kind = STT_NOTYPE) and (y^.size = 0));
end;

{ one that chooses the procedure to be used when the program starts }
function chooser(y: PSymbol): Boolean;
begin
  Result := (y <> nil) and (y^.kind = STT_IFUNC) and y^.defined and (y^.lib = nil);
end;

{ its address depends on where a library is loaded }
function movable(y: PSymbol): Boolean;
begin
  Result := opt.shared and (y <> nil) and y^.defined and ((y^.section <> nil) or y^.moves);
end;

function classof(kind: LongWord): LongInt;
begin
  Result := cUnknown;
  if machine = EM_X86_64 then
    case kind of
      0: Result := cNone;
      1: Result := cAddress;
      10, 11, 12, 14: Result := cSmall;
      2, 13, 15, 24: Result := cRelative;
      4: Result := cCall;
      9, 28, 41, 42: Result := cGot;
      25: Result := cGotBase;
      26, 29: Result := cGotSelf;
      19: Result := cGd;
      20: Result := cLd;
      17, 21: Result := cDtpoff;
      22: Result := cIe;
      18, 23: Result := cLe;
      34: Result := cDesc;
      35: Result := cDescCall;
      32, 33: Result := cSize;
    end
  else
    case kind of
      0, 256: Result := cNone;
      257: Result := cAddress;
      258, 259, 263..272: Result := cSmall;
      260..262, 273..280, 284..293, 299: Result := cRelative;
      282, 283, 314: Result := cCall;
      309, 311, 312: Result := cGot;
      513, 514: Result := cGd;
      518, 519: Result := cLd;
      528, 529, 530: Result := cDtpoff;
      541, 542: Result := cIe;
      544..559, 570, 571: Result := cLe;
      562..564: Result := cDesc;
      569: Result := cDescCall;
      1029: Result := cDtpoff;
    end;
end;

{ can the instruction do without .got? 0: no; else what it becomes }
function shorter(s: PSection; r: PElfRela; y: PSymbol): LongInt;
var p: PByte;
begin
  Result := 0;
  if opt.norelax or (machine <> EM_X86_64) or not (r^.kind in [9, 41, 42]) or (r^.addend <> -4) or (r^.offset < 3) then Exit;
  if (y = nil) or not y^.defined or y^.gone or elsewhere(y) or chooser(y) or (y^.section = nil) then Exit;
  p := s^.bytes + r^.offset;
  if (p[-2] = $8B) and (p[-1] and $C7 = 5) then Exit(1);                { mov: lea }
  if (r^.kind = 41) and (p[-2] = $FF) then
    if p[-1] = $15 then Exit(2)                                         { call }
    else if p[-1] = $25 then Exit(3);                                   { jmp }
end;

{ ---- what has to be prepared ---- }

procedure todynamic(y: PSymbol);
begin
  if y^.lib <> nil then y^.lib^.needed := True;
  if y^.dynamic <> 0 then Exit;
  if Length(dyns) = 0 then SetLength(dyns, 1);
  y^.dynamic := Length(dyns);
  SetLength(dyns, y^.dynamic + 1);
  dyns[y^.dynamic] := y;
end;

procedure tojump(y: PSymbol);
begin
  if y^.plt >= 0 then Exit;
  if not chooser(y) or elsewhere(y) then todynamic(y);
  y^.plt := Length(plts);
  SetLength(plts, y^.plt + 1);
  plts[y^.plt] := y;
end;

procedure tocopy(y: PSymbol; s: PSection);
var i: LongInt; other: PSymbol; e: PElfSymbol; here: QWord; align: LongInt;
begin
  if y^.copied then Exit;
  if (y^.kind = STT_TLS) or (y^.size = 0) then
  begin
    if not y^.told then complain(objects[s^.owner].name + ': ' + y^.name + ' of ' + y^.lib^.name + ' cannot be used like this; it needs code that can lie anywhere (-Cg)');
    y^.told := True;
    Exit;
  end;
  { at the same address in the library there may be others: they move, too }
  e := y^.lib^.symbols;
  here := e[y^.libsymbol].value;
  align := 64;
  while (align > 1) and (here and (align - 1) <> 0) do align := align div 2;
  sCopies^.size := up(sCopies^.size, align);
  if align > sCopies^.align then sCopies^.align := align;
  for i := 1 to y^.lib^.count - 1 do
  begin
    if (e[i].value <> here) or (e[i].section <> e[y^.libsymbol].section) or (e[i].info shr 4 = STB_LOCAL) then Continue;
    other := known(y^.lib^.strings + e[i].name);
    if (other = nil) or (other^.lib <> y^.lib) or other^.copied then Continue;
    other^.copied := True;
    other^.value := sCopies^.size;
    todynamic(other);
  end;
  Inc(sCopies^.size, y^.size);
  SetLength(copies, Length(copies) + 1);
  copies[High(copies)] := y;
  Inc(countrelas);
end;

{ a place in .got; the relocations it needs are counted }
function toplace(kind: LongInt; y: PSymbol): LongInt;
begin
  Result := Length(places_);
  SetLength(places_, Result + 1);
  places_[Result].kind := kind;
  places_[Result].y := y;
  places_[Result].at := gotwords;
  Inc(gotwords);
  if kind in [gGd, gLd, gDesc] then Inc(gotwords);
  case kind of
    gAddress: if elsewhere(y) or movable(y) then Inc(countrelas);
    gTpoff: if elsewhere(y) or opt.shared then Inc(countrelas);
    gGd: if elsewhere(y) then Inc(countrelas, 2) else if opt.shared then Inc(countrelas);
    gLd: if opt.shared then Inc(countrelas);
    gDesc: Inc(countrelas);
  end;
  if (y <> nil) and elsewhere(y) then todynamic(y);
end;

procedure notpic(s: PSection; y: PSymbol; const why: string);
var name: string;
begin
  if (y <> nil) and y^.told then Exit;
  if y <> nil then begin y^.told := True; name := y^.name; if (name = '') and (y^.section <> nil) then name := y^.section^.name; end else name := 'an address';
  complain(objects[s^.owner].name + ': ' + name + ' ' + why + '; a library needs code that can lie anywhere (-Cg)');
end;

{ what the relocations of a section need, before anything has its address }
procedure scan(s: PSection; r: PElfRela; count: LongInt);
var i, c: LongInt; y: PSymbol;
begin
  i := 0;
  while i < count do
  begin
    y := objects[s^.owner].symbols[r[i].symbol];
    c := classof(r[i].kind);
    if (y <> nil) and (y^.lib <> nil) then y^.lib^.needed := True;
    case c of
      cAddress:
        if elsewhere(y) and (opt.shared or (s^.flags and SHF_WRITE <> 0)) then
        begin
          todynamic(y);
          Inc(countrelas);
          if s^.flags and SHF_WRITE = 0 then textrel := True;
        end
        else if imported(y) then
        begin
          if procedural(y) then begin tojump(y); y^.direct := True; end else tocopy(y, s);
        end
        else
        begin
          if chooser(y) then begin tojump(y); y^.direct := True; end;
          if movable(y) then
          begin
            Inc(countrelas);
            if s^.flags and SHF_WRITE = 0 then textrel := True;
          end;
        end;
      cSmall, cRelative, cGotBase:
        if imported(y) then
        begin
          if procedural(y) and ((c <> cSmall) or not opt.shared) then begin tojump(y); y^.direct := not opt.shared; end
          else if opt.shared then begin if y^.defined or y^.strong then notpic(s, y, 'is in another library'); end
          else tocopy(y, s);
        end
        else if chooser(y) then begin tojump(y); y^.direct := True; end
        else if (c = cSmall) and movable(y) then notpic(s, y, 'is used by its address');
      cCall: if elsewhere(y) or chooser(y) then tojump(y);
      cGot:
        if shorter(s, @r[i], y) = 0 then
        begin
          if chooser(y) and not elsewhere(y) then begin tojump(y); y^.direct := True; end;
          if y^.got < 0 then y^.got := toplace(gAddress, y);
        end;
      cGd:
        if (machine = EM_X86_64) and not opt.shared then
        begin
          if elsewhere(y) then if y^.tpoff < 0 then y^.tpoff := toplace(gTpoff, y);
          Inc(i);               { the call }
        end
        else if y^.tlsgd < 0 then y^.tlsgd := toplace(gGd, y);
      cLd:
        if (machine = EM_X86_64) and not opt.shared then Inc(i)
        else if ldplace < 0 then ldplace := toplace(gLd, nil);
      cIe:
        begin
          if y^.tpoff < 0 then y^.tpoff := toplace(gTpoff, y);
          if opt.shared then statictls := True;
        end;
      cLe: if opt.shared then notpic(s, y, 'is a threadvar used like in a program')
        else if elsewhere(y) then complain(objects[s^.owner].name + ': the threadvar ' + y^.name + ' is in a library');
      cDesc:
        if not opt.shared then
        begin
          if elsewhere(y) then if y^.tpoff < 0 then y^.tpoff := toplace(gTpoff, y);
        end
        else if y^.tlsdesc < 0 then y^.tlsdesc := toplace(gDesc, y);
      cUnknown: complain(objects[s^.owner].name + ': relocation ' + number(r[i].kind) + ' is not known to this linker');
    end;
    Inc(i);
  end;
end;

{ ---- the sections of the program ---- }

function newout(const name: string; part: LongInt; kind: LongWord; flags: QWord): POut;
begin
  New(Result);
  Result^.name := name;
  Result^.part := part;
  Result^.kind := kind;
  Result^.flags := flags;
  Result^.align := 1;
  Result^.addr := 0;
  Result^.offset := 0;
  Result^.size := 0;
  Result^.entsize := 0;
  Result^.link := nil;
  Result^.info := nil;
  Result^.infonumber := 0;
  Result^.first := nil;
  Result^.last := nil;
  Result^.index := 0;
  Result^.nameat := 0;
  SetLength(outs, Length(outs) + 1);
  outs[High(outs)] := Result;
end;

procedure into(o: POut; s: PSection);
begin
  if o^.last = nil then o^.first := s else o^.last^.next := s;
  o^.last := s;
  s^.next := nil;
  if QWord(s^.align) > o^.align then o^.align := s^.align;
end;

{ where a section of an object file goes }
procedure sort(s: PSection);
var i, part, n: LongInt; whole: string; o: POut; kind: LongWord;
begin
  whole := '';
  part := -1;
  if s^.flags and SHF_ALLOC = 0 then
  begin
    part := P_INFO;
    whole := StrPas(s^.name);
  end
  else
  begin
    for i := 0 to High(PLACES) do
    begin
      n := Length(PLACES[i].name);
      if startswith(s^.name, PLACES[i].name) and (s^.name[n] in [#0, '.']) then
      begin
        part := PLACES[i].part;
        whole := PLACES[i].whole;
        Break;
      end;
    end;
    { the name is one thing, what it asks for is another }
    if (part >= 0) then
      if s^.flags and SHF_EXEC <> 0 then begin if part div 100 <> 1 then part := -1; end
      else if s^.flags and SHF_TLS <> 0 then begin if not (part in [P_TDATA, P_TBSS]) then part := -1; end
      else if s^.flags and SHF_WRITE <> 0 then begin if part div 100 < 2 then part := -1; end
      else if part = P_RELRO then
      else if part div 100 <> 0 then part := -1;
    if (part = P_OTHERBSS) and (s^.kind <> SHT_NOBITS) then part := P_OTHERDATA;
    if (part >= P_GOTPLT) and (part < P_OTHERBSS) and (s^.kind = SHT_NOBITS) then begin part := P_BSS; whole := '.bss'; end;
    if (part = P_BSS) and (s^.kind <> SHT_NOBITS) then begin part := P_DATA; whole := '.data'; end;
    if part < 0 then
    begin
      whole := StrPas(s^.name);
      if s^.flags and SHF_EXEC <> 0 then part := P_OTHERCODE
      else if s^.flags and SHF_TLS <> 0 then
      begin
        if s^.kind = SHT_NOBITS then begin part := P_TBSS; whole := '.tbss'; end else begin part := P_TDATA; whole := '.tdata'; end;
      end
      else if s^.flags and SHF_WRITE <> 0 then
      begin
        if s^.kind = SHT_NOBITS then part := P_OTHERBSS else part := P_OTHERDATA;
      end
      else if s^.kind = SHT_NOTE then part := P_NOTE
      else part := P_CONST;
    end;
  end;
  o := nil;
  for i := 0 to High(outs) do
    if (outs[i]^.part = part) and (outs[i]^.name = whole) then begin o := outs[i]; Break; end;
  if o = nil then
  begin
    kind := s^.kind;
    if kind = SHT_X86_64_UNWIND then kind := SHT_PROGBITS;
    case part of
      P_INITS: kind := SHT_INIT_ARRAY;
      P_FINIS: kind := SHT_FINI_ARRAY;
      P_PREINITS: kind := SHT_PREINIT_ARRAY;
    end;
    o := newout(whole, part, kind, s^.flags and (SHF_ALLOC or SHF_WRITE or SHF_EXEC or SHF_TLS));
    if part = P_RELRO then o^.flags := SHF_ALLOC or SHF_WRITE;
  end;
  if (s^.kind <> SHT_NOBITS) and (o^.kind = SHT_NOBITS) then o^.kind := s^.kind;
  into(o, s);
end;

{ .init_array.00100 comes before .init_array.00200 and those before .init_array }
procedure order(o: POut);
var list: array of PSection; keys: array of LongInt; s, x: PSection; i, k, key, code: LongInt; name: string;
begin
  list := nil;
  keys := nil;
  s := o^.first;
  while s <> nil do
  begin
    k := Length(list);
    SetLength(list, k + 1);
    SetLength(keys, k + 1);
    list[k] := s;
    name := Copy(StrPas(s^.name), Length(o^.name) + 2, 20);
    Val(name, key, code);
    if (name = '') or (code <> 0) then key := High(LongInt);
    keys[k] := key;
    s := s^.next;
  end;
  for i := 1 to High(list) do
  begin
    x := list[i];
    key := keys[i];
    k := i;
    while (k > 0) and (keys[k - 1] > key) do
    begin
      list[k] := list[k - 1];
      keys[k] := keys[k - 1];
      Dec(k);
    end;
    list[k] := x;
    keys[k] := key;
  end;
  o^.first := nil;
  o^.last := nil;
  for i := 0 to High(list) do into(o, list[i]);
end;

{ one that the linker makes }
function make(const name: string; part: LongInt; kind: LongWord; flags: QWord; size: Int64; align: LongInt; entsize: QWord): PSection;
var o: POut;
begin
  o := newout(name, part, kind, flags);
  o^.entsize := entsize;
  Result := newsection('', size, align, kind, flags);
  Result^.owner := -1;
  Result^.wanted := True;
  into(o, Result);
end;

function outof(s: PSection): POut;
var i: LongInt;
begin
  for i := 0 to High(outs) do if (s <> nil) and (outs[i]^.first = s) then Exit(outs[i]);
  Result := nil;
end;

function outnamed(const name: string): POut;
var i: LongInt;
begin
  for i := 0 to High(outs) do if outs[i]^.name = name then Exit(outs[i]);
  Result := nil;
end;

procedure arrange;
var i, k, n: LongInt; o: POut; used: LongInt;
begin
  { by part; those of the same part stay as they came }
  for i := 1 to High(outs) do
  begin
    o := outs[i];
    k := i;
    while (k > 0) and (outs[k - 1]^.part > o^.part) do begin outs[k] := outs[k - 1]; Dec(k); end;
    outs[k] := o;
  end;
  used := 0;
  for i := 0 to High(outs) do
  begin
    n := Length(outs[i]^.name);
    if n = 0 then ;
    Inc(used);
    outs[i]^.index := used;
  end;
end;

{ ---- the linker's own symbols ---- }

procedure setmark(y: PSymbol; what: LongInt);
begin
  y^.defined := True;
  y^.lib := nil;
  y^.weak := False;
  y^.section := nil;
  y^.moves := True;
  y^.visibility := STV_HIDDEN;
  y^.kind := STT_NOTYPE;
  y^.size := 0;
  SetLength(marks, Length(marks) + 1);
  marks[High(marks)].y := y;
  marks[High(marks)].what := what;
end;

{ can a name in C be made of it? }
function nameable(p: PChar): Boolean;
begin
  Result := p^ in ['A'..'Z', 'a'..'z', '_'];
  while p^ <> #0 do
  begin
    if not (p^ in ['A'..'Z', 'a'..'z', '_', '0'..'9']) then Exit(False);
    Inc(p);
  end;
end;

procedure provide;
var i, k: LongInt; y: PSymbol; s: PSection; name: string;
begin
  for i := 0 to High(MARKS_) do
  begin
    y := known(PChar(MARKS_[i].name));
    if (y = nil) or (y^.defined and (y^.lib = nil)) then Continue;
    { without the dynamic linker there is no such thing, and that is how C asks }
    if (MARKS_[i].what = mDynamic) and not dynamic then Continue;
    setmark(y, MARKS_[i].what);
  end;
  { a program for Intel gets along without this one, see cGd in relocate }
  y := known('__tls_get_addr');
  if (y <> nil) and (machine = EM_X86_64) and not opt.shared then y^.strong := False;
  for i := 0 to High(objects) do
    for k := 1 to High(objects[i].sections) do
    begin
      s := objects[i].sections[k];
      if (s = nil) or not nameable(s^.name) then Continue;
      name := StrPas(s^.name);
      y := known(PChar('__start_' + name));
      if (y <> nil) and not y^.defined then setmark(y, mStart);
      y := known(PChar('__stop_' + name));
      if (y <> nil) and not y^.defined then setmark(y, mStop);
    end;
end;

procedure started(y: PSymbol);
var i, k: LongInt; name: PChar;
begin
  if startswith(y^.name, '__start_') then name := y^.name + 8
  else if startswith(y^.name, '__stop_') then name := y^.name + 7
  else Exit;
  for i := 0 to High(objects) do
    for k := 1 to High(objects[i].sections) do
      if (objects[i].sections[k] <> nil) and (StrComp(objects[i].sections[k]^.name, name) = 0) then want(objects[i].sections[k]);
end;

procedure setmarks;
var i: LongInt; o: POut; a, etext, edata, bss, end_: QWord;

  function bound(const name: string; last: Boolean): QWord;
  var o: POut;
  begin
    o := outnamed(name);
    if o = nil then Exit(base);
    Result := o^.addr;
    if last then Inc(Result, o^.size);
  end;

begin
  etext := base;
  edata := base;
  bss := 0;
  end_ := base;
  for i := 0 to High(outs) do
  begin
    o := outs[i];
    if (o^.flags and SHF_ALLOC = 0) or (o^.part = P_TBSS) then Continue;
    if o^.flags and SHF_EXEC <> 0 then etext := o^.addr + o^.size;
    if o^.kind <> SHT_NOBITS then edata := o^.addr + o^.size else if bss = 0 then bss := o^.addr;
    end_ := o^.addr + o^.size;
  end;
  if bss = 0 then bss := end_;
  for i := 0 to High(marks) do
  begin
    case marks[i].what of
      mEtext: a := etext;
      mEdata: a := edata;
      mBss: a := bss;
      mEnd: a := end_;
      mInits: a := bound('.init_array', False);
      mInitsEnd: a := bound('.init_array', True);
      mFinis: a := bound('.fini_array', False);
      mFinisEnd: a := bound('.fini_array', True);
      mPreinits: a := bound('.preinit_array', False);
      mPreinitsEnd: a := bound('.preinit_array', True);
      { with a dynamic linker that one does it }
      mIplt: if dynamic or (sRelaplt = nil) then a := base else a := sRelaplt^.addr;
      mIpltEnd: if dynamic or (sRelaplt = nil) then a := base else a := sRelaplt^.addr + QWord(sRelaplt^.size);
      mDynamic: a := sDynamic^.addr;
      mGot: if (machine = EM_X86_64) or (sGot = nil) then a := sGotplt^.addr else a := sGot^.addr;
      mTls: a := tlsaddr;
      mFrames: if sFramehdr <> nil then a := sFramehdr^.addr else a := base;
      mStart: a := bound(Copy(StrPas(marks[i].y^.name), 9, 1000), False);
      mStop: a := bound(Copy(StrPas(marks[i].y^.name), 8, 1000), True);
    else a := base;
    end;
    marks[i].y^.value := a;
  end;
end;

{ ---- for the dynamic linker ---- }

{ gives .dynsym, .dynstr, .hash and the versions their sizes }
procedure preparedynamic;
var i, k, n, count, at: LongInt; y: PSymbol; l: PLibrary; one: string; used: array of LongInt; versioned: Boolean;

  procedure put(n: LongWord; size: LongInt);
  begin
    while size > 0 do begin one := one + Chr(n and 255); n := n shr 8; Dec(size); end;
  end;

  function elfhash(p: PChar): LongWord;
  var g: LongWord;
  begin
    Result := 0;
    while p^ <> #0 do
    begin
      Result := Result shl 4 + Ord(p^);
      g := Result and $F0000000;
      if g <> 0 then Result := Result xor (g shr 24);
      Result := Result and not g;
      Inc(p);
    end;
  end;

begin
  if Length(dyns) = 0 then SetLength(dyns, 1);
  for i := 0 to High(libraries) do if libraries[i]^.needed then add(dynnames, libraries[i]^.name);
  versioned := False;
  verneed := '';
  verneeds := 0;
  n := 1;
  for i := 0 to High(libraries) do
  begin
    l := libraries[i];
    if not l^.needed or (Length(l^.versions) = 0) then Continue;
    used := nil;
    for k := 1 to High(dyns) do
    begin
      y := dyns[k];
      if (y^.lib <> l) or (y^.version < 2) or (y^.version > High(l^.versions)) or (l^.versions[y^.version] = nil) then Continue;
      if l^.numbers[y^.version] <> 0 then Continue;
      Inc(n);
      l^.numbers[y^.version] := n;
      SetLength(used, Length(used) + 1);
      used[High(used)] := y^.version;
    end;
    if used = nil then Continue;
    versioned := True;
    one := '';
    count := Length(used);
    put(1, 2); put(count, 2); put(add(dynnames, l^.name), 4); put(16, 4);
    put(16 + count * 16, 4);
    for k := 0 to count - 1 do
    begin
      put(elfhash(l^.versions[used[k]]), 4); put(0, 2); put(l^.numbers[used[k]], 2);
      put(add(dynnames, StrPas(l^.versions[used[k]])), 4);
      if k = count - 1 then put(0, 4) else put(16, 4);
    end;
    verneed := verneed + one;
    Inc(verneeds);
  end;
  { the last library's record has no next }
  if verneeds > 0 then
  begin
    at := 1;
    for i := 2 to verneeds do Inc(at, PLongInt(@verneed[at + 12])^);
    PLongWord(@verneed[at + 12])^ := 0;
  end;
  n := Length(dyns);
  sDynsym^.size := n * SizeOf(TElfSymbol);
  sDynsym^.bytes := memory(sDynsym^.size);
  sHash^.size := (2 + n + n) * 4;
  sHash^.bytes := memory(sHash^.size);
  PLongWord(sHash^.bytes)[0] := n;
  PLongWord(sHash^.bytes)[1] := n;
  for i := 1 to n - 1 do
  begin
    PElfSymbol(sDynsym^.bytes)[i].name := add(dynnames, StrPas(dyns[i]^.name));
    k := elfhash(dyns[i]^.name) mod LongWord(n);
    { a new one goes to the front of its chain }
    PLongWord(sHash^.bytes)[2 + n + i] := PLongWord(sHash^.bytes)[2 + k];
    PLongWord(sHash^.bytes)[2 + k] := i;
  end;
  if versioned then
  begin
    sVersym^.size := n * 2;
    sVersym^.bytes := memory(n * 2);
    for i := 1 to n - 1 do
    begin
      y := dyns[i];
      PWord(sVersym^.bytes)[i] := 1;
      if (y^.lib <> nil) and (y^.version <= High(y^.lib^.numbers)) and (y^.lib^.numbers[y^.version] > 0) then
        PWord(sVersym^.bytes)[i] := y^.lib^.numbers[y^.version];
    end;
    sVerneed^.size := Length(verneed);
    sVerneed^.bytes := PByte(@verneed[1]);
  end;
end;

{ the section .dynamic; again with the addresses when they are known }
function dynamics: LongInt;
var n, i: LongInt; o: POut; y: PSymbol; flags: LongWord;

  procedure put(tag: QWord; value: QWord);
  begin
    if sDynamic^.bytes <> nil then
    begin
      PQWord(sDynamic^.bytes)[n * 2] := tag;
      PQWord(sDynamic^.bytes)[n * 2 + 1] := value;
    end;
    Inc(n);
  end;

  procedure bounds(const name: string; start, size: QWord);
  begin
    o := outnamed(name);
    if (o = nil) or (o^.first = nil) then Exit;
    put(start, o^.addr);
    put(size, o^.size);
  end;

  { its place is known since names are never put in twice with other lengths }
  function text(const s: string): QWord;
  var p: LongInt;
  begin
    p := Pos(#0 + s + #0, dynnames.s);
    if (p > 0) and (p < dynnames.used) then Exit(p);
    Result := add(dynnames, s);
  end;

begin
  n := 0;
  for i := 0 to High(libraries) do if libraries[i]^.needed then put(1, text(libraries[i]^.name));
  if opt.soname <> '' then put(14, text(opt.soname));
  if opt.rpath <> '' then if opt.oldrpath then put(15, text(opt.rpath)) else put(29, text(opt.rpath));
  y := known(PChar(opt.init));
  if (y <> nil) and present(y) then put(12, address(y));
  y := known(PChar(opt.fini));
  if (y <> nil) and present(y) then put(13, address(y));
  if not opt.shared then bounds('.preinit_array', 32, 33);
  bounds('.init_array', 25, 27);
  bounds('.fini_array', 26, 28);
  put(4, sHash^.addr);
  put(5, sDynstr^.addr);
  put(6, sDynsym^.addr);
  put(10, sDynstr^.size);
  put(11, SizeOf(TElfSymbol));
  if not opt.shared then put(21, 0);            { for debuggers }
  if Length(plts) > 0 then
  begin
    put(3, sGotplt^.addr);
    put(2, sRelaplt^.size);
    put(20, 7);
    put(23, sRelaplt^.addr);
  end;
  if countrelas > 0 then
  begin
    put(7, sRela^.addr);
    put(8, sRela^.size);
    put(9, SizeOf(TElfRela));
  end;
  if textrel then put(22, 0);
  flags := 0;
  if opt.symbolic then flags := flags or 2;
  if textrel then flags := flags or 4;
  if opt.now then flags := flags or 8;
  if statictls then flags := flags or 16;
  if flags <> 0 then put(30, flags);
  if opt.now then put($6FFFFFFB, 1);
  if verneeds > 0 then
  begin
    put($6FFFFFFE, sVerneed^.addr);
    put($6FFFFFFF, verneeds);
    put($6FFFFFF0, sVersym^.addr);
  end;
  put(0, 0);
  Result := n;
end;

{ ---- addresses ---- }

{ A Pascal program finds the start of itself, for the lines in its error
  messages, by walking down from its code page by page until there is an ELF
  header.  So there may be no hole on the way, and no page that has the
  header a second time.  With small pages the code starts on a page of its
  own, in the file too.  With large ones that would waste much, so there the
  code is in one segment with what can only be read, as GNU's linker does. }
function together: Boolean; inline;
begin
  Result := maxpage > 4096;
end;

procedure layout;
var at, offset: QWord; i, rights, now, headers: LongInt; o: POut; s: PSection; delta: QWord;

  procedure lay(o: POut; at: QWord);
  var from: QWord;
  begin
    from := at;
    s := o^.first;
    while s <> nil do
    begin
      at := up(at, s^.align);
      s^.addr := at;
      Inc(at, s^.size);
      s := s^.next;
    end;
    o^.size := at - from;
  end;

begin
  for i := 0 to High(outs) do if outs[i]^.align > maxpage then maxpage := outs[i]^.align;
  tlsalign := 1;
  for i := 0 to High(outs) do
    if (outs[i]^.part = P_TDATA) or (outs[i]^.part = P_TBSS) then if outs[i]^.align > tlsalign then tlsalign := outs[i]^.align;
  headers := headersize;
  at := base + headers;
  offset := headers;
  rights := 0;
  tlsaddr := 0;
  tlssize := 0;
  tlsfile := 0;
  relroend := 0;
  for i := 0 to High(outs) do
  begin
    o := outs[i];
    now := o^.part div 100;
    if now >= 4 then Break;
    if now <> rights then
    begin
      { the same place in the file is in two pages of memory then, with the
        rights of this side and of that }
      if now = 1 then
      begin
        if not together then
        begin
          at := up(at, maxpage);
          offset := at - base;
        end;
      end
      else if (rights = 2) then
      begin
        relroend := up(at, maxpage);
        at := relroend + offset and (maxpage - 1);
      end
      else if offset and (maxpage - 1) = 0 then at := up(at, maxpage)
      else Inc(at, maxpage);
      rights := now;
    end;
    if (o^.part = P_TDATA) or (o^.part = P_TBSS) then o^.align := tlsalign;
    delta := up(at, o^.align) - at;
    Inc(at, delta);
    { zeros need no place in the file; they are the last there }
    if (o^.kind <> SHT_NOBITS) or (o^.part = P_TBSS) then Inc(offset, delta);
    o^.addr := at;
    o^.offset := offset;
    lay(o, at);
    if (o^.part = P_TDATA) or (o^.part = P_TBSS) then
    begin
      if tlsaddr = 0 then tlsaddr := at;
      tlssize := at + o^.size - tlsaddr;
      if o^.part = P_TDATA then tlsfile := tlssize;
      { it has no place of its own: every thread gets a copy elsewhere }
      if o^.part = P_TBSS then Continue;
    end;
    Inc(at, o^.size);
    if o^.kind <> SHT_NOBITS then Inc(offset, o^.size);
  end;
  if (rights = 2) then relroend := up(at, maxpage);
  { how far a threadvar is from the thread's pointer }
  if machine = EM_X86_64 then tlsoffset := -up(tlssize, tlsalign)
  else tlsoffset := up(16, tlsalign);
  { the rest is not in memory and has no address, only a place }
  for i := 0 to High(outs) do
  begin
    o := outs[i];
    if o^.part < P_INFO then Continue;
    lay(o, 0);
    offset := up(offset, o^.align);
    o^.offset := offset;
    if o^.kind <> SHT_NOBITS then Inc(offset, o^.size);
  end;
  filesize := offset;
end;

function segments(out list: array of TSegment): LongInt;
var n, i, rights: LongInt; o: POut;

  procedure put(kind, flags: LongWord; offset, addr, filesize, size, align: QWord);
  begin
    list[n].kind := kind;
    list[n].flags := flags;
    list[n].offset := offset;
    list[n].addr := addr;
    list[n].filesize := filesize;
    list[n].size := size;
    list[n].align := align;
    Inc(n);
  end;

  procedure stretch(var g: TSegment; o: POut);
  begin
    if o^.part = P_TBSS then Exit;
    g.size := o^.addr + o^.size - g.addr;
    if o^.kind <> SHT_NOBITS then g.filesize := o^.offset + o^.size - g.offset;
  end;

const
  RIGHTS_: array[0..3] of LongWord = (4, 5, 6, 6);
begin
  n := 0;
  if sInterp <> nil then
  begin
    put(6, 4, SizeOf(TElfHeader), base + SizeOf(TElfHeader), headersize - SizeOf(TElfHeader), headersize - SizeOf(TElfHeader), 8);
    put(3, 4, sInterp^.addr - base, sInterp^.addr, sInterp^.size, sInterp^.size, 1);
  end;
  if together then put(1, 5, 0, base, headersize, headersize, maxpage)
  else put(1, 4, 0, base, headersize, headersize, maxpage);
  rights := 0;
  for i := 0 to High(outs) do
  begin
    o := outs[i];
    if o^.part >= P_INFO then Break;
    if o^.part div 100 <> rights then
    begin
      rights := o^.part div 100;
      if (rights > 1) or not together then put(1, RIGHTS_[rights], o^.offset, o^.addr, 0, 0, maxpage);
      { .tbss itself is nowhere }
    end;
    stretch(list[n - 1], o);
    if (rights = 2) and (relroend > 0) and (list[n - 1].addr <= relroend) then
      list[n - 1].size := relroend - list[n - 1].addr;
  end;
  if sDynamic <> nil then
  begin
    o := outof(sDynamic);
    put(2, 6, o^.offset, o^.addr, o^.size, o^.size, 8);
  end;
  for i := 0 to High(outs) do
    if outs[i]^.part = P_NOTE then put(4, 4, outs[i]^.offset, outs[i]^.addr, outs[i]^.size, outs[i]^.size, outs[i]^.align);
  for i := 0 to High(outs) do
    if (outs[i]^.part = P_TDATA) or (outs[i]^.part = P_TBSS) then
    begin
      put(7, 4, outs[i]^.offset, tlsaddr, tlsfile, tlssize, tlsalign);
      Break;
    end;
  if sFramehdr <> nil then
  begin
    o := outof(sFramehdr);
    put($6474E550, 4, o^.offset, o^.addr, o^.size, o^.size, 4);
  end;
  if opt.execstack then put($6474E551, 7, 0, 0, 0, 0, 16) else put($6474E551, 6, 0, 0, 0, 0, 16);
  if not opt.norelro then
    for i := 0 to High(outs) do
      if outs[i]^.part div 100 = 2 then
      begin
        put($6474E552, 4, outs[i]^.offset, outs[i]^.addr, 0, relroend - outs[i]^.addr, 1);
        for rights := i to High(outs) do
          if (outs[rights]^.part div 100 = 2) and (outs[rights]^.part <> P_TBSS) then
            list[n - 1].filesize := outs[rights]^.offset + outs[rights]^.size - outs[i]^.offset;
        Break;
      end;
  Result := n;
end;

{ ---- filling in ---- }

function offsetof(o: POut; addr: QWord): QWord; inline;
begin
  Result := o^.offset + (addr - o^.addr);
end;

procedure relocation(addr: QWord; kind: LongWord; y: PSymbol; addend: Int64);
begin
  if nrelas >= countrelas then fail('internal error: more relocations than expected');
  relas[nrelas].offset := addr;
  relas[nrelas].kind := kind;
  relas[nrelas].symbol := 0;
  if y <> nil then relas[nrelas].symbol := y^.dynamic;
  relas[nrelas].addend := addend;
  Inc(nrelas);
end;

function jumpof(y: PSymbol): QWord;
begin
  Result := sPlt^.addr + QWord(y^.plt) * 16;
  if (machine = EM_X86_64) then Inc(Result, 16) else Inc(Result, 32);
end;

{ where the program finds it }
function finalof(y: PSymbol): QWord;
begin
  if y = nil then Exit(0);
  if y^.copied then Exit(sCopies^.addr + y^.value);
  if (y^.plt >= 0) and (imported(y) or chooser(y)) then Exit(jumpof(y));
  if (y^.lib <> nil) or not y^.defined then Exit(0);
  Result := address(y);
end;

function placeof(i: LongInt): QWord;
begin
  Result := sGot^.addr + QWord(places_[i].at) * 8;
end;

function tpof(y: PSymbol; addend: Int64): Int64;
begin
  if (y = nil) or not y^.defined then Exit(addend);
  Result := Int64(address(y)) - Int64(tlsaddr) + Int64(tlsoffset) + addend;
end;

{ here: the address of what r is in, bytes: it in the image }
procedure relocate(s: PSection; r: PElfRela; count: LongInt; bytes: PByte; here: QWord; from: Int64);
var i, c, how: LongInt; y: PSymbol; p: PByte; at, target, x: Int64; w: LongWord;

  procedure imm12(v: LongWord; scale: LongInt);
  begin
    PLongWord(p)^ := (PLongWord(p)^ and $FFC003FF) or (((v and $FFF) shr scale) shl 10);
  end;

  procedure bytesat(p: PByte; const s: string);
  begin
    Move(s[1], p^, Length(s));
  end;

begin
  i := 0;
  while i < count do
  begin
    y := objects[s^.owner].symbols[r[i].symbol];
    p := bytes + (Int64(r[i].offset) - from);
    at := Int64(here) + Int64(r[i].offset) - from;
    c := classof(r[i].kind);
    if s^.flags and SHF_ALLOC = 0 then
    begin
      { for debuggers }
      if (y <> nil) and (not y^.defined or y^.gone or (y^.lib <> nil) or ((y^.section <> nil) and not y^.section^.wanted)) then
      begin
        { of something left out. Two zeros would end a list of ranges }
        target := 0;
        if startswith(s^.name, '.debug_ranges') or startswith(s^.name, '.debug_loc') then target := 1;
      end
      else if c = cDtpoff then target := Int64(address(y)) - Int64(tlsaddr) + r[i].addend
      else if y <> nil then target := Int64(address(y)) + r[i].addend
      else target := r[i].addend;
      if c = cDtpoff then begin if r[i].kind = 21 then PLongInt(p)^ := target else PInt64(p)^ := target; end
      else patch(r[i].kind, p, target, at, s, y);
      Inc(i);
      Continue;
    end;
    case c of
      cNone, cUnknown: ;
      cAddress:
        begin
          target := Int64(finalof(y)) + r[i].addend;
          if elsewhere(y) and (opt.shared or (s^.flags and SHF_WRITE <> 0)) then
          begin
            relocation(at, R_ADDRESS, y, r[i].addend);
            target := 0;
          end
          else if movable(y) then relocation(at, R_RELATIVE, nil, target);
          PInt64(p)^ := target;
        end;
      cSmall, cRelative:
        patch(r[i].kind, p, Int64(finalof(y)) + r[i].addend, at, s, y);
      cCall:
        begin
          if (y <> nil) and (y^.plt >= 0) then target := jumpof(y) + r[i].addend
          else if (machine = EM_AARCH64) and (y <> nil) and not y^.defined then
          begin
            { nobody has it and nobody minds: go on }
            if r[i].kind = 314 then target := at else begin PLongWord(p)^ := $D503201F; Inc(i); Continue; end;
          end
          else target := Int64(finalof(y)) + r[i].addend;
          patch(r[i].kind, p, target, at, s, y);
        end;
      cGot:
        begin
          how := shorter(s, @r[i], y);
          case how of
            0: patch(r[i].kind, p, Int64(placeof(y^.got)) + r[i].addend, at, s, y);
            1: begin p[-2] := $8D; patch(2, p, Int64(finalof(y)) - 4, at, s, y); end;
            2: begin p[-2] := $67; p[-1] := $E8; patch(2, p, Int64(finalof(y)) - 4, at, s, y); end;
            3: begin p[-2] := $E9; p[3] := $90; patch(2, p - 1, Int64(finalof(y)) - 4, at - 1, s, y); end;
          end;
        end;
      cGotBase: PInt64(p)^ := Int64(finalof(y)) + r[i].addend - Int64(sGotplt^.addr);
      cGotSelf: patch(r[i].kind, p, Int64(sGotplt^.addr) + r[i].addend, at, s, y);
      cGd:
        if (machine = EM_X86_64) and not opt.shared then
        begin
          { lea x@tlsgd(%rip),%rdi; call __tls_get_addr: 16 bytes }
          if elsewhere(y) then
          begin
            bytesat(p - 4, #$64#$48#$8B#$04#$25#0#0#0#0#$48#$03#$05#0#0#0#0);
            PLongInt(p + 8)^ := Int64(placeof(y^.tpoff)) - (at + 12);
          end
          else
          begin
            bytesat(p - 4, #$64#$48#$8B#$04#$25#0#0#0#0#$48#$8D#$80#0#0#0#0);
            PLongInt(p + 8)^ := tpof(y, r[i].addend + 4);
          end;
          Inc(i);
        end
        else if machine = EM_X86_64 then patch(2, p, Int64(placeof(y^.tlsgd)) + r[i].addend, at, s, y)
        else if r[i].kind = 513 then patch(275, p, placeof(y^.tlsgd), at, s, y)
        else imm12(placeof(y^.tlsgd), 0);
      cLd:
        if (machine = EM_X86_64) and not opt.shared then
        begin
          { lea x@tlsld(%rip),%rdi; call: 12 bytes, or 13 }
          if p[4] = $E8 then bytesat(p - 3, #$66#$66#$66#$64#$48#$8B#$04#$25#0#0#0#0)
          else bytesat(p - 3, #$66#$66#$66#$66#$64#$48#$8B#$04#$25#0#0#0#0);
          Inc(i);
        end
        else if machine = EM_X86_64 then patch(2, p, Int64(placeof(ldplace)) + r[i].addend, at, s, y)
        else if r[i].kind = 518 then patch(275, p, placeof(ldplace), at, s, y)
        else imm12(placeof(ldplace), 0);
      cDtpoff:
        begin
          x := Int64(address(y)) - Int64(tlsaddr) + r[i].addend;
          if machine = EM_X86_64 then
          begin
            if not opt.shared then Inc(x, Int64(tlsoffset));
            if r[i].kind = 21 then PLongInt(p)^ := x else PInt64(p)^ := x;
          end
          else if r[i].kind = 1029 then PInt64(p)^ := x
          else if r[i].kind = 528 then imm12(LongWord(x shr 12), 0)
          else imm12(x, 0);
        end;
      cIe:
        if machine = EM_X86_64 then patch(2, p, Int64(placeof(y^.tpoff)) + r[i].addend, at, s, y)
        else if r[i].kind = 541 then patch(275, p, placeof(y^.tpoff), at, s, y)
        else imm12(placeof(y^.tpoff), 3);
      cLe:
        begin
          x := tpof(y, r[i].addend);
          if machine = EM_X86_64 then
          begin
            if r[i].kind = 18 then PInt64(p)^ := x
            else if (x < Low(LongInt)) or (x > High(LongInt)) then toofar(s, y) else PLongInt(p)^ := x;
          end
          else
            case r[i].kind of
              544: patch(272, p, x, at, s, y);
              545: patch(271, p, x, at, s, y);
              546: patch(266, p, x, at, s, y);
              547: patch(270, p, x, at, s, y);
              548: patch(264, p, x, at, s, y);
              549: begin if (x < 0) or (x >= 1 shl 24) then toofar(s, y); imm12(LongWord(x shr 12), 0); end;
              550: begin if (x < 0) or (x >= 4096) then toofar(s, y); imm12(x, 0); end;
              551: imm12(x, 0);
              552, 553: imm12(x, 0);
              554, 555: imm12(x, 1);
              556, 557: imm12(x, 2);
              558, 559: imm12(x, 3);
              570, 571: imm12(x, 4);
            end;
        end;
      cDesc:
        if machine = EM_X86_64 then
        begin
          { lea x@tlsdesc(%rip),%rax }
          if opt.shared then patch(2, p, Int64(placeof(y^.tlsdesc)) + r[i].addend, at, s, y)
          else if elsewhere(y) then begin p[-2] := $8B; patch(2, p, Int64(placeof(y^.tpoff)) + r[i].addend, at, s, y); end
          else begin
            { mov $x,%rax; the register moves from one field to the other }
            p[-3] := $48 or ((p[-3] shr 2) and 1);
            p[-2] := $C7;
            p[-1] := $C0 or ((p[-1] shr 3) and 7);
            PLongInt(p)^ := tpof(y, r[i].addend + 4);
          end;
        end
        else if opt.shared then
          case r[i].kind of
            562: patch(275, p, placeof(y^.tlsdesc), at, s, y);
            563: imm12(placeof(y^.tlsdesc), 3);
            564: imm12(placeof(y^.tlsdesc), 0);
          end
        else if elsewhere(y) then
          case r[i].kind of
            562: begin PLongWord(p)^ := $90000000; patch(275, p, placeof(y^.tpoff), at, s, y); end;     { adrp x0 }
            563: begin PLongWord(p)^ := $F9400000; imm12(placeof(y^.tpoff), 3); end;                    { ldr x0,[x0] }
            564: PLongWord(p)^ := $D503201F;
          end
        else
        begin
          w := LongWord(tpof(y, r[i].addend));
          case r[i].kind of
            562: PLongWord(p)^ := $D2A00000 or (w shr 16) shl 5;        { movz x0,#,lsl 16 }
            563: PLongWord(p)^ := $F2800000 or (w and $FFFF) shl 5;     { movk x0,# }
            564: PLongWord(p)^ := $D503201F;
          end;
        end;
      cDescCall:
        if not opt.shared then
          if machine = EM_X86_64 then begin p[0] := $66; p[1] := $90; end else PLongWord(p)^ := $D503201F;
      cSize:
        if y <> nil then
          if r[i].kind = 32 then PLongInt(p)^ := y^.size + r[i].addend else PInt64(p)^ := Int64(y^.size) + r[i].addend;
    end;
    Inc(i);
  end;
end;

procedure fillgot;
var i: LongInt; p: PQWord; y: PSymbol; a: QWord; o: POut;
begin
  if sGot = nil then Exit;
  o := outof(sGot);
  for i := 0 to High(places_) do
  begin
    y := places_[i].y;
    a := placeof(i);
    p := PQWord(image + offsetof(o, a));
    case places_[i].kind of
      gAddress:
        if elsewhere(y) then relocation(a, R_GLOB, y, 0)
        else
        begin
          p[0] := finalof(y);
          if movable(y) then relocation(a, R_RELATIVE, nil, p[0]);
        end;
      gTpoff:
        if elsewhere(y) then relocation(a, R_TPOFF, y, 0)
        else if opt.shared then relocation(a, R_TPOFF, nil, address(y) - tlsaddr)
        else p[0] := QWord(tpof(y, 0));
      gGd:
        if elsewhere(y) then begin relocation(a, R_MODULE, y, 0); relocation(a + 8, R_OFFSET, y, 0); end
        else
        begin
          { the program itself is always module 1 }
          if opt.shared then relocation(a, R_MODULE, nil, 0) else p[0] := 1;
          p[1] := address(y) - tlsaddr;
        end;
      gLd:
        if opt.shared then relocation(a, R_MODULE, nil, 0) else p[0] := 1;
      gDesc:
        if elsewhere(y) then relocation(a, R_DESC, y, 0)
        else relocation(a, R_DESC, nil, address(y) - tlsaddr);
    end;
  end;
end;

procedure fillplt;
var i: LongInt; code, table: PByte; r: PElfRela; y: PSymbol; here, slot, first: QWord;

  { adrp x16,page; ldr x17,[x16,low]; add x16,x16,low; br x17 }
  procedure jump(p: PLongWord; here, slot: QWord);
  begin
    p[0] := $90000010;
    patch(275, PByte(p), slot, here, sPlt, nil);
    p[1] := $F9400211 or LongWord((slot and $FFF) shr 3) shl 10;
    p[2] := $91000210 or LongWord(slot and $FFF) shl 10;
    p[3] := $D61F0220;
  end;

begin
  if sGotplt = nil then Exit;
  table := image + outof(sGotplt)^.offset;
  if sDynamic <> nil then PQWord(table)[0] := sDynamic^.addr;
  if Length(plts) = 0 then Exit;
  code := image + outof(sPlt)^.offset;
  r := PElfRela(image + outof(sRelaplt)^.offset);
  first := sPlt^.addr;
  { the first asks the dynamic linker, which has put itself into the table }
  if machine = EM_X86_64 then
  begin
    PLongWord(code)[0] := $35FF; PLongInt(code + 2)^ := Int64(sGotplt^.addr + 8) - Int64(first + 6);
    PWord(code + 6)^ := $25FF; PLongInt(code + 8)^ := Int64(sGotplt^.addr + 16) - Int64(first + 12);
    PLongWord(code + 12)^ := $00401F0F;
  end
  else
  begin
    PLongWord(code)[0] := $A9BF7BF0;            { stp x16,x30,[sp,#-16]! }
    jump(PLongWord(code + 4), first + 4, sGotplt^.addr + 16);
    for i := 5 to 7 do PLongWord(code)[i] := $D503201F;
  end;
  for i := 0 to High(plts) do
  begin
    y := plts[i];
    here := jumpof(y);
    slot := sGotplt^.addr + QWord(3 + i) * 8;
    code := image + outof(sPlt)^.offset + (here - first);
    if machine = EM_X86_64 then
    begin
      PWord(code)^ := $25FF; PLongInt(code + 2)^ := Int64(slot) - Int64(here + 6);
      code[6] := $68; PLongInt(code + 7)^ := i;
      code[11] := $E9; PLongInt(code + 12)^ := Int64(first) - Int64(here + 16);
      PQWord(table)[3 + i] := here + 6;
    end
    else
    begin
      jump(PLongWord(code), here, slot);
      PQWord(table)[3 + i] := first;
    end;
    r[i].offset := slot;
    if chooser(y) and not elsewhere(y) then
    begin
      r[i].kind := R_IRELATIVE;
      r[i].symbol := 0;
      r[i].addend := address(y);
    end
    else
    begin
      r[i].kind := R_JUMP;
      r[i].symbol := y^.dynamic;
      r[i].addend := 0;
    end;
  end;
end;

{ which section of the program a symbol is in }
function numberof(y: PSymbol; a: QWord): LongInt;
var i: LongInt; o: POut;
begin
  if (y^.section = nil) and not y^.moves then Exit(SHN_ABS);
  for i := 0 to High(outs) do
  begin
    o := outs[i];
    if o^.flags and SHF_ALLOC = 0 then Break;
    if (o^.part = P_TBSS) <> (y^.kind = STT_TLS) then if (o^.part = P_TBSS) or (o^.part <> P_TDATA) then Continue;
    if (a >= o^.addr) and (a < o^.addr + o^.size) then Exit(o^.index);
  end;
  { right behind one }
  for i := High(outs) downto 0 do
    if (outs[i]^.flags and SHF_ALLOC <> 0) and (outs[i]^.part <> P_TBSS) and (a >= outs[i]^.addr) and (a <= outs[i]^.addr + outs[i]^.size) then Exit(outs[i]^.index);
  Result := SHN_ABS;
end;

procedure describe(var e: TElfSymbol; y: PSymbol; binding: LongInt);
var a: QWord;
begin
  a := address(y);
  if y^.weak and (binding = STB_GLOBAL) then binding := STB_WEAK;
  e.info := binding shl 4 or y^.kind;
  e.other := y^.visibility;
  if binding = STB_LOCAL then e.other := 0;
  e.section := numberof(y, a);
  e.value := a;
  if y^.kind = STT_TLS then e.value := a - tlsaddr;
  e.size := y^.size;
end;

procedure filldynsym;
var i: LongInt; e: PElfSymbol; y: PSymbol;
begin
  e := PElfSymbol(image + outof(sDynsym)^.offset);
  for i := 1 to High(dyns) do
  begin
    y := dyns[i];
    if y^.copied then
    begin
      e[i].info := STB_GLOBAL shl 4 or STT_OBJECT;
      e[i].section := outof(sCopies)^.index;
      e[i].value := sCopies^.addr + y^.value;
      e[i].size := y^.size;
    end
    else if imported(y) then
    begin
      e[i].info := STB_GLOBAL shl 4;
      if not y^.strong then e[i].info := STB_WEAK shl 4;
      if y^.kind in [STT_OBJECT, STT_FUNC, STT_TLS] then e[i].info := e[i].info or y^.kind;
      if y^.kind = STT_IFUNC then e[i].info := e[i].info or STT_FUNC;
      { the address everybody is to use for it }
      if y^.direct then e[i].value := jumpof(y);
    end
    else
    begin
      describe(e[i], y, STB_GLOBAL);
      if y^.direct and chooser(y) and not opt.shared then
      begin
        e[i].info := e[i].info and $F0 or STT_FUNC;
        e[i].value := jumpof(y);
        e[i].section := outof(sPlt)^.index;
      end;
    end;
  end;
end;

type
  TPair = record pc, frame: LongInt; end;

{ the frames with their new distances, and a table of them by address }
procedure fillframes;
var f: PFrame; p, table: PByte; o: POut; list, other: array of TPair; n, width, a, b, c, middle, stop: LongInt; y: PSymbol;
begin
  if sFrames = nil then Exit;
  o := outof(sFrames);
  list := nil;
  SetLength(list, nframes);
  n := 0;
  f := frames;
  while f <> nil do
  begin
    if f^.wanted then
    begin
      p := image + offsetof(o, f^.addr);
      Move((f^.section^.bytes + f^.from)^, p^, f^.size);
      if f^.common <> nil then PLongWord(p + 4)^ := f^.addr + 4 - f^.common^.addr;
      relocate(f^.section, f^.rela, f^.nrela, p, f^.addr, f^.from);
      if f^.common <> nil then
      begin
        y := objects[f^.section^.owner].symbols[f^.rela^.symbol];
        list[n].pc := LongInt(address(y) + QWord(f^.rela^.addend) - sFramehdr^.addr);
        list[n].frame := LongInt(f^.addr - sFramehdr^.addr);
        Inc(n);
      end;
    end;
    f := f^.after;
  end;
  other := nil;
  SetLength(other, n);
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
        if (b >= stop) or ((a < middle) and (list[a].pc <= list[b].pc)) then begin other[c] := list[a]; Inc(a); end
        else begin other[c] := list[b]; Inc(b); end;
        Inc(c);
      end;
    end;
    for a := 0 to n - 1 do list[a] := other[a];
    width := width * 2;
  end;
  table := image + outof(sFramehdr)^.offset;
  table[0] := 1;
  table[1] := $1B;              { relative to itself, 4 bytes }
  table[2] := 3;                { a number of 4 bytes }
  table[3] := $3B;              { relative to this table, 4 bytes }
  PLongInt(table + 4)^ := Int64(sFrames^.addr) - Int64(sFramehdr^.addr + 4);
  PLongInt(table + 8)^ := n;
  if n > 0 then Move(list[0], table[12], n * SizeOf(TPair));
end;

{ ---- the symbols for people and debuggers ---- }

procedure symbols(out table: PElfSymbol; out count, locals: LongInt; out names: TText);
var i, k: LongInt; y: PSymbol; list: TSymbols; space: LongInt;
begin
  clear(names);
  list := placed;
  space := 1 + Length(list) + Length(dyns);
  for i := 0 to High(objects) do Inc(space, Length(objects[i].symbols));
  table := memory(Int64(space) * SizeOf(TElfSymbol));
  count := 1;
  for i := 0 to High(objects) do
    for k := 1 to objects[i].first - 1 do
    begin
      if k > High(objects[i].symbols) then Break;
      y := objects[i].symbols[k];
      if (y = nil) or (y^.name^ = #0) or (y^.kind = STT_SECTION) or not present(y) or startswith(y^.name, '.L') then Continue;
      if (y^.section <> nil) and (y^.section^.flags and SHF_ALLOC = 0) then Continue;
      { $x and $d tell code from data on ARM; the sections do, too }
      if (machine = EM_AARCH64) and (y^.name[0] = '$') and (y^.name[1] in ['x', 'd']) and (y^.name[2] in [#0, '.']) then Continue;
      describe(table[count], y, STB_LOCAL);
      table[count].name := add(names, StrPas(y^.name));
      Inc(count);
    end;
  for i := 0 to High(list) do
    if list[i]^.visibility in [STV_HIDDEN, STV_INTERNAL] then
    begin
      describe(table[count], list[i], STB_LOCAL);
      table[count].name := add(names, StrPas(list[i]^.name));
      Inc(count);
    end;
  locals := count;
  for i := 0 to High(list) do
    if not (list[i]^.visibility in [STV_HIDDEN, STV_INTERNAL]) then
    begin
      describe(table[count], list[i], STB_GLOBAL);
      table[count].name := add(names, StrPas(list[i]^.name));
      Inc(count);
    end;
  for i := 1 to High(dyns) do
    if imported(dyns[i]) then
    begin
      table[count] := PElfSymbol(image + outof(sDynsym)^.offset)[i];
      table[count].name := add(names, StrPas(dyns[i]^.name));
      Inc(count);
    end;
end;

{ ---- the number of this very program ---- }

{$push}{$Q-}{$R-}
type
  TSha = record
    h: array[0..4] of LongWord;
    rest: array[0..63] of Byte;
    used: LongInt;
    count: QWord;
  end;

procedure shablock(var c: TSha; p: PByte);
var w: array[0..79] of LongWord; i: LongInt; a, b, d, e, f, k, t, x: LongWord;
begin
  for i := 0 to 15 do begin Move(p[i * 4], x, 4); w[i] := BEtoN(x); end;
  for i := 16 to 79 do w[i] := RolDWord(w[i - 3] xor w[i - 8] xor w[i - 14] xor w[i - 16], 1);
  a := c.h[0]; b := c.h[1]; x := c.h[2]; d := c.h[3]; e := c.h[4];
  for i := 0 to 79 do
  begin
    case i div 20 of
      0: begin f := (b and x) or (not b and d); k := $5A827999; end;
      1: begin f := b xor x xor d; k := $6ED9EBA1; end;
      2: begin f := (b and x) or (b and d) or (x and d); k := $8F1BBCDC; end;
    else begin f := b xor x xor d; k := $CA62C1D6; end;
    end;
    t := RolDWord(a, 5) + f + e + k + w[i];
    e := d;
    d := x;
    x := RolDWord(b, 30);
    b := a;
    a := t;
  end;
  Inc(c.h[0], a); Inc(c.h[1], b); Inc(c.h[2], x); Inc(c.h[3], d); Inc(c.h[4], e);
end;

procedure shaadd(var c: TSha; p: PByte; n: Int64);
var k: LongInt;
begin
  Inc(c.count, n);
  while n > 0 do
  begin
    if (c.used = 0) and (n >= 64) then begin shablock(c, p); Inc(p, 64); Dec(n, 64); Continue; end;
    k := 64 - c.used;
    if k > n then k := n;
    Move(p^, c.rest[c.used], k);
    Inc(c.used, k); Inc(p, k); Dec(n, k);
    if c.used = 64 then begin shablock(c, @c.rest); c.used := 0; end;
  end;
end;

{ SHA-1 of both pieces }
function sha(const pieces: array of Pointer; const sizes: array of Int64): string;
const FIRST: array[0..4] of LongWord = ($67452301, $EFCDAB89, $98BADCFE, $10325476, $C3D2E1F0);
var c: TSha; i: LongInt; b: Byte; bits: QWord; x: LongWord;
begin
  c.h := FIRST;
  c.used := 0;
  c.count := 0;
  for i := 0 to High(pieces) do shaadd(c, pieces[i], sizes[i]);
  bits := NtoBE(QWord(c.count * 8));
  b := $80;
  shaadd(c, @b, 1);
  b := 0;
  while c.used <> 56 do shaadd(c, @b, 1);
  shaadd(c, @bits, 8);
  SetLength(Result, 20);
  for i := 0 to 4 do begin x := NtoBE(c.h[i]); Move(x, Result[i * 4 + 1], 4); end;
end;
{$pop}

{ ---- the whole ---- }

procedure collect;
const
  ALWAYS: array[0..8] of string = ('.init', '.fini', '.init_array', '.fini_array', '.preinit_array', '.ctors', '.dtors', '.note', '.fpc');
var i, k, j: LongInt; s: PSection; y: PSymbol;

  procedure root(const name: string);
  var y: PSymbol;
  begin
    if name = '' then Exit;
    y := known(PChar(name));
    if (y <> nil) and y^.defined then want(y^.section);
  end;

begin
  root(entry);
  if dynamic then begin root(opt.init); root(opt.fini); end;
  for i := 0 to High(opt.needed) do root(opt.needed[i]);
  for i := 0 to High(objects) do
  begin
    for k := 1 to High(objects[i].sections) do
    begin
      s := objects[i].sections[k];
      if s = nil then Continue;
      if not opt.collect or (s^.flags and (SHF_RETAIN or SHF_ALLOC) <> SHF_ALLOC) then begin want(s); Continue; end;
      for j := 0 to High(ALWAYS) do
        if startswith(s^.name, ALWAYS[j]) and (s^.name[Length(ALWAYS[j])] in [#0, '.']) then begin want(s); Break; end;
    end;
    if opt.shared or opt.all or (Length(libraries) > 0) then
      for k := objects[i].first to High(objects[i].symbols) do
      begin
        y := objects[i].symbols[k];
        if shown(y) and (y^.section <> nil) and ((y^.section^.owner = i) or (y^.section^.owner = -1)) then want(y^.section);
      end;
  end;
  mark;
end;

procedure linkprogram(var o: TElfOptions);
var
  i, k, count, locals, nsegments: LongInt; s: PSection; y, start: PSymbol; f: PFrame; list: array[0..31] of TSegment;
  h: PElfHeader; table: PElfSymbol; names, sectionnames: TText; ph: PQWord; sh: PElfSection; x: POut; p: PByte; at: QWord;
  pieces: array[0..1] of Pointer; sizes: array[0..1] of Int64; heads: PByte;
  oSym, oStr, oShstr: POut;
begin
  opt := o;
  if (machine <> EM_X86_64) and (machine <> EM_AARCH64) then
    if machine = 0 then fail('there is nothing to link') else fail('this processor is not known to this linker');
  if machine = EM_X86_64 then
  begin
    R_COPY := 5; R_GLOB := 6; R_JUMP := 7; R_RELATIVE := 8; R_ADDRESS := 1; R_MODULE := 16; R_OFFSET := 17; R_TPOFF := 18;
    R_DESC := 36; R_IRELATIVE := 37;
    maxpage := 4096;
    if opt.loader = '' then opt.loader := '/lib64/ld-linux-x86-64.so.2';
  end
  else
  begin
    R_COPY := 1024; R_GLOB := 1025; R_JUMP := 1026; R_RELATIVE := 1027; R_ADDRESS := 257; R_MODULE := 1028; R_OFFSET := 1029;
    R_TPOFF := 1030; R_DESC := 1031; R_IRELATIVE := 1032;
    maxpage := 65536;
    if opt.loader = '' then opt.loader := '/lib/ld-linux-aarch64.so.1';
  end;
  base := $400000;
  if opt.shared then base := 0;
  dynamic := opt.shared or (Length(libraries) > 0);
  open := opt.shared and not opt.complete;
  outs := nil;
  marks := nil;
  places_ := nil;
  gotwords := 0;
  ldplace := -1;
  plts := nil;
  copies := nil;
  dyns := nil;
  clear(dynnames);
  nrelas := 0;
  countrelas := 0;
  textrel := False;
  statictls := False;
  sInterp := nil; sHash := nil; sDynsym := nil; sDynstr := nil; sVersym := nil; sVerneed := nil; sRela := nil;
  sRelaplt := nil; sFramehdr := nil; sFrames := nil; sPlt := nil; sGot := nil; sGotplt := nil; sDynamic := nil; sCopies := nil;
  sBuildid := nil;
  provide;
  start := known(PChar(entry));
  if not opt.shared and ((start = nil) or not start^.defined or (start^.lib <> nil)) then fail('nothing defines ' + entry);
  onstart := @started;
  collect;
  if bad then Exit;

  { in one that is so large some variables can only be reached through .got }
  at := 0;
  for i := 0 to High(objects) do
    for k := 1 to High(objects[i].sections) do
      if (objects[i].sections[k] <> nil) and objects[i].sections[k]^.wanted and (objects[i].sections[k]^.flags and SHF_ALLOC <> 0) then
        Inc(at, objects[i].sections[k]^.size);
  if at > $70000000 then opt.norelax := True;

  { those a library shows, and those of the program that libraries know }
  if dynamic then
    for i := 0 to High(objects) do
      for k := objects[i].first to High(objects[i].symbols) do
      begin
        y := objects[i].symbols[k];
        if (y^.dynamic = 0) and shown(y) and present(y) then todynamic(y);
      end;
  sCopies := newsection('.bss', 0, 1, SHT_NOBITS, SHF_ALLOC or SHF_WRITE);
  sCopies^.owner := -1;
  sCopies^.wanted := True;
  for i := 0 to High(objects) do
    for k := 1 to High(objects[i].sections) do
    begin
      s := objects[i].sections[k];
      if (s = nil) or not s^.wanted then Continue;
      if startswith(s^.name, '.note.gnu.property') or startswith(s^.name, '.note.GNU-stack') then begin s^.wanted := False; Continue; end;
      if s^.flags and SHF_ALLOC = 0 then
        { compressed, or the same again and again. An empty section is not the
          same as none for those who read it }
        if (s^.size = 0) or (s^.flags and SHF_COMPRESSED <> 0) or startswith(s^.name, '.comment') or startswith(s^.name, '.note') then
        begin s^.wanted := False; Continue; end;
      if s^.flags and SHF_ALLOC <> 0 then scan(s, s^.rela, s^.nrela);
      sort(s);
    end;
  at := 0;
  nframes := 0;
  f := frames;
  while f <> nil do
  begin
    if f^.wanted then
    begin
      scan(f^.section, f^.rela, f^.nrela);
      f^.addr := at;
      Inc(at, f^.size);
      if f^.common <> nil then Inc(nframes);
    end;
    f := f^.after;
  end;
  if bad then Exit;
  if nframes > 0 then
  begin
    sFramehdr := make('.eh_frame_hdr', P_FRAMEHDR, SHT_PROGBITS, SHF_ALLOC, 12 + nframes * 8, 4, 0);
    sFrames := make('.eh_frame', P_FRAMES, SHT_PROGBITS, SHF_ALLOC, at + 4, 8, 0);
  end;
  if sCopies^.size > 0 then
  begin
    x := nil;
    for i := 0 to High(outs) do if outs[i]^.part = P_BSS then x := outs[i];
    if x = nil then x := newout('.bss', P_BSS, SHT_NOBITS, SHF_ALLOC or SHF_WRITE);
    { outof goes by the first }
    sCopies^.next := x^.first;
    x^.first := sCopies;
    if x^.last = nil then x^.last := sCopies;
    if QWord(sCopies^.align) > x^.align then x^.align := sCopies^.align;
  end;
  for i := 0 to High(outs) do if outs[i]^.part in [P_PREINITS, P_INITS, P_FINIS] then order(outs[i]);
  if opt.buildid <> '' then
    sBuildid := make('.note.gnu.build-id', P_NOTE, SHT_NOTE, SHF_ALLOC, 16 + up(Length(opt.buildid), 4), 4, 0);
  if gotwords > 0 then sGot := make('.got', P_GOT, SHT_PROGBITS, SHF_ALLOC or SHF_WRITE, gotwords * 8, 8, 8);
  k := P_GOTPLT;
  if opt.now or not dynamic then k := P_GOTPLTNOW;
  if (Length(plts) > 0) or (known('_GLOBAL_OFFSET_TABLE_') <> nil) or dynamic then
    sGotplt := make('.got.plt', k, SHT_PROGBITS, SHF_ALLOC or SHF_WRITE, (3 + Length(plts)) * 8, 8, 8);
  if Length(plts) > 0 then
  begin
    k := 16;
    if machine = EM_AARCH64 then k := 32;
    sPlt := make('.plt', P_PLT, SHT_PROGBITS, SHF_ALLOC or SHF_EXEC, k + Length(plts) * 16, 16, 16);
    sRelaplt := make('.rela.plt', P_RELAPLT, SHT_RELA, SHF_ALLOC, Length(plts) * SizeOf(TElfRela), 8, SizeOf(TElfRela));
  end;
  if dynamic then
  begin
    if not opt.shared then
    begin
      sInterp := make('.interp', P_INTERP, SHT_PROGBITS, SHF_ALLOC, Length(opt.loader) + 1, 1, 0);
      sInterp^.bytes := PByte(PChar(opt.loader));
    end;
    sHash := make('.hash', P_HASH, SHT_HASH, SHF_ALLOC, 0, 8, 4);
    sDynsym := make('.dynsym', P_DYNSYM, SHT_DYNSYM, SHF_ALLOC, 0, 8, SizeOf(TElfSymbol));
    sDynstr := make('.dynstr', P_DYNSTR, SHT_STRTAB, SHF_ALLOC, 0, 1, 0);
    sVersym := make('.gnu.version', P_VERSYM, SHT_GNU_VERSYM, SHF_ALLOC, 0, 2, 2);
    sVerneed := make('.gnu.version_r', P_VERNEED, SHT_GNU_VERNEED, SHF_ALLOC, 0, 8, 0);
    if countrelas > 0 then sRela := make('.rela.dyn', P_RELA, SHT_RELA, SHF_ALLOC, countrelas * SizeOf(TElfRela), 8, SizeOf(TElfRela));
    sDynamic := make('.dynamic', P_DYNAMIC, SHT_DYNAMIC, SHF_ALLOC or SHF_WRITE, 0, 8, 16);
    preparedynamic;
    sDynamic^.size := dynamics * 16;
    sDynamic^.bytes := memory(sDynamic^.size);
    sDynstr^.size := dynnames.used;
    outof(sHash)^.link := outof(sDynsym);
    outof(sDynsym)^.link := outof(sDynstr);
    outof(sDynsym)^.infonumber := 1;
    outof(sVersym)^.link := outof(sDynsym);
    outof(sVerneed)^.link := outof(sDynstr);
    outof(sVerneed)^.infonumber := verneeds;
    outof(sDynamic)^.link := outof(sDynstr);
    if sRela <> nil then outof(sRela)^.link := outof(sDynsym);
    if sRelaplt <> nil then outof(sRelaplt)^.link := outof(sDynsym);
  end
  else if countrelas > 0 then fail('internal error: relocations without a dynamic linker');
  if sRelaplt <> nil then outof(sRelaplt)^.info := outof(sGotplt);
  if verneeds = 0 then
  begin
    { nothing has versions: without these two }
    k := 0;
    for i := 0 to High(outs) do
      if dynamic and ((outs[i]^.first = sVersym) or (outs[i]^.first = sVerneed)) then Dispose(outs[i])
      else begin outs[k] := outs[i]; Inc(k); end;
    SetLength(outs, k);
  end;
  arrange;

  { once for the number of segments, then for good }
  headersize := SizeOf(TElfHeader);
  layout;
  nsegments := segments(list);
  headersize := SizeOf(TElfHeader) + nsegments * 56;
  layout;
  setmarks;
  if sDynamic <> nil then dynamics;
  if sDynstr <> nil then sDynstr^.bytes := PByte(@dynnames.s[1]);
  if sFrames <> nil then
  begin
    f := frames;
    while f <> nil do begin Inc(f^.addr, sFrames^.addr); f := f^.after; end;
  end;

  image := AllocMem(filesize + 16);
  if sRela <> nil then relas := PElfRela(image + outof(sRela)^.offset);
  for i := 0 to High(outs) do
  begin
    x := outs[i];
    if x^.kind = SHT_NOBITS then Continue;
    { between pieces of code there may be a gap that is run through (.init) }
    if x^.flags and SHF_EXEC <> 0 then
      if machine = EM_X86_64 then FillChar(image[x^.offset], x^.size, $90)
      else for k := 0 to x^.size div 4 - 1 do PLongWord(image + x^.offset)[k] := $D503201F;
    s := x^.first;
    while s <> nil do
    begin
      p := image + offsetof(x, s^.addr);
      if s^.bytes <> nil then
      begin
        Move(s^.bytes^, p^, s^.size);
        relocate(s, s^.rela, s^.nrela, p, s^.addr, 0);
      end
      else if s^.size > 0 then FillChar(p^, s^.size, 0);
      s := s^.next;
    end;
  end;
  fillframes;
  fillgot;
  fillplt;
  if dynamic then
  begin
    for i := 0 to High(copies) do relocation(sCopies^.addr + copies[i]^.value, R_COPY, copies[i], 0);
    filldynsym;
    if nrelas <> countrelas then fail('internal error: ' + number(countrelas) + ' relocations expected, ' + number(nrelas) + ' made');
  end;
  if bad then begin FreeMem(image); Exit; end;

  { what is not in memory: symbols and the table of sections }
  oSym := nil;
  if not stripped then
  begin
    symbols(table, count, locals, names);
    oSym := newout('.symtab', P_SYMTAB, SHT_SYMTAB, 0);
    oSym^.size := Int64(count) * SizeOf(TElfSymbol);
    oSym^.align := 8;
    oSym^.entsize := SizeOf(TElfSymbol);
    oSym^.infonumber := locals;
    oStr := newout('.strtab', P_STRTAB, SHT_STRTAB, 0);
    oStr^.size := names.used;
    oSym^.link := oStr;
  end;
  oShstr := newout('.shstrtab', P_SHSTRTAB, SHT_STRTAB, 0);
  clear(sectionnames);
  for i := 0 to High(outs) do
  begin
    outs[i]^.index := i + 1;
    outs[i]^.nameat := add(sectionnames, outs[i]^.name);
  end;
  oShstr^.size := sectionnames.used;
  at := filesize;
  for i := 0 to High(outs) do
    if outs[i]^.part >= P_SYMTAB then
    begin
      at := up(at, outs[i]^.align);
      outs[i]^.offset := at;
      Inc(at, outs[i]^.size);
    end;
  at := up(at, 8);
  sizes[0] := filesize;
  sizes[1] := at + QWord(Length(outs) + 1) * SizeOf(TElfSection) - filesize;
  heads := AllocMem(sizes[1]);
  if oSym <> nil then
  begin
    Move(table^, heads[oSym^.offset - filesize], oSym^.size);
    Move(names.s[1], heads[oStr^.offset - filesize], oStr^.size);
  end;
  Move(sectionnames.s[1], heads[oShstr^.offset - filesize], oShstr^.size);
  sh := PElfSection(heads + (at - filesize));
  for i := 0 to High(outs) do
  begin
    x := outs[i];
    sh[i + 1].name := x^.nameat;
    sh[i + 1].kind := x^.kind;
    sh[i + 1].flags := x^.flags;
    sh[i + 1].addr := x^.addr;
    sh[i + 1].offset := x^.offset;
    sh[i + 1].size := x^.size;
    if x^.link <> nil then sh[i + 1].link := x^.link^.index;
    sh[i + 1].info := x^.infonumber;
    if x^.info <> nil then begin sh[i + 1].info := x^.info^.index; sh[i + 1].flags := x^.flags or $40; end;
    sh[i + 1].align := x^.align;
    sh[i + 1].entsize := x^.entsize;
  end;

  h := PElfHeader(image);
  h^.ident[0] := $7F;
  h^.ident[1] := Ord('E');
  h^.ident[2] := Ord('L');
  h^.ident[3] := Ord('F');
  h^.ident[4] := 2;             { 64 bits }
  h^.ident[5] := 1;             { the low byte first }
  h^.ident[6] := 1;
  h^.kind := 2;
  if opt.shared then h^.kind := 3;
  h^.machine := machine;
  h^.version := 1;
  if (start <> nil) and present(start) then h^.entry := address(start);
  h^.phoff := SizeOf(TElfHeader);
  h^.shoff := at;
  h^.ehsize := SizeOf(TElfHeader);
  h^.phentsize := 56;
  h^.phnum := segments(list);
  h^.shentsize := SizeOf(TElfSection);
  h^.shnum := Length(outs) + 1;
  h^.shstrndx := oShstr^.index;
  if h^.phnum <> nsegments then fail('internal error: segments');
  ph := PQWord(image + SizeOf(TElfHeader));
  for i := 0 to nsegments - 1 do
  begin
    ph[0] := list[i].kind or QWord(list[i].flags) shl 32;
    ph[1] := list[i].offset;
    ph[2] := list[i].addr;
    ph[3] := list[i].addr;
    ph[4] := list[i].filesize;
    ph[5] := list[i].size;
    ph[6] := list[i].align;
    Inc(ph, 7);
  end;
  pieces[0] := image;
  pieces[1] := heads;
  if sBuildid <> nil then
  begin
    p := image + outof(sBuildid)^.offset;
    PLongWord(p)[0] := 4;
    PLongWord(p)[1] := Length(opt.buildid);
    PLongWord(p)[2] := 3;         { NT_GNU_BUILD_ID }
    PLongWord(p)[3] := $554E47;   { GNU }
    if opt.hashid then opt.buildid := sha(pieces, sizes);
    Move(opt.buildid[1], p[16], Length(opt.buildid));
  end;
  save(pieces, sizes);
  FreeMem(heads);
  FreeMem(image);
  if mapfile <> '' then writemap;
end;

{ ---- as GNU's linker is asked ---- }

{ what --build-id= says. Every kind of hash is SHA-1 here }
function buildid(const style: string; out hash: Boolean): string;
var i, v, code: LongInt;
begin
  Result := '';
  hash := False;
  case style of
    'none': ;
    '', 'sha1', 'md5', 'uuid', 'tree', 'fast':
      begin
        hash := True;
        SetLength(Result, 20);
        FillChar(Result[1], 20, 0);
      end;
  else
    if (Copy(style, 1, 2) <> '0x') or (Length(style) < 4) or Odd(Length(style)) then fail('--build-id=' + style + ' is not known to this linker');
    for i := 1 to Length(style) div 2 - 1 do
    begin
      Val('$' + Copy(style, i * 2 + 1, 2), v, code);
      if code <> 0 then fail('--build-id=' + style + ': that is not a number');
      Result := Result + Chr(v);
    end;
  end;
end;

procedure parse(const args: TNames; var o: TElfOptions);
var
  i: LongInt; a, name, value: string; has, asneeded, whole: Boolean;
  states: array of LongInt;

  { the option name, with what belongs to it, as --name=value, -name value ... }
  function takes(const wanted: string): Boolean;
  begin
    Result := name = wanted;
    if not Result or has then Exit;
    if i = High(args) then fail('-' + wanted + ' needs something behind it');
    Inc(i);
    value := args[i];
  end;

  { a letter with something right behind it or as the next word }
  function letter(c: Char): Boolean;
  begin
    Result := (Length(a) >= 2) and (a[1] = '-') and (a[2] = c);
    if not Result then Exit;
    value := Copy(a, 3, Length(a));
    if value <> '' then Exit;
    if i = High(args) then fail('-' + c + ' needs something behind it');
    Inc(i);
    value := args[i];
  end;

begin
  onlystatic := False;
  asneeded := False;
  whole := False;
  states := nil;
  i := 0;
  while i <= High(args) do
  begin
    a := args[i];
    if (a = '') then begin Inc(i); Continue; end;
    if a[1] <> '-' then begin later(a, False, onlystatic, asneeded, whole); Inc(i); Continue; end;
    name := Copy(a, 2, Length(a));
    if (name <> '') and (name[1] = '-') then Delete(name, 1, 1);
    has := Pos('=', name) > 0;
    value := '';
    if has then begin value := Copy(name, Pos('=', name) + 1, Length(name)); name := Copy(name, 1, Pos('=', name) - 1); end;
    case name of
      's', 'strip-all': stripped := True;
      'S', 'strip-debug': others := False;
      'shared', 'Bshareable': o.shared := True;
      'static', 'Bstatic', 'dn', 'non_shared':
        begin onlystatic := True; if name = 'static' then o.static := True; end;
      'Bdynamic', 'dy', 'call_shared': onlystatic := False;
      'Bsymbolic', 'Bsymbolic-functions': o.symbolic := True;
      'as-needed': asneeded := True;
      'no-as-needed': asneeded := False;
      'push-state':
        begin
          SetLength(states, Length(states) + 1);
          states[High(states)] := Ord(onlystatic) or Ord(asneeded) shl 1 or Ord(whole) shl 2;
        end;
      'pop-state':
        if Length(states) > 0 then
        begin
          onlystatic := states[High(states)] and 1 <> 0;
          asneeded := states[High(states)] and 2 <> 0;
          whole := states[High(states)] and 4 <> 0;
          SetLength(states, Length(states) - 1);
        end;
      'whole-archive': whole := True;
      'no-whole-archive': whole := False;
      'gc-sections': o.collect := True;
      'no-gc-sections': o.collect := False;
      'E', 'export-dynamic': o.all := True;
      'no-export-dynamic': o.all := False;
      'no-undefined': o.complete := True;
      'enable-new-dtags': o.oldrpath := False;
      'disable-new-dtags': o.oldrpath := True;
      'relax': o.norelax := False;
      'no-relax': o.norelax := True;
      't', 'trace', 'verbose': verbose := True;
      'build-id': begin o.buildid := buildid(value, o.hashid); end;
      { what is so anyway, or makes no difference here }
      'eh-frame-hdr', 'start-group', '(', 'end-group', ')', 'nostdlib', 'no-pie', 'no-dynamic-linker', 'x', 'X', 'discard-all',
      'discard-locals', 'EL', 'g', 'O0', 'O1', 'O2', 'O3', 'fatal-warnings', 'no-fatal-warnings', 'warn-common', 'sort-common',
      'no-ld-generated-unwind-info', 'allow-shlib-undefined', 'no-allow-shlib-undefined', 'hash-style',
      'no-warn-rwx-segments', 'no-warn-execstack', 'warn-rwx-segments', 'demangle', 'no-demangle', 'fix-cortex-a53-835769', 'v', 'compress-debug-sections': ;
      'fix-cortex-a53-843419': ;
      'pie', 'pic-executable': fail('-pie is not supported');
      'r', 'relocatable': fail('-r is not supported: this linker only makes programs and libraries');
      'plugin', 'plugin-opt': fail('this linker has no plugins (LTO)');
    else
      if takes('Map') then mapfile := value
      else if takes('soname') then o.soname := value
      else if takes('rpath') then begin if o.rpath <> '' then o.rpath := o.rpath + ':'; o.rpath := o.rpath + value; end
      else if takes('rpath-link') then
      else if takes('init') then o.init := value
      else if takes('fini') then o.fini := value
      else if takes('dynamic-linker') then o.loader := value
      else if takes('entry') then entry := value
      else if takes('sysroot') then sysroot := value
      else if takes('output') then output := value
      else if takes('library') then later(value, True, onlystatic, asneeded, whole)
      else if takes('library-path') then addfolder(value)
      else if takes('script') then readscript(value)
      else if takes('version-script') then readscript(value)
      else if takes('undefined') then begin SetLength(o.needed, Length(o.needed) + 1); o.needed[High(o.needed)] := value; end
      else if takes('format') or takes('max-page-size') then
      else if Copy(a, 1, 2) = '--' then fail('the option ' + a + ' is not known to this linker')
      else if letter('o') then output := value
      else if letter('L') then addfolder(value)
      else if letter('l') then later(value, True, onlystatic, asneeded, whole)
      else if letter('T') then readscript(value)
      else if letter('e') then entry := value
      else if letter('I') then o.loader := value
      else if letter('h') then o.soname := value
      else if letter('u') then begin SetLength(o.needed, Length(o.needed) + 1); o.needed[High(o.needed)] := value; end
      else if letter('R') then begin if o.rpath <> '' then o.rpath := o.rpath + ':'; o.rpath := o.rpath + value; end
      else if letter('b') or letter('m') then
      else if letter('z') then
        case value of
          'now': o.now := True;
          'lazy': o.now := False;
          'defs': o.complete := True;
          'norelro': o.norelro := True;
          'relro': o.norelro := False;
          'execstack': o.execstack := True;
          'noexecstack': o.execstack := False;
        end
      else fail('the option ' + a + ' is not known to this linker');
    end;
    Inc(i);
  end;
end;

function linklinux(const args: TNames): Boolean;
const
  USUAL: array[0..7] of string = ('/usr/local/lib/$', '/lib/$', '/usr/lib/$', '/lib64', '/usr/lib64', '/usr/local/lib', '/lib', '/usr/lib');
var o: TElfOptions; i, k: LongInt; triple, folder: string; y: PSymbol;
begin
  linkcore.start;
  defaults(o);
  unwinding := True;
  others := True;
  try
    parse(args, o);
    if stripped then others := False;
    { the usual folders come last; what is there for another processor is passed over }
    for k := 0 to 1 do
    begin
      triple := 'x86_64-linux-gnu';
      if k = 1 then triple := 'aarch64-linux-gnu';
      for i := 0 to High(USUAL) do
      begin
        folder := USUAL[i];
        if folder[Length(folder)] = '$' then folder := Copy(folder, 1, Length(folder) - 1) + triple
        else if k = 0 then Continue;
        addfolder(sysroot + folder);
      end;
    end;
    for i := 0 to High(o.needed) do
    begin
      y := findname(o.needed[i]);
      y^.strong := True;
    end;
    if not o.shared then findname(entry)^.strong := True;
    readall;
    if o.static and (Length(libraries) > 0) then fail('-static, but there are shared libraries');
    if not bad then linkprogram(o);
    Result := not bad;
  except
    on ELinker do Result := False;
  end;
  for i := 0 to High(outs) do Dispose(outs[i]);
  outs := nil;
  finish;
end;

end.

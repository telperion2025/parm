{ objfiles.pas - what ar, nm, size, strip and ld need to know of the files
  that programs are made of: object files (64-bit ELF), programs (our
  a.out) and archives, which hold several files.

  An archive is a line of its own, "!<arch>", and then for each file a head
  of 60 letters and the file, filled up to an even length. A name that is
  too long for the head stands before the file, as in BSD; those of GNU's
  ar, in a file of their own, are understood, too.

  Copyright (c) 2026 Andrew Christison. MIT licence (see LICENSE). }
unit objfiles;

{$mode objfpc}{$H+}{$R-}{$Q-}

interface

const
  ARMAG = '!<arch>'#10;
  AOUT_MAGIC = $34364947;

type
  TObjSymbol = record
    value, size: QWord;
    letter: Char;               { as nm shows it: T code, D data, B zeros, R constants, U undefined ... }
    name: string;
  end;
  TObjFile = record
    what: string;               { 'object file' or 'program' }
    text, data, bss, extra: Int64;      { extra: what is there for a debugger }
    symbols: array of TObjSymbol;
  end;

  TMember = record
    name: string;
    time: Int64;
    uid, gid, mode: LongInt;
    from, size: Int64;          { in the archive: s[from + 1] is its first byte }
    head: Int64;                { where its head is }
  end;

{ False if s is neither an object file nor a program }
function readobject(const s: string; out o: TObjFile): Boolean;
{ the file whose head is at; at goes on to the next. False at the end or
  when that is no archive }
function nextmember(const s: string; var at: Int64; out m: TMember): Boolean;
{ a head for that file, with the name behind it if that is long }
function memberhead(const m: TMember): string;

implementation

uses Strings;

type
  PHead = ^THead;
  THead = packed record
    ident: array[0..15] of Byte;
    kind, machine: Word;
    version: LongWord;
    entry, phoff, shoff: QWord;
    flags: LongWord;
    ehsize, phentsize, phnum, shentsize, shnum, shstrndx: Word;
  end;
  PSect = ^TSect;
  TSect = packed record
    name, kind: LongWord;
    flags, addr, offset, size: QWord;
    link, info: LongWord;
    align, entsize: QWord;
  end;
  PSym = ^TSym;
  TSym = packed record
    name: LongWord;
    info, other: Byte;
    section: Word;
    value, size: QWord;
  end;

function readelf(const s: string; out o: TObjFile): Boolean;
var h: PHead; sect: PSect; sym: PSym; i, k, n: LongInt; names: PChar; c: Char; f: QWord; last: Int64;
begin
  Result := False;
  h := @s[1];
  last := Length(s);
  if (Length(s) < SizeOf(THead)) or (h^.ident[4] <> 2) or (h^.shentsize <> SizeOf(TSect)) or (h^.shoff > QWord(last)) or
    (Int64(h^.shoff) + h^.shnum * SizeOf(TSect) > last) then Exit;
  sect := @s[h^.shoff + 1];
  o.what := 'object file';
  for i := 0 to h^.shnum - 1 do
  begin
    f := sect[i].flags;
    if f and 2 = 0 then
    begin
      if (sect[i].kind = 1) and (f and $30 = 0) then Inc(o.extra, sect[i].size);
      Continue;
    end;
    if sect[i].kind = 8 then Inc(o.bss, sect[i].size)
    else if f and 1 <> 0 then Inc(o.data, sect[i].size)
    else Inc(o.text, sect[i].size);
  end;
  for i := 0 to h^.shnum - 1 do
    if (sect[i].kind = 2) and (sect[i].link < h^.shnum) and (Int64(sect[i].offset + sect[i].size) <= last) then
    begin
      sym := @s[sect[i].offset + 1];
      names := @s[sect[sect[i].link].offset + 1];
      n := sect[i].size div SizeOf(TSym);
      for k := 1 to n - 1 do
      begin
        { sections and files are no names of somebody's }
        if (sym[k].info and 15 in [3, 4]) or (sect[sect[i].link].offset + sym[k].name >= QWord(last)) then Continue;
        case sym[k].section of
          0: c := 'U';
          $FFF1: c := 'A';
          $FFF2: c := 'C';
        else
          c := '?';
          if sym[k].section < h^.shnum then
          begin
            f := sect[sym[k].section].flags;
            if f and 4 <> 0 then c := 'T'
            else if sect[sym[k].section].kind = 8 then c := 'B'
            else if f and 1 <> 0 then c := 'D'
            else if f and 2 <> 0 then c := 'R'
            else c := 'N';
          end;
        end;
        if sym[k].info shr 4 = 2 then begin if c = 'U' then c := 'w' else c := 'W'; end
        else if sym[k].info shr 4 = 0 then c := Chr(Ord(c) or 32);
        SetLength(o.symbols, Length(o.symbols) + 1);
        with o.symbols[High(o.symbols)] do
        begin
          name := StrPas(names + sym[k].name);
          value := sym[k].value;
          size := sym[k].size;
          letter := c;
        end;
      end;
    end;
  Result := True;
end;

function readprogram(const s: string; out o: TObjFile): Boolean;
var h: array[0..7] of LongWord; parts: array[0..3] of LongWord; at, stop: Int64; a: LongWord;
begin
  Move(s[1], h, SizeOf(h));
  Result := Int64(SizeOf(h)) + h[1] + h[2] <= Length(s);
  o.what := 'program';
  o.text := h[1];
  o.data := h[2];
  o.bss := h[3];
  o.extra := h[7];
  if not Result or (h[7] < SizeOf(parts)) then Exit;
  at := SizeOf(h) + Int64(h[1]) + h[2] + 1;
  if at + h[7] - 1 > Length(s) then Exit;
  Move(s[at], parts, SizeOf(parts));
  at := at + SizeOf(parts) + parts[0] + parts[1] + parts[2];
  stop := at + parts[3];
  if stop - 1 > Length(s) then Exit;
  while at + 5 <= stop do
  begin
    Move(s[at], a, 4);
    SetLength(o.symbols, Length(o.symbols) + 1);
    with o.symbols[High(o.symbols)] do
    begin
      name := StrPas(PChar(@s[at + 4]));
      value := a;
      if a >= $50000000 + h[2] then letter := 'B' else if a >= $50000000 then letter := 'D' else if a >= $40000000 then letter := 'T' else letter := 'A';
      Inc(at, 5 + Length(name));
    end;
  end;
end;

function readobject(const s: string; out o: TObjFile): Boolean;
begin
  o.what := '';
  o.text := 0;
  o.data := 0;
  o.bss := 0;
  o.extra := 0;
  o.symbols := nil;
  if (Length(s) >= 32) and (PLongWord(@s[1])^ = AOUT_MAGIC) then Exit(readprogram(s, o));
  Result := (Copy(s, 1, 4) = #$7F'ELF') and readelf(s, o);
end;

{ ---- archives ---- }

function field(const s: string; at: Int64; len, base: LongInt): Int64;
var i: Int64;
begin
  Result := 0;
  for i := at to at + len - 1 do if s[i] in ['0'..'9'] then Result := Result * base + Ord(s[i]) - 48;
end;

function nextmember(const s: string; var at: Int64; out m: TMember): Boolean;
var n, k, i: Int64; other: TMember;
begin
  Result := False;
  m.name := '';
  if at = 0 then
  begin
    if Copy(s, 1, 8) <> ARMAG then Exit;
    at := 8;
  end;
  if (at + 60 > Length(s)) or (s[at + 59] <> '`') then Exit;
  m.head := at;
  m.name := Copy(s, at + 1, 16);
  while (m.name <> '') and (m.name[Length(m.name)] = ' ') do SetLength(m.name, Length(m.name) - 1);
  m.time := field(s, at + 17, 12, 10);
  m.uid := field(s, at + 29, 6, 10);
  m.gid := field(s, at + 35, 6, 10);
  m.mode := field(s, at + 41, 8, 8);
  m.size := field(s, at + 49, 10, 10);
  m.from := at + 60;
  at := m.from + m.size;
  if Odd(at) then Inc(at);
  if m.from + m.size > Length(s) then Exit;
  if Copy(m.name, 1, 3) = '#1/' then
  begin
    { BSD's long names }
    n := field(m.name, 4, Length(m.name) - 3, 10);
    if n > m.size then Exit;
    m.name := StrPas(PChar(Copy(s, m.from + 1, n) + #0));
    Inc(m.from, n);
    Dec(m.size, n);
  end
  else if (m.name = '/') or (m.name = '//') or (m.name = '__.SYMDEF') then
    { a table of GNU's or BSD's: nobody's file }
    Exit(nextmember(s, at, m))
  else if (Length(m.name) > 1) and (m.name[1] = '/') then
  begin
    { GNU's stand in a file // at the beginning }
    n := field(m.name, 2, Length(m.name) - 1, 10);
    k := 8;
    m.name := '?';
    while k + 60 <= Length(s) do
    begin
      other.size := field(s, k + 49, 10, 10);
      if Copy(s, k + 1, 3) = '// ' then
      begin
        i := k + 61 + n;
        m.name := '';
        while (i <= Length(s)) and not (s[i] in ['/', #10]) do begin m.name := m.name + s[i]; Inc(i); end;
        Break;
      end;
      Inc(k, 60 + other.size + other.size and 1);
    end;
  end
  else if (Length(m.name) > 1) and (m.name[Length(m.name)] = '/') then SetLength(m.name, Length(m.name) - 1);
  Result := True;
end;

function memberhead(const m: TMember): string;
var long: string; k: LongInt;

  function put(n: Int64; base, len: LongInt): string;
  begin
    put := '';
    repeat put := Chr(48 + n mod base) + put; n := n div base; until n = 0;
    while Length(put) < len do put := put + ' ';
  end;

begin
  long := '';
  Result := m.name;
  if (Length(m.name) > 15) or (Pos(' ', m.name) > 0) then
  begin
    long := m.name;
    { zeros so that the file begins at a multiple of 8 }
    k := (8 - (Length(long) + 60 + 8) and 7) and 7;
    while k > 0 do begin long := long + #0; Dec(k); end;
    Result := '#1/' + put(Length(long), 10, 1);
  end;
  while Length(Result) < 16 do Result := Result + ' ';
  Result := Result + put(m.time, 10, 12) + put(m.uid, 10, 6) + put(m.gid, 10, 6) + put(m.mode, 8, 8) + put(m.size + Length(long), 10, 10) + '`'#10 + long;
end;

end.

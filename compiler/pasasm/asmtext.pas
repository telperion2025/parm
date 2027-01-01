{ asmtext.pas - what the assemblers for both processors share: reading the
  text, its labels, expressions and directives. asmarm and asmintel know
  the instructions, and objfile makes the object file of it all.

  It takes the GNU assembler's notation, and for macOS Apple's, which has
  other directives and names for sections. The text is read once.

  Copyright (c) 2026 Andrew Christison. MIT licence (see LICENSE). }
unit asmtext;

{$mode objfpc}{$H+}{$R-}{$Q-}

interface

uses objfile;

const
  EM_X86_64 = objfile.EM_X86_64; EM_AARCH64 = objfile.EM_AARCH64;

  LETTERS = ['A'..'Z', 'a'..'z', '_', '.', '$', '0'..'9', #128..#255];

type
  PSection = objfile.PSection;
  PSymbol = objfile.PSymbol;
  TExpression = objfile.TExpression;

  { what a processor's own unit fills in }
  TProcessor = record
    machine: LongInt;                   { its number in ELF }
    wordsize: LongInt;                  { of .word }
    aligninbytes: Boolean;              { .align 8, not .align 3 }
    hash: Boolean;                      { # begins a comment anywhere }
    semicolon: Boolean;                 { ; begins one, too, and not a statement }
    { relocations: to 1, 2, 4 and 8 bytes, and relative to where they stand }
    absolute8, absolute16, absolute32, absolute64, relative32, relative64: LongInt;
    { translate the instruction m; p is behind its name }
    instruction: procedure(const m: ShortString);
    { and the directive d, if it is one of the processor's own; or nil }
    directive: function(const d: ShortString): Boolean;
    { n bytes that do nothing }
    idle: procedure(n: LongInt);
    { put the distance d in an instruction; False if a fixup of this kind
      is not of that sort }
    distance: function(kind: LongInt; at: PByte; d: Int64): Boolean;
    { what comes behind the last line, or nil }
    finish: procedure;
  end;

var
  processor: TProcessor;
  target: TFormat = ELF;                { what kind of file it is to be }
  minimum: LongInt = $000B0000;         { and for which macOS, as $000B0000 for 11.0 }
  obj: TObjectFile;                     { the file }
  p: PChar;                             { where we are in the text }
  errors: LongInt = 0;
  patience: LongInt = 50;               { how many of them until it gives up }

procedure error(const s: string);

{ ---- where things go ---- }
{ the section where what comes goes }
function current: PSection; inline;
procedure emit(v: Int64; n: LongInt);
{ n bytes with this value }
procedure space(n: Int64; value: Byte);
procedure align(n: LongInt);
{ a symbol for this very place }
function here: PSymbol;
{ note that value is to be put in here, at some bytes from here on }
procedure fix(kind: LongInt; const value: TExpression; ahead: LongInt = 0);

{ ---- reading ---- }
procedure blanks;
{ of the statement }
function ending: Boolean;
function accept(c: Char): Boolean;
procedure expect(c: Char);
{ the word that comes next, in small letters; it is not skipped }
function lowered: ShortString;
{ and skip to the end of the statement }
procedure rest;
procedure expression(out e: TExpression);
{ make a number of e now if that can be done }
procedure settle(var e: TExpression);
function isnumber(const e: TExpression): Boolean;
function constant: Int64;

{ translate the file source to the object file output; it returns how many
  errors there were }
function assemble(const source, output: string): LongInt;

implementation

uses {$ifdef unix} BaseUnix, {$endif} Strings;

type
  { .macro }
  TMacro = record
    name, body: string;
    params, defaults: array of string;
  end;

var
  counts: array[0..99] of LongInt;      { of the labels that are numbers }
  macros: array of TMacro;
  expansions: LongInt = 0;
  sourcename: string;
  line: LongInt = 0;
  depth: LongInt = 0;                   { in macros }
  dots: LongInt = 0;

procedure error(const s: string);
begin
  WriteLn(StdErr, sourcename, ':', line, ': Error: ', s);
  Inc(errors);
  if errors > patience then Halt(1);
end;

procedure complaint(const s: string; at: LongInt);
var back: LongInt;
begin
  back := line;
  line := at;
  error(s);
  line := back;
end;

{ ---- where things go ---- }

function current: PSection; inline;
begin
  Result := obj.current;
end;

procedure emit(v: Int64; n: LongInt);
begin
  obj.emit(v, n);
end;

procedure space(n: Int64; value: Byte);
begin
  obj.space(n, value);
end;

procedure align(n: LongInt);
begin
  obj.align(n);
end;

procedure fix(kind: LongInt; const value: TExpression; ahead: LongInt);
begin
  obj.line := line;
  obj.fix(kind, value, ahead);
end;

procedure settle(var e: TExpression);
begin
  obj.settle(e);
end;

function isnumber(const e: TExpression): Boolean;
begin
  Result := objfile.isnumber(e);
end;

function lookup(const s: string): PSymbol;
begin
  Result := obj.lookup(s);
end;

procedure define(y: PSymbol);
begin
  obj.line := line;
  obj.define(y);
end;

const
  { what the names of labels begin with that only the assembler sees }
  LOCAL_: array[TFormat] of string[2] = ('.L', 'L');

{ labels that are numbers: 1b is the last 1 before here, 1f the next }
function numbered(n, count: LongInt): PSymbol;
var a, b: string;
begin
  Str(n, a);
  Str(count, b);
  Result := lookup(LOCAL_[target] + a + '~' + b);
end;

{ a symbol for this very place }
function here: PSymbol;
var a: string;
begin
  Inc(dots);
  Str(dots, a);
  Result := lookup(LOCAL_[target] + '~' + a);
  define(Result);
end;
{ ---- reading ---- }

{ to the next word; a comment within the line counts as a blank }
procedure blanks;
begin
  repeat
    while p^ in [' ', #9, #13] do Inc(p);
    if (p^ <> '/') or (p[1] <> '*') then Exit;
    Inc(p, 2);
    while (p^ <> #0) and ((p^ <> '*') or (p[1] <> '/')) do
    begin
      if (p^ = #10) and (depth = 0) then Inc(line);
      Inc(p);
    end;
    if p^ <> #0 then Inc(p, 2);
  until False;
end;

{ does a comment to the end of the line begin here? }
function comment: Boolean;
begin
  Result := ((p^ = '/') and (p[1] = '/')) or ((p^ = '#') and processor.hash) or ((p^ = ';') and processor.semicolon);
end;

function ending: Boolean;
begin
  blanks;
  { Apple has %% where others have a semicolon }
  Result := (p^ in [#0, #10, ';']) or (p^ = '%') and (p[1] = '%') and (target = MACHO) or comment;
end;

function accept(c: Char): Boolean;
begin
  blanks;
  Result := p^ = c;
  if Result then Inc(p);
end;

procedure expect(c: Char);
begin
  if not accept(c) then error('a ' + c + ' is expected');
end;

{ a name as it stands, perhaps in quotes }
procedure word_(out start: PChar; out len: LongInt);
begin
  blanks;
  if p^ = '"' then
  begin
    Inc(p);
    start := p;
    while not (p^ in ['"', #0, #10]) do Inc(p);
    len := p - start;
    if p^ = '"' then Inc(p);
    Exit;
  end;
  start := p;
  while p^ in LETTERS do Inc(p);
  len := p - start;
end;

function name_: string;
var s: PChar; n: LongInt;
begin
  word_(s, n);
  SetString(Result, s, n);
end;

function symbol_: PSymbol;
var s: PChar; n: LongInt;
begin
  word_(s, n);
  if n = 0 then
  begin
    error('a name is expected');
    n := 1;
  end;
  Result := obj.lookup(s, n);
end;

function digits: Int64;
var base, d: LongInt; q: QWord;
begin
  base := 10;
  q := 0;
  if (p^ = '0') and (p[1] in ['x', 'X']) then begin base := 16; Inc(p, 2); end
  else if (p^ = '0') and (p[1] in ['0'..'7']) then base := 8;
  repeat
    case p^ of
      '0'..'9': d := Ord(p^) - 48;
      'a'..'f': d := Ord(p^) - 87;
      'A'..'F': d := Ord(p^) - 55;
    else d := 99;
    end;
    if d >= base then Break;
    q := q * QWord(base) + QWord(d);
    Inc(p);
  until False;
  Result := Int64(q);
end;

{ something that is added: a number, a symbol, or more in brackets }
function lowered: ShortString;
var q: PChar;
begin
  Result := '';
  q := p;
  while (q^ in LETTERS) and (Length(Result) < 40) do
  begin
    Result := Result + LowerCase(q^);
    Inc(q);
  end;
end;

procedure skiptext;
begin
  Inc(p);
  while not (p^ in ['"', #0, #10]) do
  begin
    if (p^ = '\') and (p[1] >= ' ') then Inc(p);
    Inc(p);
  end;
  if p^ = '"' then Inc(p);
end;

procedure rest;
begin
  while not ending do
    if p^ = '"' then skiptext else Inc(p);
  if comment then
    while not (p^ in [#0, #10]) do Inc(p);
end;

{ ---- expressions ---- }

{ a - b, or with other signs a + b }
procedure join(var a: TExpression; b: TExpression; subtract: Boolean);
var y: PSymbol;
begin
  if subtract then
  begin
    y := b.symbol;
    b.symbol := b.minus;
    b.minus := y;
    b.add := -b.add;
  end;
  if ((a.symbol <> nil) and (b.symbol <> nil)) or ((a.minus <> nil) and (b.minus <> nil)) then
    error('this is too hard to work out');
  if b.symbol <> nil then a.symbol := b.symbol;
  if b.minus <> nil then a.minus := b.minus;
  a.fixed := a.fixed or b.fixed;
  Inc(a.add, b.add);
  settle(a);
end;

{ a number, a symbol, or more in brackets, perhaps with a sign }
procedure term(out e: TExpression);
var y: PSymbol; n: LongInt; q: PChar; b: TExpression;
begin
  FillChar(e, SizeOf(e), 0);
  blanks;
  y := nil;
  case p^ of
    '-': begin Inc(p); term(b); join(e, b, True); Exit; end;
    '+': begin Inc(p); term(e); Exit; end;
    '~', '!':
      begin
        q := p;
        Inc(p);
        term(e);
        if not isnumber(e) then error('a number is expected');
        if q^ = '~' then e.add := not e.add else e.add := Ord(e.add = 0);
        Exit;
      end;
    '(':
      begin
        Inc(p);
        expression(e);
        expect(')');
        Exit;
      end;
    '0'..'9':
      begin
        q := p;
        while q^ in ['0'..'9'] do Inc(q);
        if not (q^ in ['b', 'f']) or (q[1] in LETTERS) or (q - p > 2) then
        begin
          e.add := digits;
          Exit;
        end;
        n := digits;
        if q^ = 'b' then y := numbered(n, counts[n]) else y := numbered(n, counts[n] + 1);
        p := q + 1;
      end;
    '''':
      begin
        e.add := Ord(p[1]);
        Inc(p, 2);
        if p^ = '''' then Inc(p);
        Exit;
      end;
  else
    if (p^ = '.') and not (p[1] in LETTERS) then
    begin
      Inc(p);
      y := here;
    end
    else if (p^ in LETTERS) or (p^ = '"') then y := symbol_
    else
    begin
      error('a value is expected');
      rest;
      Exit;
    end;
  end;
  { a symbol that .set made a number, or one that stands for another }
  if y^.defined and (y^.section = nil) and ((target <> MACHO) or y^.temporary or (y^.alias = nil) or (y^.minus <> nil)) then
  begin
    e.symbol := y^.alias;
    e.minus := y^.minus;
    e.fixed := y^.minus <> nil;
    e.add := y^.value;
  end
  else e.symbol := y;
end;

{ which operator is this, and how strongly does it bind? }
{ Apple's assembler has an order of its own }
function operator_(out strength, len: LongInt): Char;
begin
  blanks;
  Result := p^;
  len := 1;
  strength := 0;
  case p^ of
    '*': strength := 6;
    '/': if not comment then strength := 6;
    '%': if not (p[1] in ['a'..'z', '%']) then strength := 6;
    '|':
      if p[1] = '|' then begin Result := 'o'; strength := 1; len := 2; end
      else strength := 5;
    '&':
      if p[1] = '&' then begin Result := 'a'; strength := 2; len := 2; end
      else strength := 5;
    '^': strength := 5;
    '+', '-': strength := 4;
    '=': if p[1] = '=' then begin strength := 3; len := 2; end;
    '!': if p[1] = '=' then begin Result := '#'; strength := 3; len := 2; end;
    '<', '>':
      begin
        strength := 3;
        if p[1] = p^ then begin strength := 6; len := 2; if p^ = '<' then Result := 'l' else Result := 'r'; end
        else if (p^ = '<') and (p[1] = '>') then begin len := 2; Result := '#'; end
        else if p[1] = '=' then begin len := 2; if p^ = '<' then Result := '{' else Result := '}'; end;
      end;
  end;
  if target = MACHO then
    case Result of
      'o', 'a': strength := 1;
      '|', '&', '^': if strength > 0 then strength := 2;
      'l', 'r': strength := 4;
      '+', '-': strength := 5;
    end;
end;

{ terms with operators between them that bind at least so strongly }
procedure operation(least: LongInt; out e: TExpression);
var c: Char; strength, len: LongInt; b: TExpression;
begin
  term(e);
  repeat
    c := operator_(strength, len);
    if (strength = 0) or (strength < least) then Exit;
    Inc(p, len);
    operation(strength + 1, b);
    if c in ['+', '-'] then
    begin
      join(e, b, c = '-');
      Continue;
    end;
    if not isnumber(e) or not isnumber(b) then error('this is too hard to work out');
    if (c in ['/', '%']) and (b.add = 0) then begin error('this divides by 0'); b.add := 1; end;
    case c of
      '*': e.add := e.add * b.add;
      '/': e.add := e.add div b.add;
      '%': e.add := e.add mod b.add;
      'l': e.add := e.add shl b.add;
      'r': e.add := Int64(QWord(e.add) shr b.add);
      '|': e.add := e.add or b.add;
      '&': e.add := e.add and b.add;
      '^': e.add := e.add xor b.add;
      '=': e.add := -Ord(e.add = b.add);
      '#': e.add := -Ord(e.add <> b.add);
      '<': e.add := -Ord(e.add < b.add);
      '>': e.add := -Ord(e.add > b.add);
      '{': e.add := -Ord(e.add <= b.add);
      '}': e.add := -Ord(e.add >= b.add);
      'a': e.add := Ord((e.add <> 0) and (b.add <> 0));
      'o': e.add := Ord((e.add <> 0) or (b.add <> 0));
    end;
  until False;
end;

procedure expression(out e: TExpression);
begin
  operation(1, e);
end;

function constant: Int64;
var e: TExpression;
begin
  expression(e);
  if not isnumber(e) then error('a number is expected');
  Result := e.add;
end;

{ ---- directives ---- }

procedure run(text: PChar); forward;

procedure values(size: LongInt);
var e: TExpression;
begin
  repeat
    expression(e);
    if not isnumber(e) then
    begin
      case size of
        8: fix(processor.absolute64, e);
        4: fix(processor.absolute32, e);
        2: fix(processor.absolute16, e);
      else fix(processor.absolute8, e);
      end;
      emit(0, size);
    end
    else emit(e.add, size);
  until not accept(',');
end;

{ .float and .double }
procedure fractions(single_: Boolean);
var start: PChar; t: string; d: Double; code: LongInt; f: Single;
begin
  repeat
    blanks;
    start := p;
    while p^ in ['0'..'9', '+', '-', '.', 'e', 'E'] do Inc(p);
    SetString(t, start, p - start);
    Val(t, d, code);
    if code <> 0 then error('a number is expected');
    f := d;
    if single_ then emit(PLongInt(@f)^, 4) else emit(PInt64(@d)^, 8);
  until not accept(',');
end;

procedure leb128(signed: Boolean);
var e: TExpression;
begin
  repeat
    expression(e);
    obj.line := line;
    obj.leb(e, signed);
  until not accept(',');
end;

procedure strings_(closing: Boolean);
var n, i: LongInt;
begin
  repeat
    blanks;
    if p^ <> '"' then begin error('a string is expected'); Exit; end;
    Inc(p);
    while not (p^ in ['"', #0, #10]) do
    begin
      if p^ <> '\' then
      begin
        emit(Ord(p^), 1);
        Inc(p);
        Continue;
      end;
      Inc(p);
      case p^ of
        '0'..'7':
          begin
            n := 0;
            i := 0;
            while (i < 3) and (p^ in ['0'..'7']) do
            begin
              n := n * 8 + Ord(p^) - 48;
              Inc(p);
              Inc(i);
            end;
            emit(n and 255, 1);
            Continue;
          end;
        'n': emit(10, 1);
        't': emit(9, 1);
        'r': emit(13, 1);
        'b': emit(8, 1);
        'f': emit(12, 1);
        '\', '"', '''', '/': emit(Ord(p^), 1);
        'x', 'X':
          begin
            { as many digits as there are; the last two count }
            n := 0;
            i := 0;
            Inc(p);
            while p^ in ['0'..'9', 'a'..'f', 'A'..'F'] do
            begin
              n := (n shl 4) and 255;
              if p^ <= '9' then n := n or (Ord(p^) - 48) else n := n or ((Ord(p^) and 15) + 9);
              Inc(p);
              Inc(i);
            end;
            if i = 0 then error('digits are expected after \x');
            emit(n, 1);
            Continue;
          end;
      else error('unknown sign \' + p^ + ' in a string');
      end;
      Inc(p);
    end;
    if p^ = '"' then Inc(p) else error('the string does not end');
    if closing then emit(0, 1);
  until not accept(',');
end;

procedure sectionline;
var name, s: string; flags, kind, i: LongInt;
begin
  blanks;
  if p^ = '"' then name := name_
  else
  begin
    { a section may have characters in its name that a symbol may not }
    name := '';
    while not (p^ in [',', ' ', #9, #10, #13, #0]) do begin name := name + p^; Inc(p); end;
  end;
  flags := -1;
  kind := 0;
  if accept(',') then
  begin
    s := name_;
    flags := 0;
    for i := 1 to Length(s) do
      case s[i] of
        'a': flags := flags or SHF_ALLOC;
        'w': flags := flags or SHF_WRITE;
        'x': flags := flags or SHF_EXEC;
        'T': flags := flags or SHF_TLS;
        { the linker could keep only one of the same strings or numbers; it
          is right without that, too }
        'M', 'S': ;
      else error('the flag ' + s[i] + ' of a section is not possible here');
      end;
    if accept(',') then
    begin
      blanks;
      if p^ in ['@', '%'] then Inc(p);
      s := name_;
      case s of
        'progbits': kind := SHT_PROGBITS;
        'nobits': kind := SHT_NOBITS;
        'note': kind := SHT_NOTE;
        'init_array': kind := SHT_INIT_ARRAY;
        'fini_array': kind := SHT_FINI_ARRAY;
        'preinit_array': kind := SHT_PREINIT_ARRAY;
      else error('unknown type of section ' + s);
      end;
      while not ending do Inc(p);
    end;
  end;
  obj.enter(name, flags, kind);
end;

{ what is between commas or blanks }
function piece: string;
begin
  blanks;
  Result := '';
  while not (p^ in [',', '+', ' ', #9, #10, #13, #0]) and not comment do begin Result := Result + p^; Inc(p); end;
end;

{ ---- repetition, conditions and macros: whole lines at a time ---- }

procedure nextline;
begin
  while not (p^ in [#0, #10]) do Inc(p);
  if p^ = #10 then
  begin
    Inc(p);
    if depth = 0 then Inc(line);
  end;
end;

{ the lines from the next one on to the one with closing, which is skipped }
function body(const opening, closing: ShortString): string;
var start: PChar; nested: LongInt; s: ShortString;
begin
  nextline;
  start := p;
  nested := 0;
  while p^ <> #0 do
  begin
    blanks;
    s := lowered;
    if s = closing then
    begin
      if nested = 0 then
      begin
        SetString(Result, start, p - start);
        Inc(p, Length(s));
        Exit;
      end;
      Dec(nested);
    end
    else if (s = opening) or ((opening = '.rept') and (s = '.irp')) then Inc(nested);
    nextline;
  end;
  error('there is no ' + closing);
  Result := '';
end;

{ a condition did not hold, or its part is over: go on behind .else,
  .elseif or .endif }
procedure skipcondition(over: Boolean);
var nested: LongInt; s: ShortString;
begin
  nextline;
  nested := 0;
  while p^ <> #0 do
  begin
    blanks;
    s := lowered;
    if Copy(s, 1, 3) = '.if' then Inc(nested)
    else if s = '.endif' then
    begin
      if nested = 0 then begin Inc(p, 6); Exit; end;
      Dec(nested);
    end
    else if (nested = 0) and not over then
      if s = '.else' then begin Inc(p, 5); Exit; end
      else if s = '.elseif' then
      begin
        Inc(p, 7);
        if constant <> 0 then Exit;
      end;
    nextline;
  end;
  error('there is no .endif');
end;

procedure ifline(const d: ShortString);
var holds: Boolean; y: PSymbol;
begin
  case d of
    '.ifdef', '.ifndef':
      begin
        y := symbol_;
        holds := (y^.defined or y^.common) = (d = '.ifdef');
      end;
    '.ifeq': holds := constant = 0;
    '.ifgt': holds := constant > 0;
    '.ifge': holds := constant >= 0;
    '.iflt': holds := constant < 0;
    '.ifle': holds := constant <= 0;
  else holds := constant <> 0;          { .if and .ifne }
  end;
  if not holds then skipcondition(False);
end;

{ one of the values that are given to a macro }
function given: string;
var start: PChar; nested: LongInt;
begin
  blanks;
  if p^ = '"' then
  begin
    start := p;
    skiptext;
    SetString(Result, start + 1, p - start - 2);
    Exit;
  end;
  start := p;
  nested := 0;
  while not (p^ in [#0, #10, #13, ';']) and not comment and ((nested > 0) or not (p^ in [',', ' ', #9])) do
  begin
    if p^ = '(' then Inc(nested) else if p^ = ')' then Dec(nested);
    Inc(p);
  end;
  SetString(Result, start, p - start);
end;

{ text with every \name as its value }
function filled(const text: string; const names_, values_: array of string): string;
var i, k, start, len: LongInt; count: string; found: Boolean;
begin
  Result := '';
  Str(expansions, count);
  i := 1;
  start := 1;
  while i <= Length(text) do
  begin
    if text[i] <> '\' then begin Inc(i); Continue; end;
    Result := Result + Copy(text, start, i - start);
    len := 0;
    while (i + 1 + len <= Length(text)) and (text[i + 1 + len] in (LETTERS - ['.', '$'])) do Inc(len);
    found := True;
    if Copy(text, i + 1, 2) = '()' then len := 2
    else if Copy(text, i + 1, 1) = '@' then begin len := 1; Result := Result + count; end
    else
    begin
      found := False;
      for k := 0 to High(names_) do
        if names_[k] = Copy(text, i + 1, len) then
        begin
          Result := Result + values_[k];
          found := True;
        end;
    end;
    start := i;
    if found then start := i + 1 + len;
    Inc(i, 1 + len);
  end;
  Result := Result + Copy(text, start, Length(text));
end;

procedure macroline;
var m: TMacro; n: LongInt;
begin
  m.name := LowerCase(name_);
  m.params := nil;
  m.defaults := nil;
  accept(',');
  while not ending do
  begin
    n := Length(m.params);
    SetLength(m.params, n + 1);
    SetLength(m.defaults, n + 1);
    m.params[n] := name_;
    if m.params[n] = '' then begin error('a name is expected'); Exit; end;
    if accept('=') then m.defaults[n] := given;
    accept(',');
  end;
  m.body := body('.macro', '.endm');
  SetLength(macros, Length(macros) + 1);
  macros[High(macros)] := m;
end;

{ is m a macro? Then do what it says }
function expanded(const m: ShortString): Boolean;
var i, n: LongInt; values_: array of string; text: string;
begin
  for i := High(macros) downto 0 do
    if macros[i].name = m then
    begin
      values_ := Copy(macros[i].defaults);
      n := 0;
      while not ending do
      begin
        if n > High(values_) then begin error('more than ' + m + ' wants'); rest; Break; end;
        values_[n] := given;
        accept(',');
        Inc(n);
      end;
      text := filled(macros[i].body, macros[i].params, values_);
      Inc(expansions);
      run(PChar(text));
      Exit(True);
    end;
  Result := False;
end;

procedure repeated;
var n: Int64; text: string;
begin
  n := constant;
  text := body('.rept', '.endr');
  while n > 0 do begin run(PChar(text)); Dec(n); end;
end;

{ .irp name, value, value ... }
procedure foreach;
var name, text, each: string; list: array of string; i: LongInt;
begin
  name := name_;
  accept(',');
  list := nil;
  while not ending do
  begin
    SetLength(list, Length(list) + 1);
    list[High(list)] := given;
    accept(',');
  end;
  text := body('.rept', '.endr');
  for i := 0 to High(list) do
  begin
    each := filled(text, [name], [list[i]]);
    run(PChar(each));
  end;
end;

{ the whole file. Files of the RTL have names of at most 255 characters }
function contents(const name: string; out size: LongInt): PChar;
{$ifdef unix}
var f, n, got: LongInt; info: Stat;
begin
  f := fpOpen(name, O_RDONLY);
  if (f < 0) or (fpFStat(f, info) <> 0) then
  begin
    WriteLn(StdErr, 'as: cannot open ', name);
    Halt(1);
  end;
  size := info.st_size;
  GetMem(Result, size + 1);
  got := 0;
  repeat
    n := fpRead(f, Result + got, size - got);
    if n > 0 then Inc(got, n);
  until (n <= 0) or (got = size);
  size := got;
  Result[size] := #0;
  fpClose(f);
end;
{$else}
var f: File;
begin
  Assign(f, name);
  FileMode := 0;
  {$I-} Reset(f, 1); {$I+}
  if IOResult <> 0 then
  begin
    WriteLn(StdErr, 'as: cannot open ', name);
    Halt(1);
  end;
  size := FileSize(f);
  GetMem(Result, size + 1);
  BlockRead(f, Result^, size, size);
  Result[size] := #0;
  Close(f);
end;
{$endif}

procedure back(s: PSection);
begin
  if s = nil then begin error('there was no section before'); Exit; end;
  obj.previous := obj.current;
  obj.current := s;
end;

{ ---- what macOS has instead ---- }

{ 13, 2, 1 as $000D0201 }
function version: LongInt;
begin
  Result := LongInt(constant and $FFFF) shl 16;
  if accept(',') then Result := Result or LongInt(constant and 255) shl 8;
  if accept(',') then Result := Result or LongInt(constant and 255);
end;

{ False if it is a directive that both have }
function apple(const d: string): Boolean;
var y: PSymbol; segment, name: string; n: Int64; size: LongInt;
begin
  Result := True;
  if d = '.section' then
  begin
    name := d + ' ';
    while not ending do begin name := name + p^; Inc(p); end;
    if not obj.directive(name) then error('this is no section: ' + name);
    Exit;
  end;
  if obj.directive(d) then Exit;
  case d of
    '.zerofill':
      begin
        segment := piece;
        expect(',');
        name := piece;
        if accept(',') then
        begin
          y := symbol_;
          expect(',');
          n := constant;
          size := 0;
          if accept(',') then size := constant;
          obj.line := line;
          obj.reserve(y, segment, name, n, 1 shl (size and 31));
        end;
      end;
    '.lcomm':
      begin
        y := symbol_;
        expect(',');
        n := constant;
        size := 0;
        if accept(',') then size := constant;
        obj.line := line;
        obj.reserve(y, '__DATA', '__bss', n, 1 shl (size and 31));
      end;
    '.private_extern':
      repeat y := symbol_; y^.global := True; y^.hidden := True; until not accept(',');
    '.weak_definition', '.weak_reference':
      repeat
        y := symbol_;
        y^.weak := True;
        if d = '.weak_reference' then y^.global := True;
      until not accept(',');
    '.no_dead_strip', '.reference', '.lazy_reference':
      repeat
        y := symbol_;
        y^.kept := True;
        y^.used := True;
        if d = '.lazy_reference' then y^.description := 1;
      until not accept(',');
    '.desc':
      begin
        y := symbol_;
        expect(',');
        y^.description := constant and $FFFF;
        y^.used := True;
      end;
    '.build_version':
      begin
        name := LowerCase(piece);
        expect(',');
        size := High(PLATFORMS);
        while (size >= 0) and (PLATFORMS[size].name <> name) do Dec(size);
        if size < 0 then error('unknown platform ' + name) else obj.platform := PLATFORMS[size].number;
        obj.minimum := version;
        if lowered = 'sdk_version' then
        begin
          Inc(p, 11);
          obj.sdk := version;
        end;
      end;
    '.macosx_version_min', '.ios_version_min', '.tvos_version_min', '.watchos_version_min':
      begin
        case d of
          '.macosx_version_min': obj.platform := PLATFORM_MACOS;
          '.ios_version_min': obj.platform := PLATFORM_IOS;
          '.tvos_version_min': obj.platform := 3;
        else obj.platform := 4;
        end;
        obj.minimum := version;
        if lowered = 'sdk_version' then
        begin
          Inc(p, 11);
          obj.sdk := version;
        end;
      end;
    '.indirect_symbol': obj.indirect(symbol_);
    '.subsections_via_symbols': obj.subsections := True;
    '.data_region':
      begin
        name := piece;
        case name of
          '': obj.region(1);
          'jt8': obj.region(2);
          'jt16': obj.region(3);
          'jt32': obj.region(4);
        else error('unknown kind of data ' + name);
        end;
      end;
    '.end_data_region': obj.endregion;
    '.linker_option', '.loh': rest;
  else Result := False;
  end;
end;

{ make y what comes; reminding: with .set, not = }
procedure assignment(y: PSymbol; reminding: Boolean);
var e: TExpression;
begin
  expression(e);
  obj.line := line;
  obj.assign(y, e);
  { Apple's assembler keeps what is no other name for a symbol }
  if (target = MACHO) and reminding and ((e.symbol = nil) or (e.minus <> nil) or (e.add <> 0)) then y^.kept := True;
end;

{ how far, with what, and at most how much; the last two need not be there }
procedure alignment(inbytes: Boolean);
var n, fill, most: LongInt;
begin
  n := constant;
  if not inbytes then n := 1 shl (n and 31);
  fill := -1;
  most := 0;
  if accept(',') then
  begin
    blanks;
    if p^ <> ',' then fill := constant and 255;
    if accept(',') then most := constant;
  end;
  obj.align(n, fill, most);
end;

procedure directive(const d: string);
var y: PSymbol; e: TExpression; size: LongInt; n, v: Int64; text: PChar;
begin
  if (target = MACHO) and apple(d) then Exit;
  case d of
    '.section': sectionline;
    '.text', '.data', '.bss': obj.enter(d, -1, 0);
    '.previous': back(obj.previous);
    '.byte': values(1);
    '.short', '.hword', '.2byte', '.half': values(2);
    '.word': values(processor.wordsize);
    '.long', '.int', '.4byte': values(4);
    '.quad', '.xword', '.8byte': values(8);
    '.float', '.single': fractions(True);
    '.double': fractions(False);
    '.ascii': strings_(False);
    '.asciz', '.string': strings_(True);
    '.uleb128': leb128(False);
    '.sleb128': leb128(True);
    '.zero', '.skip', '.space':
      begin
        n := constant;
        v := 0;
        if accept(',') then v := constant;
        space(n, v);
      end;
    '.fill':
      begin
        n := constant;
        size := 1;
        v := 0;
        if accept(',') then size := constant;
        if accept(',') then v := constant;
        if size < 0 then error('a size cannot be negative');
        { as others do: at most 8 bytes, of which only 4 hold the number }
        if size > 8 then size := 8;
        while n > 0 do
        begin
          if size > 4 then begin emit(v and $FFFFFFFF, 4); emit(0, size - 4); end
          else emit(v, size);
          Dec(n);
        end;
      end;
    '.balign': alignment(True);
    '.p2align': alignment(False);
    '.align': alignment(processor.aligninbytes);
    '.org': space(constant - current^.size, 0);
    '.if', '.ifne', '.ifeq', '.ifgt', '.ifge', '.iflt', '.ifle', '.ifdef', '.ifndef': ifline(d);
    '.else', '.elseif': skipcondition(True);
    '.endif': ;
    '.rept': repeated;
    '.irp': foreach;
    '.macro': macroline;
    '.include':
      begin
        text := contents(name_, size);
        run(text);
        FreeMem(text);
      end;
    '.incbin':
      begin
        text := contents(name_, size);
        obj.bytes(text^, size);
        FreeMem(text);
      end;
    '.globl', '.global':
      repeat symbol_^.global := True; until not accept(',');
    '.weak':
      repeat y := symbol_; y^.global := True; y^.weak := True; until not accept(',');
    '.hidden', '.internal':
      repeat symbol_^.hidden := True; until not accept(',');
    '.local':
      repeat
        y := symbol_;
        y^.global := False;
        y^.secret := True;
        { one that .comm has already asked for }
        if y^.common then
        begin
          y^.common := False;
          obj.line := line;
          obj.reserve(y, '__DATA', '.bss', y^.size, y^.value);
        end;
      until not accept(',');
    '.type':
      begin
        y := symbol_;
        expect(',');
        blanks;
        if p^ in ['@', '%', '#'] then Inc(p);
        case name_ of
          'function': y^.kind := 2;
          'object': y^.kind := 1;
        end;
      end;
    '.size':
      begin
        y := symbol_;
        expect(',');
        expression(e);
        if isnumber(e) then y^.size := e.add;
      end;
    '.set', '.equ':
      begin
        y := symbol_;
        expect(',');
        assignment(y, True);
      end;
    '.comm', '.lcomm':
      begin
        y := symbol_;
        expect(',');
        n := constant;
        size := 8;
        if target = MACHO then size := 0;
        if accept(',') then size := constant;
        if target = MACHO then size := 1 shl (size and 31);
        if (d = '.comm') and not y^.secret then
        begin
          y^.global := True;
          y^.common := True;
          y^.kind := 1;
          y^.value := size;
          y^.size := n;
        end
        else
        begin
          obj.line := line;
          obj.reserve(y, '__DATA', '.bss', n, size);
          y^.kind := 1;
          y^.size := n;
        end;
      end;
    '.file', '.ident', '.loc', '.arch', '.arch_extension', '.cpu',
    '.end', '.ltorg', '.pool', '.title': rest;
  else
    if (processor.directive <> nil) and processor.directive(d) then Exit;
    if Pos('.cfi_', d) = 1 then rest
    else begin error('unknown directive ' + d); rest; end;
  end;
end;

{ ---- the lines ---- }

procedure statement;
var y: PSymbol; start, q: PChar; len, n: LongInt; m: ShortString;
begin
  repeat
    if ending then begin rest; Exit; end;
    if p^ = '#' then                    { on ARM, too, at the start of a line }
    begin
      while not (p^ in [#0, #10]) do Inc(p);
      Exit;
    end;
    { a label? }
    q := p;
    word_(start, len);
    if len = 0 then begin error('this is not understood'); rest; Exit; end;
    blanks;
    if p^ <> ':' then Break;
    Inc(p);
    if start^ in ['0'..'9'] then
    begin
      n := Ord(start^) - 48;
      if (len = 2) and (start[1] in ['0'..'9']) then n := n * 10 + Ord(start[1]) - 48
      else if len > 1 then begin error('a label that is a number can have two digits'); n := 0; end;
      Inc(counts[n]);
      define(numbered(n, counts[n]));
    end
    else define(obj.lookup(start, len));
  until False;
  { name = value is .set }
  if (p^ = '=') and (p[1] <> '=') then
  begin
    p := q;
    y := symbol_;
    expect('=');
    assignment(y, False);
    if not ending then error('there is more on the line than expected');
    rest;
    Exit;
  end;
  p := q;
  m := lowered;
  Inc(p, Length(m));
  if not expanded(m) then
    if m[1] = '.' then directive(m) else processor.instruction(m);
  if not ending then error('there is more on the line than expected');
  rest;
end;

{ translate a text; one from within another, as of a macro, has no lines of
  its own }
procedure run(text: PChar);
var back: PChar;
begin
  back := p;
  Inc(depth);
  if depth > 100 then begin error('a macro that never ends'); Halt(1); end;
  p := text;
  while p^ <> #0 do
  begin
    statement;
    if p^ = #10 then
    begin
      if depth = 0 then Inc(line);
      Inc(p);
    end
    else if p^ = ';' then Inc(p)
    else if p^ = '%' then Inc(p, 2);
  end;
  Dec(depth);
  p := back;
end;

{ remove what cannot be used, but not /dev/null and the like }
procedure discard(const name: string);
{$ifdef unix}
var info: Stat;
begin
  if (fpStat(name, info) = 0) and fpS_ISREG(info.st_mode) then fpUnlink(name);
end;
{$else}
var f: File;
begin
  Assign(f, name);
  {$I-} Erase(f); {$I+}
  if IOResult <> 0 then ;
end;
{$endif}

function written(const name: string; const b: TBuffer): Boolean;
{$ifdef unix}
var f, n, done: LongInt;
begin
  f := fpOpen(name, O_WRONLY or O_CREAT or O_TRUNC, &666);
  if f < 0 then Exit(False);
  done := 0;
  repeat
    n := fpWrite(f, b.data[done], b.size - done);
    if n > 0 then Inc(done, n);
  until (n <= 0) or (done = b.size);
  Result := (fpClose(f) = 0) and (done = b.size);
end;
{$else}
var f: File;
begin
  Assign(f, name);
  FileMode := 2;
  {$I-}
  Rewrite(f, 1);
  if IOResult <> 0 then Exit(False);
  BlockWrite(f, b.data^, b.size);
  Result := IOResult = 0;
  Close(f);
  if IOResult <> 0 then Result := False;
  {$I+}
end;
{$endif}

function assemble(const source, output: string): LongInt;
var text: PChar; size: LongInt;
begin
  sourcename := source;
  text := contents(source, size);
  obj := TObjectFile.create(target, processor.machine);
  obj.complain := @complaint;
  obj.idle := processor.idle;
  obj.distance := processor.distance;
  obj.absolute8 := processor.absolute8;
  obj.absolute16 := processor.absolute16;
  obj.absolute32 := processor.absolute32;
  obj.absolute64 := processor.absolute64;
  obj.relative32 := processor.relative32;
  obj.relative64 := processor.relative64;
  obj.minimum := minimum;
  processor.semicolon := target = MACHO;
  directive('.text');
  line := 1;
  depth := -1;
  run(text);
  FreeMem(text);
  if processor.finish <> nil then processor.finish();
  if errors = 0 then obj.finish;
  if errors > 0 then discard(output)
  else if not written(output, obj.output) then
  begin
    { half a file is worse than none }
    discard(output);
    WriteLn(StdErr, 'as: cannot write ', output);
    Halt(1);
  end;
  Result := errors;
  obj.Free;
  obj := nil;
end;

end.

{ asmarm.pas - the instructions of 64-bit ARM as text: their operands are
  read here, and armcode knows what becomes of them. Places within a page
  can be written as GNU's assembler has them, :lo12:name, or as Apple's,
  name@PAGEOFF.
  Copyright (c) 2026 Andrew Christison. MIT licence (see LICENSE). }
unit asmarm;

{$mode objfpc}{$H+}{$R-}{$Q-}

interface

{ make asmtext an assembler for ARM }
procedure forarm;

implementation

uses asmtext, objfile, armcode;

type
  TLiteral = record
    section: PSection;
    offset: LongInt;            { of the instruction }
    value: TExpression;
  end;

var
  literals: array of TLiteral;
  op: array[0..MAXOPERANDS] of TOperand;
  values: array[0..MAXOPERANDS] of TExpression;
  ops: LongInt;
  literal: LongInt;             { the operand that is =value, or -1 }

{ ---- operands ---- }

{ a number at the end of a register's name, 0 to last; -1 if it is none }
function digits(const s: ShortString; from, last: LongInt): LongInt;
var i: LongInt;
begin
  Result := -1;
  if (Length(s) < from) or (Length(s) > from + 1) or (s[from] = '0') and (Length(s) > from) then Exit;
  Result := 0;
  for i := from to Length(s) do
  begin
    if not (s[i] in ['0'..'9']) then Exit(-1);
    Result := Result * 10 + Ord(s[i]) - 48;
  end;
  if Result > last then Result := -1;
end;

{ .4s, .s or .4b: how a vector is divided. False if that is not known }
function arrangement(const s: ShortString; var o: TOperand): Boolean;
var i: LongInt; t: ShortString;
begin
  Result := True;
  o.size := Pos(s[Length(s)], 'bhsdq') - 1;
  o.full := False;
  o.group := 0;
  if o.size < 0 then Exit(False);
  t := '';
  for i := 2 to Length(s) - 1 do t := t + s[i];
  if t = '' then begin o.group := -1; Exit; end;        { needs [n] }
  case s of
    '.16b', '.8h', '.4s', '.2d', '.1q': o.full := True;
    '.8b', '.4h', '.2s', '.1d': ;
    '.4b': o.group := 4;
    '.2h': begin o.group := 2; o.size := 5; end;
  else Result := False;
  end;
end;

{ is s a register? }
function register_(const s: ShortString; out o: TOperand): Boolean;
var n, dot: LongInt;
begin
  Result := True;
  clear(o);
  o.kind := oReg;
  o.bits := 64;
  o.reg := 31;
  case s of
    'sp': begin o.sp := True; Exit; end;
    'wsp': begin o.sp := True; o.bits := 32; Exit; end;
    'xzr': Exit;
    'wzr': begin o.bits := 32; Exit; end;
    'lr': begin o.reg := 30; Exit; end;
    'fp': begin o.reg := 29; Exit; end;
    '': Exit(False);
  end;
  if s[1] = 'v' then
  begin
    dot := Pos('.', s);
    if dot = 0 then Exit(False);
    n := digits(Copy(s, 1, dot - 1), 2, 31);
    if (n < 0) or not arrangement(Copy(s, dot, 255), o) then Exit(False);
    o.reg := n;
    o.kind := oVector;
    Exit;
  end;
  n := digits(s, 2, 31);
  if n < 0 then Exit(False);
  o.reg := n;
  case s[1] of
    'x': Exit;
    'w': begin o.bits := 32; Exit; end;
    'b': o.bits := 8;
    'h': o.bits := 16;
    's': o.bits := 32;
    'd': o.bits := 64;
    'q': o.bits := 128;
  else Exit(False);
  end;
  o.kind := oFloatReg;
end;

{ :lo12: before a name }
function before_: TModifier;
var s: ShortString;
begin
  Result := mNone;
  blanks;
  if p^ <> ':' then Exit;
  Inc(p);
  s := lowered;
  Inc(p, Length(s));
  if p^ = ':' then Inc(p);
  case s of
    'lo12': Result := mLo12;
    'got': Result := mGot;
    'got_lo12': Result := mGotLo12;
  else error('unknown modifier :' + s + ':');
  end;
end;

{ a number, or a symbol with what belongs to it }
procedure value(var o: TOperand; out e: TExpression);
var s: ShortString; more: TExpression;
begin
  o.modifier := before_;
  expression(e);
  if (p^ = '@') and (e.symbol <> nil) then
  begin
    Inc(p);
    s := lowered;
    Inc(p, Length(s));
    case s of
      'page': o.modifier := mPage;
      'pageoff': o.modifier := mLo12;
      'gotpage': o.modifier := mGot;
      'gotpageoff': o.modifier := mGotLo12;
      'tlvppage': o.modifier := mTlv;
      'tlvppageoff': o.modifier := mTlvLo12;
    else error('unknown modifier @' + s);
    end;
    if p^ in ['+', '-'] then
    begin
      expression(more);
      if not isnumber(more) then error('a number is expected');
      Inc(e.add, more.add);
    end;
  end;
  o.symbolic := not isnumber(e);
  o.number := e.add;
end;

{ an amount after a shift or extension: #n, or nothing }
procedure amount(var o: TOperand);
begin
  blanks;
  o.given := p^ in ['#', '0'..'9'];
  if p^ = '#' then Inc(p);
  if o.given then o.number := constant;
end;

{ where s stands in a list, or -1 }
function shiftname(const s: ShortString): LongInt;
begin
  for Result := 0 to High(SHIFTS) do if SHIFTS[Result] = s then Exit;
  Result := -1;
end;

function extendname(const s: ShortString): LongInt;
begin
  for Result := 0 to High(EXTENDS) do if EXTENDS[Result] = s then Exit;
  Result := -1;
end;

{ [n] behind a vector }
procedure lane(var o: TOperand);
begin
  if p^ <> '[' then
  begin
    if o.group = -1 then error('which item is meant, [n], is expected');
    Exit;
  end;
  Inc(p);
  if p^ = '#' then Inc(p);
  o.lane := constant;
  if (o.lane < 0) or (o.lane > 15) then begin error('there is no such item'); o.lane := 0; end;
  expect(']');
  if o.kind = oVector then
  begin
    if o.group = 0 then error('an item is written without how many there are: .s[1]');
    o.kind := oLane;
  end;
  if o.group = -1 then o.group := 0;
end;

{ [base, ...] }
procedure memory(var o: TOperand; out e: TExpression);
var s: ShortString; r: TOperand;
begin
  Inc(p);
  blanks;
  s := lowered;
  Inc(p, Length(s));
  if not register_(s, r) or (r.kind <> oReg) or (r.bits <> 64) or (r.reg = 31) and not r.sp then
    error('a 64-bit register is expected');
  o.kind := oMemory;
  o.reg := r.reg;
  if accept(',') then
  begin
    blanks;
    s := lowered;
    if register_(s, r) then
    begin
      Inc(p, Length(s));
      if (r.kind <> oReg) or r.sp then error('a general register is expected');
      o.index := r.reg;
      o.extend := 3;                            { lsl }
      if accept(',') then
      begin
        blanks;
        s := lowered;
        Inc(p, Length(s));
        if s <> 'lsl' then o.extend := extendname(s);
        if o.extend < 0 then begin error('''' + s + ''' is not expected here'); o.extend := 3; end;
        amount(o);
        if (s = 'lsl') and not o.given then error('how far to shift is expected');
      end;
      if (r.bits = 64) <> (o.extend and 3 = 3) then error('the register does not fit the extension');
    end
    else
    begin
      if p^ = '#' then Inc(p);
      value(o, e);
      o.given := True;
    end;
  end;
  expect(']');
  if accept('!') then o.before := True;
end;

{ registers in braces }
procedure list(var o: TOperand);
var s: ShortString; r: TOperand; n: LongInt;
begin
  Inc(p);
  n := 0;
  repeat
    blanks;
    s := lowered;
    Inc(p, Length(s));
    if not register_(s, r) or (r.kind <> oVector) then begin error('a vector register is expected'); Exit; end;
    if n = 0 then
    begin
      o := r;
      n := 1;
      if accept('-') then
      begin
        blanks;
        s := lowered;
        Inc(p, Length(s));
        if not register_(s, r) or (r.kind <> oVector) or (r.size <> o.size) or (r.full <> o.full) then error('a vector register is expected');
        n := (r.reg - o.reg) and 31 + 1;
        if n = 1 then error('from one register to the same is no list');
      end;
    end
    else
    begin
      if (r.reg <> (o.reg + n) and 31) or (r.size <> o.size) or (r.full <> o.full) then
        error('the registers of a list must follow each other');
      Inc(n);
    end;
  until not accept(',');
  expect('}');
  if n > 4 then begin error('at most 4 registers can be in a list'); n := 4; end;
  o.kind := oList;
  o.count := n;
  blanks;
  lane(o);
end;

{ 1.5 or 1e3, for the floating-point instructions; False if it is another number }
function fractional(var o: TOperand): Boolean;
var q: PChar; t: string; code: LongInt;
begin
  q := p;
  while q^ in ['0'..'9', '-', '+'] do Inc(q);
  Result := (q > p) and ((q^ = '.') and (q[1] in ['0'..'9']) or (q^ in ['e', 'E'])) and not (p[1] in ['x', 'X']);
  if not Result then Exit;
  while q^ in ['0'..'9', '-', '+', '.', 'e', 'E'] do Inc(q);
  SetString(t, p, q - p);
  Val(t, o.float, code);
  if code <> 0 then error(t + ' is not a number');
  p := q;
  o.kind := oFloat;
end;

procedure operand(var o: TOperand; out e: TExpression);
var s: ShortString; r: TOperand; code: LongInt;
begin
  blanks;
  clear(o);
  FillChar(e, SizeOf(e), 0);
  case p^ of
    '[': begin memory(o, e); Exit; end;
    '{': begin list(o); Exit; end;
    '=':
      begin
        Inc(p);
        literal := ops;
        o.kind := oSymbol;
        o.symbolic := True;
        expression(e);
        Exit;
      end;
    '#', '-', '0'..'9':
      begin
        if p^ = '#' then Inc(p);
        blanks;
        if fractional(o) then Exit;
        o.raw := (p^ = '0') and (p[1] in ['x', 'X']);
      end;
    'a'..'z', 'A'..'Z':
      begin
        s := lowered;
        if register_(s, r) then
        begin
          Inc(p, Length(s));
          o := r;
          if o.kind = oVector then lane(o);
          Exit;
        end;
        code := shiftname(s);
        if code >= 0 then
        begin
          Inc(p, 3);
          o.kind := oShift;
          o.reg := code;
          amount(o);
          if not o.given then error('how far to shift is expected');
          Exit;
        end;
        code := extendname(s);
        if code >= 0 then
        begin
          Inc(p, 4);
          o.kind := oExtend;
          o.reg := code;
          amount(o);
          Exit;
        end;
        { a condition, a system register or a symbol: the instruction knows }
        o.name := s;
      end;
  end;
  value(o, e);
  if not o.symbolic then o.kind := oNumber
  else if (o.name <> '') and (o.modifier = mNone) then o.kind := oName
  else o.kind := oSymbol;
end;

{ ---- instructions ---- }

procedure instruction(const m: ShortString);
var i, number: LongInt; code: TCode; why: ShortString; w: LongWord;
begin
  ops := 0;
  literal := -1;
  if (Length(m) > 2) and (m[1] = 'b') and (m[2] = '.') then
  begin
    number := mnemonic('b.');
    clear(op[0]);
    op[0].kind := oName;
    op[0].name := Copy(m, 3, 31);
    ops := 1;
  end
  else number := mnemonic(m);
  if number < 0 then begin error('unknown instruction ''' + m + ''''); rest; Exit; end;
  if not ending then
    repeat
      operand(op[ops], values[ops]);
      Inc(ops);
    until not accept(',') or (ops > High(op));
  for i := 0 to ops - 1 do
    if (op[i].kind = oMemory) and op[i].before and not op[i].given and (op[i].index < 0) and (m <> 'ldraa') and (m <> 'ldrab') then
      error('how far to go is expected before the ]');
  w := 0;
  if encode(number, @op, ops, code, why) then
  begin
    w := code.word;
    if (literal >= 0) and (op[0].kind <> oReg) then error('=value is only possible with a general register')
    else if (literal >= 0) and (code.fixup = R_LDPREL19) then
    begin
      { from a place at the end of the section, which holds the value }
      SetLength(literals, Length(literals) + 1);
      literals[High(literals)].section := obj.current;
      literals[High(literals)].offset := obj.current^.size;
      literals[High(literals)].value := values[literal];
    end
    else if literal >= 0 then error('=value is only possible with ldr')
    else if code.fixup <> 0 then fix(code.fixup, values[code.which]);
  end
  else error(why);
  obj.code(w);
end;

procedure placeliterals;
var i: LongInt; e: TExpression; at: PSymbol;
begin
  for i := 0 to High(literals) do
  begin
    obj.current := literals[i].section;
    { nobody comes by here, so no instructions that do nothing }
    space(-obj.current^.size and 7, 0);
    align(8);
    at := here;
    FillChar(e, SizeOf(e), 0);
    e.symbol := at;
    fix(R_LDPREL19, e, literals[i].offset - obj.current^.size);
    if literals[i].value.symbol <> nil then
    begin
      fix(R_ABS64, literals[i].value);
      emit(0, 8);
    end
    else emit(literals[i].value.add, 8);
  end;
end;

{ put a distance in an instruction }
function distance(kind: LongInt; at: PByte; d: Int64): Boolean;
var how: LongInt;
begin
  how := reach(kind, PLongWord(at), d);
  if how = 2 then obj.error('a branch is too long');
  Result := how <> 0;
end;

procedure idle(n: LongInt);
begin
  while (n and 3) <> 0 do begin emit(0, 1); Dec(n); end;
  while n > 0 do begin emit(NOP, 4); Dec(n, 4); end;
end;

procedure forarm;
begin
  FillChar(processor, SizeOf(processor), 0);
  processor.machine := EM_AARCH64;
  processor.wordsize := 4;
  processor.absolute8 := R_ABS16 + 1000;        { there is none; only this unit's own }
  processor.absolute16 := R_ABS16;
  processor.absolute32 := R_ABS32;
  processor.absolute64 := R_ABS64;
  processor.relative32 := R_PREL32;
  processor.relative64 := R_PREL64;
  processor.instruction := @instruction;
  processor.idle := @idle;
  processor.distance := @distance;
  processor.finish := @placeliterals;
end;

end.

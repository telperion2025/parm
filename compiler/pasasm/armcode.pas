{ armcode.pas - the instructions of 64-bit ARM: from a name and operands to
  the word the processor reads. It knows those for whole numbers, floating
  point, vectors, cryptography and the system, as of ARMv8.4.

  It reads no text and writes no file, so that an assembler (asmarm) and a
  compiler can both use it. What depends on a symbol comes back as the kind
  of a fixup, with the numbers that ELF has for them.

  Every name has one or more forms; the first that the operands fit is the
  one. A form is a procedure below, and what tells its instructions apart is
  the code that they have in common with nothing else.

  Copyright (c) 2026 Andrew Christison. MIT licence (see LICENSE). }
unit armcode;

{$mode objfpc}{$H+}{$R-}{$Q-}

interface

const
  { fixups, as ELF numbers them }
  R_ABS64 = 257; R_ABS32 = 258; R_ABS16 = 259;
  R_PREL64 = 260; R_PREL32 = 261; R_PREL16 = 262;
  R_LDPREL19 = 273; R_ADRPREL21 = 274; R_ADRPAGE21 = 275; R_ADDLO12 = 277;
  R_LDST8 = 278; R_TSTBR14 = 279; R_CONDBR19 = 280; R_JUMP26 = 282; R_CALL26 = 283;
  R_LDST16 = 284; R_LDST32 = 285; R_LDST64 = 286; R_LDST128 = 299;
  R_ADRGOTPAGE = 311; R_LDGOTLO12 = 312;
  { and two that only Mach-O has: the descriptor of a thread's variable }
  R_TLVPAGE = 9001; R_TLVLO12 = 9002;

type
  TOperandKind = (oNone, oReg, oFloatReg, oVector, oLane, oList, oNumber, oFloat, oSymbol,
    oMemory, oShift, oExtend, oName);
  TModifier = (mNone, mPage, mLo12, mGot, mGotLo12, mTlv, mTlvLo12);

  TOperand = record
    kind: TOperandKind;
    reg: LongInt;               { a register, the first of a list, the base of an address;
                                  the kind of a shift (SHIFTS) or extension (EXTENDS) }
    bits: LongInt;              { how wide the register is }
    sp: Boolean;                { register 31 is the stack pointer, not zero }
    size: LongInt;              { of a vector's items: 0 to 4 for b, h, s, d, q }
    full: Boolean;              { the vector fills all 128 bits }
    count: LongInt;             { of the registers in a list }
    lane: LongInt;              { which item, or -1: all }
    group: LongInt;             { .4b[1] and .2h[1]: so many together are an item, else 0 }
    number: Int64;              { a number, an address's offset, a shift's amount }
    given: Boolean;             { the amount was written, even if it is 0 }
    float: Double;
    raw: Boolean;               { the number was written as 0x..: for fmov it is then the bits }
    modifier: TModifier;
    symbolic: Boolean;          { number is not all: a symbol belongs to it }
    index, extend: LongInt;     { the register in an address, or -1 }
    before: Boolean;            { [x0, #8]! }
    name: string[31];           { a condition, a system register ... }
  end;
  POperand = ^TOperand;

  { what an instruction becomes }
  TCode = record
    word: LongWord;
    fixup: LongInt;             { 0: none }
    which: LongInt;             { the operand that the fixup is for }
  end;

const
  MAXOPERANDS = 6;
  CONDITIONS: array[0..17] of string[2] = ('eq', 'ne', 'hs', 'lo', 'mi', 'pl', 'vs', 'vc',
    'hi', 'ls', 'ge', 'lt', 'gt', 'le', 'al', 'nv', 'cs', 'cc');
  { msl is for vectors only }
  SHIFTS: array[0..4] of string[3] = ('lsl', 'lsr', 'asr', 'ror', 'msl');
  EXTENDS: array[0..7] of string[4] = ('uxtb', 'uxth', 'uxtw', 'uxtx', 'sxtb', 'sxth', 'sxtw', 'sxtx');
  NOP = $D503201F;

{ the number of an instruction's name, in small letters; -1 if there is none.
  Conditional branches are all 'b.', with the condition as first operand }
function mnemonic(const s: ShortString): LongInt;
{ translate; ops operands from op on. If they do not fit, it is False and
  why says what is wrong }
function encode(m: LongInt; op: POperand; ops: LongInt; out code: TCode; out why: ShortString): Boolean;
{ put the distance d in the instruction at at. That is possible for the
  kinds that are relative to the instruction; otherwise it is 0. 1: done,
  2: it is too far, or not a multiple of 4 }
function reach(kind: LongInt; at: PLongWord; d: Int64): LongInt;

procedure clear(out o: TOperand);

implementation

type
  TForm = (fNothing,
    { whole numbers }
    fAddSub, fCompare, fNegate, fLogic, fTest, fInvert, fThree, fTwo, fMultiply, fMultiply4,
    fLong, fLong4, fHigh, fShift, fBitfield, fExtract, fInsert, fClear, fExtend, fExtr, fReverse,
    fMoveWide, fMove, fSelect, fSet, fSelectOne, fCondCompare, fCrc,
    { branches, addresses }
    fBranch, fBranchIf, fBranchZero, fBranchBit, fBranchReg, fBranchSigned, fReturn, fAddress, fPage,
    { memory }
    fLoad, fSized, fPrefetch, fPair, fExclusive, fExclusiveSize, fExclusivePair, fAtomic, fAtomicStore, fSwap, fSwapPair, fLoadSigned,
    fRelease,
    { system }
    fPlain, fSync, fTarget, fRestrict, fSystem, fSystemLoad, fFlags, fFlagsRotate, fNumber16, fHint, fBarrier, fClearEx, fFromSystem, fToSystem, fUpkeep, fPointer1, fPointer2, fPointerZero, fPointerGeneric,
    { floating point }
    fFloat1, fFloat2, fFloat3, fFloatCompare, fFloatCondCompare, fFloatSelect, fFloatMove, fFloatConvert,
    fToInt, fFromInt, fToIntExact,
    { vectors, and the same on single registers }
    fSame3, fSame3Scalar, fSameF3, fSameF3Scalar, fSame2, fSame2Scalar, fSameF2, fSameF2Scalar, fZero, fZeroScalar,
    fZeroF, fZeroFScalar, fDifferent, fDifferentScalar, fWide, fNarrow3, fNarrow, fNarrowScalar, fPairLong, fShiftLong,
    fConvertLong, fConvertNarrow, fConvertOdd, fConvertOddScalar, fAcross, fAcrossLong, fAcrossF, fPairScalar, fPairScalarF,
    fItem, fItemScalar, fItemF, fItemFScalar, fItemLong, fItemLongScalar, fDot, fDotItem,
    fTurned, fTurnedScalar, fTurnedF, fTurnedFScalar,           { with the last two the other way round }
    fShiftLeft, fShiftLeftScalar, fShiftRight, fShiftRightScalar, fShiftNarrow, fShiftNarrowScalar, fShiftWiden, fWiden,
    fFixed, fFixedScalar, fBitwise, fBitwiseNumber, fNot, fPermute, fExtractBytes, fTable,
    fDupItem, fDupReg, fDupScalar, fInsertReg, fInsertItem, fToReg, fMoveVector, fVectorNumber, fVectorFloat,
    fLoadMany, fLoadAll, fCrypto2, fCrypto3, fCryptoQ, fFour, fRotate, fComplex, fMatrix, fLongF, fLongFItem, fComplexItem);

  TEntry = record
    form: TForm;
    code: LongWord;
    sizes: LongWord;            { which arrangements there are, or something else }
    next: LongInt;              { another form with this name }
  end;
  TName = record
    name: string[11];
    first, last: LongInt;       { entries }
    next: LongInt;              { with the same hash }
  end;

const
  { sizes: a bit for each arrangement, 2 * size + full }
  S8B = 1; S16B = 2; S4H = 4; S8H = 8; S2S = 16; S4S = 32; S1D = 64; S2D = 128;
  BYTES = S8B or S16B; HALVES = S4H or S8H; WORDS = S2S or S4S;
  BHS = BYTES or HALVES or WORDS;
  BHSD = BHS or S2D;
  HS = HALVES or WORDS;
  { sizes of single registers: 1, 2, 4, 8 for b, h, s, d }
  XD = 8; XHS = 6; XBHS = 7; XBHSD = 15;

var
  entries: array of TEntry;
  nentries: LongInt = 0;
  names: array of TName;
  nnames: LongInt = 0;
  buckets: array[0..2047] of LongInt;
  { the instruction in hand }
  op: POperand;
  ops: LongInt;
  result_: TCode;
  misfit: Boolean;              { the operands are of other kinds }
  wrong: ShortString;           { they are of the right ones, but ... }

{ ---- names ---- }

function hash(const s: ShortString): LongInt;
var h: LongWord; i: LongInt;
begin
  h := 5381;
  for i := 1 to Length(s) do h := h * 33 + Ord(s[i]);
  Result := (h xor (h shr 11)) and High(buckets);
end;

function mnemonic(const s: ShortString): LongInt;
begin
  Result := buckets[hash(s)];
  while (Result >= 0) and (names[Result].name <> s) do Result := names[Result].next;
end;

procedure add(const s: ShortString; form: TForm; code: LongWord; sizes: LongWord = 0);
var m, h: LongInt;
begin
  m := mnemonic(s);
  if m < 0 then
  begin
    if nnames = Length(names) then SetLength(names, nnames + 1024);
    m := nnames;
    Inc(nnames);
    h := hash(s);
    names[m].name := s;
    names[m].first := -1;
    names[m].next := buckets[h];
    buckets[h] := m;
  end;
  if nentries = Length(entries) then SetLength(entries, nentries + 1024);
  entries[nentries].form := form;
  entries[nentries].code := code;
  entries[nentries].sizes := sizes;
  entries[nentries].next := -1;
  if names[m].first < 0 then names[m].first := nentries else entries[names[m].last].next := nentries;
  names[m].last := nentries;
  Inc(nentries);
end;

procedure clear(out o: TOperand);
begin
  FillChar(o, SizeOf(o), 0);
  o.lane := -1;
  o.index := -1;
end;

{ ---- the operands ---- }

procedure put(w: LongWord);
begin
  result_.word := w;
end;

procedure bad(const s: ShortString);
begin
  if wrong = '' then wrong := s;
end;

{ is operand i of this kind? If not, this form is not the one }
function is_(i: LongInt; kind: TOperandKind): Boolean;
begin
  Result := (i < ops) and (op[i].kind = kind);
end;

{ no more than n operands, and no less }
procedure count(n: LongInt);
begin
  if ops <> n then misfit := True;
end;

{ a general register as wide as the first operand; not the stack pointer }
function reg(i: LongInt): LongWord;
begin
  Result := 0;
  if not is_(i, oReg) then begin misfit := True; Exit; end;
  if op[i].bits <> op[0].bits then bad('the registers are not equally wide');
  if op[i].sp then bad('the stack pointer cannot be used here');
  Result := op[i].reg;
end;

{ one of a certain width }
function regof(i, bits: LongInt): LongWord;
begin
  Result := 0;
  if not is_(i, oReg) then begin misfit := True; Exit; end;
  if op[i].bits <> bits then
    if bits = 64 then bad('a 64-bit register is expected') else bad('a 32-bit register is expected');
  if op[i].sp then bad('the stack pointer cannot be used here');
  Result := op[i].reg;
end;

{ one that may be the stack pointer, but not zero }
function regsp(i: LongInt): LongWord;
begin
  Result := 0;
  if not is_(i, oReg) then begin misfit := True; Exit; end;
  if op[i].bits <> op[0].bits then bad('the registers are not equally wide');
  if (op[i].reg = 31) and not op[i].sp then bad('the zero register cannot be used here');
  Result := op[i].reg;
end;

function wide(i: LongInt): LongWord;
begin
  if op[i].bits = 64 then Result := LongWord(1) shl 31 else Result := 0;
end;

{ a floating-point register as wide as the first operand }
function freg(i: LongInt): LongWord;
begin
  Result := 0;
  if not is_(i, oFloatReg) then begin misfit := True; Exit; end;
  if op[i].bits <> op[0].bits then bad('the registers are not equally wide');
  Result := op[i].reg;
end;

function fregof(i, bits: LongInt): LongWord;
begin
  Result := 0;
  if not is_(i, oFloatReg) then begin misfit := True; Exit; end;
  if op[i].bits <> bits then misfit := True;
  Result := op[i].reg;
end;

{ a whole vector of this arrangement }
function vec(i, size: LongInt; full: Boolean): LongWord;
begin
  Result := 0;
  if not is_(i, oVector) or (op[i].size <> size) or (op[i].full <> full) then begin misfit := True; Exit; end;
  Result := op[i].reg;
end;

{ one with the same as the first operand }
function same(i: LongInt): LongWord;
begin
  Result := vec(i, op[0].size, op[0].full);
end;

function num(i: LongInt; low_, high_: Int64): Int64;
begin
  Result := low_;
  if not is_(i, oNumber) then begin misfit := True; Exit; end;
  if op[i].symbolic then begin bad('a number is expected'); Exit; end;
  Result := op[i].number;
  if (Result < low_) or (Result > high_) then
  begin
    bad('the number is out of range');
    Result := low_;
  end;
end;

function condition(i: LongInt): LongWord;
var k: LongInt;
begin
  Result := 0;
  if not is_(i, oName) then begin misfit := True; Exit; end;
  for k := 0 to High(CONDITIONS) do
    if CONDITIONS[k] = op[i].name then
    begin
      if k > 15 then Exit(k - 14);
      Exit(k);
    end;
  bad('''' + op[i].name + ''' is not a condition');
end;

{ the opposite one, for those that have it }
function opposite(i: LongInt): LongWord;
begin
  Result := condition(i);
  if Result > 13 then bad('this condition cannot be used here');
  Result := Result xor 1;
end;

{ note that this operand has to be filled in later }
procedure later(kind, i: LongInt);
begin
  result_.fixup := kind;
  result_.which := i;
end;

{ can operand i be where to go? }
function target(i: LongInt): Boolean;
begin
  Result := is_(i, oSymbol) or is_(i, oName);
  if not Result then begin misfit := True; Exit; end;
  if op[i].modifier <> mNone then bad('a label is expected');
end;

{ the bits for operand i, where to go or to load from. It can also be a number,
  the distance }
function place(kind, i: LongInt): LongWord;
begin
  Result := 0;
  if is_(i, oNumber) and not op[i].symbolic then
  begin
    if reach(kind, @Result, op[i].number) <> 1 then bad('it cannot go that far');
  end
  else if target(i) then later(kind, i);
end;

{ the arrangement of operand i, if it is among sizes }
function arranged(i: LongInt; sizes: LongWord): Boolean;
begin
  Result := is_(i, oVector) and (op[i].size < 4) and (sizes and (LongWord(1) shl (op[i].size * 2 + Ord(op[i].full))) <> 0);
  if not Result then misfit := True;
end;

{ Q and size as most instructions have them }
function quarter(i: LongInt): LongWord;
begin
  if op[i].full then Result := $40000000 else Result := 0;
end;

function sized_(i: LongInt): LongWord;
begin
  Result := quarter(i) or (LongWord(op[i].size) shl 22);
end;

{ the size of a single register, 0 to 3, if it is among sizes }
function single_(i: LongInt; sizes: LongWord): LongInt;
begin
  Result := 0;
  if not is_(i, oFloatReg) then begin misfit := True; Exit; end;
  case op[i].bits of
    8: Result := 0;
    16: Result := 1;
    32: Result := 2;
    64: Result := 3;
  else misfit := True;
  end;
  if sizes and (1 shl Result) = 0 then misfit := True;
end;

{ ---- whole numbers ---- }

{ is v a run of ones, repeated, as the logical instructions have them?
  code is then N, immr and imms }
function pattern(v: QWord; bits: LongInt; out code: LongWord): Boolean;
var size, ones, rotation, i: LongInt; mask, part: QWord;
begin
  code := 0;
  if bits = 32 then
  begin
    v := v and $FFFFFFFF;
    v := v or (v shl 32);
  end;
  Result := False;
  if (v = 0) or (v = High(QWord)) then Exit;
  size := 64;
  repeat
    i := size shr 1;
    mask := (QWord(1) shl i) - 1;
    if (v and mask) <> ((v shr i) and mask) then Break;
    size := i;
  until size = 2;
  if size = 64 then mask := High(QWord) else mask := (QWord(1) shl size) - 1;
  part := v and mask;
  { turn it until the ones are at the bottom }
  rotation := 0;
  while ((part and 1) = 0) or ((part shr (size - 1)) <> 0) do
  begin
    if rotation = size then Exit;
    part := ((part shr 1) or (part shl (size - 1))) and mask;
    Inc(rotation);
  end;
  ones := 0;
  while (part and 1) <> 0 do
  begin
    part := part shr 1;
    Inc(ones);
  end;
  if part <> 0 then Exit;
  code := (LongWord((size - rotation) and (size - 1)) shl 6) or
    ((LongWord(not (size * 2 - 1)) and $3F) or LongWord(ones - 1));
  if size = 64 then code := code or $1000;
  Result := True;
end;

{ a number for a register of 32 bits may be written with or without a sign }
function fits32(v: Int64): Boolean;
begin
  Result := (v >= -Int64($80000000)) and (v <= $FFFFFFFF);
end;

{ code: S and op. From operand first on: a number or a register, with a shift
  or extension }
procedure addsub(code, rd, rn, sf: LongWord; first: LongInt; sp: Boolean);
var w: LongWord; v: Int64; shift, amount: LongWord;
begin
  w := sf or code or (rn shl 5) or rd;
  if ops > first + 2 then misfit := True;
  if is_(first, oNumber) or is_(first, oSymbol) then
  begin
    if op[first].symbolic then
    begin
      case op[first].modifier of
        mLo12: later(R_ADDLO12, first);
        mTlvLo12: later(R_TLVLO12, first);
      else bad('only the place within a page is possible here');
      end;
      if ops > first + 1 then
        if not is_(first + 1, oShift) or (op[first + 1].reg <> 0) then misfit := True
        else if op[first + 1].number = 12 then w := w or $400000
        else if op[first + 1].number <> 0 then bad('only a shift by 12 is possible');
      put(w or $11000000);
      Exit;
    end;
    v := op[first].number;
    if v < 0 then begin v := -v; w := w xor $40000000; end;
    shift := 0;
    if ops > first + 1 then
    begin
      if not is_(first + 1, oShift) or (op[first + 1].reg <> 0) then begin misfit := True; Exit; end;
      if op[first + 1].number = 12 then shift := 1
      else if op[first + 1].number <> 0 then bad('only a shift by 12 is possible');
    end
    else if (v > 4095) and ((v and 4095) = 0) then
    begin
      v := v shr 12;
      shift := 1;
    end;
    if (v < 0) or (v > 4095) then bad('the number is out of range');
    put(w or $11000000 or (shift shl 22) or (LongWord(v and 4095) shl 10));
    Exit;
  end;
  if not is_(first, oReg) then begin misfit := True; Exit; end;
  if op[first].sp then bad('the stack pointer cannot be used here');
  w := w or (LongWord(op[first].reg) shl 16);
  if is_(first + 1, oExtend) or sp then
  begin
    amount := 0;
    if ops > first + 1 then
    begin
      amount := op[first + 1].number;
      if op[first + 1].kind = oExtend then w := w or (LongWord(op[first + 1].reg) shl 13)
      else if is_(first + 1, oShift) and (op[first + 1].reg = 0) then
        if sf <> 0 then w := w or $6000 else w := w or $4000
      else misfit := True;
    end
    else if sf <> 0 then w := w or $6000
    else w := w or $4000;
    if amount > 4 then bad('the shift is out of range');
    { with x registers the last may be a w one }
    if (sf = 0) and (op[first].bits <> 32) then bad('the registers are not equally wide');
    if (sf <> 0) and ((op[first].bits = 64) <> ((w shr 13) and 3 = 3)) and
      ((op[first].bits = 64) or (code and $20000000 = 0) or not is_(first + 1, oExtend)) then bad('the register does not fit the extension');
    put(w or $0B200000 or (amount shl 10));
    Exit;
  end;
  if (op[first].bits = 64) <> (sf <> 0) then bad('the registers are not equally wide');
  if ops > first + 1 then
  begin
    if not is_(first + 1, oShift) or (op[first + 1].reg > 2) then begin misfit := True; Exit; end;
    if (op[first + 1].number < 0) or (op[first + 1].number > 31 + Ord(sf <> 0) * 32) then bad('the shift is out of range');
    w := w or (LongWord(op[first + 1].reg) shl 22) or (LongWord(op[first + 1].number and 63) shl 10);
  end;
  put(w or $0B000000);
end;

{ the extended form is needed when a register is the stack pointer }
procedure addition(code: LongWord);
var rd, rn: LongWord;
begin
  if not is_(0, oReg) or not is_(1, oReg) or (ops < 3) then begin misfit := True; Exit; end;
  if (code and $20000000 = 0) and ((op[2].kind <> oReg) or op[0].sp or op[1].sp or is_(3, oExtend)) then rd := regsp(0) else rd := reg(0);
  if (op[2].kind <> oReg) or op[0].sp or op[1].sp or is_(3, oExtend) then rn := regsp(1) else rn := reg(1);
  addsub(code, rd, rn, wide(0), 2, op[0].sp or op[1].sp);
end;

procedure comparison(code: LongWord);
var rn: LongWord;
begin
  if ops < 2 then begin misfit := True; Exit; end;
  if (op[1].kind <> oReg) or is_(0, oReg) and op[0].sp or is_(2, oExtend) then rn := regsp(0) else rn := reg(0);
  addsub(code, 31, rn, wide(0), 1, op[0].sp);
end;

{ and, orr, eor, ands; bit 21 of code: the last operand inverted }
procedure logical(code, rd, rn, sf: LongWord; first: LongInt);
var w, c: LongWord; v: Int64; bits: LongInt;
begin
  w := sf or (code and $60000000) or (rn shl 5) or rd;
  bits := 32 + 32 * Ord(sf <> 0);
  if is_(first, oReg) then
  begin
    w := w or code or (reg(first) shl 16);
    if ops > first + 1 then
    begin
      if not is_(first + 1, oShift) or (op[first + 1].reg > 3) or (ops > first + 2) then begin misfit := True; Exit; end;
      if (op[first + 1].number < 0) or (op[first + 1].number >= bits) then bad('the shift is out of range');
      w := w or (LongWord(op[first + 1].reg) shl 22) or (LongWord(op[first + 1].number and 63) shl 10);
    end;
    put(w);
    Exit;
  end;
  count(first + 1);
  v := num(first, Low(Int64), High(Int64));
  if (bits = 32) and (QWord(v) shr 32 <> 0) and (QWord(v) shr 32 <> $FFFFFFFF) then bad('the number is out of range');
  if code and $200000 <> 0 then v := not v;
  if not pattern(QWord(v), bits, c) then bad('this number does not fit in an instruction');
  put(w or $12000000 or (c shl 10));
end;

procedure logic(code: LongWord);
var rd: LongWord;
begin
  if is_(0, oReg) and is_(2, oNumber) and (code and $60000000 <> $60000000) then rd := regsp(0) else rd := reg(0);
  logical(code, rd, reg(1), wide(0), 2);
end;

{ code 0: sbfm, 1: bfm, 2: ubfm }
procedure bitfield(code, sf, rd, rn, immr, imms: LongWord);
begin
  put(sf or (code shl 29) or $13000000 or ((sf shr 31) shl 22) or (immr shl 16) or (imms shl 10) or (rn shl 5) or rd);
end;

{ extract (a field to the bottom) or insert (the bottom to a field) }
procedure field(code: LongWord; extract: Boolean);
var bits, lsb, width: LongWord;
begin
  count(4);
  bits := op[0].bits;
  lsb := num(2, 0, bits - 1);
  width := num(3, 1, bits - lsb);
  if extract then bitfield(code, wide(0), reg(0), reg(1), lsb, lsb + width - 1)
  else bitfield(code, wide(0), reg(0), reg(1), (bits - lsb) and (bits - 1), width - 1);
end;

{ code: 0 lsl, 1 lsr, 2 asr, 3 ror }
procedure shift(code: LongInt);
var bits, n: LongWord;
begin
  count(3);
  if is_(2, oReg) then
  begin
    put(wide(0) or $1AC02000 or (reg(2) shl 16) or (LongWord(code) shl 10) or (reg(1) shl 5) or reg(0));
    Exit;
  end;
  bits := op[0].bits;
  n := num(2, 0, bits - 1);
  case code of
    0: bitfield(2, wide(0), reg(0), reg(1), (bits - n) and (bits - 1), bits - 1 - n);
    1: bitfield(2, wide(0), reg(0), reg(1), n, bits - 1);
    2: bitfield(0, wide(0), reg(0), reg(1), n, bits - 1);
  else
    put(wide(0) or $13800000 or ((wide(0) shr 31) shl 22) or (reg(1) shl 16) or (n shl 10) or (reg(1) shl 5) or reg(0));
  end;
end;

{ sxtb and the like; code: sbfm or ubfm, and how many bits }
procedure extension(code, last: LongWord);
begin
  count(2);
  if not is_(1, oReg) then begin misfit := True; Exit; end;
  if op[1].sp then bad('the stack pointer cannot be used here');
  if (op[1].bits = 64) and ((op[0].bits = 32) or (code = 2) and (last <> 31)) then bad('a 32-bit register is expected');
  if last = 31 then regof(0, 64);
  { what these leave in the lower half is all there is }
  if (code = 2) and (last <> 31) then bitfield(code, 0, reg(0), op[1].reg, 0, last)
  else bitfield(code, wide(0), reg(0), op[1].reg, 0, last);
end;

{ movn, movz, movk }
procedure movewide(code: LongWord);
var hw: LongWord; v: Int64;
begin
  hw := 0;
  v := num(1, 0, 65535);
  if ops > 2 then
  begin
    count(3);
    if not is_(2, oShift) or (op[2].reg <> 0) then begin misfit := True; Exit; end;
    if (op[2].number and 15 <> 0) or (op[2].number < 0) or (op[2].number >= op[0].bits) then bad('the shift is out of range');
    hw := (op[2].number and 63) div 16;
  end;
  put(wide(0) or code or (hw shl 21) or (LongWord(v) shl 5) or reg(0));
end;

procedure move_;
var v, u: QWord; c: LongWord; i: LongInt;
begin
  count(2);
  if is_(1, oReg) then
  begin
    if not is_(0, oReg) then begin misfit := True; Exit; end;
    if op[0].sp or op[1].sp then put(wide(0) or $11000000 or (regsp(1) shl 5) or regsp(0))
    else put(wide(0) or $2A0003E0 or (reg(1) shl 16) or reg(0));
    Exit;
  end;
  if not is_(0, oReg) then begin misfit := True; Exit; end;
  v := QWord(num(1, Low(Int64), High(Int64)));
  if op[0].bits = 32 then
  begin
    if not fits32(Int64(v)) then bad('the number is out of range');
    v := v and $FFFFFFFF;
  end;
  if not op[0].sp then
  begin
    for i := 0 to op[0].bits div 16 - 1 do
      if (v and not (QWord($FFFF) shl (i * 16))) = 0 then
      begin
        put(wide(0) or $52800000 or (LongWord(i) shl 21) or (LongWord(v shr (i * 16)) shl 5) or reg(0));
        Exit;
      end;
    u := not v;
    if op[0].bits = 32 then u := u and $FFFFFFFF;
    for i := 0 to op[0].bits div 16 - 1 do
      if (u and not (QWord($FFFF) shl (i * 16))) = 0 then
      begin
        put(wide(0) or $12800000 or (LongWord(i) shl 21) or (LongWord(u shr (i * 16)) shl 5) or reg(0));
        Exit;
      end;
  end;
  if pattern(v, op[0].bits, c) then put(wide(0) or $320003E0 or (c shl 10) or regsp(0))
  else bad('this number does not fit in an instruction');
end;

{ rd, rn, rm; the last as wide as code says }
procedure crc(code: LongWord);
begin
  count(3);
  if code shr 31 <> 0 then put(code or (regof(2, 64) shl 16) or (regof(1, 32) shl 5) or regof(0, 32))
  else put(code or (regof(2, 32) shl 16) or (regof(1, 32) shl 5) or regof(0, 32));
end;

{ ---- memory ---- }

{ how a load or store that names a register is encoded: size and V, and
  the scale of its offset }
procedure access(load: Boolean; out size, opc, v: LongWord; out scale: LongInt);
begin
  v := 0;
  if load then opc := 1 else opc := 0;
  if is_(0, oFloatReg) then
  begin
    v := 1;
    case op[0].bits of
      8: scale := 0;
      16: scale := 1;
      32: scale := 2;
      64: scale := 3;
    else
      scale := 4;
      opc := opc or 2;
    end;
    size := scale and 3;
    Exit;
  end;
  if not is_(0, oReg) then misfit := True;
  if op[0].bits = 64 then size := 3 else size := 2;
  scale := size;
end;

const
  LDSTFIX: array[0..4] of LongInt = (R_LDST8, R_LDST16, R_LDST32, R_LDST64, R_LDST128);

{ how: 0 the usual, 1 unscaled (ldur), 2 for the user (ldtr) }
{ an address (mem) that is written back must not also be the register moved: the
  processor may do anything then }
procedure written(mem, i: LongInt);
begin
  if is_(i, oReg) and (op[i].reg = op[mem].reg) and (op[i].reg <> 31) then
    bad('the address changes here, so its register cannot be the one that is moved');
end;

procedure transfer(size, opc, v, rt: LongWord; scale: LongInt; how: LongInt);
var w: LongWord; offset: Int64;
begin
  if is_(1, oSymbol) or is_(1, oName) or is_(1, oNumber) then
  begin
    { from a place near by }
    count(2);
    { stores cannot do that; the one of a q register has 2 here }
    if (opc = 0) or (v <> 0) and (opc = 2) or (how <> 0) then begin misfit := True; Exit; end;
    if v <> 0 then
    begin
      if scale < 2 then bad('a register of another size is expected');
      w := LongWord(scale - 2) shl 30;
    end
    else if (size = 2) and (opc = 2) or (size = 3) and (opc = 2) then w := LongWord(size) shl 30
    else w := (size and 1) shl 30;
    if (size = 3) and (opc = 2) and (v = 0) then w := $C0000000
    else if (size = 2) and (opc = 2) and (v = 0) then w := $80000000
    else if (size < 2) and (v = 0) then misfit := True;
    put($18000000 or w or (v shl 26) or rt or place(R_LDPREL19, 1));
    Exit;
  end;
  if not is_(1, oMemory) then begin misfit := True; Exit; end;
  w := (size shl 30) or $38000000 or (v shl 26) or (opc shl 22) or (LongWord(op[1].reg) shl 5) or rt;
  if how = 2 then w := w or $800;
  if op[1].index >= 0 then
  begin
    count(2);
    if (how <> 0) or op[1].before then misfit := True;
    w := w or $200800 or (LongWord(op[1].index) shl 16) or (LongWord(op[1].extend) shl 13);
    if op[1].extend and 2 = 0 then bad('this extension is not possible here');
    if (op[1].number <> 0) or (op[1].given and (scale = 0)) then
    begin
      if op[1].number <> scale then bad('the shift does not fit the size');
      w := w or $1000;
    end;
    put(w);
    Exit;
  end;
  if op[1].symbolic then
  begin
    count(2);
    if (how <> 0) or op[1].before then misfit := True;
    case op[1].modifier of
      mGotLo12: later(R_LDGOTLO12, 1);
      mTlvLo12: later(R_TLVLO12, 1);
      mLo12: later(LDSTFIX[scale], 1);
    else bad('a number is expected');
    end;
    if (op[1].modifier in [mGotLo12, mTlvLo12]) and ((scale <> 3) or (v <> 0) or (opc <> 1)) then bad('this needs a 64-bit register');
    put(w or $1000000);
    Exit;
  end;
  offset := op[1].number;
  if ops > 2 then
  begin
    count(3);
    if (how <> 0) or op[1].before or op[1].given then misfit := True;
    offset := num(2, -256, 255);
    written(1, 0);
    put(w or $400 or (LongWord(offset and $1FF) shl 12));
  end
  else if op[1].before then
  begin
    if how <> 0 then misfit := True;
    written(1, 0);
    if (offset < -256) or (offset > 255) then bad('the number is out of range');
    put(w or $C00 or (LongWord(offset and $1FF) shl 12));
  end
  else if (how = 0) and (offset >= 0) and ((offset and ((1 shl scale) - 1)) = 0) and ((offset shr scale) < 4096) then
    put(w or $1000000 or (LongWord(offset shr scale) shl 10))
  else
  begin
    if (offset < -256) or (offset > 255) then bad('the number is out of range');
    put(w or (LongWord(offset and $1FF) shl 12));
  end;
end;

{ code: 1 load; how in sizes }
procedure loadstore(load: Boolean; how: LongInt);
var size, opc, v: LongWord; scale: LongInt;
begin
  access(load, size, opc, v, scale);
  if (v <> 0) and (how = 2) then misfit := True;
  if is_(0, oReg) and op[0].sp then bad('the stack pointer cannot be used here');
  transfer(size, opc, v, op[0].reg, scale, how);
end;

{ the ones that name their size; code: size, 4 to load, 8 signed, into 32 or 64 bits }
procedure sized(code: LongWord; how: LongInt);
var opc: LongWord;
begin
  reg(0);
  if code and 4 = 0 then opc := 0
  else if code and 8 = 0 then opc := 1
  else if op[0].bits = 64 then opc := 2
  else opc := 3;
  if (code and 8 <> 0) and (code and 3 = 2) then regof(0, 64)
  else if code and 8 = 0 then regof(0, 32);
  transfer(code and 3, opc, 0, op[0].reg, code and 3, how);
end;

{ a hint of what will be read or written soon }
procedure prefetch(how: LongInt);
var kind: LongWord; s: string[31];
begin
  kind := 0;
  if is_(0, oNumber) then kind := num(0, 0, 31)
  else if is_(0, oName) then
  begin
    { pldl1keep: what for, which cache, and for how long }
    s := op[0].name;
    case Copy(s, 1, 3) of
      'pld': ;
      'pli': kind := 8;
      'pst': kind := 16;
    else bad('unknown hint ' + s);
    end;
    if Copy(s, 4, 3) = 'slc' then begin kind := kind or 6; Delete(s, 4, 1); end
    else
      case Copy(s, 4, 2) of
        'l1': ;
        'l2': kind := kind or 2;
        'l3': kind := kind or 4;
      else bad('unknown hint ' + s);
      end;
    case Copy(s, 6, 31) of
      'keep': ;
      'strm': kind := kind or 1;
    else bad('unknown hint ' + s);
    end;
  end
  else misfit := True;
  if (ops > 2) or is_(1, oMemory) and op[1].before then misfit := True;
  transfer(3, 2, 0, kind, 3, how);
end;

{ code: 1 load, 2 signed words, 4 only a hint }
procedure pair(code: LongWord);
var w, rt, rt2: LongWord; scale: LongInt; offset: Int64;
begin
  if is_(0, oFloatReg) then
  begin
    rt := freg(0);
    rt2 := freg(1);
    case op[0].bits of
      32: scale := 2;
      64: scale := 3;
      128: scale := 4;
    else scale := 2; bad('a register of another size is expected');
    end;
    if code and 2 <> 0 then misfit := True;
    w := $04000000 or (LongWord(scale - 2) shl 30);
  end
  else
  begin
    rt := reg(0);
    rt2 := reg(1);
    scale := 2;
    w := 0;
    if code and 2 <> 0 then begin regof(0, 64); w := $40000000; end
    else if op[0].bits = 64 then begin w := $80000000; scale := 3; end;
  end;
  if not is_(2, oMemory) then begin misfit := True; Exit; end;
  if op[2].symbolic or (op[2].index >= 0) then bad('a number is expected');
  offset := op[2].number;
  if code and 1 <> 0 then
  begin
    w := w or $400000;
    if rt = rt2 then bad('two different registers are expected');
  end;
  if (ops > 3) or op[2].before then begin written(2, 0); written(2, 1); end;
  if (code and 4 <> 0) and ((ops > 3) or op[2].before) then misfit := True;
  if ops > 3 then
  begin
    count(4);
    if op[2].before or op[2].given then misfit := True;
    offset := num(3, -1024, 1008);
    w := w or $28800000;
  end
  else if op[2].before then w := w or $29800000
  else if code and 4 <> 0 then w := w or $28000000
  else w := w or $29000000;
  if ((offset and ((1 shl scale) - 1)) <> 0) or (SarInt64(offset, scale) < -64) or (SarInt64(offset, scale) > 63) then
    bad('the number is out of range');
  put(w or ((LongWord(SarInt64(offset, scale)) and 127) shl 15) or (rt2 shl 10) or (LongWord(op[2].reg) shl 5) or rt);
end;

{ an address that is only a register }
function plainaddress(i: LongInt): LongWord;
begin
  Result := 0;
  if not is_(i, oMemory) then begin misfit := True; Exit; end;
  if (op[i].index >= 0) or op[i].symbolic or (op[i].number <> 0) or op[i].before then bad('only a register can be the address here');
  Result := op[i].reg;
end;

{ the register that says whether a store worked must not be one of the others }
procedure status(rs: LongWord; first, last: LongInt);
var i: LongInt;
begin
  for i := first to last do
    if LongWord(op[i].reg) = rs then bad('the register for the status must be another one');
  if (LongWord(op[last + 1].reg) = rs) and (rs <> 31) then bad('the register for the status must be another one');
end;

{ exclusive and ordered access. sizes: 1 if a register comes first that says
  whether a store worked; 4 to 7: the size, else the register tells }
procedure exclusive(code, sizes: LongWord);
var rs, rt, size: LongWord; i: LongInt;
begin
  rs := 31;
  i := 0;
  if sizes and 1 <> 0 then begin rs := regof(0, 32); i := 1; end;
  count(i + 2);
  if not is_(i, oReg) then begin misfit := True; Exit; end;
  rt := regof(i, op[i].bits);
  if sizes and 4 <> 0 then begin size := (sizes shr 4) and 3; regof(i, 32); end
  else if op[i].bits = 64 then size := 3 else size := 2;
  if i = 1 then status(rs, 1, 1);
  put((size shl 30) or code or (rs shl 16) or (plainaddress(i + 1) shl 5) or rt);
end;

{ two registers at once }
procedure exclusivepair(code, sizes: LongWord);
var rs: LongWord; i: LongInt;
begin
  rs := 31;
  i := 0;
  if sizes and 1 <> 0 then begin rs := regof(0, 32); i := 1; end;
  count(i + 3);
  if not is_(i, oReg) or not is_(i + 1, oReg) then begin misfit := True; Exit; end;
  if op[i].bits <> op[i + 1].bits then bad('the registers are not equally wide');
  if i = 1 then status(rs, 1, 2);
  put($80000000 or (LongWord(Ord(op[i].bits = 64)) shl 30) or code or (rs shl 16) or
    (regof(i + 1, op[i].bits) shl 10) or (plainaddress(i + 2) shl 5) or regof(i, op[i].bits));
end;

{ rs, rt, [xn]; sizes: 4 to 7 the size, else the register tells. The stores
  have no rt }
procedure atomic(code, sizes: LongWord; store: Boolean);
var size, rt: LongWord; i: LongInt;
begin
  i := 2;
  rt := 31;
  if store then i := 1 else rt := reg(1);
  count(i + 1);
  reg(0);
  if sizes and 4 <> 0 then begin size := sizes and 3; regof(0, 32); end
  else if op[0].bits = 64 then size := 3 else size := 2;
  put((size shl 30) or code or (reg(0) shl 16) or (plainaddress(i) shl 5) or rt);
end;

{ casp: two pairs of registers }
procedure swappair(code: LongWord);
begin
  count(5);
  if (reg(0) and 1 <> 0) or (reg(2) and 1 <> 0) or (reg(1) <> reg(0) + 1) or (reg(3) <> reg(2) + 1) then
    bad('pairs of registers are expected, the first of them even');
  put(code or (wide(0) shr 1) or (reg(0) shl 16) or (plainaddress(4) shl 5) or reg(2));
end;

{ ldraa and ldrab: the address is signed }
procedure loadsigned(code: LongWord);
var rt: LongWord; offset: Int64;
begin
  count(2);
  rt := regof(0, 64);
  if not is_(1, oMemory) then begin misfit := True; Exit; end;
  if op[1].symbolic or (op[1].index >= 0) then bad('a number is expected');
  offset := op[1].number;
  if (offset and 7 <> 0) or (offset < -4096) or (offset > 4088) then bad('the number is out of range');
  offset := SarInt64(offset, 3);
  code := code or (LongWord(offset and $1FF) shl 12) or (LongWord(offset and $200) shl 13);
  if op[1].before then begin code := code or $800; written(1, 0); end;
  put(code or (LongWord(op[1].reg) shl 5) or rt);
end;

{ ---- the system ---- }

{ which system register: op0 (less 2), op1, CRn, CRm, op2 as in the instruction }
{$I armregs.inc}

function sysreg(i: LongInt): LongWord;
var a: array[1..5] of LongWord; k, n, low_, high_: LongInt; s: ShortString;

  function code(o0, o1, cn, cm, o2: LongWord): LongWord;
  begin
    Result := ((o0 and 3) shl 19) or (o1 shl 16) or (cn shl 12) or (cm shl 8) or (o2 shl 5);
  end;

begin
  Result := 0;
  if not is_(i, oName) then begin misfit := True; Exit; end;
  s := op[i].name;
  { half of what is left each time }
  low_ := 0;
  high_ := High(SYSTEMREGISTERS);
  while low_ <= high_ do
  begin
    k := (low_ + high_) div 2;
    if SYSTEMREGISTERS[k].name = s then Exit(LongWord(SYSTEMREGISTERS[k].code) shl 5);
    if SYSTEMREGISTERS[k].name < s then low_ := k + 1 else high_ := k - 1;
  end;
  { s3_3_c4_c2_0 }
  n := 0;
  FillChar(a, SizeOf(a), 0);
  for k := 2 to Length(s) do
    if s[k] in ['0'..'9'] then
    begin
      if (k = 2) or not (s[k - 1] in ['0'..'9']) then Inc(n);
      if n in [1..5] then a[n] := a[n] * 10 + LongWord(Ord(s[k]) - 48);
    end;
  if (n <> 5) or (s[1] <> 's') or (a[1] > 3) or (a[2] > 7) or (a[3] > 15) or (a[4] > 15) or (a[5] > 7) then
  begin
    bad('unknown system register ' + s);
    Exit;
  end;
  Result := code(a[1], a[2], a[3], a[4], a[5]);
end;

{ what dmb and dsb wait for }
procedure barrier(code: LongWord);
const NAMES: array[0..15] of string[5] = ('', 'oshld', 'oshst', 'osh', '', 'nshld', 'nshst', 'nsh',
  '', 'ishld', 'ishst', 'ish', '', 'ld', 'st', 'sy');
var i: LongInt;
begin
  if ops = 0 then
  begin
    if code and $FF <> $DF then misfit := True;
    put(code or $F00);
    Exit;
  end;
  count(1);
  if is_(0, oNumber) then begin put(code or (LongWord(num(0, 0, 15)) shl 8)); Exit; end;
  if not is_(0, oName) then begin misfit := True; Exit; end;
  for i := 0 to 15 do
    if (NAMES[i] <> '') and (NAMES[i] = op[0].name) and ((i = 15) or (code and $FF <> $DF)) then
    begin
      put(code or (LongWord(i) shl 8));
      Exit;
    end;
  bad('unknown barrier ' + op[0].name);
end;

{ tlbi, ic, dc and at (code 0 to 3): which operation, and whether it has an operand }
procedure upkeep(kind: LongWord);
const
  KINDS: array[0..3] of string[5] = ('tlbi ', 'ic ', 'dc ', 'at ');
var i: LongInt; code: LongWord; s: ShortString;
begin
  if not is_(0, oName) then begin misfit := True; Exit; end;
  s := KINDS[kind] + op[0].name;
  for i := 0 to High(OPERATIONS) do
    if OPERATIONS[i].name = s then
    begin
      code := $D5080000 or OPERATIONS[i].code;
      if OPERATIONS[i].alone then begin count(1); code := code or 31; end
      else begin count(2); code := code or regof(1, 64); end;
      put(code);
      Exit;
    end;
  bad('unknown operation ' + op[0].name);
end;

{ msr with a number: only some bits of the state }
procedure setstate;
var code: LongWord;
begin
  code := 0;
  if is_(0, oName) then
    case op[0].name of
      'spsel': code := $000A0;
      'daifset': code := $300C0;
      'daifclr': code := $300E0;
      'pan': code := $00080;
      'uao': code := $00060;
      'dit': code := $30040;
      'ssbs': code := $30020;
      'tco': code := $30080;
      'allint': code := $10000;
      'pm': code := $10200;
    else bad(op[0].name + ' cannot be set to a number');
    end;
  put($D500401F or code or (LongWord(num(1, 0, 15)) shl 8));
end;

{ ---- floating point ---- }

{ the type field of a floating-point instruction }
function ftype(i: LongInt): LongWord;
begin
  Result := 0;
  if not is_(i, oFloatReg) then begin misfit := True; Exit; end;
  case op[i].bits of
    32: Result := 0;
    64: Result := 1 shl 22;
    16: Result := 3 shl 22;
  else misfit := True;
  end;
end;

{ a number to the eight bits that fmov has for it }
function fraction(i: LongInt): LongWord;
var q: QWord; e: LongInt; d: Double;
begin
  Result := 0;
  if is_(i, oNumber) and op[i].raw then Exit(num(i, 0, 255));
  if is_(i, oFloat) then d := op[i].float
  else if is_(i, oNumber) and not op[i].symbolic then d := op[i].number
  else begin misfit := True; Exit; end;
  q := PQWord(@d)^;
  e := LongInt((q shr 52) and $7FF) - 1023;
  if ((q and QWord($0000FFFFFFFFFFFF)) <> 0) or (e < -3) or (e > 4) then bad('this number does not fit in an instruction');
  { exponent bits: not b, then b repeated, then c d }
  Result := (LongWord(q shr 63) shl 7) or ((LongWord(((e + 3) and 7) xor 4)) shl 4) or LongWord((q shr 48) and 15);
end;

{ #0.0, which needs no space in an instruction }
procedure nought(i: LongInt; float: Boolean);
begin
  if float and is_(i, oFloat) then begin if PQWord(@op[i].float)^ <> 0 then bad('only 0 is possible here'); end
  else if is_(i, oNumber) then begin if op[i].symbolic or (op[i].number <> 0) then bad('only 0 is possible here'); end
  else misfit := True;
end;

procedure floatmove;
var c: LongWord;
begin
  count(2);
  if is_(0, oReg) and is_(1, oLane) then
  begin
    if (op[1].size <> 3) or (op[1].lane <> 1) then bad('only .d[1] is possible here');
    put($9EAE0000 or (LongWord(op[1].reg) shl 5) or regof(0, 64));
  end
  else if is_(0, oLane) and is_(1, oReg) then
  begin
    if (op[0].size <> 3) or (op[0].lane <> 1) then bad('only .d[1] is possible here');
    put($9EAF0000 or (regof(1, 64) shl 5) or LongWord(op[0].reg));
  end
  else if is_(0, oReg) and is_(1, oFloatReg) then
  begin
    if (op[1].bits <> 16) and (op[0].bits <> op[1].bits) then bad('the registers are not equally wide');
    put($1E260000 or wide(0) or ftype(1) or (LongWord(op[1].reg) shl 5) or reg(0));
  end
  else if is_(0, oFloatReg) and is_(1, oReg) then
  begin
    if (op[0].bits <> 16) and (op[0].bits <> op[1].bits) then bad('the registers are not equally wide');
    put($1E270000 or wide(1) or ftype(0) or (regof(1, op[1].bits) shl 5) or freg(0));
  end
  else if is_(0, oFloatReg) and (is_(1, oFloat) and (PQWord(@op[1].float)^ = 0) or
    is_(1, oNumber) and not op[1].symbolic and not op[1].raw and (op[1].number = 0)) then
  begin
    { 0 is none of the numbers that fit, but the register for zero will do }
    c := ftype(0);
    if op[0].bits = 64 then c := c or $80000000;
    put($1E2703E0 or c or freg(0));
  end
  else if is_(1, oFloatReg) then put($1E204000 or ftype(0) or (freg(1) shl 5) or freg(0))
  else put($1E201000 or ftype(0) or (fraction(1) shl 13) or freg(0));
end;

{ floating point to integer, perhaps with bits behind the point (sizes 1:
  it can have them) }
procedure toint(code, sizes: LongWord);
var w: LongWord;
begin
  w := code or wide(0) or ftype(1) or (LongWord(op[1].reg) shl 5) or reg(0);
  if ops = 2 then begin put(w or $200000); Exit; end;
  count(3);
  if sizes = 0 then misfit := True;
  put(w and not LongWord($70000) or (code and $10000) or (LongWord(3 and (code shr 19)) shl 19) or
    (LongWord(64 - num(2, 1, op[0].bits)) shl 10));
end;

procedure fromint(code: LongWord);
var w: LongWord;
begin
  if not is_(1, oReg) then begin misfit := True; Exit; end;
  w := code or wide(1) or ftype(0) or (regof(1, op[1].bits) shl 5) or freg(0);
  if ops = 2 then begin put(w or $200000); Exit; end;
  count(3);
  put(w or (LongWord(64 - num(2, 1, op[1].bits)) shl 10));
end;

{ ---- vectors ---- }

{ size and Q of three or two vectors of floating-point numbers; those of 16
  bits are encoded in their own way. code is that for 32 bits }
function floats(code: LongWord; three: Boolean; size: LongInt): LongWord;
begin
  Result := code;
  if size = 3 then Result := Result or $400000
  else if size = 1 then
    if three then Result := (Result and not LongWord($0020C000)) or $00400000
    else Result := Result or $00580000;
end;

{ registers d, n and m }
function dnm(d, n, m: LongWord): LongWord;
begin
  Result := (m shl 16) or (n shl 5) or d;
end;

{ which item of which register: H, L and M, and the register }
function item(i, size: LongInt): LongWord;
var k: LongWord;
begin
  Result := 0;
  if not is_(i, oLane) or (op[i].size <> size) or (op[i].group <> 0) then begin misfit := True; Exit; end;
  k := op[i].lane;
  if (op[i].lane < 0) or (op[i].lane >= 16 shr size) then bad('there is no such item');
  Result := LongWord(op[i].reg) shl 16;
  case size of
    1:
      begin
        if op[i].reg > 15 then bad('only v0 to v15 are possible here');
        Result := Result or ((k shr 2) shl 11) or ((k and 2) shl 20) or ((k and 1) shl 20);
      end;
    2: Result := Result or ((k shr 1) shl 11) or ((k and 1) shl 21);
    3: Result := Result or (k shl 11);
  else misfit := True;
  end;
end;

{ .b[3] and the like as five bits }
function item5(i: LongInt): LongWord;
begin
  Result := 0;
  if not is_(i, oLane) or (op[i].group <> 0) then begin misfit := True; Exit; end;
  if (op[i].lane < 0) or (op[i].lane >= 16 shr op[i].size) then bad('there is no such item');
  Result := ((LongWord(op[i].lane) * 2 + 1) shl op[i].size) and 31;
end;

{ a shift of items of so many bits, to the left or the right }
function amount(i, size: LongInt; left: Boolean): LongWord;
var bits: LongInt;
begin
  bits := 8 shl size;
  if left then Result := bits + num(i, 0, bits - 1) else Result := 2 * bits - num(i, 1, bits);
  Result := Result shl 16;
end;

{ the numbers that movi, mvni, orr, bic and fmov can put in every item }
procedure vectornumber(code: LongWord);
var cmode, abcdefgh, i: LongWord; v: Int64; shift: LongInt;
begin
  { code: bit 29 inverts; bit 0: orr and bic, which have no cmode of bytes }
  shift := 0;
  if (ops < 2) or (ops > 3) then misfit := True;
  if ops = 3 then
  begin
    if not is_(2, oShift) then begin misfit := True; Exit; end;
    shift := op[2].number;
  end;
  if is_(0, oFloatReg) or is_(0, oVector) and (op[0].size = 3) then
  begin
    { 64 bits, every byte of them 0 or 255 }
    if (code <> 0) or (ops <> 2) then begin misfit := True; Exit; end;
    if is_(0, oFloatReg) and (op[0].bits <> 64) or is_(0, oVector) and not op[0].full then begin misfit := True; Exit; end;
    v := num(1, Low(Int64), High(Int64));
    abcdefgh := 0;
    for i := 0 to 7 do
      case (QWord(v) shr (i * 8)) and 255 of
        0: ;
        255: abcdefgh := abcdefgh or (LongWord(1) shl i);
      else bad('this number does not fit in an instruction');
      end;
    cmode := $2000E000;
    if is_(0, oVector) then cmode := cmode or $40000000;
  end
  else
  begin
    if not is_(0, oVector) then begin misfit := True; Exit; end;
    v := num(1, 0, 255);
    abcdefgh := v;
    cmode := 0;
    case op[0].size of
      0:
        begin
          if (code <> 0) or (ops = 3) and ((op[2].reg <> 0) or (shift <> 0)) then misfit := True;
          cmode := $E000;
        end;
      1:
        begin
          if (ops = 3) and (op[2].reg <> 0) then misfit := True;
          if (shift <> 0) and (shift <> 8) then bad('the shift is out of range');
          cmode := $8000 or (LongWord(shift div 8) shl 13);
        end;
      2:
        if (ops = 3) and (op[2].reg = 4) then
        begin
          if code and 1 <> 0 then misfit := True;
          if (shift <> 8) and (shift <> 16) then bad('the shift is out of range');
          cmode := $C000 or (LongWord(shift div 16) shl 12);
        end
        else
        begin
          if (ops = 3) and (op[2].reg <> 0) then misfit := True;
          if (shift and 7 <> 0) or (shift < 0) or (shift > 24) then bad('the shift is out of range');
          cmode := LongWord(shift div 8) shl 13;
        end;
    else misfit := True;
    end;
    if code and 1 <> 0 then cmode := cmode or $1000;
    cmode := cmode or (code and $20000000) or quarter(0);
  end;
  put($0F000400 or cmode or ((abcdefgh shr 5) shl 16) or ((abcdefgh and 31) shl 5) or LongWord(op[0].reg));
end;

{ ld1 to ld4 and st1 to st4; code: how many registers belong together, and 1
  shl 22 to load }
procedure many(code, structure: LongWord);
const ONES: array[1..4] of LongWord = (7, 10, 6, 2);
var w, opc, size, k, total: LongWord;
begin
  if not is_(0, oList) then begin misfit := True; Exit; end;
  size := op[0].size;
  if op[0].lane >= 0 then
  begin
    { one item of each register }
    if LongWord(op[0].count) <> structure then misfit := True;
    if size > 3 then begin misfit := True; Exit; end;
    k := op[0].lane;
    if k >= 16 shr size then bad('there is no such item');
    k := k shl size;            { Q, S and size are where the item begins }
    w := $0D000000 or ((k shr 3) shl 30) or ((k and 7) shl 10) or (((structure - 1) and 1) shl 21) or (((structure - 1) shr 1) shl 13);
    case size of
      1: w := w or $4000;
      2: w := w or $8000;
      3: w := w or $8400;
    end;
    total := structure shl size;
  end
  else
  begin
    if structure = 1 then opc := ONES[op[0].count]
    else
    begin
      if LongWord(op[0].count) <> structure then misfit := True;
      opc := (4 - structure) * 4;
      if (size = 3) and not op[0].full then bad('.1d is not possible here');
    end;
    if size > 3 then misfit := True;
    w := $0C000000 or quarter(0) or (opc shl 12) or (size shl 10);
    total := LongWord(op[0].count) * 8 * (1 + Ord(op[0].full));
  end;
  w := w or code or LongWord(op[0].reg) or (plainaddress(1) shl 5);
  if ops = 3 then
  begin
    { and add to the address: what was loaded, or a register }
    w := w or $800000;
    if is_(2, oReg) then
    begin
      if regof(2, 64) = 31 then bad('the zero register cannot be used here');
      w := w or (regof(2, 64) shl 16);
    end
    else
    begin
      if num(2, 0, 64) <> total then bad('only the size of what is loaded can be added');
      w := w or $1F0000;
    end;
  end
  else count(2);
  put(w);
end;

{ ld1r to ld4r }
procedure loadall(structure: LongWord);
var w: LongWord;
begin
  if not is_(0, oList) or (op[0].lane >= 0) or (op[0].size > 3) or (LongWord(op[0].count) <> structure) then begin misfit := True; Exit; end;
  w := $0D40C000 or quarter(0) or (((structure - 1) and 1) shl 21) or (((structure - 1) shr 1) shl 13) or (LongWord(op[0].size) shl 10) or
    LongWord(op[0].reg) or (plainaddress(1) shl 5);
  if ops = 3 then
  begin
    w := w or $800000;
    if is_(2, oReg) then
    begin
      if regof(2, 64) = 31 then bad('the zero register cannot be used here');
      w := w or (regof(2, 64) shl 16);
    end
    else
    begin
      if num(2, 0, 64) <> structure shl op[0].size then bad('only the size of what is loaded can be added');
      w := w or $1F0000;
    end;
  end
  else count(2);
  put(w);
end;

{ an angle: a multiple of 90, or 90 and 270 }
function angle(i: LongInt; odd: Boolean): LongWord;
var v: Int64;
begin
  v := num(i, 0, 270);
  Result := v div 90;
  if (v mod 90 <> 0) or odd and (v mod 180 = 0) then bad('this angle is not possible here');
  if odd then Result := Result shr 1;
end;

{ ---- the forms ---- }

{ c0 to c15 of sys }
function control(i: LongInt): LongWord;
var code: LongInt;
begin
  Result := 0;
  if not is_(i, oName) or (op[i].name = '') or (op[i].name[1] <> 'c') then begin misfit := True; Exit; end;
  Val(Copy(op[i].name, 2, 31), Result, code);
  if (code <> 0) or (Result > 15) then begin misfit := True; Result := 0; end;
end;

{ stlur, ldapur and so on. which 0: registers of 32 and 64 bits, 1: of 32,
  2: both, but it is where the sign goes, 3: of 64 }
procedure release(code: LongWord; which: LongInt);
begin
  count(2);
  reg(0);
  if not is_(1, oMemory) or op[1].before or (op[1].index >= 0) or op[1].symbolic then begin misfit := True; Exit; end;
  case which of
    0: if op[0].bits = 64 then code := code or $40000000;
    1: regof(0, 32);
    2: if op[0].bits = 64 then code := code or $800000 else code := code or $C00000;
    3: regof(0, 64);
  end;
  if (op[1].number < -256) or (op[1].number > 255) then bad('the number is out of range');
  put(code or (LongWord(op[1].number and $1FF) shl 12) or (LongWord(op[1].reg) shl 5) or LongWord(op[0].reg));
end;

procedure tryform(const e: TEntry);
const
  SYNCS: array[1..2] of string[5] = ('csync', 'dsync');
var c, n, w: LongWord; k: LongInt; b: Boolean; other: TEntry; o: TOperand;
begin
  c := e.code;
  n := e.sizes;
  case e.form of
    fNothing: begin count(0); put(c); end;
    { whole numbers }
    fAddSub: addition(c);
    fCompare: comparison(c);
    fNegate:
      begin
        if not is_(1, oReg) then begin misfit := True; Exit; end;
        if is_(2, oExtend) then misfit := True;
        addsub(c, reg(0), 31, wide(0), 1, False);
      end;
    fLogic: logic(c);
    fTest: logical(c, 31, reg(0), wide(0), 1);
    fInvert: begin if not is_(1, oReg) then misfit := True; logical(c, reg(0), 31, wide(0), 1); end;
    fThree: begin count(3); put(c or wide(0) or dnm(reg(0), reg(1), reg(2))); end;
    fTwo: begin count(2); put(c or wide(0) or dnm(reg(0), 31, reg(1))); end;
    fMultiply: begin count(3); put(c or wide(0) or $7C00 or dnm(reg(0), reg(1), reg(2))); end;
    fMultiply4: begin count(4); put(c or wide(0) or (reg(3) shl 10) or dnm(reg(0), reg(1), reg(2))); end;
    fLong: begin count(3); put(c or $80007C00 or dnm(regof(0, 64), regof(1, 32), regof(2, 32))); end;
    fLong4: begin count(4); put(c or $80000000 or (regof(3, 64) shl 10) or dnm(regof(0, 64), regof(1, 32), regof(2, 32))); end;
    fHigh: begin count(3); put(c or $80007C00 or dnm(regof(0, 64), regof(1, 64), regof(2, 64))); end;
    fShift: shift(c);
    fBitfield: begin count(4); bitfield(c, wide(0), reg(0), reg(1), num(2, 0, op[0].bits - 1), num(3, 0, op[0].bits - 1)); end;
    fExtract: field(c, True);
    fInsert: field(c, False);
    fClear:
      begin
        { bfc: insert zeros }
        count(3);
        w := num(1, 0, op[0].bits - 1);
        bitfield(1, wide(0), reg(0), 31, (LongWord(op[0].bits) - w) and LongWord(op[0].bits - 1), num(2, 1, op[0].bits - LongInt(w)) - 1);
      end;
    fExtend: extension(c, n);
    fExtr: begin count(4); put(c or wide(0) or ((wide(0) shr 31) shl 22) or (LongWord(num(3, 0, op[0].bits - 1)) shl 10) or dnm(reg(0), reg(1), reg(2))); end;
    fReverse:
      begin
        { n 1: only for 64 bits, 2: another bit for 64 }
        count(2);
        w := reg(0) or (reg(1) shl 5) or wide(0);
        if (n = 1) and (wide(0) = 0) then bad('a 64-bit register is expected');
        if n = 2 then w := w or (wide(0) shr 21);
        put(c or w);
      end;
    fMoveWide: movewide(c);
    fMove: move_;
    fSelect: begin count(4); put(c or wide(0) or (condition(3) shl 12) or dnm(reg(0), reg(1), reg(2))); end;
    fSet: begin count(2); put(c or wide(0) or (opposite(1) shl 12) or reg(0)); end;
    fSelectOne: begin count(3); put(c or wide(0) or (opposite(2) shl 12) or dnm(reg(0), reg(1), reg(1))); end;
    fCondCompare:
      begin
        count(4);
        if is_(1, oReg) then w := reg(1) shl 16 else w := $800 or (LongWord(num(1, 0, 31)) shl 16);
        put(c or wide(0) or w or (condition(3) shl 12) or (reg(0) shl 5) or LongWord(num(2, 0, 15)));
      end;
    fCrc: crc(c);
    { branches, addresses }
    fBranch: begin count(1); put(c or place(n, 0)); end;
    fBranchIf: begin count(2); put(c or place(R_CONDBR19, 1) or condition(0)); end;
    fBranchZero: begin count(2); put(c or place(R_CONDBR19, 1) or wide(0) or reg(0)); end;
    fBranchBit:
      begin
        count(3);
        reg(0);
        { an x register will do for the lower bits, too }
        w := num(1, 0, op[0].bits - 1);
        put(c or place(R_TSTBR14, 2) or ((w and 32) shl 26) or ((w and 31) shl 19) or LongWord(op[0].reg));
      end;
    fBranchReg: begin count(1); put(c or (regof(0, 64) shl 5)); end;
    fBranchSigned: begin count(2); if not is_(1, oReg) then begin misfit := True; Exit; end; op[1].sp := op[1].sp or (op[1].reg = 31); put(c or (regof(0, 64) shl 5) or regsp(1)); end;
    fReturn: if ops = 0 then put(c or (30 shl 5)) else begin count(1); put(c or (regof(0, 64) shl 5)); end;
    fAddress: begin count(2); put(c or place(R_ADRPREL21, 1) or regof(0, 64)); end;
    fPage:
      begin
        count(2);
        if is_(1, oNumber) and not op[1].symbolic then
        begin
          if op[1].number and 4095 <> 0 then bad('only whole pages are possible here');
          w := 0;
          if reach(R_ADRPREL21, @w, SarInt64(op[1].number, 12)) <> 1 then bad('it cannot go that far');
          put(c or w or regof(0, 64));
          Exit;
        end;
        if not is_(1, oSymbol) and not is_(1, oName) then begin misfit := True; Exit; end;
        case op[1].modifier of
          mNone, mPage: later(R_ADRPAGE21, 1);
          mGot: later(R_ADRGOTPAGE, 1);
          mTlv: later(R_TLVPAGE, 1);
        else bad('only a page is possible here');
        end;
        put(c or regof(0, 64));
      end;
    { memory }
    fLoad: loadstore(c <> 0, n);
    fSized: sized(c, n);
    fPrefetch: prefetch(n);
    fPair: pair(c);
    fExclusive, fExclusiveSize: exclusive(c, n);
    fExclusivePair: exclusivepair(c, n);
    fAtomic, fSwap: atomic(c, n, False);
    fAtomicStore: atomic(c, n, True);
    fSwapPair: swappair(c);
    fLoadSigned: loadsigned(c);
    fRelease: release(c, n);
    { system }
    fPlain: begin count(0); put(c); end;
    fSync:
      begin
        { the name says nothing new, but has to be there }
        count(1);
        if n = 0 then b := is_(0, oReg) and (op[0].reg = 16) and (op[0].bits = 64)
        else b := is_(0, oName) and (op[0].name = SYNCS[n]);
        if not b then misfit := True;
        put(c);
      end;
    fTarget:
      if ops = 0 then put(c)
      else
      begin
        count(1);
        if not is_(0, oName) then begin misfit := True; Exit; end;
        case op[0].name of
          'c': put(c or $40);
          'j': put(c or $80);
          'jc': put(c or $C0);
        else misfit := True;
        end;
      end;
    fRestrict:
      begin
        count(2);
        if not is_(0, oName) or (op[0].name <> 'rctx') then misfit := True;
        put(c or regof(1, 64));
      end;
    fSystem:
      begin
        if ops = 4 then w := 31 else begin count(5); w := regof(4, 64); end;
        put(c or w or (LongWord(num(0, 0, 7)) shl 16) or (control(1) shl 12) or (control(2) shl 8) or (LongWord(num(3, 0, 7)) shl 5));
      end;
    fSystemLoad:
      begin
        count(5);
        put(c or regof(0, 64) or (LongWord(num(1, 0, 7)) shl 16) or (control(2) shl 12) or (control(3) shl 8) or (LongWord(num(4, 0, 7)) shl 5));
      end;
    fFlags: begin count(1); put(c or (regof(0, 32) shl 5)); end;
    fFlagsRotate: begin count(3); put(c or (regof(0, 64) shl 5) or (LongWord(num(1, 0, 63)) shl 15) or LongWord(num(2, 0, 15))); end;
    fNumber16: if (ops = 0) and (n = 1) then put(c) else begin count(1); put(c or (LongWord(num(0, 0, 65535)) shl (5 * Ord(n <> 2)))); end;
    fHint: begin count(1); put(c or (LongWord(num(0, 0, 127)) shl 5)); end;
    fBarrier: barrier(c);
    fClearEx: if ops = 0 then put(c or $F00) else begin count(1); put(c or (LongWord(num(0, 0, 15)) shl 8)); end;
    fFromSystem: begin count(2); put(c or sysreg(1) or regof(0, 64)); end;
    fToSystem: begin count(2); if is_(1, oNumber) then setstate else put(c or sysreg(0) or regof(1, 64)); end;
    fUpkeep: upkeep(c);
    fPointer1: begin count(1); put(c or regof(0, 64)); end;
    fPointer2: begin count(2); if not is_(1, oReg) then begin misfit := True; Exit; end; op[1].sp := op[1].sp or (op[1].reg = 31); put(c or (regsp(1) shl 5) or regof(0, 64)); end;
    fPointerZero: begin count(1); put(c or (31 shl 5) or regof(0, 64)); end;
    fPointerGeneric: begin count(3); put(c or (regsp(2) shl 16) or (regof(1, 64) shl 5) or regof(0, 64)); end;
    { floating point }
    fFloat1: begin count(2); if (n <> 0) and (op[0].bits < 32) then misfit := True; put(c or ftype(0) or (freg(1) shl 5) or freg(0)); end;
    fFloat2: begin count(3); put(c or ftype(0) or dnm(freg(0), freg(1), freg(2))); end;
    fFloat3: begin count(4); put(c or ftype(0) or (freg(3) shl 10) or dnm(freg(0), freg(1), freg(2))); end;
    fFloatCompare:
      begin
        count(2);
        if is_(1, oFloatReg) then put(c or ftype(0) or (freg(1) shl 16) or (freg(0) shl 5))
        else begin nought(1, True); put(c or 8 or ftype(0) or (freg(0) shl 5)); end;
      end;
    fFloatCondCompare: begin count(4); put(c or ftype(0) or (freg(1) shl 16) or (condition(3) shl 12) or (freg(0) shl 5) or LongWord(num(2, 0, 15))); end;
    fFloatSelect: begin count(4); put(c or ftype(0) or (condition(3) shl 12) or dnm(freg(0), freg(1), freg(2))); end;
    fFloatMove: floatmove;
    fFloatConvert:
      begin
        count(2);
        w := (ftype(0) shr 22) shl 15;
        if not is_(1, oFloatReg) then begin misfit := True; Exit; end;
        if op[0].bits = op[1].bits then bad('the registers are equally wide');
        put(c or ftype(1) or w or (LongWord(op[1].reg) shl 5) or freg(0));
      end;
    fToInt: toint(c, n);
    fFromInt: fromint(c);
    fToIntExact: begin count(2); put(c or (fregof(1, 64) shl 5) or regof(0, 32)); end;
    { vectors }
    fSame3: begin count(3); if arranged(0, n) then put(c or sized_(0) or dnm(op[0].reg, same(1), same(2))); end;
    fSame3Scalar: begin count(3); k := single_(0, n); put(c or $50000000 or (LongWord(k) shl 22) or dnm(freg(0), freg(1), freg(2))); end;
    fSameF3:
      begin
        count(3);
        if arranged(0, n) then put(floats(c, True, op[0].size) or quarter(0) or dnm(op[0].reg, same(1), same(2)));
      end;
    fSameF3Scalar:
      begin
        count(3);
        k := single_(0, 14);
        put(floats(c, True, k) or $50000000 or dnm(freg(0), freg(1), freg(2)));
      end;
    fTurned, fTurnedScalar, fTurnedF, fTurnedFScalar:
      if ops <> 3 then misfit := True
      else
      begin
        other := e;
        case e.form of
          fTurned: other.form := fSame3;
          fTurnedScalar: other.form := fSame3Scalar;
          fTurnedF: other.form := fSameF3;
        else other.form := fSameF3Scalar;
        end;
        o := op[1];
        op[1] := op[2];
        op[2] := o;
        tryform(other);
        op[2] := op[1];
        op[1] := o;
      end;
    fSame2: begin count(2); if arranged(0, n) then put(c or sized_(0) or dnm(op[0].reg, same(1), 0)); end;
    fSame2Scalar: begin count(2); k := single_(0, n); put(c or $50000000 or (LongWord(k) shl 22) or dnm(freg(0), freg(1), 0)); end;
    fSameF2: begin count(2); if arranged(0, n) then put(floats(c, False, op[0].size) or quarter(0) or dnm(op[0].reg, same(1), 0)); end;
    fSameF2Scalar: begin count(2); k := single_(0, 14); put(floats(c, False, k) or $50000000 or dnm(freg(0), freg(1), 0)); end;
    fZero: begin count(3); nought(2, False); if arranged(0, n) then put(c or sized_(0) or dnm(op[0].reg, same(1), 0)); end;
    fZeroScalar: begin count(3); nought(2, False); k := single_(0, XD); put(c or $50C00000 or dnm(freg(0), freg(1), 0)); end;
    fZeroF: begin count(3); nought(2, True); if arranged(0, n) then put(floats(c, False, op[0].size) or quarter(0) or dnm(op[0].reg, same(1), 0)); end;
    fZeroFScalar: begin count(3); nought(2, True); k := single_(0, 14); put(floats(c, False, k) or $50000000 or dnm(freg(0), freg(1), 0)); end;
    { the results are twice as wide. Bit 0 of code: take the upper half (the
      names that end in 2) }
    fDifferent:
      begin
        count(3);
        b := c and 1 <> 0;
        if not arranged(1, n) then Exit;
        if op[1].full <> b then misfit := True;
        put((c and not 1) or sized_(1) or dnm(vec(0, op[1].size + 1, True), op[1].reg, vec(2, op[1].size, b)));
      end;
    fDifferentScalar:
      begin
        count(3);
        k := single_(1, n);
        put(c or $50000000 or (LongWord(k) shl 22) or dnm(fregof(0, 16 shl k), op[1].reg, fregof(2, 8 shl k)));
      end;
    fWide:
      begin
        count(3);
        b := c and 1 <> 0;
        if not arranged(2, n) then Exit;
        if op[2].full <> b then misfit := True;
        put((c and not 1) or sized_(2) or dnm(vec(0, op[2].size + 1, True), vec(1, op[2].size + 1, True), op[2].reg));
      end;
    fNarrow3:
      begin
        count(3);
        if not arranged(0, n) then Exit;
        if op[0].full <> (c and 1 <> 0) then misfit := True;
        put((c and not 1) or sized_(0) or dnm(op[0].reg, vec(1, op[0].size + 1, True), vec(2, op[0].size + 1, True)));
      end;
    fNarrow:
      begin
        count(2);
        if not arranged(0, n) then Exit;
        if op[0].full <> (c and 1 <> 0) then misfit := True;
        put((c and not 1) or sized_(0) or dnm(op[0].reg, vec(1, op[0].size + 1, True), 0));
      end;
    fNarrowScalar: begin count(2); k := single_(0, XBHS); put(c or $50000000 or (LongWord(k) shl 22) or dnm(op[0].reg, fregof(1, 16 shl k), 0)); end;
    fPairLong: begin count(2); if arranged(1, n) then put(c or sized_(1) or dnm(vec(0, op[1].size + 1, op[1].full), op[1].reg, 0)); end;
    fShiftLong:
      begin
        { shll, always by the size of an item }
        count(3);
        if not arranged(1, n) then Exit;
        if op[1].full <> (c and 1 <> 0) then misfit := True;
        if num(2, 0, 64) <> 8 shl op[1].size then bad('only a shift by the size of an item is possible');
        put((c and not 1) or sized_(1) or dnm(vec(0, op[1].size + 1, True), op[1].reg, 0));
      end;
    fConvertLong:
      begin
        count(2);
        if not arranged(1, HS) then Exit;
        if op[1].full <> (c and 1 <> 0) then misfit := True;
        put((c and not 1) or quarter(1) or (LongWord(op[1].size - 1) shl 22) or dnm(vec(0, op[1].size + 1, True), op[1].reg, 0));
      end;
    fConvertNarrow:
      begin
        count(2);
        if not arranged(0, n) then Exit;
        if op[0].full <> (c and 1 <> 0) then misfit := True;
        put((c and not 1) or quarter(0) or (LongWord(op[0].size - 1) shl 22) or dnm(op[0].reg, vec(1, op[0].size + 1, True), 0));
      end;
    fConvertOddScalar: begin count(2); put(c or dnm(fregof(0, 32), fregof(1, 64), 0)); end;
    fAcross:
      begin
        count(2);
        if not arranged(1, BYTES or HALVES or S4S) then Exit;
        put(c or sized_(1) or dnm(fregof(0, 8 shl op[1].size), op[1].reg, 0));
      end;
    fAcrossLong:
      begin
        count(2);
        if not arranged(1, BYTES or HALVES or S4S) then Exit;
        put(c or sized_(1) or dnm(fregof(0, 16 shl op[1].size), op[1].reg, 0));
      end;
    fAcrossF:
      begin
        count(2);
        if not arranged(1, HALVES or S4S) then Exit;
        w := c or quarter(1);
        if op[1].size = 1 then w := w and not LongWord($20000000);
        put(w or dnm(fregof(0, 8 shl op[1].size), op[1].reg, 0));
      end;
    fPairScalar: begin count(2); put(c or dnm(fregof(0, 64), vec(1, 3, True), 0)); end;
    fPairScalarF:
      begin
        count(2);
        k := single_(0, 14);
        w := c;
        if k = 3 then w := w or $400000 else if k = 1 then w := w and not LongWord($20000000);
        if k > 1 then w := w or (vec(1, k, k = 3) shl 5)
        else
        begin
          { of v1.2h, a shape that is only for these }
          w := w or (vec(1, 5, False) shl 5);
          if op[1].group <> 2 then misfit := True;
        end;
        put(w or op[0].reg);
      end;
    { with one item of the last register }
    fItem: begin count(3); if arranged(0, n) then put(c or sized_(0) or (LongWord(op[0].reg)) or (same(1) shl 5) or item(2, op[0].size)); end;
    fItemScalar: begin count(3); k := single_(0, XHS); put(c or $50000000 or (LongWord(k) shl 22) or freg(0) or (freg(1) shl 5) or item(2, k)); end;
    fItemF:
      begin
        count(3);
        if not arranged(0, n) then Exit;
        w := 0;
        if op[0].size > 1 then w := LongWord(op[0].size) shl 22;
        put(c or w or quarter(0) or LongWord(op[0].reg) or (same(1) shl 5) or item(2, op[0].size));
      end;
    fItemFScalar:
      begin
        count(3);
        k := single_(0, 14);
        w := 0;
        if k > 1 then w := LongWord(k) shl 22;
        put(c or w or $50000000 or freg(0) or (freg(1) shl 5) or item(2, k));
      end;
    fItemLong:
      begin
        count(3);
        if not arranged(1, HS) then Exit;
        if op[1].full <> (c and 1 <> 0) then misfit := True;
        put((c and not 1) or sized_(1) or vec(0, op[1].size + 1, True) or (LongWord(op[1].reg) shl 5) or item(2, op[1].size));
      end;
    fItemLongScalar:
      begin
        count(3);
        k := single_(1, XHS);
        put(c or $50000000 or (LongWord(k) shl 22) or fregof(0, 16 shl k) or (LongWord(op[1].reg) shl 5) or item(2, k));
      end;
    fDot: begin count(3); if arranged(0, WORDS) then put(c or quarter(0) or dnm(op[0].reg, vec(1, 0, op[0].full), vec(2, 0, op[0].full))); end;
    fDotItem:
      begin
        count(3);
        if not arranged(0, WORDS) then Exit;
        if not is_(2, oLane) or (op[2].size <> 0) or (op[2].group <> 4) then begin misfit := True; Exit; end;
        if op[2].lane > 3 then bad('there is no such item');
        put(c or quarter(0) or dnm(op[0].reg, vec(1, 0, op[0].full), op[2].reg) or (LongWord(op[2].lane shr 1) shl 11) or (LongWord(op[2].lane and 1) shl 21));
      end;
    { shifts by a number }
    fShiftLeft: begin count(3); if arranged(0, BHSD) then put(c or quarter(0) or amount(2, op[0].size, True) or dnm(op[0].reg, same(1), 0)); end;
    fShiftLeftScalar: begin count(3); k := single_(0, n); put(c or $50000000 or amount(2, k, True) or dnm(freg(0), freg(1), 0)); end;
    fShiftRight: begin count(3); if arranged(0, BHSD) then put(c or quarter(0) or amount(2, op[0].size, False) or dnm(op[0].reg, same(1), 0)); end;
    fShiftRightScalar: begin count(3); k := single_(0, n); put(c or $50000000 or amount(2, k, False) or dnm(freg(0), freg(1), 0)); end;
    fShiftNarrow:
      begin
        count(3);
        if not arranged(0, BHS) then Exit;
        if op[0].full <> (c and 1 <> 0) then misfit := True;
        put((c and not 1) or quarter(0) or amount(2, op[0].size, False) or dnm(op[0].reg, vec(1, op[0].size + 1, True), 0));
      end;
    fShiftNarrowScalar:
      begin
        count(3);
        k := single_(0, XBHS);
        put(c or $50000000 or amount(2, k, False) or dnm(op[0].reg, fregof(1, 16 shl k), 0));
      end;
    fShiftWiden, fWiden:
      begin
        { sxtl is sshll by 0 }
        if not arranged(1, BHS) then Exit;
        if op[1].full <> (c and 1 <> 0) then misfit := True;
        if e.form = fWiden then begin count(2); w := LongWord(8 shl op[1].size) shl 16; end
        else begin count(3); w := amount(2, op[1].size, True); end;
        put((c and not 1) or quarter(1) or w or dnm(vec(0, op[1].size + 1, True), op[1].reg, 0));
      end;
    fFixed: begin count(3); if arranged(0, HS or S2D) then put(c or quarter(0) or amount(2, op[0].size, False) or dnm(op[0].reg, same(1), 0)); end;
    fFixedScalar: begin count(3); k := single_(0, 14); put(c or $50000000 or amount(2, k, False) or dnm(freg(0), freg(1), 0)); end;
    { bit by bit }
    fBitwise: begin count(3); if arranged(0, BYTES) then put(c or quarter(0) or dnm(op[0].reg, same(1), same(2))); end;
    fBitwiseNumber: begin if is_(0, oVector) and (op[0].size in [1, 2]) then vectornumber(c) else misfit := True; end;
    fNot: begin count(2); if arranged(0, BYTES) then put(c or quarter(0) or dnm(op[0].reg, same(1), 0)); end;
    fPermute: begin count(3); if arranged(0, BHSD) then put(c or sized_(0) or dnm(op[0].reg, same(1), same(2))); end;
    fExtractBytes:
      begin
        count(4);
        if arranged(0, BYTES) then
          put(c or quarter(0) or (LongWord(num(3, 0, 7 + 8 * Ord(op[0].full))) shl 11) or dnm(op[0].reg, same(1), same(2)));
      end;
    fTable:
      begin
        count(3);
        if not arranged(0, BYTES) then Exit;
        if not is_(1, oList) or (op[1].size <> 0) or not op[1].full or (op[1].lane >= 0) then begin misfit := True; Exit; end;
        put(c or quarter(0) or (LongWord(op[1].count - 1) shl 13) or dnm(op[0].reg, op[1].reg, same(2)));
      end;
    { to and from single items }
    fDupItem:
      begin
        count(2);
        if not arranged(0, BHSD) then Exit;
        w := item5(1);
        if misfit then Exit;
        if op[1].size <> op[0].size then misfit := True;
        put(c or quarter(0) or dnm(op[0].reg, op[1].reg, w));
      end;
    fDupReg:
      begin
        count(2);
        if not arranged(0, BHSD) then Exit;
        if op[0].size = 3 then w := regof(1, 64) else w := regof(1, 32);
        put(c or quarter(0) or dnm(op[0].reg, w, LongWord(1) shl op[0].size));
      end;
    fDupScalar:
      begin
        count(2);
        k := single_(0, XBHSD);
        w := item5(1);
        if misfit then Exit;
        if op[1].size <> k then misfit := True;
        put(c or dnm(op[0].reg, op[1].reg, w));
      end;
    fInsertReg:
      begin
        count(2);
        w := item5(0);
        if misfit then Exit;
        if op[0].size = 3 then put(c or dnm(op[0].reg, regof(1, 64), w)) else put(c or dnm(op[0].reg, regof(1, 32), w));
      end;
    fInsertItem:
      begin
        count(2);
        w := item5(0);
        item5(1);
        if misfit then Exit;
        if op[0].size <> op[1].size then begin misfit := True; Exit; end;
        put(c or (LongWord(op[1].lane shl op[1].size) shl 11) or dnm(op[0].reg, op[1].reg, w));
      end;
    fToReg:
      begin
        { n: the sizes for w and, 4 higher, those for x registers }
        count(2);
        reg(0);
        w := item5(1);
        if misfit then Exit;
        if op[0].bits = 64 then begin n := n shr 4; w := w or $4000; end;
        if n and (LongWord(1) shl op[1].size) = 0 then begin misfit := True; Exit; end;
        put(c or ((w and $4000) shl 16) or dnm(op[0].reg, op[1].reg, w and 31));
      end;
    fMoveVector: begin count(2); if arranged(0, BHSD or S1D) then put(c or quarter(0) or dnm(op[0].reg, same(1), same(1))); end;
    fVectorNumber: vectornumber(c);
    fVectorFloat:
      begin
        count(2);
        if not arranged(0, HS or S2D) then Exit;
        w := fraction(1);
        case op[0].size of
          1: w := (w shl 8) or 1;       { its own bit, 11 }
          3: w := (w shl 8) or 2;
        else w := w shl 8;
        end;
        put($0F00F400 or quarter(0) or ((w shr 13) shl 16) or (((w shr 8) and 31) shl 5) or (LongWord(w and 1) shl 11) or
          (LongWord(w and 2) shl 28) or LongWord(op[0].reg));
      end;
    fLoadMany: many(c, n);
    fLoadAll: loadall(n);
    { cryptography; n: the arrangement }
    fCrypto2: begin count(2); if arranged(0, n) then put(c or dnm(op[0].reg, same(1), 0)); end;
    fCrypto3: begin count(3); if arranged(0, n) then put(c or dnm(op[0].reg, same(1), same(2))); end;
    fCryptoQ:
      begin
        { registers q or s first, then a vector; 1: s in second place, 2: only two s, 3: only q }
        if n = 2 then begin count(2); put(c or dnm(fregof(0, 32), fregof(1, 32), 0)); Exit; end;
        count(3);
        if n = 1 then w := fregof(1, 32) else w := fregof(1, 128);
        if n = 4 then put(c or dnm(fregof(0, 128), w, vec(2, 3, True))) else put(c or dnm(fregof(0, 128), w, vec(2, 2, True)));
      end;
    fFour: begin count(4); if arranged(0, n) then put(c or (same(3) shl 10) or dnm(op[0].reg, same(1), same(2))); end;
    fRotate: begin count(4); if arranged(0, S2D) then put(c or (LongWord(num(3, 0, 63)) shl 10) or dnm(op[0].reg, same(1), same(2))); end;
    { n 1: fcadd, by 90 or 270; 2: fcmla }
    fComplex:
      begin
        count(4);
        if not arranged(0, HS or S2D) then Exit;
        w := angle(3, n = 1);
        if n = 1 then w := w shl 12 else w := w shl 11;
        put(c or sized_(0) or w or dnm(op[0].reg, same(1), same(2)));
      end;
    fComplexItem:
      begin
        count(4);
        if not arranged(0, HALVES or S4S) then Exit;
        if not is_(2, oLane) or (op[2].size <> op[0].size) or (op[2].group <> 0) then begin misfit := True; Exit; end;
        k := op[2].lane;
        if (k < 0) or (k >= (4 shr op[0].size) * (1 + Ord(op[0].full))) then bad('there is no such item');
        if op[0].size = 1 then w := (LongWord(k shr 1) shl 11) or (LongWord(k and 1) shl 21) else w := LongWord(k) shl 11;
        put(c or sized_(0) or w or (angle(3, False) shl 13) or dnm(op[0].reg, same(1), op[2].reg));
      end;
    fMatrix: begin count(3); if arranged(0, S4S) then put(c or dnm(op[0].reg, vec(1, 0, True), vec(2, 0, True))); end;
    fLongF:
      begin
        count(3);
        if not arranged(0, WORDS) then Exit;
        { .2h is no arrangement of its own: text and compiler give it as size 1 with count 2 }
        if op[0].full then w := dnm(op[0].reg, vec(1, 1, False), vec(2, 1, False))
        else
        begin
          if not is_(1, oVector) or (op[1].size <> 5) or not is_(2, oVector) or (op[2].size <> 5) then misfit := True;
          w := dnm(op[0].reg, op[1].reg, op[2].reg);
        end;
        put(c or quarter(0) or w);
      end;
    fLongFItem:
      begin
        count(3);
        if not arranged(0, WORDS) then Exit;
        if op[0].full then w := vec(1, 1, False)
        else begin if not is_(1, oVector) or (op[1].size <> 5) then misfit := True; w := op[1].reg; end;
        put(c or quarter(0) or LongWord(op[0].reg) or (w shl 5) or item(2, 1));
      end;
  else misfit := True;
  end;
end;

function encode(m: LongInt; op: POperand; ops: LongInt; out code: TCode; out why: ShortString): Boolean;
var i: LongInt;
begin
  armcode.op := op;
  armcode.ops := ops;
  why := '';
  i := -1;
  if (m >= 0) and (m < nnames) then i := names[m].first;
  while i >= 0 do
  begin
    misfit := False;
    wrong := '';
    result_.word := 0;
    result_.fixup := 0;
    result_.which := 0;
    tryform(entries[i]);
    if not misfit and (wrong = '') then
    begin
      code := result_;
      Exit(True);
    end;
    if not misfit then why := wrong;
    i := entries[i].next;
  end;
  if why = '' then why := 'the operands do not fit the instruction';
  FillChar(code, SizeOf(code), 0);
  Result := False;
end;

function reach(kind: LongInt; at: PLongWord; d: Int64): LongInt;

  function bits(count, shift: LongInt): LongInt;
  var v: Int64; mask: LongWord;
  begin
    v := SarInt64(d, 2);
    if (d and 3 <> 0) or (v < -(Int64(1) shl (count - 1))) or (v >= Int64(1) shl (count - 1)) then Exit(2);
    mask := (LongWord(1) shl count) - 1;
    at^ := (at^ and not (mask shl shift)) or ((LongWord(v) and mask) shl shift);
    Result := 1;
  end;

begin
  case kind of
    R_JUMP26, R_CALL26: Result := bits(26, 0);
    R_CONDBR19, R_LDPREL19: Result := bits(19, 5);
    R_TSTBR14: Result := bits(14, 5);
    R_ADRPREL21:
      begin
        if (d < -$100000) or (d > $FFFFF) then Exit(2);
        at^ := (at^ and $9F00001F) or ((LongWord(d) and 3) shl 29) or ((LongWord(SarInt64(d, 2)) and $7FFFF) shl 5);
        Result := 1;
      end;
  else Result := 0;
  end;
end;

{ ---- the table ---- }

const
  { where the kinds of vector instructions begin; U is bit 29 }
  U = $20000000;
  SAME3 = $0E200400;            { + opcode shl 11 }
  MISC = $0E200800;             { + opcode shl 12 }
  ACROSS = $0E300800;           { + opcode shl 12 }
  DIFF = $0E200000;             { + opcode shl 12 }
  ITEM_ = $0F000000;            { + opcode shl 12 }
  SHIFT_ = $0F000400;           { + opcode shl 11 }
  HIGH_ = $800000;              { the second half of the floating-point ones }

{ both on vectors and on single registers }
procedure add3(const s: ShortString; code, sizes, singles: LongWord);
begin
  add(s, fSame3, SAME3 or code, sizes);
  if singles <> 0 then add(s, fSame3Scalar, SAME3 or code, singles);
end;

procedure add3f(const s: ShortString; code: LongWord; single: Boolean);
begin
  add(s, fSameF3, SAME3 or code, HS or S2D);
  if single then add(s, fSameF3Scalar, SAME3 or code);
end;

procedure add2(const s: ShortString; code, sizes, singles: LongWord);
begin
  add(s, fSame2, MISC or code, sizes);
  if singles <> 0 then add(s, fSame2Scalar, MISC or code, singles);
end;

procedure add2f(const s: ShortString; code: LongWord; single: Boolean);
begin
  add(s, fSameF2, MISC or code, HS or S2D);
  if single then add(s, fSameF2Scalar, MISC or code);
end;

{ with a second name for the upper half }
procedure addtwice(const s: ShortString; form: TForm; code: LongWord; sizes: LongWord = 0);
begin
  add(s, form, code, sizes);
  add(s + '2', form, code or 1, sizes);
end;

procedure addright(const s: ShortString; code: LongWord);
begin
  add(s, fShiftRight, SHIFT_ or code);
  add(s, fShiftRightScalar, SHIFT_ or code, XD);
end;

{ the atomic operations, with every order and size }
procedure addatomic(const s: ShortString; form: TForm; code, acquire, release: LongWord);
const SIZES: array[0..2] of string[1] = ('', 'b', 'h');
var i: LongInt; n: LongWord;
begin
  for i := 0 to 2 do
  begin
    n := 0;
    if i > 0 then n := 4 or LongWord(i - 1);
    add(s + SIZES[i], form, code, n);
    if form <> fAtomicStore then
    begin
      add(s + 'a' + SIZES[i], form, code or acquire, n);
      add(s + 'al' + SIZES[i], form, code or acquire or release, n);
    end;
    add(s + 'l' + SIZES[i], form, code or release, n);
  end;
end;

procedure addexclusive(const s: ShortString; code, status: LongWord);
begin
  add(s, fExclusive, code or $7C00, status);
  add(s + 'b', fExclusiveSize, code or $7C00, status or 4);
  add(s + 'h', fExclusiveSize, code or $7C00, status or 4 or 16);
end;

procedure build;
const
  OPERATIONS: array[0..7] of string[4] = ('add', 'clr', 'eor', 'set', 'smax', 'smin', 'umax', 'umin');
  CRCS: array[0..3] of string[1] = ('b', 'h', 'w', 'x');
  KEYS: array[0..3] of string[2] = ('ia', 'ib', 'da', 'db');
var i: LongInt;
begin
  for i := 0 to High(buckets) do buckets[i] := -1;
  { arithmetic }
  add('add', fAddSub, 0);
  add('adds', fAddSub, $20000000);
  add('sub', fAddSub, $40000000);
  add('subs', fAddSub, $60000000);
  add('cmp', fCompare, $60000000);
  add('cmn', fCompare, $20000000);
  add('neg', fNegate, $40000000);
  add('negs', fNegate, $60000000);
  add('adc', fThree, $1A000000);
  add('adcs', fThree, $3A000000);
  add('sbc', fThree, $5A000000);
  add('sbcs', fThree, $7A000000);
  add('ngc', fTwo, $5A000000);
  add('ngcs', fTwo, $7A000000);
  add('madd', fMultiply4, $1B000000);
  add('msub', fMultiply4, $1B008000);
  add('mul', fMultiply, $1B000000);
  add('mneg', fMultiply, $1B008000);
  add('smaddl', fLong4, $1B200000);
  add('smsubl', fLong4, $1B208000);
  add('umaddl', fLong4, $1BA00000);
  add('umsubl', fLong4, $1BA08000);
  add('smull', fLong, $1B200000);
  add('smnegl', fLong, $1B208000);
  add('umull', fLong, $1BA00000);
  add('umnegl', fLong, $1BA08000);
  add('smulh', fHigh, $1B400000);
  add('umulh', fHigh, $1BC00000);
  add('udiv', fThree, $1AC00800);
  add('sdiv', fThree, $1AC00C00);
  for i := 0 to 3 do
  begin
    add('crc32' + CRCS[i], fCrc, $1AC04000 or (LongWord(i) shl 10) or (LongWord(Ord(i = 3)) shl 31));
    add('crc32c' + CRCS[i], fCrc, $1AC05000 or (LongWord(i) shl 10) or (LongWord(Ord(i = 3)) shl 31));
  end;
  { logic }
  add('and', fLogic, $0A000000);
  add('orr', fLogic, $2A000000);
  add('eor', fLogic, $4A000000);
  add('ands', fLogic, $6A000000);
  add('bic', fLogic, $0A200000);
  add('orn', fLogic, $2A200000);
  add('eon', fLogic, $4A200000);
  add('bics', fLogic, $6A200000);
  add('tst', fTest, $6A000000);
  add('mvn', fInvert, $2A200000);
  add('mov', fMove, 0);
  add('movn', fMoveWide, $12800000);
  add('movz', fMoveWide, $52800000);
  add('movk', fMoveWide, $72800000);
  { shifts and fields }
  add('lsl', fShift, 0);
  add('lsr', fShift, 1);
  add('asr', fShift, 2);
  add('ror', fShift, 3);
  add('lslv', fThree, $1AC02000);
  add('lsrv', fThree, $1AC02400);
  add('asrv', fThree, $1AC02800);
  add('rorv', fThree, $1AC02C00);
  add('sbfm', fBitfield, 0);
  add('bfm', fBitfield, 1);
  add('ubfm', fBitfield, 2);
  add('sbfx', fExtract, 0);
  add('bfxil', fExtract, 1);
  add('ubfx', fExtract, 2);
  add('sbfiz', fInsert, 0);
  add('bfi', fInsert, 1);
  add('ubfiz', fInsert, 2);
  add('bfc', fClear, 0);
  add('sxtb', fExtend, 0, 7);
  add('sxth', fExtend, 0, 15);
  add('sxtw', fExtend, 0, 31);
  add('uxtb', fExtend, 2, 7);
  add('uxth', fExtend, 2, 15);
  add('uxtw', fExtend, 2, 31);
  add('extr', fExtr, $13800000);
  add('rbit', fReverse, $5AC00000);
  add('rev16', fReverse, $5AC00400);
  add('rev32', fReverse, $5AC00800, 1);
  add('rev', fReverse, $5AC00800, 2);
  add('rev64', fReverse, $5AC00C00, 1);
  add('clz', fReverse, $5AC01000);
  add('cls', fReverse, $5AC01400);
  add('ctz', fReverse, $5AC01800);
  { on a condition }
  add('csel', fSelect, $1A800000);
  add('csinc', fSelect, $1A800400);
  add('csinv', fSelect, $5A800000);
  add('csneg', fSelect, $5A800400);
  add('cset', fSet, $1A9F07E0);
  add('csetm', fSet, $5A9F03E0);
  add('cinc', fSelectOne, $1A800400);
  add('cinv', fSelectOne, $5A800000);
  add('cneg', fSelectOne, $5A800400);
  add('ccmp', fCondCompare, $7A400000);
  add('ccmn', fCondCompare, $3A400000);
  add('cfinv', fPlain, $D500401F);
  { branches }
  add('b', fBranch, $14000000, R_JUMP26);
  add('bl', fBranch, $94000000, R_CALL26);
  add('b.', fBranchIf, $54000000);
  add('cbz', fBranchZero, $34000000);
  add('cbnz', fBranchZero, $35000000);
  add('tbz', fBranchBit, $36000000);
  add('tbnz', fBranchBit, $37000000);
  add('br', fBranchReg, $D61F0000);
  add('blr', fBranchReg, $D63F0000);
  add('ret', fReturn, $D65F0000);
  add('eret', fPlain, $D69F03E0);
  add('drps', fPlain, $D6BF03E0);
  { addresses }
  add('adr', fAddress, $10000000);
  add('adrp', fPage, $90000000);
  { memory }
  add('ldr', fLoad, 1);
  add('str', fLoad, 0);
  add('ldur', fLoad, 1, 1);
  add('stur', fLoad, 0, 1);
  add('ldtr', fLoad, 1, 2);
  add('sttr', fLoad, 0, 2);
  add('ldrb', fSized, 4);
  add('ldrh', fSized, 5);
  add('strb', fSized, 0);
  add('strh', fSized, 1);
  add('ldrsb', fSized, 12);
  add('ldrsh', fSized, 13);
  add('ldrsw', fSized, 14);
  add('ldurb', fSized, 4, 1);
  add('ldurh', fSized, 5, 1);
  add('sturb', fSized, 0, 1);
  add('sturh', fSized, 1, 1);
  add('ldursb', fSized, 12, 1);
  add('ldursh', fSized, 13, 1);
  add('ldursw', fSized, 14, 1);
  add('ldtrb', fSized, 4, 2);
  add('ldtrh', fSized, 5, 2);
  add('sttrb', fSized, 0, 2);
  add('sttrh', fSized, 1, 2);
  add('ldtrsb', fSized, 12, 2);
  add('ldtrsh', fSized, 13, 2);
  add('ldtrsw', fSized, 14, 2);
  add('prfm', fPrefetch, 0);
  add('prfum', fPrefetch, 0, 1);
  add('ldp', fPair, 1);
  add('stp', fPair, 0);
  add('ldpsw', fPair, 3);
  add('ldnp', fPair, 5);
  add('stnp', fPair, 4);
  addexclusive('ldxr', $08400000, 0);
  addexclusive('ldaxr', $08408000, 0);
  addexclusive('ldar', $08C08000, 0);
  addexclusive('ldlar', $08C00000, 0);
  addexclusive('stlr', $08808000, 0);
  addexclusive('stllr', $08800000, 0);
  addexclusive('stxr', $08000000, 1);
  addexclusive('stlxr', $08008000, 1);
  add('ldapr', fExclusive, $38BFC000);
  add('stlur', fRelease, $99000000);
  add('ldapur', fRelease, $99400000);
  add('ldapursw', fRelease, $99800000, 3);
  add('stlurb', fRelease, $19000000, 1);
  add('ldapurb', fRelease, $19400000, 1);
  add('ldapursb', fRelease, $19000000, 2);
  add('stlurh', fRelease, $59000000, 1);
  add('ldapurh', fRelease, $59400000, 1);
  add('ldapursh', fRelease, $59000000, 2);
  add('ldaprb', fExclusiveSize, $38BFC000, 4);
  add('ldaprh', fExclusiveSize, $38BFC000, 4 or 16);
  add('ldxp', fExclusivePair, $08600000);
  add('ldaxp', fExclusivePair, $08608000);
  add('stxp', fExclusivePair, $08200000, 1);
  add('stlxp', fExclusivePair, $08208000, 1);
  { all at once }
  for i := 0 to 7 do
  begin
    addatomic('ld' + OPERATIONS[i], fAtomic, $38200000 or (LongWord(i) shl 12), $800000, $400000);
    addatomic('st' + OPERATIONS[i], fAtomicStore, $38200000 or (LongWord(i) shl 12), 0, $400000);
  end;
  addatomic('swp', fSwap, $38208000, $800000, $400000);
  addatomic('cas', fSwap, $08A07C00, $400000, $8000);
  add('casp', fSwapPair, $08207C00);
  add('caspa', fSwapPair, $08607C00);
  add('caspal', fSwapPair, $0860FC00);
  add('caspl', fSwapPair, $0820FC00);
  { the system }
  add('svc', fNumber16, $D4000001);
  add('hvc', fNumber16, $D4000002);
  add('smc', fNumber16, $D4000003);
  add('brk', fNumber16, $D4200000);
  add('hlt', fNumber16, $D4400000);
  add('dcps1', fNumber16, $D4A00001, 1);
  add('dcps2', fNumber16, $D4A00002, 1);
  add('dcps3', fNumber16, $D4A00003, 1);
  add('udf', fNumber16, 0, 2);
  add('hint', fHint, $D503201F);
  add('nop', fPlain, NOP);
  add('yield', fPlain, $D503203F);
  add('wfe', fPlain, $D503205F);
  add('wfi', fPlain, $D503207F);
  add('sev', fPlain, $D503209F);
  add('sevl', fPlain, $D50320BF);
  add('csdb', fPlain, $D503229F);
  add('esb', fPlain, $D503221F);
  add('dgh', fPlain, $D50320DF);
  add('clrbhb', fPlain, $D50322DF);
  add('pacm', fPlain, $D50324FF);
  add('tsb', fSync, $D503225F, 1);
  add('gcsb', fSync, $D503227F, 2);
  add('chkfeat', fSync, $D503251F);
  add('bti', fTarget, $D503241F);
  add('ssbb', fPlain, $D503309F);
  add('pssbb', fPlain, $D503349F);
  add('sb', fPlain, $D50330FF);
  add('xaflag', fPlain, $D500403F);
  add('axflag', fPlain, $D500405F);
  add('rmif', fFlagsRotate, $BA000400);
  add('setf8', fFlags, $3A00080D);
  add('setf16', fFlags, $3A00480D);
  add('sys', fSystem, $D5080000);
  add('sysl', fSystemLoad, $D5280000);
  add('cfp', fRestrict, $D50B7380);
  add('dvp', fRestrict, $D50B73A0);
  add('cosp', fRestrict, $D50B73C0);
  add('cpp', fRestrict, $D50B73E0);
  add('clrex', fClearEx, $D503305F);
  add('dsb', fBarrier, $D503309F);
  add('dmb', fBarrier, $D50330BF);
  add('isb', fBarrier, $D50330DF);
  add('mrs', fFromSystem, $D5200000);
  add('msr', fToSystem, $D5000000);
  add('tlbi', fUpkeep, 0);
  add('ic', fUpkeep, 1);
  add('dc', fUpkeep, 2);
  add('at', fUpkeep, 3);
  { signed pointers }
  add('paciaz', fPlain, $D503231F);
  add('paciasp', fPlain, $D503233F);
  add('pacibz', fPlain, $D503235F);
  add('pacibsp', fPlain, $D503237F);
  add('autiaz', fPlain, $D503239F);
  add('autiasp', fPlain, $D50323BF);
  add('autibz', fPlain, $D50323DF);
  add('autibsp', fPlain, $D50323FF);
  add('pacia1716', fPlain, $D503211F);
  add('pacib1716', fPlain, $D503215F);
  add('autia1716', fPlain, $D503219F);
  add('autib1716', fPlain, $D50321DF);
  add('xpaclri', fPlain, $D50320FF);
  add('xpaci', fPointer1, $DAC143E0);
  add('xpacd', fPointer1, $DAC147E0);
  add('pacga', fPointerGeneric, $9AC03000);
  add('retaa', fPlain, $D65F0BFF);
  add('retab', fPlain, $D65F0FFF);
  add('eretaa', fPlain, $D69F0BFF);
  add('eretab', fPlain, $D69F0FFF);
  for i := 0 to 3 do
  begin
    if i < 2 then
    begin
      add('bra' + KEYS[i][2], fBranchSigned, $D71F0800 or (LongWord(i) shl 10));
      add('blra' + KEYS[i][2], fBranchSigned, $D73F0800 or (LongWord(i) shl 10));
      add('bra' + KEYS[i][2] + 'z', fBranchReg, $D61F081F or (LongWord(i) shl 10));
      add('blra' + KEYS[i][2] + 'z', fBranchReg, $D63F081F or (LongWord(i) shl 10));
      add('ldra' + KEYS[i][2], fLoadSigned, $F8200400 or (LongWord(i) shl 23));
    end;
    add('pac' + KEYS[i], fPointer2, $DAC10000 or (LongWord(i) shl 10));
    add('aut' + KEYS[i], fPointer2, $DAC11000 or (LongWord(i) shl 10));
    add('pac' + KEYS[i][1] + 'z' + KEYS[i][2], fPointer1, $DAC123E0 or (LongWord(i) shl 10));
    add('aut' + KEYS[i][1] + 'z' + KEYS[i][2], fPointer1, $DAC133E0 or (LongWord(i) shl 10));
  end;
  { floating point }
  add('fmov', fFloatMove, 0);
  add('fabs', fFloat1, $1E20C000);
  add('fneg', fFloat1, $1E214000);
  add('fsqrt', fFloat1, $1E21C000);
  add('frintn', fFloat1, $1E244000);
  add('frintp', fFloat1, $1E24C000);
  add('frintm', fFloat1, $1E254000);
  add('frintz', fFloat1, $1E25C000);
  add('frinta', fFloat1, $1E264000);
  add('frintx', fFloat1, $1E274000);
  add('frinti', fFloat1, $1E27C000);
  add('frint32z', fFloat1, $1E284000, 1);
  add('frint32x', fFloat1, $1E28C000, 1);
  add('frint64z', fFloat1, $1E294000, 1);
  add('frint64x', fFloat1, $1E29C000, 1);
  add('fcvt', fFloatConvert, $1E224000);
  add('fmul', fFloat2, $1E200800);
  add('fdiv', fFloat2, $1E201800);
  add('fadd', fFloat2, $1E202800);
  add('fsub', fFloat2, $1E203800);
  add('fmax', fFloat2, $1E204800);
  add('fmin', fFloat2, $1E205800);
  add('fmaxnm', fFloat2, $1E206800);
  add('fminnm', fFloat2, $1E207800);
  add('fnmul', fFloat2, $1E208800);
  add('fmadd', fFloat3, $1F000000);
  add('fmsub', fFloat3, $1F008000);
  add('fnmadd', fFloat3, $1F200000);
  add('fnmsub', fFloat3, $1F208000);
  add('fcmp', fFloatCompare, $1E202000);
  add('fcmpe', fFloatCompare, $1E202010);
  add('fccmp', fFloatCondCompare, $1E200400);
  add('fccmpe', fFloatCondCompare, $1E200410);
  add('fcsel', fFloatSelect, $1E200C00);
  add('scvtf', fFromInt, $1E020000);
  add('ucvtf', fFromInt, $1E030000);
  add('fcvtns', fToInt, $1E000000);
  add('fcvtnu', fToInt, $1E010000);
  add('fcvtas', fToInt, $1E040000);
  add('fcvtau', fToInt, $1E050000);
  add('fcvtps', fToInt, $1E080000);
  add('fcvtpu', fToInt, $1E090000);
  add('fcvtms', fToInt, $1E100000);
  add('fcvtmu', fToInt, $1E110000);
  add('fcvtzs', fToInt, $1E180000, 1);
  add('fcvtzu', fToInt, $1E190000, 1);
  add('fjcvtzs', fToIntExact, $1E7E0000);

  { ---- vectors: three alike ---- }
  add3('shadd', 0 shl 11, BHS, 0);
  add3('sqadd', 1 shl 11, BHSD, XBHSD);
  add3('srhadd', 2 shl 11, BHS, 0);
  add3('shsub', 4 shl 11, BHS, 0);
  add3('sqsub', 5 shl 11, BHSD, XBHSD);
  add3('cmgt', 6 shl 11, BHSD, XD);
  add3('cmge', 7 shl 11, BHSD, XD);
  add3('sshl', 8 shl 11, BHSD, XD);
  add3('sqshl', 9 shl 11, BHSD, XBHSD);
  add3('srshl', 10 shl 11, BHSD, XD);
  add3('sqrshl', 11 shl 11, BHSD, XBHSD);
  add3('smax', 12 shl 11, BHS, 0);
  add3('smin', 13 shl 11, BHS, 0);
  add3('sabd', 14 shl 11, BHS, 0);
  add3('saba', 15 shl 11, BHS, 0);
  add3('add', 16 shl 11, BHSD, XD);
  add3('cmtst', 17 shl 11, BHSD, XD);
  add3('mla', 18 shl 11, BHS, 0);
  add3('mul', 19 shl 11, BHS, 0);
  add3('smaxp', 20 shl 11, BHS, 0);
  add3('sminp', 21 shl 11, BHS, 0);
  add3('sqdmulh', 22 shl 11, HS, XHS);
  add3('addp', 23 shl 11, BHSD, 0);
  add3('uhadd', U or 0 shl 11, BHS, 0);
  add3('uqadd', U or 1 shl 11, BHSD, XBHSD);
  add3('urhadd', U or 2 shl 11, BHS, 0);
  add3('uhsub', U or 4 shl 11, BHS, 0);
  add3('uqsub', U or 5 shl 11, BHSD, XBHSD);
  add3('cmhi', U or 6 shl 11, BHSD, XD);
  add3('cmhs', U or 7 shl 11, BHSD, XD);
  add3('ushl', U or 8 shl 11, BHSD, XD);
  add3('uqshl', U or 9 shl 11, BHSD, XBHSD);
  add3('urshl', U or 10 shl 11, BHSD, XD);
  add3('uqrshl', U or 11 shl 11, BHSD, XBHSD);
  add3('umax', U or 12 shl 11, BHS, 0);
  add3('umin', U or 13 shl 11, BHS, 0);
  add3('uabd', U or 14 shl 11, BHS, 0);
  add3('uaba', U or 15 shl 11, BHS, 0);
  add3('sub', U or 16 shl 11, BHSD, XD);
  add3('cmeq', U or 17 shl 11, BHSD, XD);
  add3('mls', U or 18 shl 11, BHS, 0);
  add3('pmul', U or 19 shl 11, BYTES, 0);
  add3('umaxp', U or 20 shl 11, BHS, 0);
  add3('uminp', U or 21 shl 11, BHS, 0);
  add3('sqrdmulh', U or 22 shl 11, HS, XHS);
  add('sqrdmlah', fSame3, $2E008400, HS);
  add('sqrdmlah', fSame3Scalar, $2E008400, XHS);
  add('sqrdmlsh', fSame3, $2E008C00, HS);
  add('sqrdmlsh', fSame3Scalar, $2E008C00, XHS);
  { floating point }
  add3f('fmaxnm', 24 shl 11, False);
  add3f('fmla', 25 shl 11, False);
  add3f('fadd', 26 shl 11, False);
  add3f('fmulx', 27 shl 11, True);
  add3f('fcmeq', 28 shl 11, True);
  add3f('fmax', 30 shl 11, False);
  add3f('frecps', 31 shl 11, True);
  add3f('fminnm', HIGH_ or 24 shl 11, False);
  add3f('fmls', HIGH_ or 25 shl 11, False);
  add3f('fsub', HIGH_ or 26 shl 11, False);
  add3f('fmin', HIGH_ or 30 shl 11, False);
  add3f('frsqrts', HIGH_ or 31 shl 11, True);
  add3f('fmaxnmp', U or 24 shl 11, False);
  add3f('faddp', U or 26 shl 11, False);
  add3f('fmul', U or 27 shl 11, False);
  add3f('fcmge', U or 28 shl 11, True);
  add3f('facge', U or 29 shl 11, True);
  add3f('fmaxp', U or 30 shl 11, False);
  add3f('fdiv', U or 31 shl 11, False);
  add3f('fminnmp', U or HIGH_ or 24 shl 11, False);
  add3f('fabd', U or HIGH_ or 26 shl 11, True);
  add3f('fcmgt', U or HIGH_ or 28 shl 11, True);
  add3f('facgt', U or HIGH_ or 29 shl 11, True);
  add3f('fminp', U or HIGH_ or 30 shl 11, False);
  { less is greater the other way round }
  add('cmle', fTurned, SAME3 or 7 shl 11, BHSD);
  add('cmle', fTurnedScalar, SAME3 or 7 shl 11, XD);
  add('cmlt', fTurned, SAME3 or 6 shl 11, BHSD);
  add('cmlt', fTurnedScalar, SAME3 or 6 shl 11, XD);
  add('cmls', fTurned, SAME3 or U or 7 shl 11, BHSD);
  add('cmls', fTurnedScalar, SAME3 or U or 7 shl 11, XD);
  add('cmlo', fTurned, SAME3 or U or 6 shl 11, BHSD);
  add('cmlo', fTurnedScalar, SAME3 or U or 6 shl 11, XD);
  add('fcmle', fTurnedF, SAME3 or U or 28 shl 11, HS or S2D);
  add('fcmle', fTurnedFScalar, SAME3 or U or 28 shl 11);
  add('fcmlt', fTurnedF, SAME3 or U or HIGH_ or 28 shl 11, HS or S2D);
  add('fcmlt', fTurnedFScalar, SAME3 or U or HIGH_ or 28 shl 11);
  add('facle', fTurnedF, SAME3 or U or 29 shl 11, HS or S2D);
  add('facle', fTurnedFScalar, SAME3 or U or 29 shl 11);
  add('faclt', fTurnedF, SAME3 or U or HIGH_ or 29 shl 11, HS or S2D);
  add('faclt', fTurnedFScalar, SAME3 or U or HIGH_ or 29 shl 11);
  { two }
  add2('rev64', 0 shl 12, BHS, 0);
  add2('rev16', 1 shl 12, BYTES, 0);
  add2('rev32', U or 0 shl 12, BYTES or HALVES, 0);
  add2('suqadd', 3 shl 12, BHSD, XBHSD);
  add2('usqadd', U or 3 shl 12, BHSD, XBHSD);
  add2('cls', 4 shl 12, BHS, 0);
  add2('clz', U or 4 shl 12, BHS, 0);
  add2('cnt', 5 shl 12, BYTES, 0);
  add2('sqabs', 7 shl 12, BHSD, XBHSD);
  add2('sqneg', U or 7 shl 12, BHSD, XBHSD);
  add2('abs', 11 shl 12, BHSD, XD);
  add2('neg', U or 11 shl 12, BHSD, XD);
  add('not', fNot, $2E205800);
  add('mvn', fNot, $2E205800);
  add('rbit', fNot, $2E605800);
  add('urecpe', fSameF2, MISC or HIGH_ or 28 shl 12, WORDS);
  add('ursqrte', fSameF2, MISC or U or HIGH_ or 28 shl 12, WORDS);
  add2f('frintn', 24 shl 12, False);
  add2f('frintm', 25 shl 12, False);
  add2f('fcvtns', 26 shl 12, True);
  add2f('fcvtms', 27 shl 12, True);
  add2f('fcvtas', 28 shl 12, True);
  add2f('scvtf', 29 shl 12, True);
  add2f('fabs', HIGH_ or 15 shl 12, False);
  add2f('frintp', HIGH_ or 24 shl 12, False);
  add2f('frintz', HIGH_ or 25 shl 12, False);
  add2f('fcvtps', HIGH_ or 26 shl 12, True);
  add2f('fcvtzs', HIGH_ or 27 shl 12, True);
  add2f('frecpe', HIGH_ or 29 shl 12, True);
  add('frecpx', fSameF2Scalar, MISC or HIGH_ or 31 shl 12);
  add2f('frinta', U or 24 shl 12, False);
  add2f('frintx', U or 25 shl 12, False);
  add2f('fcvtnu', U or 26 shl 12, True);
  add2f('fcvtmu', U or 27 shl 12, True);
  add2f('fcvtau', U or 28 shl 12, True);
  add2f('ucvtf', U or 29 shl 12, True);
  add2f('fneg', U or HIGH_ or 15 shl 12, False);
  add2f('frinti', U or HIGH_ or 25 shl 12, False);
  add('frint32z', fSameF2, MISC or 30 shl 12, WORDS or S2D);
  add('frint32x', fSameF2, MISC or U or 30 shl 12, WORDS or S2D);
  add('frint64z', fSameF2, MISC or 31 shl 12, WORDS or S2D);
  add('frint64x', fSameF2, MISC or U or 31 shl 12, WORDS or S2D);
  add2f('fcvtpu', U or HIGH_ or 26 shl 12, True);
  add2f('fcvtzu', U or HIGH_ or 27 shl 12, True);
  add2f('frsqrte', U or HIGH_ or 29 shl 12, True);
  add2f('fsqrt', U or HIGH_ or 31 shl 12, False);
  { against zero }
  add('cmgt', fZero, MISC or 8 shl 12, BHSD);
  add('cmgt', fZeroScalar, MISC or 8 shl 12);
  add('cmeq', fZero, MISC or 9 shl 12, BHSD);
  add('cmeq', fZeroScalar, MISC or 9 shl 12);
  add('cmlt', fZero, MISC or 10 shl 12, BHSD);
  add('cmlt', fZeroScalar, MISC or 10 shl 12);
  add('cmge', fZero, MISC or U or 8 shl 12, BHSD);
  add('cmge', fZeroScalar, MISC or U or 8 shl 12);
  add('cmle', fZero, MISC or U or 9 shl 12, BHSD);
  add('cmle', fZeroScalar, MISC or U or 9 shl 12);
  add('fcmgt', fZeroF, MISC or HIGH_ or 12 shl 12, HS or S2D);
  add('fcmgt', fZeroFScalar, MISC or HIGH_ or 12 shl 12);
  add('fcmeq', fZeroF, MISC or HIGH_ or 13 shl 12, HS or S2D);
  add('fcmeq', fZeroFScalar, MISC or HIGH_ or 13 shl 12);
  add('fcmlt', fZeroF, MISC or HIGH_ or 14 shl 12, HS or S2D);
  add('fcmlt', fZeroFScalar, MISC or HIGH_ or 14 shl 12);
  add('fcmge', fZeroF, MISC or U or HIGH_ or 12 shl 12, HS or S2D);
  add('fcmge', fZeroFScalar, MISC or U or HIGH_ or 12 shl 12);
  add('fcmle', fZeroF, MISC or U or HIGH_ or 13 shl 12, HS or S2D);
  add('fcmle', fZeroFScalar, MISC or U or HIGH_ or 13 shl 12);
  { to twice the width, and to half of it }
  addtwice('saddl', fDifferent, DIFF or 0 shl 12, BHS);
  addtwice('ssubl', fDifferent, DIFF or 2 shl 12, BHS);
  addtwice('sabal', fDifferent, DIFF or 5 shl 12, BHS);
  addtwice('sabdl', fDifferent, DIFF or 7 shl 12, BHS);
  addtwice('smlal', fDifferent, DIFF or 8 shl 12, BHS);
  addtwice('sqdmlal', fDifferent, DIFF or 9 shl 12, HS);
  addtwice('smlsl', fDifferent, DIFF or 10 shl 12, BHS);
  addtwice('sqdmlsl', fDifferent, DIFF or 11 shl 12, HS);
  addtwice('smull', fDifferent, DIFF or 12 shl 12, BHS);
  addtwice('sqdmull', fDifferent, DIFF or 13 shl 12, HS);
  addtwice('pmull', fDifferent, DIFF or 14 shl 12, BYTES or S1D or S2D);
  addtwice('uaddl', fDifferent, DIFF or U or 0 shl 12, BHS);
  addtwice('usubl', fDifferent, DIFF or U or 2 shl 12, BHS);
  addtwice('uabal', fDifferent, DIFF or U or 5 shl 12, BHS);
  addtwice('uabdl', fDifferent, DIFF or U or 7 shl 12, BHS);
  addtwice('umlal', fDifferent, DIFF or U or 8 shl 12, BHS);
  addtwice('umlsl', fDifferent, DIFF or U or 10 shl 12, BHS);
  addtwice('umull', fDifferent, DIFF or U or 12 shl 12, BHS);
  add('sqdmlal', fDifferentScalar, DIFF or 9 shl 12, XHS);
  add('sqdmlsl', fDifferentScalar, DIFF or 11 shl 12, XHS);
  add('sqdmull', fDifferentScalar, DIFF or 13 shl 12, XHS);
  addtwice('saddw', fWide, DIFF or 1 shl 12, BHS);
  addtwice('ssubw', fWide, DIFF or 3 shl 12, BHS);
  addtwice('uaddw', fWide, DIFF or U or 1 shl 12, BHS);
  addtwice('usubw', fWide, DIFF or U or 3 shl 12, BHS);
  addtwice('addhn', fNarrow3, DIFF or 4 shl 12, BHS);
  addtwice('subhn', fNarrow3, DIFF or 6 shl 12, BHS);
  addtwice('raddhn', fNarrow3, DIFF or U or 4 shl 12, BHS);
  addtwice('rsubhn', fNarrow3, DIFF or U or 6 shl 12, BHS);
  addtwice('xtn', fNarrow, MISC or $10000 or 2 shl 12, BHS);
  addtwice('sqxtn', fNarrow, MISC or $10000 or 4 shl 12, BHS);
  addtwice('sqxtun', fNarrow, MISC or U or $10000 or 2 shl 12, BHS);
  addtwice('uqxtn', fNarrow, MISC or U or $10000 or 4 shl 12, BHS);
  add('sqxtn', fNarrowScalar, MISC or $10000 or 4 shl 12);
  add('sqxtun', fNarrowScalar, MISC or U or $10000 or 2 shl 12);
  add('uqxtn', fNarrowScalar, MISC or U or $10000 or 4 shl 12);
  add('saddlp', fPairLong, MISC or 2 shl 12, BHS);
  add('uaddlp', fPairLong, MISC or U or 2 shl 12, BHS);
  add('sadalp', fPairLong, MISC or 6 shl 12, BHS);
  add('uadalp', fPairLong, MISC or U or 6 shl 12, BHS);
  addtwice('shll', fShiftLong, MISC or U or $10000 or 3 shl 12, BHS);
  addtwice('fcvtl', fConvertLong, $0E217800);
  addtwice('fcvtn', fConvertNarrow, $0E216800, HS);
  addtwice('fcvtxn', fConvertNarrow, $2E216800, WORDS);
  add('fcvtxn', fConvertOddScalar, $7E616800);
  { to one }
  add('addv', fAcross, ACROSS or 27 shl 12);
  add('smaxv', fAcross, ACROSS or 10 shl 12);
  add('sminv', fAcross, ACROSS or 26 shl 12);
  add('umaxv', fAcross, ACROSS or U or 10 shl 12);
  add('uminv', fAcross, ACROSS or U or 26 shl 12);
  add('saddlv', fAcrossLong, ACROSS or 3 shl 12);
  add('uaddlv', fAcrossLong, ACROSS or U or 3 shl 12);
  add('fmaxnmv', fAcrossF, $2E30C800);
  add('fmaxv', fAcrossF, $2E30F800);
  add('fminnmv', fAcrossF, $2EB0C800);
  add('fminv', fAcrossF, $2EB0F800);
  add('addp', fPairScalar, $5EF1B800);
  add('faddp', fPairScalarF, $7E30D800);
  add('fmaxnmp', fPairScalarF, $7E30C800);
  add('fmaxp', fPairScalarF, $7E30F800);
  add('fminnmp', fPairScalarF, $7EB0C800);
  add('fminp', fPairScalarF, $7EB0F800);
  { with one item }
  add('mul', fItem, ITEM_ or 8 shl 12, HS);
  add('mla', fItem, ITEM_ or U or 0 shl 12, HS);
  add('mls', fItem, ITEM_ or U or 4 shl 12, HS);
  add('sqdmulh', fItem, ITEM_ or 12 shl 12, HS);
  add('sqdmulh', fItemScalar, ITEM_ or 12 shl 12);
  add('sqrdmulh', fItem, ITEM_ or 13 shl 12, HS);
  add('sqrdmulh', fItemScalar, ITEM_ or 13 shl 12);
  add('sqrdmlah', fItem, ITEM_ or U or 13 shl 12, HS);
  add('sqrdmlah', fItemScalar, ITEM_ or U or 13 shl 12);
  add('sqrdmlsh', fItem, ITEM_ or U or 15 shl 12, HS);
  add('sqrdmlsh', fItemScalar, ITEM_ or U or 15 shl 12);
  add('fmla', fItemF, ITEM_ or 1 shl 12, HS or S2D);
  add('fmla', fItemFScalar, ITEM_ or 1 shl 12);
  add('fmls', fItemF, ITEM_ or 5 shl 12, HS or S2D);
  add('fmls', fItemFScalar, ITEM_ or 5 shl 12);
  add('fmul', fItemF, ITEM_ or 9 shl 12, HS or S2D);
  add('fmul', fItemFScalar, ITEM_ or 9 shl 12);
  add('fmulx', fItemF, ITEM_ or U or 9 shl 12, HS or S2D);
  add('fmulx', fItemFScalar, ITEM_ or U or 9 shl 12);
  addtwice('smlal', fItemLong, ITEM_ or 2 shl 12);
  addtwice('smlsl', fItemLong, ITEM_ or 6 shl 12);
  addtwice('smull', fItemLong, ITEM_ or 10 shl 12);
  addtwice('umlal', fItemLong, ITEM_ or U or 2 shl 12);
  addtwice('umlsl', fItemLong, ITEM_ or U or 6 shl 12);
  addtwice('umull', fItemLong, ITEM_ or U or 10 shl 12);
  addtwice('sqdmlal', fItemLong, ITEM_ or 3 shl 12);
  addtwice('sqdmlsl', fItemLong, ITEM_ or 7 shl 12);
  addtwice('sqdmull', fItemLong, ITEM_ or 11 shl 12);
  add('sqdmlal', fItemLongScalar, ITEM_ or 3 shl 12);
  add('sqdmlsl', fItemLongScalar, ITEM_ or 7 shl 12);
  add('sqdmull', fItemLongScalar, ITEM_ or 11 shl 12);
  add('sdot', fDot, $0E809400);
  add('udot', fDot, $2E809400);
  add('usdot', fDot, $0E809C00);
  add('sdot', fDotItem, $0F80E000);
  add('udot', fDotItem, $2F80E000);
  add('usdot', fDotItem, $0F80F000);
  add('sudot', fDotItem, $0F00F000);
  add('smmla', fMatrix, $4E80A400);
  add('ummla', fMatrix, $6E80A400);
  add('usmmla', fMatrix, $4E80AC00);
  add('fmlal', fLongF, $0E20EC00);
  add('fmlsl', fLongF, $0EA0EC00);
  add('fmlal2', fLongF, $2E20CC00);
  add('fmlsl2', fLongF, $2EA0CC00);
  add('fmlal', fLongFItem, $0F800000);
  add('fmlsl', fLongFItem, $0F804000);
  add('fmlal2', fLongFItem, $2F808000);
  add('fmlsl2', fLongFItem, $2F80C000);
  add('fcadd', fComplex, $2E00E400, 1);
  add('fcmla', fComplex, $2E00C400, 2);
  add('fcmla', fComplexItem, $2F001000);
  { shifts }
  add('shl', fShiftLeft, SHIFT_ or 10 shl 11);
  add('shl', fShiftLeftScalar, SHIFT_ or 10 shl 11, XD);
  add('sli', fShiftLeft, SHIFT_ or U or 10 shl 11);
  add('sli', fShiftLeftScalar, SHIFT_ or U or 10 shl 11, XD);
  add('sqshl', fShiftLeft, SHIFT_ or 14 shl 11);
  add('sqshl', fShiftLeftScalar, SHIFT_ or 14 shl 11, XBHSD);
  add('uqshl', fShiftLeft, SHIFT_ or U or 14 shl 11);
  add('uqshl', fShiftLeftScalar, SHIFT_ or U or 14 shl 11, XBHSD);
  add('sqshlu', fShiftLeft, SHIFT_ or U or 12 shl 11);
  add('sqshlu', fShiftLeftScalar, SHIFT_ or U or 12 shl 11, XBHSD);
  addright('sshr', 0 shl 11);
  addright('ssra', 2 shl 11);
  addright('srshr', 4 shl 11);
  addright('srsra', 6 shl 11);
  addright('ushr', U or 0 shl 11);
  addright('usra', U or 2 shl 11);
  addright('urshr', U or 4 shl 11);
  addright('ursra', U or 6 shl 11);
  addright('sri', U or 8 shl 11);
  addtwice('shrn', fShiftNarrow, SHIFT_ or 16 shl 11);
  addtwice('rshrn', fShiftNarrow, SHIFT_ or 17 shl 11);
  addtwice('sqshrn', fShiftNarrow, SHIFT_ or 18 shl 11);
  addtwice('sqrshrn', fShiftNarrow, SHIFT_ or 19 shl 11);
  addtwice('sqshrun', fShiftNarrow, SHIFT_ or U or 16 shl 11);
  addtwice('sqrshrun', fShiftNarrow, SHIFT_ or U or 17 shl 11);
  addtwice('uqshrn', fShiftNarrow, SHIFT_ or U or 18 shl 11);
  addtwice('uqrshrn', fShiftNarrow, SHIFT_ or U or 19 shl 11);
  add('sqshrn', fShiftNarrowScalar, SHIFT_ or 18 shl 11);
  add('sqrshrn', fShiftNarrowScalar, SHIFT_ or 19 shl 11);
  add('sqshrun', fShiftNarrowScalar, SHIFT_ or U or 16 shl 11);
  add('sqrshrun', fShiftNarrowScalar, SHIFT_ or U or 17 shl 11);
  add('uqshrn', fShiftNarrowScalar, SHIFT_ or U or 18 shl 11);
  add('uqrshrn', fShiftNarrowScalar, SHIFT_ or U or 19 shl 11);
  addtwice('sshll', fShiftWiden, SHIFT_ or 20 shl 11);
  addtwice('ushll', fShiftWiden, SHIFT_ or U or 20 shl 11);
  addtwice('sxtl', fWiden, SHIFT_ or 20 shl 11);
  addtwice('uxtl', fWiden, SHIFT_ or U or 20 shl 11);
  { numbers with so many bits behind the point }
  add('scvtf', fFixed, SHIFT_ or 28 shl 11);
  add('scvtf', fFixedScalar, SHIFT_ or 28 shl 11);
  add('ucvtf', fFixed, SHIFT_ or U or 28 shl 11);
  add('ucvtf', fFixedScalar, SHIFT_ or U or 28 shl 11);
  add('fcvtzs', fFixed, SHIFT_ or 31 shl 11);
  add('fcvtzs', fFixedScalar, SHIFT_ or 31 shl 11);
  add('fcvtzu', fFixed, SHIFT_ or U or 31 shl 11);
  add('fcvtzu', fFixedScalar, SHIFT_ or U or 31 shl 11);
  { bit by bit }
  add('and', fBitwise, $0E201C00);
  add('bic', fBitwise, $0E601C00);
  add('orr', fBitwise, $0EA01C00);
  add('orn', fBitwise, $0EE01C00);
  add('eor', fBitwise, $2E201C00);
  add('bsl', fBitwise, $2E601C00);
  add('bit', fBitwise, $2EA01C00);
  add('bif', fBitwise, $2EE01C00);
  add('orr', fBitwiseNumber, 1);
  add('bic', fBitwiseNumber, U or 1);
  add('movi', fVectorNumber, 0);
  add('mvni', fVectorNumber, U);
  add('fmov', fVectorFloat, 0);
  { moving items about }
  add('uzp1', fPermute, $0E001800);
  add('trn1', fPermute, $0E002800);
  add('zip1', fPermute, $0E003800);
  add('uzp2', fPermute, $0E005800);
  add('trn2', fPermute, $0E006800);
  add('zip2', fPermute, $0E007800);
  add('ext', fExtractBytes, $2E000000);
  add('tbl', fTable, $0E000000);
  add('tbx', fTable, $0E001000);
  add('dup', fDupItem, $0E000400);
  add('dup', fDupReg, $0E000C00);
  add('dup', fDupScalar, $5E000400);
  add('ins', fInsertReg, $4E001C00);
  add('ins', fInsertItem, $6E000400);
  add('smov', fToReg, $0E002C00, $73);
  add('umov', fToReg, $0E003C00, $87);
  add('mov', fMoveVector, $0EA01C00);
  add('mov', fDupScalar, $5E000400);
  add('mov', fInsertReg, $4E001C00);
  add('mov', fInsertItem, $6E000400);
  add('mov', fToReg, $0E003C00, $84);
  for i := 1 to 4 do
  begin
    add('ld' + Chr(48 + i), fLoadMany, $400000, i);
    add('st' + Chr(48 + i), fLoadMany, 0, i);
    add('ld' + Chr(48 + i) + 'r', fLoadAll, 0, i);
  end;
  { cryptography }
  add('aese', fCrypto2, $4E284800, S16B);
  add('aesd', fCrypto2, $4E285800, S16B);
  add('aesmc', fCrypto2, $4E286800, S16B);
  add('aesimc', fCrypto2, $4E287800, S16B);
  add('sha1c', fCryptoQ, $5E000000, 1);
  add('sha1p', fCryptoQ, $5E001000, 1);
  add('sha1m', fCryptoQ, $5E002000, 1);
  add('sha1su0', fCrypto3, $5E003000, S4S);
  add('sha1h', fCryptoQ, $5E280800, 2);
  add('sha1su1', fCrypto2, $5E281800, S4S);
  add('sha256h', fCryptoQ, $5E004000, 3);
  add('sha256h2', fCryptoQ, $5E005000, 3);
  add('sha256su1', fCrypto3, $5E006000, S4S);
  add('sha256su0', fCrypto2, $5E282800, S4S);
  add('sha512h', fCryptoQ, $CE608000, 4);
  add('sha512h2', fCryptoQ, $CE608400, 4);
  add('sha512su0', fCrypto2, $CEC08000, S2D);
  add('sha512su1', fCrypto3, $CE608800, S2D);
  add('rax1', fCrypto3, $CE608C00, S2D);
  add('eor3', fFour, $CE000000, S16B);
  add('bcax', fFour, $CE200000, S16B);
  add('xar', fRotate, $CE800000);
end;

initialization
  build;
end.

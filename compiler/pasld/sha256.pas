{ sha256.pas - SHA-256, with which macOS checks the pages of a program.

  Copyright (c) 2026 Andrew Christison. MIT licence (see LICENSE). }
unit sha256;

{$mode objfpc}{$H+}{$R-}{$Q-}

interface

type
  TSha256 = packed array[0..31] of Byte;

procedure sha256of(p: PByte; size: SizeInt; out sum: TSha256);

implementation

const
  K: array[0..63] of LongWord = (
    $428A2F98, $71374491, $B5C0FBCF, $E9B5DBA5, $3956C25B, $59F111F1, $923F82A4, $AB1C5ED5,
    $D807AA98, $12835B01, $243185BE, $550C7DC3, $72BE5D74, $80DEB1FE, $9BDC06A7, $C19BF174,
    $E49B69C1, $EFBE4786, $0FC19DC6, $240CA1CC, $2DE92C6F, $4A7484AA, $5CB0A9DC, $76F988DA,
    $983E5152, $A831C66D, $B00327C8, $BF597FC7, $C6E00BF3, $D5A79147, $06CA6351, $14292967,
    $27B70A85, $2E1B2138, $4D2C6DFC, $53380D13, $650A7354, $766A0ABB, $81C2C92E, $92722C85,
    $A2BFE8A1, $A81A664B, $C24B8B70, $C76C51A3, $D192E819, $D6990624, $F40E3585, $106AA070,
    $19A4C116, $1E376C08, $2748774C, $34B0BCB5, $391C0CB3, $4ED8AA4A, $5B9CCA4F, $682E6FF3,
    $748F82EE, $78A5636F, $84C87814, $8CC70208, $90BEFFFA, $A4506CEB, $BEF9A3F7, $C67178F2);

type
  TState = array[0..7] of LongWord;

procedure block(var s: TState; p: PByte);
var w: array[0..63] of LongWord; i: LongInt; a, b, c, d, e, f, g, h, x, y: LongWord;
begin
  for i := 0 to 15 do w[i] := BEtoN(PLongWord(p + i * 4)^);
  for i := 16 to 63 do
  begin
    x := w[i - 15];
    y := w[i - 2];
    w[i] := w[i - 16] + (RorDWord(x, 7) xor RorDWord(x, 18) xor (x shr 3)) + w[i - 7] + (RorDWord(y, 17) xor RorDWord(y, 19) xor (y shr 10));
  end;
  a := s[0]; b := s[1]; c := s[2]; d := s[3]; e := s[4]; f := s[5]; g := s[6]; h := s[7];
  for i := 0 to 63 do
  begin
    x := h + (RorDWord(e, 6) xor RorDWord(e, 11) xor RorDWord(e, 25)) + (g xor (e and (f xor g))) + K[i] + w[i];
    y := (RorDWord(a, 2) xor RorDWord(a, 13) xor RorDWord(a, 22)) + ((a and b) or (c and (a or b)));
    h := g; g := f; f := e; e := d + x; d := c; c := b; b := a; a := x + y;
  end;
  Inc(s[0], a); Inc(s[1], b); Inc(s[2], c); Inc(s[3], d); Inc(s[4], e); Inc(s[5], f); Inc(s[6], g); Inc(s[7], h);
end;

procedure sha256of(p: PByte; size: SizeInt; out sum: TSha256);
var s: TState; rest: array[0..127] of Byte; left, n, i: SizeInt;
begin
  s[0] := $6A09E667; s[1] := $BB67AE85; s[2] := $3C6EF372; s[3] := $A54FF53A;
  s[4] := $510E527F; s[5] := $9B05688C; s[6] := $1F83D9AB; s[7] := $5BE0CD19;
  left := size;
  while left >= 64 do begin block(s, p); Inc(p, 64); Dec(left, 64); end;
  FillChar(rest, SizeOf(rest), 0);
  if left > 0 then Move(p^, rest, left);
  rest[left] := $80;
  n := 64;
  if left >= 56 then n := 128;
  PQWord(@rest[n - 8])^ := NtoBE(QWord(size) * 8);
  block(s, @rest);
  if n = 128 then block(s, @rest[64]);
  for i := 0 to 7 do PLongWord(@sum[i * 4])^ := NtoBE(s[i]);
end;

end.

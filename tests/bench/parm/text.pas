{ text and memory benchmarks: name, best ms of 5, checksum }
program btext;
{$mode objfpc}{$H+}
uses sysutils, {$ifdef wasi}wasiapi,{$else}unixtype,{$endif} {$ifdef linux}linux,{$endif} generics.collections;
{$ifdef darwin}
const CLOCK_MONOTONIC=6;
function clock_gettime(id:LongInt; t:ptimespec):LongInt; cdecl; external 'c' name 'clock_gettime';
{$endif}
type TD = specialize TDictionary<string, LongInt>;
     TU = specialize TDictionary<UnicodeString, LongInt>;
var buf, buf2: array[0..70000] of byte; keys: array of string; ukeys: array of UnicodeString; d: TD; du: TU;
    sizes: array[0..5] of LongInt = (5, 12, 30, 100, 1000, 30000);
    text, other: string; utext: UnicodeString; sum: Int64;

function now_: Double;
{$ifdef wasi}
var t: __wasi_timestamp_t;
begin __wasi_clock_time_get(__WASI_CLOCKID_MONOTONIC, 1, @t); Result := Double(Int64(t)) / Double(1000000); end;
{$else}
var t: timespec;
begin clock_gettime(CLOCK_MONOTONIC, @t); Result := Double(Int64(t.tv_sec) * 1000) + Double(t.tv_nsec) / Double(1000000); end;
{$endif}

procedure work(k, n: LongInt);
var i, r, v: LongInt; x: SizeInt;
begin
  r := 20000000 div (n + 40); 
  case k of
    0: for i := 1 to r do begin Move(buf[i and 15], buf2[i and 7], n); Inc(sum, buf2[8]); end;
    1: for i := 1 to r do begin FillChar(buf2[i and 15], n, i); Inc(sum, buf2[8]); end;
    2: for i := 1 to r do Inc(sum, IndexByte(buf[i and 15], n, 255));
    3: for i := 1 to r do Inc(sum, IndexWord(buf[(i and 7) * 2], n div 2, 65535));
    4: for i := 1 to r do Inc(sum, CompareByte(buf[i and 15], text[1 + i and 15], n));
    5: for i := 1 to r do Inc(sum, CompareWord(buf[(i and 7) * 2], text[1 + (i and 7) * 2], n div 2));
    10: for i := 0 to High(keys) do d.AddOrSetValue(keys[i], i);
    11: for i := 0 to High(keys) do if d.TryGetValue(keys[i], v) then Inc(sum, v);
    12: for i := 0 to High(ukeys) do if du.TryGetValue(ukeys[i], v) then Inc(sum, v);
    13: begin x := 0; repeat x := Pos('needle', other, x + 1); Inc(sum, x); until x = 0; end;
    14: begin x := 0; repeat x := Pos(UnicodeString('needle'), utext, x + 1); Inc(sum, x); until x = 0; end;
    15: for i := 1 to High(keys) do Inc(sum, Ord(keys[i] < keys[i - 1]));
  end;
end;

procedure time_(const name: string; k, n: LongInt);
var i: LongInt; t, best: Double;
begin
  best := 1e9;
  for i := 1 to 5 do begin sum := 0; t := now_; work(k, n); t := now_ - t; if t < best then best := t; end;
  WriteLn(name, '|', best:0:3, '|', sum);
end;

const names: array[0..5] of string = ('Move', 'FillChar', 'IndexByte', 'IndexWord', 'CompareByte', 'CompareWord');
var i, j: LongInt;
begin
  for i := 0 to High(buf) do buf[i] := (i and 15) * 3;
  SetLength(text, SizeOf(buf)); for i := 1 to Length(text) do text[i] := Chr(((i - 1) and 15) * 3);
  for j := 0 to 5 do for i := 0 to 5 do time_(names[j] + ' ' + IntToStr(sizes[i]), j, sizes[i]);
  SetLength(keys, 300000); SetLength(ukeys, 300000);
  for i := 0 to High(keys) do begin keys[i] := 'customer/' + IntToStr(Int64(i) * 7919 mod 1000003); ukeys[i] := UnicodeString(keys[i]); end;
  d := TD.Create; du := TU.Create; for i := 0 to High(ukeys) do du.AddOrSetValue(ukeys[i], i);
  time_('text dictionary, set', 10, 0); time_('text dictionary, get', 11, 0); time_('Unicode text dictionary, get', 12, 0);
  other := ''; for i := 1 to 40000 do other := other + 'some hay without a need for it, but ' + IntToStr(i) + ' '; Insert('needle', other, 900000);
  utext := UnicodeString(other);
  time_('Pos', 13, 0); time_('Pos, Unicode', 14, 0); time_('compare strings', 15, 0);
end.

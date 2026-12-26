{ dictionaries with integer, pointer or string keys hash and compare them without calling the comparer }
program tdictplain1;
{$mode objfpc}{$H+}
uses sysutils, generics.collections, generics.defaults, generics.hashes;
type
  TSmall = -5..100000; TEnum = (e1, e2);
  generic TCheck<K> = class
    class procedure run(const name: string);
  end;
  TOdd = class(TInterfacedObject, specialize IEqualityComparer<LongWord>)
    function Equals(const a, b: LongWord): Boolean; reintroduce;
    function GetHashCode(const a: LongWord): UInt32; reintroduce;
  end;
var errors: LongInt;

function TOdd.Equals(const a, b: LongWord): Boolean;
begin Result := a div 10 = b div 10; end;
function TOdd.GetHashCode(const a: LongWord): UInt32;
begin Result := a div 10; end;

procedure check(ok: Boolean; const what: string);
begin
  if not ok then begin WriteLn('wrong: ', what); Inc(errors); end;
end;

class procedure TCheck.run(const name: string);
type TD = specialize TDictionary<K, LongInt>;
var d: TD; i, v: LongInt; x: Int64; k1: K; seen: LongInt; p: specialize TPair<K, LongInt>;
  function key(n: LongInt): K;
  begin
    x := Int64(n) * 7 - 3; Move(x, Result, SizeOf(K));
  end;
begin
  d := TD.Create;
  for i := 0 to 9999 do d.Add(key(i), i);
  for i := 0 to 9999 do
  begin
    check(d.TryGetValue(key(i), v) and (v = i), name + ' find');
    if i mod 3 = 0 then d.Remove(key(i));
  end;
  for i := 0 to 19999 do
    check(d.ContainsKey(key(i)) = ((i < 10000) and (i mod 3 <> 0)), name + ' contains');
  seen := 0;
  for p in d do begin Inc(seen); check(d[p.Key] = p.Value, name + ' pair'); end;
  check(seen = d.Count, name + ' count');
  try d.Add(key(1), 0); check(False, name + ' twice'); except on EListError do ; end;
  d.Free;
end;

procedure texts;
var
  d: specialize TDictionary<string, LongInt>;
  u: specialize TDictionary<UnicodeString, LongInt>;
  i, v: LongInt; s: string;
begin
  d := specialize TDictionary<string, LongInt>.Create;
  u := specialize TDictionary<UnicodeString, LongInt>.Create;
  s := '';
  for i := 0 to 3000 do
  begin
    { also the empty string, and many lengths }
    if i mod 50 = 0 then s := '' else s := s + Chr(32 + i mod 90);
    d.AddOrSetValue(s, i);
    u.AddOrSetValue(UnicodeString(s), i);
  end;
  s := '';
  for i := 0 to 3000 do
  begin
    if i mod 50 = 0 then s := '' else s := s + Chr(32 + i mod 90);
    check(d.TryGetValue(s, v) and (v >= i), 'string');
    check(u.TryGetValue(UnicodeString(s), v) and (v >= i), 'UnicodeString');
    check(not d.ContainsKey(s + '?!'), 'no string');
    check(not u.ContainsKey(UnicodeString(s) + '?!'), 'no UnicodeString');
  end;
  d.Free;
  u.Free;
end;

var i: LongInt; a: LongWord; b: QWord; o: specialize TDictionary<LongWord, LongInt>;
begin
  for i := 1 to 20000 do
  begin
    a := LongWord(Random(MaxInt)) * 2 + LongWord(i and 1); b := QWord(a) * a + QWord(Random(MaxInt)) shl 33;
    check(xxHash32Of(a) = xxHash32Pascal(0, @a, 4), 'hash 4');
    check(xxHash32Of(b) = xxHash32Pascal(0, @b, 8), 'hash 8');
  end;
  specialize TCheck<LongWord>.run('LongWord');
  specialize TCheck<LongInt>.run('LongInt');
  specialize TCheck<TSmall>.run('subrange');
  specialize TCheck<Int64>.run('Int64');
  specialize TCheck<QWord>.run('QWord');
  specialize TCheck<Pointer>.run('Pointer');
  texts;
  o := specialize TDictionary<LongWord, LongInt>.Create(TOdd.Create);
  o.Add(12, 1);
  check(o.ContainsKey(17) and not o.ContainsKey(21), 'own comparer');
  o.Free;
  if errors > 0 then Halt(1);
  WriteLn('ok');
end.

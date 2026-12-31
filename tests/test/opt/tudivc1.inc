{ unsigned division and modulo by constants, compared with the division
  instruction. Many of the constants need a magic number that is one bit larger
  than a register }

{$mode objfpc}
{$r-,q-}

const
  d32: array[0..23] of dword = (7, 14, 28, 56, 100, 10,
    1000, 10000, 20, 22, 38, 42,
    74, 76, 146, 186, 1234, 1282,
    65538, 1000000, 2147483646, 2147483650, 3000000000, 4294967294);
  d64: array[0..21] of qword = (7, 14, 28, 100, 10, 10000,
    20, 22, 42, 74, 76, 146,
    186, 1234, 1000000, 10000000000, 1000000000000000000, 4294967298,
    9223372036854775806, 9223372036854775810, 18446744073709551614, 12000000000000000000);

function div32(a: dword; nr: longint; out m: dword): dword;
  begin
    result:=0;
    m:=0;
    case nr of
      0: begin result:=a div dword(7); m:=a mod dword(7); end;
      1: begin result:=a div dword(14); m:=a mod dword(14); end;
      2: begin result:=a div dword(28); m:=a mod dword(28); end;
      3: begin result:=a div dword(56); m:=a mod dword(56); end;
      4: begin result:=a div dword(100); m:=a mod dword(100); end;
      5: begin result:=a div dword(10); m:=a mod dword(10); end;
      6: begin result:=a div dword(1000); m:=a mod dword(1000); end;
      7: begin result:=a div dword(10000); m:=a mod dword(10000); end;
      8: begin result:=a div dword(20); m:=a mod dword(20); end;
      9: begin result:=a div dword(22); m:=a mod dword(22); end;
      10: begin result:=a div dword(38); m:=a mod dword(38); end;
      11: begin result:=a div dword(42); m:=a mod dword(42); end;
      12: begin result:=a div dword(74); m:=a mod dword(74); end;
      13: begin result:=a div dword(76); m:=a mod dword(76); end;
      14: begin result:=a div dword(146); m:=a mod dword(146); end;
      15: begin result:=a div dword(186); m:=a mod dword(186); end;
      16: begin result:=a div dword(1234); m:=a mod dword(1234); end;
      17: begin result:=a div dword(1282); m:=a mod dword(1282); end;
      18: begin result:=a div dword(65538); m:=a mod dword(65538); end;
      19: begin result:=a div dword(1000000); m:=a mod dword(1000000); end;
      20: begin result:=a div dword(2147483646); m:=a mod dword(2147483646); end;
      21: begin result:=a div dword(2147483650); m:=a mod dword(2147483650); end;
      22: begin result:=a div dword(3000000000); m:=a mod dword(3000000000); end;
      23: begin result:=a div dword(4294967294); m:=a mod dword(4294967294); end;
    end;
  end;

function div64(a: qword; nr: longint; out m: qword): qword;
  begin
    result:=0;
    m:=0;
    case nr of
      0: begin result:=a div qword(7); m:=a mod qword(7); end;
      1: begin result:=a div qword(14); m:=a mod qword(14); end;
      2: begin result:=a div qword(28); m:=a mod qword(28); end;
      3: begin result:=a div qword(100); m:=a mod qword(100); end;
      4: begin result:=a div qword(10); m:=a mod qword(10); end;
      5: begin result:=a div qword(10000); m:=a mod qword(10000); end;
      6: begin result:=a div qword(20); m:=a mod qword(20); end;
      7: begin result:=a div qword(22); m:=a mod qword(22); end;
      8: begin result:=a div qword(42); m:=a mod qword(42); end;
      9: begin result:=a div qword(74); m:=a mod qword(74); end;
      10: begin result:=a div qword(76); m:=a mod qword(76); end;
      11: begin result:=a div qword(146); m:=a mod qword(146); end;
      12: begin result:=a div qword(186); m:=a mod qword(186); end;
      13: begin result:=a div qword(1234); m:=a mod qword(1234); end;
      14: begin result:=a div qword(1000000); m:=a mod qword(1000000); end;
      15: begin result:=a div qword(10000000000); m:=a mod qword(10000000000); end;
      16: begin result:=a div qword(1000000000000000000); m:=a mod qword(1000000000000000000); end;
      17: begin result:=a div qword(4294967298); m:=a mod qword(4294967298); end;
      18: begin result:=a div qword(9223372036854775806); m:=a mod qword(9223372036854775806); end;
      19: begin result:=a div qword(9223372036854775810); m:=a mod qword(9223372036854775810); end;
      20: begin result:=a div qword(18446744073709551614); m:=a mod qword(18446744073709551614); end;
      21: begin result:=a div qword(12000000000000000000); m:=a mod qword(12000000000000000000); end;
    end;
  end;

var
  errors: longint = 0;

procedure test32(a: dword);
  var
    i: longint;
    d,m: dword;
  begin
    for i:=low(d32) to high(d32) do
      begin
        d:=d32[i];
        if (div32(a,i,m)<>a div d) or (m<>a mod d) then
          begin
            writeln(a,' div/mod ',d,' is wrong');
            inc(errors);
          end;
      end;
  end;

procedure test64(a: qword);
  var
    i: longint;
    d,m: qword;
  begin
    for i:=low(d64) to high(d64) do
      begin
        d:=d64[i];
        if (div64(a,i,m)<>a div d) or (m<>a mod d) then
          begin
            writeln(a,' div/mod ',d,' is wrong');
            inc(errors);
          end;
      end;
  end;

procedure testall;
  var
    i,j: longint;
    x: qword;
  begin
    for i:=0 to 63 do
      for j:=-2 to 2 do
        begin
          test32(dword((qword(1) shl i)+qword(int64(j))));
          test64((qword(1) shl i)+qword(int64(j)));
        end;
    { around the multiples of the constants }
    for i:=low(d64) to high(d64) do
      for j:=-1 to 1 do
        begin
          test64((high(qword) div d64[i])*d64[i]+qword(int64(j)));
          test64((high(qword) div d64[i] div 2)*d64[i]+qword(int64(j)));
        end;
    for i:=low(d32) to high(d32) do
      for j:=-1 to 1 do
        begin
          test32((high(dword) div d32[i])*d32[i]+dword(j));
          test32((high(dword) div d32[i] div 2)*d32[i]+dword(j));
        end;
    x:=88172645463325252;
    for i:=1 to 20000 do
      begin
        x:=x xor (x shl 13);
        x:=x xor (x shr 7);
        x:=x xor (x shl 17);
        test32(dword(x));
        test64(x);
        test64(x shr (i and 63));
      end;
    if errors<>0 then
      halt(1);
  end;

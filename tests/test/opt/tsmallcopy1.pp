{ %opt=-O3 }
{ loads and copies of 8 and 16 bit values, and addresses calculated with shifts }

{$mode objfpc}
{$r-,q-}

type
  tb4 = packed record a,b,c,d: byte; end;
  tw2 = packed record a,b: word; end;
  tb8 = packed record a,b: byte; c: word; d: longint; end;
  tentry = array[0..2] of longint;

procedure check(value,expected: qword; nr: longint);
  begin
    if value<>expected then
      begin
        writeln(nr,': ',hexstr(value,16),' instead of ',hexstr(expected,16));
        halt(nr);
      end;
  end;

function b4(x: dword): tb4; begin move(x,result,4); end;
function w2(x: dword): tw2; begin move(x,result,4); end;
function b8(x: qword): tb8; begin move(x,result,8); end;

{ only a part of the record is replaced }
function part1(r: tb4; x: byte): dword; begin r.a:=x; result:=dword(r); end;
function part2(r: tw2; x: word): dword; begin r.a:=x; result:=dword(r); end;
function part3(r: tb8; const x: byte): qword; begin r.a:=x; if r.c=$5566 then r.b:=x; result:=qword(r); end;
function part4(r,s: tb4): dword; begin r.a:=s.a; r.b:=s.b; result:=dword(r); end;
function part5(r: dword; x: byte): dword; begin tb4(r).a:=x; result:=r; end;

{ the upper bits of the parameters are undefined }
function small(a: byte; b: shortint; c: word; d: smallint): int64;
  var
    i: longint;
    x: byte;
    y: shortint;
    z: word;
    w: smallint;
  begin
    x:=a; y:=b; z:=c; w:=d;
    for i:=1 to 3 do
      begin
        x:=x+a; y:=y-b; z:=z+c; w:=w-d;
        if x>200 then
          a:=x;
      end;
    result:=int64(x)+int64(y)*1000+int64(z)*1000000+int64(w)*int64(1000000000000);
  end;

function chars(p: pchar): longint;
  var
    c,last: char;
  begin
    result:=0;
    last:=#0;
    repeat
      c:=p^;
      inc(p);
      if (c=last) or (c>='x') then
        inc(result,ord(c)-ord('0'));
      last:=c;
    until c=#0;
  end;

{ shl and add in one address, and a load that overwrites the address }
function scaled(p: plongint; i,j: ptrint): int64;
  begin
    result:=(i shl 3)+j;
    inc(result,((j shl 2)+i)*100000);
    p:=p+i;
    inc(result,int64(p[-1])*int64(10000000000));
  end;

function table(const t: array of tentry; i,j: longint): longint;
  begin
    result:=t[i+1][j]-t[i][j+1];
  end;

{ the index is used twice, and its register gets the loaded byte }
type
  tb16 = array[0..15] of byte;
  tl16 = array[0..15] of longint;

procedure sameindex(var b: tb16; const l: tl16; i: longint);
  begin
    b[i and 15]:=byte(smallint(byte(l[i and 15])));
  end;

{$ifdef cpux86_64}
{ assembler has to stay as it is written }
{$asmmode intel}
var
  onebyte: byte = $55;

function asmblock: dword;
  var
    r: dword;
  begin
    asm
      mov eax,$11223344
      mov al,[rip+onebyte]
      mov edx,$aabbccdd
      mov dl,al
      mov ax,dx
      mov r,eax
    end ['rax','rdx'];
    result:=r;
  end;
{$endif cpux86_64}

const
  values: array[0..3] of longint = (7,-8,9,10);
  entries: array[0..2] of tentry = ((1,2,3),(40,50,60),(700,800,900));
var
  x: byte;
  xw: word;
  bytes: tb16;
  ints: tl16;
begin
{$ifdef endian_little}
  x:=$98;
  xw:=$1234;
  check(part1(b4($11223344),x),$11223398,1);
  check(part2(w2($11223344),xw),$11221234,2);
  check(part3(b8($1122334455667788),x),$1122334455669898,3);
  check(part4(b4($11223344),b4($aabbccdd)),$1122ccdd,4);
  check(part5($11223344,x),$11223398,5);
{$endif endian_little}
{$ifdef cpux86_64}
  check(asmblock,$1122cc55,6);
{$endif cpux86_64}
  { x: 100,200,300-256=44,144 y: 100,0,-100,-200+256=56 }
  check(qword(small(100,100,30000,20000)),
    qword(int64(144)+int64(56)*1000+int64(120000 and 65535)*1000000+int64(smallint(-40000))*int64(1000000000000)),7);
  check(chars('abbxyzz'),50+72+73+74+74,8);
  check(qword(scaled(@values[0],2,5)),qword(int64(21+2200000)-int64(80000000000)),9);
  check(table(entries,1,1),800-60,10);
  check(table(entries,0,0),40-2,11);
  ints[5]:=$1234;
  sameindex(bytes,ints,5);
  check(bytes[5],$34,12);
end.

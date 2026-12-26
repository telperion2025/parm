{ Move, FillChar, IndexByte, IndexWord, CompareByte and CompareWord with all
  kinds of lengths, alignments and overlaps, against simple loops }
program tmemblock1;
{$mode objfpc}{$H+}
{$ifdef unix}
uses
  baseunix;
{$endif}

const
  guard = 40;
  size = 1400;

type
  tbuf = array[0..size-1] of byte;

var
  a, b, c: tbuf;

procedure error(nr, len, x, y: longint);
begin
  writeln('failed: ', nr, ' len ', len, ' at ', x, ' ', y);
  halt(1);
end;

function sign(l: sizeint): longint;
begin
  result:=ord(l>0)-ord(l<0);
end;

function same(const x, y: tbuf): boolean;
var
  i: longint;
begin
  for i:=0 to size-1 do
    if x[i]<>y[i] then
      exit(false);
  result:=true;
end;

procedure testmove(len, src, dst: longint);
var
  i: longint;
begin
  for i:=0 to size-1 do
    a[i]:=byte(i*7+i shr 8*3);
  b:=a;
  c:=a;
  for i:=0 to len-1 do
    b[dst+i]:=c[src+i];
  move(a[src],a[dst],len);
  if not same(a,b) then
    error(1,len,src,dst);
end;

procedure testfill(len, start: longint);
var
  i: longint;
begin
  for i:=0 to size-1 do
    a[i]:=1;
  b:=a;
  for i:=0 to len-1 do
    b[start+i]:=$a5;
  fillchar(a[start],len,$a5);
  if not same(a,b) then
    error(2,len,start,0);
end;

procedure testindex(p: pbyte; len, start: longint);
var
  i, at: longint;
begin
  { p points to len bytes; before and behind them can be the value that is looked for }
  for i:=0 to len-1 do
    p[i]:=byte(1+i mod 100);
  if indexbyte(p^,len,200)<>-1 then
    error(3,len,start,-1);
  at:=0;
  while at<len do
    begin
      p[at]:=200;
      if indexbyte(p^,len,200)<>at then
        error(4,len,start,at);
      if indexbyte(p^,-1,200)<>at then
        error(5,len,start,at);
      if indexbyte(p^,at,200)<>-1 then
        error(6,len,start,at);
      if at+3<len then
        begin
          p[at+3]:=200;
          if indexbyte(p^,len,200)<>at then
            error(7,len,start,at);
          p[at+3]:=1;
        end;
      p[at]:=199;
      if len<70 then
        inc(at)
      else
        inc(at,1+random(30));
    end;
end;

procedure testindexword(p: pbyte; len, start: longint);
var
  i, at: longint;
begin
  for i:=0 to len-1 do
    unaligned(pword(p)[i]):=word($c800+i mod 100);
  if indexword(p^,len,$c8c8)<>-1 then
    error(8,len,start,-1);
  at:=0;
  while at<len do
    begin
      unaligned(pword(p)[at]):=$c8c8;
      if indexword(p^,len,$c8c8)<>at then
        error(9,len,start,at);
      if indexword(p^,-1,$c8c8)<>at then
        error(10,len,start,at);
      if indexword(p^,at,$c8c8)<>-1 then
        error(11,len,start,at);
      unaligned(pword(p)[at]):=$c8;
      if len<40 then
        inc(at)
      else
        inc(at,1+random(30));
    end;
end;

procedure testcompare(p, q: pbyte; len, start: longint);
var
  i, at: longint;
begin
  for i:=0 to len-1 do
    begin
      p[i]:=byte(i*5);
      q[i]:=p[i];
    end;
  if comparebyte(p^,q^,len)<>0 then
    error(12,len,start,-1);
  if compareword(p^,q^,len div 2)<>0 then
    error(13,len,start,-1);
  at:=0;
  while at<len do
    begin
      { the first difference counts, also if a later one is the other way around }
      q[at]:=p[at] xor $80;
      if at+1<len then
        q[len-1]:=p[len-1] xor $80;
      if sign(comparebyte(p^,q^,len))<>sign(longint(p[at])-longint(q[at])) then
        error(14,len,start,at);
      if comparebyte(p^,q^,at)<>0 then
        error(15,len,start,at);
      i:=at div 2;
      if i<len div 2 then
        begin
          if sign(compareword(p^,q^,len div 2))<>sign(longint(unaligned(pword(p)[i]))-longint(unaligned(pword(q)[i]))) then
            error(16,len,start,at);
          if compareword(p^,q^,i)<>0 then
            error(17,len,start,at);
        end;
      q[at]:=p[at];
      q[len-1]:=p[len-1];
      if len<70 then
        inc(at)
      else
        inc(at,1+random(30));
    end;
end;

{$ifdef unix}
{ blocks that end or begin right at memory that cannot be read }
procedure testpages;
const
  page = 65536;
var
  p, q: pbyte;
  len: longint;
begin
  p:=fpmmap(nil,3*page,PROT_READ or PROT_WRITE,MAP_PRIVATE or MAP_ANONYMOUS,-1,0);
  q:=fpmmap(nil,3*page,PROT_READ or PROT_WRITE,MAP_PRIVATE or MAP_ANONYMOUS,-1,0);
  if (p=pbyte(-1)) or (q=pbyte(-1)) then
    exit;
  fpmunmap(p,page);
  fpmunmap(p+2*page,page);
  fpmunmap(q,page);
  fpmunmap(q+2*page,page);
  inc(p,page);
  inc(q,page);
  for len:=1 to 200 do
    begin
      testindex(p+page-len,len,-1);
      testindex(p,len,-2);
      testindexword(p+page-2*len,len,-1);
      testindexword(p,len,-2);
      testcompare(p+page-len,q+page-len,len,-1);
      testcompare(p,q+page-len,len,-2);
      testcompare(p,q,len,-3);
      move(p[page-len],q[page-len],len);
      move(p[0],q[page-len],len);
      move(p[page-len],q[0],len);
      fillchar(p[page-len],len,1);
      fillchar(p[0],len,1);
    end;
end;
{$endif}

var
  i, len, x, y: longint;
begin
  for len:=0 to 300 do
    begin
      for x:=0 to 16 do
        begin
          testfill(len,guard+x);
          fillchar(a,size,200);
          testindex(@a[guard+x],len,x);
          fillchar(a,size,$c8);
          testindexword(@a[guard+x],len,x);
          if len<100 then
            y:=0
          else
            y:=15;
          repeat
            testcompare(@a[guard+x],@b[guard+y],len,x*100+y);
            testmove(len,guard+x,700+y);
            testmove(len,700+y,guard+x);
            inc(y,3);
          until y>16;
        end;
      { overlaps }
      for x:=-70 to 70 do
        testmove(len,300,300+x);
      testmove(len,300,300+len);
      testmove(len,300,300+len-1);
      testmove(len,300,300-len);
      testmove(len,300,300-len+1);
    end;
  for i:=1 to 300 do
    testmove(300+random(350),random(700),random(700));
  a[0]:=1; b[0]:=2;
  move(a[0],b[0],-1);
  move(a[0],b[0],low(sizeint));
  fillchar(b[0],-1,9);
  if b[0]<>2 then
    error(18,0,0,0);
{$ifdef unix}
  testpages;
{$endif}
  writeln('ok');
end.

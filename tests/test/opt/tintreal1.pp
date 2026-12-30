{ %opt=-O3 }
{ conversions of integers to floating point numbers: the destination register is
  cleared first on x86, which must not destroy any other value }

{$mode objfpc}
{$r-,q-}
{$minfpconstprec 64}

function sums(n: longint): double;
  var
    i: longint;
    a,b,c,d,e,f,g,h,k,l: double;
    s: single;
    q: qword;
    i64: int64;
    w: word;
    b8: shortint;
    u: longword;
  begin
    a:=0; b:=0; c:=0; d:=0; e:=0; f:=0; g:=0; h:=0; k:=0; l:=0; s:=0;
    for i:=1 to n do
      begin
        i64:=-int64(i)*1000000007;
        q:=qword(i) shl 58;
        w:=65535-i;
        b8:=-i;
        u:=$ffffffff-longword(i);
        a:=a+i;
        b:=b+i64;
        c:=c+q/4294967296.0;
        d:=d+w;
        e:=e+b8;
        f:=f+u;
        g:=g+i/4;
        h:=h+a*i-b*0.5;
        k:=k+double(i)*double(i+1);
        l:=l+sqrt(double(i)*i);
        s:=s+i;
      end;
    result:=a+b+c+d+e+f+g+h+k+l+s;
    if a<>5050 then halt(1);
    if b<>-5050.0*1000000007 then halt(2);
    if d<>65535.0*100-5050 then halt(3);
    if e<>-5050 then halt(4);
    if f<>4294967295.0*100-5050 then halt(5);
    if g<>1262.5 then halt(6);
    if k<>343400 then halt(7);
    if l<>5050 then halt(8);
    if s<>5050 then halt(9);
  end;


{ the converted value and the old one may share a register }
function chain(x: longint; y: double): double; noinline;
  begin
    result:=y;
    result:=result+x;
    x:=trunc(result);
    result:=x;
  end;


function fromqword(q: qword): double; noinline;
  begin
    result:=q;
  end;


function fromqwords(const q: qword): single; noinline;
  begin
    result:=q;
  end;


type
  trec = record
    i: longint;
    j: int64;
  end;

function frommem(const r: trec; p: plongint): double; noinline;
  begin
    result:=r.i*1.0+r.j+p^;
  end;

var
  r: trec;
  l: longint;
begin
  sums(100);
  if chain(5,2.75)<>7 then halt(20);
  if fromqword(qword(1) shl 63)<>9223372036854775808.0 then halt(21);
  if fromqword(12345)<>12345 then halt(22);
  if fromqwords(qword(1) shl 63)<>9223372036854775808.0 then halt(23);
  if fromqwords(77)<>77 then halt(24);
  r.i:=-3; r.j:=int64(1) shl 40; l:=9;
  if frommem(r,@l)<>1099511627782.0 then halt(25);
  writeln('ok');
end.

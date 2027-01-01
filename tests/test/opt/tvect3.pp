{ %OPT=-O3 }
{ Sums of floating point numbers in loops of which several iterations are
  calculated at once: the additions have to be done in the original order }
program tvect3;

{$mode objfpc}
{$q-}{$r-}

type
  tdoubles = array of double;
  tsingles = array of single;
  tints = array of longint;

var
  failed : boolean;

procedure check(const name : string;a,b : double;n : longint);
  begin
    if qword(a)<>qword(b) then
      begin
        writeln(name,' ',n,': ',a,' instead of ',b);
        failed:=true;
      end;
  end;

{ prevents that the loop is changed }
procedure nothing;noinline;
  begin
  end;

{ the function of the benchmark "spectral norm" }
function item(i,j : longint) : double;inline;
  var
    d : double;
  begin
    d:=((i+j)*(i+j+1)) div 2+i+1;
    result:=1.0/d;
  end;

procedure rows(const u,v : tdoubles;n : longint);
  var
    i,j : longint;
    s : double;
  begin
    for i:=0 to n-1 do
      begin
        s:=0;
        for j:=0 to n-1 do
          s:=s+item(i,j)*u[j];
        v[i]:=s;
      end;
  end;

procedure rowsslow(const u,v : tdoubles;n : longint);
  var
    i,j : longint;
    s : double;
  begin
    for i:=0 to n-1 do
      begin
        s:=0;
        for j:=0 to n-1 do
          begin
            s:=s+item(i,j)*u[j];
            nothing;
          end;
        v[i]:=s;
      end;
  end;

{ several terms, backward, and a second sum }
function terms(const a,b : tdoubles;n : longint) : double;
  var
    i : longint;
    s,t : double;
  begin
    s:=0.1;
    t:=-0.0;
    for i:=n-1 downto 0 do
      begin
        s:=s+(a[i]+0.5)*b[i]-abs(a[i]/b[i]-1.5)*(a[i]-b[i])+a[i];
        t:=b[i]-a[i]+t;
      end;
    result:=s*t;
  end;

function termsslow(const a,b : tdoubles;n : longint) : double;
  var
    i : longint;
    s,t : double;
  begin
    s:=0.1;
    t:=-0.0;
    for i:=n-1 downto 0 do
      begin
        s:=s+(a[i]+0.5)*b[i]-abs(a[i]/b[i]-1.5)*(a[i]-b[i])+a[i];
        nothing;
        t:=b[i]-a[i]+t;
      end;
    result:=s*t;
  end;

function singles(const a,b : tsingles;n : longint) : single;
  var
    i : longint;
  begin
    result:=0.1;
    for i:=0 to n-1 do
      result:=result+abs((a[i]+b[i])*(a[i]-b[i])/b[i]-a[i]*a[i])*a[i];
  end;

function singlesslow(const a,b : tsingles;n : longint) : single;
  var
    i : longint;
  begin
    result:=0.1;
    for i:=0 to n-1 do
      begin
        result:=result+abs((a[i]+b[i])*(a[i]-b[i])/b[i]-a[i]*a[i])*a[i];
        nothing;
      end;
  end;

{ divisions by powers of two round towards zero }
procedure divide(const a,b : tints;n : longint);
  var
    i : longint;
  begin
    for i:=0 to n-1 do
      b[i]:=a[i] div 2+(a[i]+3) div 1024;
  end;

const
  count = 70;
var
  a,b,v1,v2 : tdoubles;
  s1,s2 : tsingles;
  i1,i2 : tints;
  i,n : longint;
begin
  setlength(a,count);
  setlength(b,count);
  setlength(v1,count);
  setlength(v2,count);
  setlength(s1,count);
  setlength(s2,count);
  setlength(i1,count);
  setlength(i2,count);
  for i:=0 to count-1 do
    begin
      a[i]:=random-0.3;
      b[i]:=random*9+0.1;
      s1[i]:=random*2-1;
      s2[i]:=random+0.5;
      i1[i]:=longint(random(maxlongint))-maxlongint div 2;
    end;
  i1[0]:=-1;
  i1[1]:=-2;
  i1[2]:=low(longint);
  i1[3]:=-3;
  for n:=0 to count do
    begin
      rows(a,v1,n);
      rowsslow(a,v2,n);
      for i:=0 to n-1 do
        check('rows',v1[i],v2[i],n);
      check('terms',terms(a,b,n),termsslow(a,b,n),n);
      check('singles',singles(s1,s2,n),singlesslow(s1,s2,n),n);
    end;
  divide(i1,i2,count);
  for i:=0 to count-1 do
    if i2[i]<>trunc(i1[i]/2)+trunc((int64(i1[i])+3)/1024) then
      begin
        writeln('div ',i1[i],': ',i2[i]);
        failed:=true;
      end;
  if failed then
    halt(1);
  writeln('ok');
end.

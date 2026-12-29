{ included by tvect1.pp with and without vectorization: RUNNAME is the name of the
  procedure, ITEM the type of the array items. r gets a checksum for each loop. }

procedure RUNNAME(out r : tresults);
  type
    T = ITEM;
    PT = ^T;
  var
    a,b,d : array[0..maxitems-1] of T;
    w : array[0..maxitems-1] of int64;
    db : array[0..maxitems-1] of double;
    s : array[0..maxitems-1] of single;

  procedure copyadd(var d : array of T;const a,b : array of T;n : longint);
    var i : longint;
    begin
      for i:=0 to n-1 do
        d[i]:=a[i]+b[i]*3;
    end;

  { the arrays may overlap }
  procedure overlap(d,s : PT;n : longint);
    var i : longint;
    begin
      for i:=0 to n-1 do
        d[i]:=s[i] xor 21;
    end;

  procedure overlapdown(d,s : PT;n : longint);
    var i : longint;
    begin
      for i:=n-1 downto 0 do
        d[i]:=s[i]-i;
    end;

  { the previous item is needed }
  procedure running(d : PT;n : longint);
    var i : longint;
    begin
      for i:=1 to n-1 do
        d[i]:=d[i]+d[i-1];
    end;

  procedure shiftdown(d : PT;n : longint);
    var i : longint;
    begin
      for i:=0 to n-2 do
        d[i]:=d[i+1];
    end;

  function sum(p : PT;n : longint) : T;
    var i : longint;
    begin
      result:=5;
      for i:=0 to n-1 do
        result:=result+p[i];
    end;

  function sumwide(p : PT;n : longint) : int64;
    var i : longint;
    begin
      result:=5;
      for i:=0 to n-1 do
        result:=result+p[i];
    end;

  function sumqword(p : PT;n : longint) : int64;
    var i : qword;
    begin
      result:=0;
      if n>0 then
        for i:=n-1 downto 0 do
          inc(result,p[i]);
    end;

  function maximum(p : PT;n : longint) : T;
    var i : longint;
    begin
      result:=low(T);
      for i:=0 to n-1 do
        if p[i]>result then
          result:=p[i];
    end;

  function minwide(p : PT;w : pint64;n : longint) : T;
    var i : longint;
    begin
      result:=high(T);
      for i:=0 to n-1 do
        begin
          w[i]:=w[i]+i;
          if p[i]<result then
            result:=p[i];
        end;
    end;

  function countif(p : PT;n : longint;limit : T) : longint;
    var i : longint;
    begin
      result:=0;
      for i:=0 to n-1 do
        if (p[i]<limit) and (p[i]<>7) then
          inc(result);
    end;

  procedure clamp(p : PT;n : longint;lo,hi : T);
    var i : longint;
    begin
      for i:=0 to n-1 do
        if p[i]<lo then
          p[i]:=lo
        else if p[i]>hi then
          p[i]:=hi
        else
          p[i]:=p[i] shr 1;
    end;

  function bits(p : PT;n : longint;out o,x : T) : T;
    var i : longint;
        a1,o1,x1 : T;
    begin
      a1:=T(-1);
      o1:=0;
      x1:=0;
      for i:=0 to n-1 do
        begin
          a1:=a1 and (p[i] or 64);
          o1:=o1 or p[i];
          x1:=x1 xor p[i];
        end;
      bits:=a1;
      o:=o1;
      x:=x1;
    end;

  procedure tofloat(d : pdouble;s : psingle;p : PT;n : longint);
    var i : longint;
    begin
      for i:=0 to n-1 do
        begin
          d[i]:=p[i]*0.5+s[i];
          s[i]:=abs(s[i])-d[i];
        end;
    end;

  { a variable of which the last value is needed afterwards }
  function lastvalue(p : PT;n : longint) : T;
    var i : longint;
        t1 : T;
    begin
      t1:=0;
      for i:=0 to n-1 do
        begin
          t1:=p[i]+1;
          p[i]:=t1*2;
        end;
      result:=t1;
    end;

  { the sum may be a part of the array }
  procedure sumvar(var s : T;p : PT;n : longint);
    var i : longint;
    begin
      for i:=0 to n-1 do
        s:=s+p[i];
    end;

  function smallcounter(p : PT;lo,hi : byte) : longint;
    var i : byte;
    begin
      result:=0;
      for i:=lo to hi do
        inc(result,p[i]);
    end;

  procedure prepare(seed : longint);
    var i : longint;
        x : dword;
    begin
      x:=seed;
      for i:=0 to maxitems-1 do
        begin
          x:=x*1664525+1013904223;
          a[i]:=T(x shr 7);
          b[i]:=T(x shr 24);
          d[i]:=T(x shr 11);
          w[i]:=int64(x)*x;
          db[i]:=0;
          s[i]:=longint(x) div 65536;
        end;
    end;

  procedure note(nr : longint;q : qword);
    var i : longint;
    begin
      r[nr]:=(r[nr] xor q)*1099511628211;
      r[nr]:=r[nr] xor (r[nr] shr 31);
    end;

  procedure notearrays(nr : longint);
    var i : longint;
    begin
      for i:=0 to maxitems-1 do
        begin
          note(nr,qword(a[i]));
          note(nr,qword(d[i]));
          note(nr,qword(w[i]));
          note(nr,pqword(@db[i])^);
          note(nr,pdword(@s[i])^);
        end;
    end;

  var
    n,i : longint;
    o,x : T;
  begin
    fillchar(r,sizeof(r),0);
    n:=0;
    while n<=140 do
      begin
        prepare(n);
        copyadd(d,a,b,n);
        notearrays(0);
        { distances of less than, exactly and more than a vector }
        for i:=0 to 18 do
          begin
            overlap(@a[i],@a[9],n);
            overlapdown(@d[i],@d[9],n);
          end;
        notearrays(1);
        running(@a[1],n);
        shiftdown(@d[2],n);
        notearrays(2);
        prepare(n);
        note(3,qword(sum(@a[1],n)));
        note(4,qword(sumwide(@a[1],n)));
        note(5,qword(sumqword(@a[1],n)));
        note(6,qword(maximum(@a[1],n)));
        note(7,qword(minwide(@a[3],@w[1],n)));
        note(8,countif(@a,n,T(100)));
        notearrays(8);
        clamp(@d[2],n,5,99);
        notearrays(9);
        note(10,qword(bits(@a[1],n,o,x)));
        note(10,qword(o));
        note(10,qword(x));
        tofloat(@db,@s[1],@a[2],n);
        notearrays(11);
        note(12,qword(lastvalue(@d[1],n)));
        notearrays(12);
        sumvar(d[1],@d[2],n);
        sumvar(d[20],@d[2],n);
        sumvar(d[n+1],@d[2],n);
        notearrays(13);
        note(14,smallcounter(@a,n,255));
        note(14,smallcounter(@a,255-n,255));
        note(14,smallcounter(@a,1,n));
        if n<36 then
          inc(n)
        else
          inc(n,13);
      end;
  end;

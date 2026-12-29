{ included by tvect2.pp with and without vectorization: RUNNAME is the name of the
  procedure, ITEM the type of the array items. r gets a checksum for each loop. }

procedure RUNNAME(out r : tresults);
  type
    T = ITEM;
    PT = ^T;
  var
    a,b,d : array[0..maxitems-1] of T;
    w : array[0..maxitems-1] of longint;
    b1 : array[0..maxitems-1] of byte;
    v1 : array[0..maxitems-1] of single;

  procedure axpy(d,s : PT;f : T;n : longint);
    var i : longint;
    begin
      for i:=0 to n-1 do
        d[i]:=d[i]+f*s[i];
    end;

  procedure functions(d,s : PT;n : longint);
    var i : longint;
    begin
      for i:=n-1 downto 0 do
        d[i]:=sqrt(abs(s[i]))/(sqr(s[i])+1)-(-d[i]);
    end;

  { comparisons with NaN }
  procedure choose(const x,y : array of T;d : PT;w : plongint;n : longint);
    var i,k : longint;
        v : T;
    begin
      for i:=0 to n-1 do
        begin
          if x[i]<y[i] then
            v:=x[i]
          else
            v:=y[i];
          d[i]:=v;
          k:=0;
          if (x[i]>=y[i]) or (x[i]=1) then
            k:=i;
          if not(x[i]>y[i]) and (x[i]<>0) then
            inc(k,3);
          w[i]:=k;
        end;
    end;

  function count(const x : array of T;limit : T;n : longint) : longint;
    var i : longint;
    begin
      result:=0;
      for i:=0 to n-1 do
        if x[i]<=limit then
          inc(result,i);
    end;

  { without fast math the order of the additions matters }
  function sum(p : PT;n : longint) : T;
    var i : longint;
    begin
      result:=0.1;
      for i:=0 to n-1 do
        begin
          result:=result+p[i]*0.3;
          p[i]:=p[i]*0.7;
        end;
    end;

  procedure convert(a : PT;const w : array of longint;b1 : pbyte;v1 : psingle;n : longint);
    var i : longint;
    begin
      for i:=0 to n-1 do
        begin
          a[i]:=b1[i]*0.1+w[i]/3;
          v1[i]:=a[i]*a[i]+i;
        end;
    end;

  procedure prepare(seed : longint);
    var i : longint;
        x : dword;
    begin
      x:=seed;
      for i:=0 to maxitems-1 do
        begin
          x:=x*1664525+1013904223;
          a[i]:=(longint(x) div 4096)*0.01;
          b[i]:=(longint(x*77) div 65536)*0.25;
          d[i]:=i-20;
          w[i]:=x;
          b1[i]:=byte(x shr 24);
          v1[i]:=0;
          case (x shr 20) and 31 of
            1: a[i]:=nan;
            2: b[i]:=nan;
            3: a[i]:=1/0.0;
            4: b[i]:=-1/0.0;
            5: a[i]:=b[i];
            6: begin a[i]:=0; b[i]:=-a[i]; end;
            7: a[i]:=1;
          end;
        end;
    end;

  procedure note(nr : longint;q : qword);
    begin
      r[nr]:=(r[nr] xor q)*1099511628211;
      r[nr]:=r[nr] xor (r[nr] shr 31);
    end;

  { NaNs can have different signs and payloads }
  procedure notevalue(nr : longint;e : double);
    begin
      if e<>e then
        note(nr,12345)
      else
        note(nr,qword(e));
    end;

  procedure notearrays(nr : longint);
    var i : longint;
    begin
      for i:=0 to maxitems-1 do
        begin
          notevalue(nr,a[i]);
          notevalue(nr,d[i]);
          notevalue(nr,v1[i]);
          note(nr,w[i]);
        end;
    end;

  var
    n : longint;
  begin
    fillchar(r,sizeof(r),0);
    n:=0;
    while n<=140 do
      begin
        prepare(n);
        axpy(@d[1],@a[2],0.7,n);
        axpy(@a[1],@a[2],0.7,n);
        axpy(@b[3],@b[1],0.7,n);
        axpy(@d[1],@b,0.7,n);
        notearrays(0);
        functions(@d[1],@a[2],n);
        notearrays(1);
        prepare(n);
        choose(a,b,@d,@w,n);
        notearrays(2);
        note(3,count(a,2.5,n));
        notevalue(4,sum(@d[3],n));
        notearrays(4);
        convert(@a,w,@b1,@v1,n);
        notearrays(5);
        if n<36 then
          inc(n)
        else
          inc(n,13);
      end;
  end;

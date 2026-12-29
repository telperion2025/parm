{ included by tscalar1.pp with and without scalar replacement: RUNNAME is the name
  of the procedure. r gets a checksum for each loop. }

procedure RUNNAME(n : longint;out r : tresults);
  type
    tbody = record
      x,y,z,vx,vy,vz,mass : double;
    end;
    tmixed = packed record
      b : byte;
      l : longint;
      s : single;
      c : char;
      p : pointer;
      e : (e0,e1,e2);
      case boolean of
        false : (d : double);
        true : (q : int64);
    end;

  var
    bodies : array[0..4] of tbody;
    m,m2 : tmixed;
    a : array[-2..5] of longint;
    matrix : array[0..2,0..2] of double;
    w : array[0..3] of word;
    count : longint;

  procedure init;
    var
      i,j : longint;
    begin
      for i:=0 to 4 do
        with bodies[i] do
          begin
            x:=i*1.5; y:=3-i; z:=i*i*0.25;
            vx:=0.125*i; vy:=-0.25; vz:=0.5-i;
            mass:=1+i;
          end;
      fillchar(m,sizeof(m),0);
      m.b:=250; m.l:=high(longint)-3; m.s:=0.5; m.c:='a'; m.d:=1.5;
      m2:=m;
      m2.p:=@r;
      for i:=-2 to 5 do
        a[i]:=i*1000003;
      for i:=0 to 2 do
        for j:=0 to 2 do
          matrix[i,j]:=i*3+j+0.5;
      for i:=0 to 3 do
        w[i]:=65530+i;
      count:=0;
    end;

  function sum : qword;

    procedure add(const x;size : longint);
      var
        i : longint;
      begin
        for i:=0 to size-1 do
          sum:=(sum xor pbyte(@x)[i])*1099511628211;
      end;

    begin
      sum:=1;
      add(bodies,sizeof(bodies));
      add(m.b,ptruint(@m.p)-ptruint(@m.b));
      add(m.e,sizeof(m.e));
      add(m.d,sizeof(m.d));
      add(a,sizeof(a));
      add(matrix,sizeof(matrix));
      add(w,sizeof(w));
      add(count,sizeof(count));
      if m.p<>nil then
        inc(sum);
    end;

  { short loops that can be written out }
  procedure planets;
    var
      b : array[0..4] of tbody;
      i,j,s : longint;
      dx,dy,dz,d : double;

    procedure copyin(k : longint);
      begin
        b[k]:=bodies[k];
      end;

    begin
      for i:=0 to 4 do
        copyin(i);
      for s:=1 to n do
        begin
          for i:=0 to 4 do
            for j:=i+1 to 4 do
              begin
                dx:=b[i].x-b[j].x; dy:=b[i].y-b[j].y; dz:=b[i].z-b[j].z;
                d:=0.01/(dx*dx+dy*dy+dz*dz);
                b[i].vx:=b[i].vx-dx*b[j].mass*d;
                b[i].vy:=b[i].vy-dy*b[j].mass*d;
                b[i].vz:=b[i].vz-dz*b[j].mass*d;
                b[j].vx:=b[j].vx+dx*b[i].mass*d;
                b[j].vy:=b[j].vy+dy*b[i].mass*d;
                b[j].vz:=b[j].vz+dz*b[i].mass*d;
              end;
          for i:=4 downto 0 do
            begin
              b[i].x:=b[i].x+0.01*b[i].vx;
              b[i].y:=b[i].y+0.01*b[i].vy;
              b[i].z:=b[i].z+0.01*b[i].vz;
            end;
        end;
      for i:=0 to 4 do
        bodies[i]:=b[i];
    end;

  { small types have to wrap around, and a variant part has two views }
  procedure mixed;
    var
      x : tmixed;
      s : longint;
    begin
      x:=m;
      for s:=1 to n do
        begin
          inc(x.b,3);
          inc(x.l);
          x.s:=x.s*1.5+x.b;
          if x.c='z' then
            x.c:='a'
          else
            inc(x.c);
          if odd(s) then
            x.p:=nil
          else
            x.p:=@bodies;
          if x.e=high(x.e) then
            x.e:=low(x.e)
          else
            inc(x.e);
          x.d:=x.d+1;
          if x.q and 1<>0 then
            inc(x.q,2);
        end;
      m:=x;
    end;

  { a pointer changes the same place }
  procedure pointers;
    var
      x : array[0..3] of longint;
      p : plongint;
      s : longint;
    begin
      for s:=0 to 3 do
        x[s]:=s;
      p:=@x[1];
      for s:=1 to n do
        begin
          x[1]:=x[1]+s;
          p^:=p^*3;
          x[0]:=x[0]+x[1];
        end;
      for s:=0 to 3 do
        a[s]:=x[s];
    end;

  { the whole record is copied inside the loop, and an unknown index }
  procedure whole;
    var
      x,y : tmixed;
      z : array[0..3] of longint;
      s : longint;
    begin
      x:=m;
      y:=m2;
      fillchar(z,sizeof(z),0);
      for s:=1 to n do
        begin
          x.l:=x.l+s;
          y:=x;
          y.s:=y.s+1;
          x.s:=x.s+y.s;
          z[2]:=z[2]+s;
          z[s and 3]:=z[s and 3] xor y.l;
          z[0]:=z[0]+z[2];
        end;
      m:=y;
      for s:=0 to 3 do
        a[s]:=z[s];
    end;

  { the loop might not be executed, or left early }
  procedure leave(limit : longint);
    var
      x : array[0..2] of double;
      k : longint;
    begin
      for k:=0 to 2 do
        x[k]:=k;
      k:=0;
      while k<limit do
        begin
          inc(k);
          x[0]:=x[0]+x[1];
          if x[0]>5 then
            break;
          if odd(k) then
            continue;
          x[2]:=x[2]-x[0];
        end;
      repeat
        x[1]:=x[1]+x[2];
        dec(k);
      until k<=0;
      for k:=0 to 2 do
        matrix[limit mod 3,k]:=x[k];
    end;

  { matrices, and more values than registers }
  procedure multiply;
    var
      x,y,z : array[0..2,0..2] of double;
      i,j,k,s : longint;
    begin
      for i:=0 to 2 do
        for j:=0 to 2 do
          begin
            x[i,j]:=matrix[i,j];
            y[i,j]:=ord(i=j)+0.01;
          end;
      for s:=1 to n do
        begin
          for i:=0 to 2 do
            for j:=0 to 2 do
              begin
                z[i,j]:=0;
                for k:=0 to 2 do
                  z[i,j]:=z[i,j]+x[i,k]*y[k,j];
              end;
          for i:=0 to 2 do
            for j:=0 to 2 do
              x[i,j]:=z[i,j]*0.5;
        end;
      for i:=0 to 2 do
        for j:=0 to 2 do
          matrix[i,j]:=x[i,j];
    end;

  { only some indices of the short loop are used, and it starts below 0 }
  procedure window;
    var
      x : array[-2..5] of longint;
      h : array[0..3] of word;
      i,s : longint;
    begin
      for i:=-2 to 5 do
        x[i]:=a[i];
      for i:=0 to 3 do
        h[i]:=w[i];
      for s:=1 to n do
        begin
          for i:=-1 to 2 do
            begin
              if i<1 then
                x[i+1]:=x[i]+s
              else
                x[i+2]:=x[i-1]-s;
              inc(h[i+1],s);
            end;
          x[5]:=x[5]+h[0];
        end;
      for i:=-2 to 5 do
        a[i]:=x[i];
      for i:=0 to 3 do
        w[i]:=h[i];
    end;

  { variables that nested procedures use, with and without a call in the loop }
  procedure nested;
    var
      x : longint;
      s : longint;

    procedure change;
      begin
        x:=x*3;
      end;

    begin
      x:=1;
      for s:=1 to n do
        x:=x+s;
      for s:=1 to n do
        begin
          x:=x+s;
          change;
        end;
      count:=x;
    end;

  begin
    init;
    planets;
    r[0]:=sum;
    init;
    mixed;
    r[1]:=sum;
    init;
    pointers;
    r[2]:=sum;
    init;
    whole;
    r[3]:=sum;
    init;
    leave(n);
    leave(2);
    r[4]:=sum;
    init;
    multiply;
    r[5]:=sum;
    init;
    window;
    r[6]:=sum;
    init;
    nested;
    r[7]:=sum;
  end;

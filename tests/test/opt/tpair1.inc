{ included by tpair1.pp with and without pairs: the names of the
  procedures are macros. All of them add their results to r. }

procedure DO_BODIES(n : longint;var r : tresults);
  var
    b : array[0..3] of tbody;
    i,j,s : longint;
    dx,dy,dz,d2,mag,mi,mj : double;
  begin
    dx:=0;
    for i:=0 to 3 do
      with b[i] do
        begin
          x:=i*1.5; y:=3-i; z:=i*i*0.25;
          vx:=0.125*i; vy:=-0.25; vz:=0.5-i; mass:=1+i;
        end;
    for s:=1 to n do
      begin
        for i:=0 to 3 do
          for j:=i+1 to 3 do
            begin
              dx:=b[i].x-b[j].x; dy:=b[i].y-b[j].y; dz:=b[i].z-b[j].z;
              d2:=dx*dx+dy*dy+dz*dz;
              mag:=0.01/(d2*sqrt(d2));
              mj:=b[j].mass*mag; mi:=b[i].mass*mag;
              b[i].vx:=b[i].vx-dx*mj; b[i].vy:=b[i].vy-dy*mj; b[i].vz:=b[i].vz-dz*mj;
              b[j].vx:=b[j].vx+dx*mi; b[j].vy:=b[j].vy+dy*mi; b[j].vz:=b[j].vz+dz*mi;
            end;
        for i:=0 to 3 do
          begin
            b[i].x:=b[i].x+0.01*b[i].vx; b[i].y:=b[i].y+0.01*b[i].vy; b[i].z:=b[i].z+0.01*b[i].vz;
          end;
      end;
    for i:=0 to 3 do
      begin
        add(r,b[i].x); add(r,b[i].y); add(r,b[i].z); add(r,b[i].vx); add(r,b[i].vy); add(r,b[i].vz);
      end;
    add(r,dx*ord(n>0));
  end;

{ every operation, operands in another order, unused results, nothing to do for n=0 }
procedure DO_OPERATIONS(n : longint;var r : tresults;a,b : double);
  var
    c,d,e,f,t : double;
    k : longint;
  begin
    c:=0.5; d:=-0.75; e:=1.5; f:=2.5; t:=0;
    for k:=1 to n do
      begin
        a:=a*0.5+c*0.25;       b:=d*0.25+b*0.5;
        c:=sqrt(abs(a+0.5));   d:=sqrt(abs(b+0.5));
        t:=t*0.5+(a*a+b*b)-(c-d);
        e:=-(e/(abs(a)+1));    f:=-(f/(abs(b)+1));
        c:=sqr(c-t)*0.125;     d:=sqr(d-t)*0.125;
      end;
    add(r,a); add(r,b); add(r,c); add(r,d); add(r,e); add(r,f); add(r,t);
  end;

{ the second assignment depends on the first one: not a pair }
procedure DO_DEPENDENT(n : longint;var r : tresults);
  var
    a,b,c,d : double;
    k : longint;
  begin
    a:=1; b:=2; c:=0.25; d:=0.5;
    for k:=1 to n do
      begin
        a:=a*0.5+b*0.25;
        b:=b*0.5+a*0.25;
        c:=c*0.5-a*0.25;
        d:=d*0.5-c*0.25;
      end;
    add(r,a); add(r,b); add(r,c); add(r,d);
  end;

{ the condition needs one of the numbers, others are stored in between }
procedure DO_CONDITIONS(n : longint;var r : tresults);
  var
    a,b,c,d,s : double;
    m : array[0..41] of double;
    k : longint;
    p : pdouble;
  begin
    a:=1; b:=-1; c:=0.125; d:=0.25; s:=0;
    for k:=0 to high(m) do
      m[k]:=k*0.5;
    p:=@m[0];
    k:=0;
    while (k<n) and (b<3) do
      begin
        a:=a+c*0.5; c:=c*1.125+p[k]*0.01;
        p[k]:=s;
        b:=b+d*0.5; d:=d*1.125+p[k+1]*0.01;
        s:=s*0.5+(a+b);
        k:=k+1;
      end;
    add(r,a); add(r,b); add(r,c); add(r,d); add(r,s); add(r,k);
    repeat
      a:=a*0.5+c; b:=b*0.5+d;
      c:=c*0.75; d:=d*0.75;
      k:=k-1;
    until (k<=0) or (a<0.5);
    add(r,a); add(r,b); add(r,c); add(r,d); add(r,k);
    for k:=0 to high(m) do
      add(r,m[k]);
  end;

{ more numbers than registers }
procedure DO_MANY(n : longint;var r : tresults);
  var
    v,w : array[0..19] of record x,y : double; end;
    i,k : longint;
    t : double;
  begin
    for i:=0 to 19 do
      begin
        v[i].x:=i; v[i].y:=-i; w[i].x:=0.5*i; w[i].y:=1-i;
      end;
    t:=0;
    for k:=1 to n do
      begin
        for i:=0 to 19 do
          begin
            v[i].x:=v[i].x*0.5+w[19-i].x*0.25;
            v[i].y:=v[i].y*0.5+w[19-i].y*0.25;
          end;
        for i:=0 to 19 do
          begin
            w[i].x:=w[i].x*0.5-v[i].x*t;
            w[i].y:=w[i].y*0.5-v[i].y*t;
            t:=t*0.25+(w[i].x*w[i].x+w[i].y*w[i].y)*0.001-v[i].y*0.0625;
          end;
      end;
    add(r,t);
    for i:=0 to 19 do
      begin
        add(r,v[i].x); add(r,v[i].y); add(r,w[i].x); add(r,w[i].y);
      end;
  end;

{ %OPT=-O3 }
{ pairs of doubles in loops: constants as factors, and numbers of which only
  some are worth being calculated in pairs }
program tpair2;

{$mode objfpc}

type
  tbody = record
    x,y,z,vx,vy,vz,mass : double;
  end;
  tbodies = array[0..2] of tbody;

procedure init(out b : tbodies);
  var
    i : longint;
  begin
    for i:=0 to 2 do
      begin
        b[i].x:=i*1.5;
        b[i].y:=2-i;
        b[i].z:=i*0.25+1;
        b[i].vx:=0.125*i;
        b[i].vy:=-0.5+i*0.25;
        b[i].vz:=0.0625*(i+1);
        b[i].mass:=1+i*0.5;
      end;
  end;


procedure steps(var res : tbodies;n : longint);
  var
    b : tbodies;
    i,j,k : longint;
    dx,dy,dz,mag,mi,mj : double;
  begin
    b:=res;
    for k:=1 to n do
      begin
        for i:=0 to 1 do
          for j:=i+1 to 2 do
            begin
              dx:=b[i].x-b[j].x;
              dy:=b[i].y-b[j].y;
              dz:=b[i].z-b[j].z;
              mag:=0.01/(1+dx*dx+dy*dy+dz*dz);
              mj:=b[j].mass*mag;
              mi:=b[i].mass*mag;
              b[i].vx:=b[i].vx-dx*mj;
              b[i].vy:=b[i].vy-dy*mj;
              b[i].vz:=b[i].vz-dz*mj;
              b[j].vx:=b[j].vx+dx*mi;
              b[j].vy:=b[j].vy+dy*mi;
              b[j].vz:=b[j].vz+dz*mi;
            end;
        for i:=0 to 2 do
          begin
            b[i].x:=b[i].x+0.01*b[i].vx;
            b[i].y:=b[i].y+0.01*b[i].vy;
            b[i].z:=b[i].z+0.01*b[i].vz;
          end;
      end;
    res:=b;
  end;


{$push}
{$optimization off}
procedure slowsteps(var b : tbodies;n : longint);
  var
    i,j,k : longint;
    dx,dy,dz,mag,mi,mj : double;
  begin
    for k:=1 to n do
      begin
        for i:=0 to 1 do
          for j:=i+1 to 2 do
            begin
              dx:=b[i].x-b[j].x;
              dy:=b[i].y-b[j].y;
              dz:=b[i].z-b[j].z;
              mag:=0.01/(1+dx*dx+dy*dy+dz*dz);
              mj:=b[j].mass*mag;
              mi:=b[i].mass*mag;
              b[i].vx:=b[i].vx-dx*mj;
              b[i].vy:=b[i].vy-dy*mj;
              b[i].vz:=b[i].vz-dz*mj;
              b[j].vx:=b[j].vx+dx*mi;
              b[j].vy:=b[j].vy+dy*mi;
              b[j].vz:=b[j].vz+dz*mi;
            end;
        for i:=0 to 2 do
          begin
            b[i].x:=b[i].x+0.01*b[i].vx;
            b[i].y:=b[i].y+0.01*b[i].vy;
            b[i].z:=b[i].z+0.01*b[i].vz;
          end;
      end;
  end;
{$pop}


procedure check(a,b : double;code : longint);
  begin
    if abs(a-b)>1e-11 then
      begin
        writeln('error ',code,': ',a,' ',b);
        halt(code);
      end;
  end;


var
  a,b : tbodies;
  n,i : longint;
begin
  for n:=0 to 20 do
    begin
      init(a);
      b:=a;
      steps(a,n*7);
      slowsteps(b,n*7);
      for i:=0 to 2 do
        begin
          check(a[i].x,b[i].x,1);
          check(a[i].y,b[i].y,2);
          check(a[i].z,b[i].z,3);
          check(a[i].vx,b[i].vx,4);
          check(a[i].vy,b[i].vy,5);
          check(a[i].vz,b[i].vz,6);
          check(a[i].mass,b[i].mass,7);
        end;
    end;
  writeln('ok');
end.

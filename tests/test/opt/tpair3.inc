function procname(var res : tbodies;n : longint) : double;
  var
    b : tbodies;
    i,j,k : longint;
    dx,dy,dz,d2,mag,mi,mj : double;
  begin
    b:=res;
    mag:=0.5;
    dz:=0.25;
    for k:=1 to n do
      begin
        for i:=0 to 4 do
          for j:=i+1 to 4 do
            begin
              dx:=b[i].x-b[j].x;
              dy:=b[i].y-b[j].y;
              dz:=b[i].z-b[j].z;
              d2:=dx*dx+dy*dy+dz*dz+0.5;
              mag:=0.01/(d2*sqrt(d2));
              mj:=b[j].mass*mag;
              mi:=b[i].mass*mag;
              b[i].vx:=b[i].vx-dx*mj;
              b[i].vy:=b[i].vy-dy*mj;
              b[i].vz:=b[i].vz-dz*mj;
              b[j].vx:=b[j].vx+dx*mi;
              b[j].vy:=b[j].vy+dy*mi;
              b[j].vz:=b[j].vz+dz*mi;
            end;
        for i:=0 to 4 do
          begin
            b[i].x:=b[i].x+0.01*b[i].vx;
            b[i].y:=b[i].y+0.01*b[i].vy;
            b[i].z:=b[i].z+0.01*b[i].vz;
          end;
      end;
    res:=b;
    result:=mag+dz;
  end;

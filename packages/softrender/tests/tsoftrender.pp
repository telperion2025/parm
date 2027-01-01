{ Tests of the software renderer. Prints nothing and returns 0 if all is right }
program tsoftrender;

{$mode objfpc}{$H+}
{$pointermath on}
{$R+}

uses
  {$ifdef unix}cthreads,{$endif}
  SysUtils, matrix, softrender;

const
  Width = 203;
  Height = 149;
  Background = $123456;
  Red = $FF0000;
  Green = $00FF00;

var
  R : TSoftRenderer;

procedure Check(OK : Boolean;const Name : String);
begin
  if not OK then
    begin
      WriteLn('failed: ',Name);
      Halt(1);
    end;
end;


function CountPixels(Color : LongWord) : Integer;
var
  I : Integer;
begin
  Result:=0;
  for I:=0 to Width*Height-1 do
    if R.Pixels[I]=Color then
      Inc(Result);
end;


{ lit from the front, which faces the camera at 0,0,0 }
function Quad(Size,Z : Single) : TSoftMesh;
begin
  Result:=TSoftMesh.Create;
  Result.AddVertex(Vec3(-Size,-Size,Z),Vec3(0,0,1),0,1);
  Result.AddVertex(Vec3(Size,-Size,Z),Vec3(0,0,1),1,1);
  Result.AddVertex(Vec3(Size,Size,Z),Vec3(0,0,1),1,0);
  Result.AddVertex(Vec3(-Size,Size,Z),Vec3(0,0,1),0,0);
  Result.AddTriangle(0,1,2);
  Result.AddTriangle(0,2,3);
end;


procedure Draw(Mesh : TSoftMesh;const Model : Tmatrix4_single;const M : TSoftMaterial);
begin
  R.BeginFrame(Background);
  R.DrawMesh(Mesh,Model,M);
  R.EndFrame;
end;


procedure TestDepthAndSides;
var
  Near,Far : TSoftMesh;
  I : Integer;
  M : TSoftMaterial;
begin
  Near:=Quad(1,-5);
  Far:=Quad(50,-20);
  for I:=0 to 1 do
    begin
      R.BeginFrame(Background);
      if I=0 then
        R.DrawMesh(Near,Scaling(1,1,1),Material(1,0,0));
      R.DrawMesh(Far,Scaling(1,1,1),Material(0,1,0));
      if I=1 then
        R.DrawMesh(Near,Scaling(1,1,1),Material(1,0,0));
      R.EndFrame;
      Check(R.Pixels[Height div 2*Width+Width div 2]=Red,'the near square is in front');
      Check(R.Pixels[0]=Green,'the far square is around it');
      Check(CountPixels(Background)=0,'the far square fills the picture');
      { 2*1/5 of the half height in pixels }
      Check(Abs(CountPixels(Red)-Sqr(Height/2/0.57735*2/5))<120,'size of the near square');
    end;
  M:=Material(1,0,0);
  { turned around }
  Draw(Near,Translation(0,0,-10)*RotationY(Pi),M);
  Check(CountPixels(Background)=Width*Height,'the back is invisible');
  M.TwoSided:=True;
  Draw(Near,Translation(0,0,-10)*RotationY(Pi),M);
  Check(CountPixels(Background)<Width*Height,'the back is visible if two-sided');
  { a mirrored mesh is still seen from its front }
  Draw(Near,Scaling(-1,1,1),Material(1,0,0));
  Check(CountPixels(Red)>100,'mirrored');
  Draw(Near,Translation(0,0,20),Material(1,0,0));
  Check((CountPixels(Background)=Width*Height) and (R.VisibleTriangles=0),'behind the camera');
  Near.Free;
  Far.Free;
end;


{ triangles that share corners have no gaps between them }
procedure TestGaps;
var
  Mesh : TSoftMesh;
  Round,X,Y,P : Integer;
const
  N = 24;
begin
  for Round:=1 to 40 do
    begin
      Mesh:=TSoftMesh.Create;
      for Y:=0 to N do
        for X:=0 to N do
          Mesh.AddVertex(Vec3((X/N-0.5)*10+(Random-0.5)*0.2,(0.5-Y/N)*8+(Random-0.5)*0.15,-3-Random*0.1),Vec3(0,0,1),0,0);
      for Y:=0 to N-1 do
        for X:=0 to N-1 do
          begin
            P:=Y*(N+1)+X;
            Mesh.AddTriangle(P,P+N+1,P+1);
            Mesh.AddTriangle(P+1,P+N+1,P+N+2);
          end;
      Draw(Mesh,RotationZ(Round*0.01),Material(1,0,0));
      Check(CountPixels(Background)=0,'no gaps');
      Check(CountPixels(Red)=Width*Height,'only the light and colour of the corners');
      Mesh.Free;
    end;
end;


{ a floor that goes on behind the camera, seen from just above it }
procedure TestClipping;
var
  Floor : TSoftMesh;
  I,X : Integer;
begin
  for I:=1 to 50 do
    begin
      Floor:=TSoftMesh.CreatePlane(2000,2000,1+I mod 7,1);
      Draw(Floor,RotationY(I*0.37)*Translation(Random,-0.2-Random,Random),Material(1,0,0));
      for X:=0 to Width-1 do
        begin
          Check(R.Pixels[(Height-1)*Width+X]=Red,'floor below the camera');
          Check(R.Pixels[(Height div 2+3)*Width+X]=Red,'floor up to the horizon');
          Check(R.Pixels[(Height div 2-3)*Width+X]=Background,'nothing above the horizon');
        end;
      Floor.Free;
    end;
end;


{ whatever the shape is: no exceptions, and no colours brighter than the material }
procedure TestRandom;
var
  Mesh : TSoftMesh;
  Texture : TSoftTexture;
  M : TSoftMaterial;
  Round,I,J : Integer;
  C : LongWord;
  Size : Single;

  function Number : Single;
  begin
    Result:=(Random-0.5)*Size;
    { many narrow triangles }
    if Random(4)=0 then
      Result:=Round;
  end;

begin
  R.Ambient:=0;
  Texture:=TSoftTexture.Create(64,16);
  for I:=0 to 15 do
    for J:=0 to 63 do
      Texture[J,I]:=$FFFFFF;
  Texture.Update;
  for Round:=1 to 300 do
    begin
      Mesh:=TSoftMesh.Create;
      Size:=Exp((Random-0.3)*12);
      for I:=0 to 20 do
        begin
          for J:=0 to 2 do
            Mesh.AddVertex(Vec3(Number,Number,Number-Size/4),Vec3(Random-0.5,Random-0.5,Random-0.5),
              (Random-0.5)*Size,(Random-0.5)*Size);
          if I>0 then
            Mesh.AddTriangle(I*3,I*3+1,I*3+2-Random(4));
        end;
      M:=Material(0.5,0.25,0);
      M.TwoSided:=True;
      if Odd(Round) then
        M.Texture:=Texture;
      R.BeginFrame(0);
      R.DrawMesh(Mesh,RotationX(Random),M);
      R.EndFrame;
      for I:=0 to Width*Height-1 do
        begin
          C:=R.Pixels[I];
          Check((C shr 16<=$80) and ((C shr 8) and $FF<=$40) and (C and $FF=0),'colours of random triangles');
        end;
      Mesh.Free;
    end;
  Texture.Free;
  R.Ambient:=1;
end;


{ a texel of the texture is where it should be }
procedure TestTexture;
var
  Texture : TSoftTexture;
  Mesh : TSoftMesh;
  X,Y : Integer;
  OK : Boolean;
begin
  Texture:=TSoftTexture.Create(4,2);
  for Y:=0 to 1 do
    for X:=0 to 3 do
      Texture[X,Y]:=LongWord(X*64) shl 16 or LongWord(Y*128);
  Texture.Update;
  { upright, as high as the picture at this distance }
  Mesh:=Quad(1,-1/0.5773503);
  Draw(Mesh,Scaling(1,1,1),Material(1,1,1,0,Texture));
  for Y:=0 to 1 do
    for X:=0 to 3 do
      { the middle of the pixel is not exactly the middle of the texel }
      Check((R.Pixels[Trunc((Y+0.5)*Height/2)*Width+Trunc(Width/2+((X+0.5)/2-1)*Height/2)]+$080808) and $F0F0F0=
        LongWord(X*64) shl 16 or LongWord(Y*128),'position in the texture');
  Mesh.Free;
  Texture.Free;
  OK:=False;
  try
    Texture:=TSoftTexture.Create(100,64);
  except
    on ESoftRender do
      OK:=True;
  end;
  Check(OK,'size of a texture');
end;


procedure TestThreads;
var
  Mesh : TSoftMesh;
  Expected : array of LongWord;
  I,Threads : Integer;
begin
  Mesh:=TSoftMesh.CreateTorus(1,0.4,40,20);
  SetLength(Expected,Width*Height);
  for I:=0 to 300 do
    begin
      if I mod 20=0 then
        begin
          Threads:=1;
          if I>0 then
            Threads:=1+Random(6);
          R.Threads:=Threads;
          Check(R.Threads=Threads,'number of threads');
        end;
      Draw(Mesh,Translation(0,0,-3)*RotationX(1),Material(0.8,0.5,0.2,0.5));
      if I=0 then
        begin
          Move(R.Pixels^,Expected[0],Width*Height*4);
          Check(CountPixels(Background)<Width*Height*9 div 10,'something is visible');
        end
      else
        Check(CompareMem(R.Pixels,@Expected[0],Width*Height*4),'same picture with threads');
    end;
  R.Threads:=1;
  Mesh.Free;
end;


{ seen from outside, all triangles of these shapes either face the camera or are hidden }
procedure TestShapes;
var
  Mesh : TSoftMesh;
  I,J,K,P : Integer;
  A,B,C,N : Tvector3_single;
begin
  for I:=0 to 3 do
    begin
      case I of
        0: Mesh:=TSoftMesh.CreateBox(1,2,3);
        1: Mesh:=TSoftMesh.CreateSphere(2,12,8);
        2: Mesh:=TSoftMesh.CreateTorus(3,1,12,8);
        else Mesh:=TSoftMesh.CreatePlane(3,4,3,1);
      end;
      for J:=0 to Mesh.TriangleCount-1 do
        begin
          P:=Mesh.Index(J*3);
          A:=Vec3(Mesh.X[P],Mesh.Y[P],Mesh.Z[P]);
          P:=Mesh.Index(J*3+1);
          B:=Vec3(Mesh.X[P],Mesh.Y[P],Mesh.Z[P]);
          P:=Mesh.Index(J*3+2);
          C:=Vec3(Mesh.X[P],Mesh.Y[P],Mesh.Z[P]);
          N:=(B-A) >< (C-A);
          { the triangles at the poles of the sphere that have no area }
          if N.length>1e-5 then
            for K:=0 to 2 do
              begin
                P:=Mesh.Index(J*3+K);
                Check(N ** Vec3(Mesh.NX[P],Mesh.NY[P],Mesh.NZ[P])>0,'normals point outwards');
              end;
        end;
      Mesh.Free;
    end;
end;


procedure TestInstances;
const
  Count = 7;
var
  Mesh : TSoftMesh;
  Texture : TSoftTexture;
  Expected : array of LongWord;
  Instances : PRenderInstance;
  Old : QWord;
  I : Integer;

  function Place(Nr : Integer) : Tmatrix4_single;
  begin
    Result:=Translation(Nr-3,0.1*Nr,-5)*RotationX(Nr)*RotationY(1);
  end;

begin
  Mesh:=TSoftMesh.CreateBox(0.8,0.7,0.6);
  Texture:=TSoftTexture.Create(8,2);
  Check(Mesh.Version<>Texture.Version,'different versions');
  Check(Mesh.Version=Mesh.Version,'version without a change');
  Old:=Mesh.Version;
  Mesh.CalculateNormals;
  Check(Mesh.Version<>Old,'version of a changed mesh');
  Old:=Texture.Version;
  for I:=0 to 15 do
    Texture[I and 7,I shr 3]:=$010101*I;
  Texture.Update;
  Check(Texture.Version<>Old,'version of a changed texture');
  Check((Texture.LevelCount=4) and (Texture.LevelPixels[0][9]=$090909) and
    (Texture.LevelPixels[1][1]=$070707),'levels');
  R.BeginFrame(Background);
  for I:=0 to Count-1 do
    R.DrawMesh(Mesh,Place(I),Material(1,I/Count,0.5,0.25,Texture));
  R.EndFrame;
  SetLength(Expected,Width*Height);
  Move(R.Pixels^,Expected[0],Width*Height*4);
  Check(CountPixels(Background)<Width*Height*19 div 20,'instances are visible');
  R.BeginFrame(Background);
  Instances:=R.AllocInstances(Count);
  for I:=0 to Count-1 do
    with Instances[I] do
      begin
        SetModel(Place(I));
        Red:=1;
        Green:=I/Count;
        Blue:=0.5;
        Specular:=0.25;
      end;
  R.DrawInstances(Mesh,Instances,Count,Texture);
  R.EndFrame;
  Check(CompareMem(R.Pixels,@Expected[0],Width*Height*4),'same picture with instances');
  Texture.Free;
  Mesh.Free;
end;

begin
  RandSeed:=1;
  R:=TSoftRenderer.Create(Width,Height);
  { everything that faces the camera gets the full light }
  R.Light:=Vec3(0,0,1);
  TestDepthAndSides;
  TestGaps;
  R.Ambient:=1;
  TestClipping;
  TestRandom;
  TestTexture;
  TestThreads;
  TestShapes;
  TestInstances;
  R.Free;
end.

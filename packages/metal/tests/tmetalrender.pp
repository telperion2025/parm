{ %target=darwin }
{ Tests of the Metal renderer: it has to draw the same as the software renderer.
  Prints nothing and returns 0 if all is right }
program tmetalrender;

{$mode objfpc}{$H+}
{$pointermath on}

uses
  cthreads, SysUtils, matrix, softrender, metalrender,
  softscene in '../../softrender/examples/softscene.pp';

const
  Width = 203;
  Height = 149;
  Background = $123456;

var
  Soft : TSoftRenderer;
  Metal : TMetalRenderer;

procedure Check(OK : Boolean;const Name : String);
begin
  if not OK then
    begin
      WriteLn('failed: ',Name);
      Halt(1);
    end;
end;


function Difference(A,B : LongWord) : Integer;
var
  I,D : Integer;
begin
  Result:=0;
  for I:=0 to 3 do
    begin
      D:=Abs(Integer((A shr (8*I)) and $FF)-Integer((B shr (8*I)) and $FF));
      if D>Result then
        Result:=D;
    end;
end;


{ Parts per thousand of the pixels may differ by more than Tolerance: edges, and
  pixels between two levels of a texture }
procedure Compare(const Name : String;Tolerance,Parts : Integer);
var
  I,N : Integer;
  A,B : PLongWord;
begin
  A:=Soft.Pixels;
  B:=Metal.Pixels;
  N:=0;
  for I:=0 to Width*Height-1 do
    if Difference(A[I],B[I])>Tolerance then
      Inc(N);
  Check(N*1000<=Width*Height*Parts,Format('%s: %d pixels are different',[Name,N]));
end;


procedure Draw(Mesh : TSoftMesh;const Model : Tmatrix4_single;const M : TSoftMaterial;Tolerance,Parts : Integer;
  const Name : String);
var
  R : TRenderer3D;
  I : Integer;
begin
  for I:=0 to 1 do
    begin
      if I=0 then
        R:=Soft
      else
        R:=Metal;
      R.BeginFrame(Background);
      R.DrawMesh(Mesh,Model,M);
      R.EndFrame;
    end;
  Compare(Name,Tolerance,Parts);
end;


procedure TestShapes;
var
  Sphere,Plane,Torus : TSoftMesh;
  Texture : TSoftTexture;
  X,Y,I,N : Integer;
  Shiny : TSoftMaterial;
begin
  Sphere:=TSoftMesh.CreateSphere(1,48,32);
  Plane:=TSoftMesh.CreatePlane(4,4,1,1);
  Torus:=TSoftMesh.CreateTorus(1,0.4,64,32);
  Texture:=TSoftTexture.Create(64,32);
  for Y:=0 to 31 do
    for X:=0 to 63 do
      Texture[X,Y]:=(X*4) shl 16 or (Y*8) shl 8 or ((X+Y)*2);
  Texture.Update;

  Draw(Sphere,Translation(0,0,-4),Material(0.9,0.5,0.2),2,3,'sphere');
  N:=0;
  for I:=0 to Width*Height-1 do
    if Metal.Pixels[I]=Background then
      Inc(N);
  Check((N>Width*Height div 4) and (N<Width*Height*9 div 10),'background');
  Draw(Sphere,Translation(0,0,-4)*Scaling(1,0.4,1.5),Material(0.3,0.5,1,0.8),3,3,'highlight, scaled');
  Draw(Torus,Translation(0,0,-4)*Scaling(-1,1,1)*RotationX(1),Material(0.3,0.9,0.4,0.5),3,3,'mirrored');
  Draw(Torus,Translation(0.3,0.2,-0.9),Material(0.3,0.9,0.4,0.5),3,3,'cut off at the near plane');
  Shiny:=Material(1,1,1,0,Texture);
  Draw(Plane,Translation(0,0,-5)*RotationX(Pi/2),Shiny,6,3,'texture');
  Draw(Plane,Translation(0,-1,-4),Shiny,24,3,'texture, seen from the side');
  Draw(Plane,Translation(0,0,-5)*RotationX(-Pi/2),Shiny,0,0,'the back can''t be seen');
  Shiny.TwoSided:=True;
  Draw(Plane,Translation(0,0,-5)*RotationX(-Pi/2),Shiny,6,3,'two sides');

  { a mesh and a texture that were changed }
  Texture[5,5]:=$FFFFFF;
  for I:=0 to 31 do
    Texture[I,I]:=$FFFFFF;
  Texture.Update;
  Draw(Plane,Translation(0,0,-5)*RotationX(Pi/2),Material(1,1,1,0,Texture),12,3,'changed texture');
  Plane.AddVertex(Vec3(-2,0,2),Vec3(0,1,0),0,0);
  Plane.AddVertex(Vec3(2,0,2),Vec3(0,1,0),0,0);
  Plane.AddVertex(Vec3(0,0,3),Vec3(0,1,0),0,0);
  Plane.AddTriangle(Plane.VertexCount-3,Plane.VertexCount-1,Plane.VertexCount-2);
  Draw(Plane,Translation(0,0,-8)*RotationX(Pi/2),Material(1,0.5,1),2,3,'changed mesh');
  Texture.Free;
  Torus.Free;
  Plane.Free;
  Sphere.Free;
end;


procedure TestInstances;
const
  Number = 3000;
var
  Mesh : TSoftMesh;
  P,Own : PRenderInstance;
  A : array of LongWord;
  I,Way,N : Integer;
  M : Tmatrix4_single;
begin
  Mesh:=TSoftMesh.CreateBox(0.1,0.1,0.1);
  GetMem(Own,Number*SizeOf(TRenderInstance));
  SetLength(A,Width*Height);
  for Way:=0 to 2 do
    begin
      Metal.BeginFrame(Background);
      if Way=1 then
        P:=Metal.AllocInstances(Number)
      else
        P:=Own;
      for I:=0 to Number-1 do
        begin
          M:=Translation((I mod 60)*0.12-3.5,((I div 60) mod 50)*0.12-3,-7-(I mod 7)*0.1)*RotationY(I);
          if Way=0 then
            Metal.DrawMesh(Mesh,M,Material(0.2+(I mod 5)*0.2,0.5,(I mod 3)*0.4,0.3))
          else
            begin
              P[I].SetModel(M);
              P[I].Red:=0.2+(I mod 5)*0.2;
              P[I].Green:=0.5;
              P[I].Blue:=(I mod 3)*0.4;
              P[I].Specular:=0.3;
            end;
        end;
      if Way>0 then
        Metal.DrawInstances(Mesh,P,Number,nil,False);
      Metal.EndFrame;
      if Way>0 then
        Check(Metal.DrawCalls=1,'one draw call')
      else
        Check(Metal.DrawCalls<20,'few draw calls');
      N:=0;
      for I:=0 to Width*Height-1 do
        begin
          if Way=0 then
            A[I]:=Metal.Pixels[I];
          if A[I]<>Metal.Pixels[I] then
            Inc(N);
        end;
      Check(N=0,Format('instances %d: %d pixels are different',[Way,N]));
    end;
  FreeMem(Own);
  Mesh.Free;
end;


procedure TestScene;
var
  Scene : TScene;
  I : Integer;
begin
  Scene:=TScene.Create;
  { more frames than are in work at the same time }
  for I:=0 to 9 do
    begin
      Soft.BeginFrame($8FB4D9);
      Scene.Draw(Soft,I*0.7);
      Soft.EndFrame;
      Metal.BeginFrame($8FB4D9);
      Scene.Draw(Metal,I*0.7);
      Metal.EndFrame;
      if I mod 3=0 then
        Compare(Format('scene %d',[I]),24,5);
    end;
  Scene.Free;
end;

var
  Empty : TSoftMesh;
  Raised : Boolean;
begin
  if not TMetalRenderer.Available then
    Halt(0);
  Soft:=TSoftRenderer.Create(Width,Height);
  Metal:=TMetalRenderer.Create(Width,Height);
  TestShapes;
  TestInstances;
  TestScene;

  Empty:=TSoftMesh.Create;
  Metal.BeginFrame(Background);
  Metal.DrawMesh(Empty,Scaling(1,1,1),Material(1,1,1));
  Metal.EndFrame;
  Check((Metal.Pixels[0]=Background) and (Metal.Pixels[Width*Height-1]=Background),'empty mesh');
  Raised:=False;
  try
    Metal.DrawMesh(Empty,Scaling(1,1,1),Material(1,1,1));
  except
    on E : ESoftRender do
      Raised:=True;
  end;
  Check(Raised,'DrawMesh without BeginFrame');
  Empty.Free;

  { smooth edges change only few pixels }
  Metal.Samples:=4;
  TestInstances;
  Empty:=TSoftMesh.CreateSphere(1,48,32);
  Draw(Empty,Translation(0,0,-4),Material(0.9,0.5,0.2),2,10,'sphere with smooth edges');
  Empty.Free;
  Metal.Free;
  Soft.Free;
end.

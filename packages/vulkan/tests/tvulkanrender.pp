{ Tests of the renderer for Vulkan, mostly against the software renderer. Prints
  nothing and returns 0 if all is right. Returns 0 with a message if there is no
  Vulkan. With the parameter -v it also uses the validation layer, and prints how
  many pixels differ. }
program tvulkanrender;

{$mode objfpc}{$H+}
{$pointermath on}

uses
  {$ifdef unix}cthreads,{$endif}
  SysUtils, matrix, softrender, vulkan, vulkanrender, softscene;

const
  Width = 203;
  Height = 149;
  Background = $123456;

var
  R : TVulkanRenderer;
  S : TSoftRenderer;

procedure Check(OK : Boolean;const Name : String);
begin
  if not OK then
    begin
      WriteLn('failed: ',Name);
      Halt(1);
    end;
end;


{ Largest difference of a colour }
function Difference(A,B : LongWord) : Integer;
var
  I,D : Integer;
begin
  Result:=0;
  for I:=0 to 3 do
    begin
      D:=Abs(Integer((A shr (I*8)) and $FF)-Integer((B shr (I*8)) and $FF));
      if D>Result then
        Result:=D;
    end;
end;


{ At edges, which of two things a pixel shows can differ, so a few may be wrong }
procedure Compare(Few : Integer;const Name : String);
var
  I,Wrong,Slightly : Integer;
  P,Q : PLongWord;
begin
  P:=R.Pixels;
  Q:=S.Pixels;
  Wrong:=0;
  Slightly:=0;
  for I:=0 to R.Width*R.Height-1 do
    if Difference(P[I],Q[I])>24 then
      Inc(Wrong)
    else if Difference(P[I],Q[I])>3 then
      Inc(Slightly);
  if ParamStr(1)='-v' then
    WriteLn(Name,': ',Wrong,' pixels differ, ',Slightly,' slightly');
  Check(Wrong<=Few,Name);
end;


procedure TestScene;
var
  Scene : TScene;
  I : Integer;
begin
  Scene:=TScene.Create;
  for I:=0 to 3 do
    begin
      S.BeginFrame(Background);
      Scene.Draw(S,I*2.7);
      S.EndFrame;
      R.BeginFrame(Background);
      Scene.Draw(R,I*2.7);
      R.EndFrame;
      Compare(Width*Height div 200,'scene '+IntToStr(I));
    end;
  Check(R.DrawCalls=5,'one call for everything with the same mesh and texture');
  Scene.Free;
end;


{ depth, sides, mirrored meshes, clipping at the near plane, mirrored view }
procedure TestSides;
var
  Box,Floor : TSoftMesh;
  M : TSoftMaterial;
  I : Integer;

  procedure Draw(Target : TRenderer3D);
  var
    V : Tmatrix4_single;
  begin
    V.init_identity;
    if I and 1<>0 then
      V:=Scaling(-1,1,1);
    Target.View:=V;
    M:=Material(1,0.5,0.25,0.5);
    M.TwoSided:=I and 2<>0;
    Target.BeginFrame(Background);
    Target.DrawMesh(Floor,Translation(0,-0.5,0),Material(0.2,0.7,0.4));
    Target.DrawMesh(Box,Translation(-1,0,-3)*RotationY(0.5),M);
    Target.DrawMesh(Box,Translation(1,0,-3)*RotationY(0.5)*Scaling(-1,1,1),M);
    Target.DrawMesh(Box,Translation(1,1,-4)*RotationY(0.5)*Scaling(1,2,0.5),M);
    { the camera is inside }
    Target.DrawMesh(Box,Scaling(3,3,3),M);
    { behind the camera }
    Target.DrawMesh(Box,Translation(0,0,5),M);
    Target.EndFrame;
  end;

begin
  Box:=TSoftMesh.CreateBox(1,1,1);
  Floor:=TSoftMesh.CreatePlane(100,100,3,1);
  for I:=0 to 3 do
    begin
      Draw(R);
      Draw(S);
      Compare(120,'sides '+IntToStr(I));
    end;
  Box.Free;
  Floor.Free;
  R.View:=Translation(0,0,0);
  S.View:=R.View;
end;


{ meshes and textures that change, are freed, and are more than one piece of memory holds }
procedure TestChanges;
var
  Mesh : TSoftMesh;
  Texture : TSoftTexture;
  I,J : Integer;
begin
  R.Ambient:=1;
  S.Ambient:=1;
  for I:=1 to 200 do
    begin
      Mesh:=TSoftMesh.CreateSphere(1,3+I,3+I div 2);
      Texture:=TSoftTexture.Create(1 shl (I mod 10),1 shl (I mod 7));
      for J:=0 to Texture.Width*Texture.Height-1 do
        Texture[J and (Texture.Width-1),J div Texture.Width]:=LongWord(I)*$010203;
      Texture.Update;
      R.BeginFrame(Background);
      R.DrawMesh(Mesh,Translation(-1,0,-4),Material(1,1,1,0,Texture));
      { changed between two calls: the first must still have the old shape }
      Mesh.Clear;
      Mesh.AddVertex(Vec3(0,0,0),Vec3(0,0,1),0,0);
      Mesh.AddVertex(Vec3(1,0,0),Vec3(0,0,1),0,0);
      Mesh.AddVertex(Vec3(0,1,0),Vec3(0,0,1),0,0);
      Mesh.AddTriangle(0,1,2);
      R.DrawMesh(Mesh,Translation(0.5,0,-4),Material(0,0,1));
      Mesh.Free;
      R.EndFrame;
      Texture.Free;
      if I mod 20=0 then
        begin
          Check(R.Pixels[Height div 2*Width+Width div 4+10]=LongWord(I)*$010203,'new mesh and texture');
          Check(R.Pixels[(Height div 2-10)*Width+Width*2 div 3-10]=$0000FF,'changed mesh');
        end;
    end;
  R.Ambient:=0.25;
  S.Ambient:=0.25;
end;


procedure TestInstances;
const
  Count = 30000;
var
  Mesh : TSoftMesh;
  Round : Integer;

  procedure Draw(Target : TRenderer3D);
  var
    P,Q : PRenderInstance;
    I : Integer;
  begin
    Target.BeginFrame(Background);
    P:=Target.AllocInstances(Count);
    Q:=Target.AllocInstances(1);
    for I:=0 to Count do
      begin
        if I<Count then
          Q:=@P[I];
        Q^.SetModel(Translation((I mod 200-99.5)*0.2,(I div 200-74.5)*0.2,-30)*RotationX(I+Round));
        Q^.Red:=1;
        Q^.Green:=(I mod 200)/200;
        Q^.Blue:=0.5;
        Q^.Specular:=0;
      end;
    Target.DrawInstances(Mesh,P,Count);
    Target.EndFrame;
  end;

begin
  Mesh:=TSoftMesh.CreateBox(0.15,0.15,0.15);
  for Round:=0 to 3 do
    begin
      Draw(R);
      Check(R.DrawCalls=1,'calls for instances');
    end;
  Round:=3;
  Draw(S);
  { many small boxes, so many edges: with fewer bits for the position, which Vulkan allows, a tenth differs }
  Compare(Width*Height div 8,'instances');
  Mesh.Free;
end;


procedure TestSizeAndErrors;
var
  Mesh : TSoftMesh;
  Other : TVulkanRenderer;
  Instance : TRenderInstance;
  Failed : Boolean;
begin
  Mesh:=TSoftMesh.CreateBox(1,1,1);
  { two renderers at the same time }
  Other:=TVulkanRenderer.Create(33,17);
  Other.BeginFrame($ABCDEF);
  Other.EndFrame;
  Check((Other.Pixels[0]=$ABCDEF) and (Other.Pixels[33*17-1]=$ABCDEF),'background');
  Other.Resize(501,7);
  Other.BeginFrame($010203);
  Other.EndFrame;
  Check(Other.Pixels[501*7-1]=$010203,'another size');
  Other.Free;
  Failed:=False;
  try
    R.DrawMesh(Mesh,Scaling(1,1,1),Material(1,1,1));
  except
    on ESoftRender do
      Failed:=True;
  end;
  Check(Failed,'DrawMesh without BeginFrame');
  Failed:=False;
  R.BeginFrame(0);
  try
    R.DrawInstances(Mesh,@Instance,1);
  except
    on ESoftRender do
      Failed:=True;
  end;
  R.EndFrame;
  Check(Failed,'instances from elsewhere');
  Mesh.Free;
end;


procedure TestUnit;
begin
  Check(VK_API_VERSION_MINOR(VK_API_VERSION_1_3)=3,'version');
  Check(VK_MAKE_API_VERSION(0,1,2,0)=VK_API_VERSION_1_2,'version');
  Check(TVkSubmitInfo.Make.sType=VK_STRUCTURE_TYPE_SUBMIT_INFO,'structure');
  Check(SizeOf(TVkResult)=4,'size of enumerations');
  {$ifdef cpu64}
  Check((SizeOf(TVkPhysicalDeviceProperties)=824) and (SizeOf(TVkGraphicsPipelineCreateInfo)=144) and
    (SizeOf(TVkAccelerationStructureInstanceKHR)=64),'size of structures');
  {$endif}
end;

begin
  TestUnit;
  VulkanValidation:=ParamStr(1)='-v';
  try
    R:=TVulkanRenderer.Create(Width,Height);
  except
    on E : EVulkan do
      begin
        WriteLn('not tested: ',E.Message);
        Halt(0);
      end;
  end;
  S:=TSoftRenderer.Create(Width,Height);
  TestScene;
  TestSides;
  TestChanges;
  TestInstances;
  TestSizeAndErrors;
  R.Free;
  S.Free;
  Check(VulkanMistakes=0,'validation');
end.

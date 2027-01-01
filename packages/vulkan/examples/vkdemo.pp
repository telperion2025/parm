{
    Shows the example scene of the package softrender below many moving boxes in a
    window, drawn by the graphics chip, until it is closed or Escape is pressed.
    Public domain.

    usage: vkdemo [WIDTH HEIGHT [BOXES [PICTURES]]]

    With PICTURES it ends after that many pictures, and does not wait for the screen.
}
program vkdemo;

{$mode objfpc}{$H+}
{$pointermath on}

uses
  {$ifdef unix}cthreads,{$endif}
  SysUtils, matrix, softrender, softscene, vulkanrender;

var
  Renderer : TRenderer3D;
  Scene : TScene;
  Box : TSoftMesh;
  Number,Last,Pictures : Integer;
  Start : QWord;
  Time : Double;

{ Every box goes round on its own way; all matrices are calculated again for each picture }
procedure DrawBoxes;
var
  Boxes : PRenderInstance;
  I : Integer;
  Angle,Distance : Single;
begin
  Boxes:=Renderer.AllocInstances(Number);
  for I:=0 to Number-1 do
    with Boxes[I] do
      begin
        Distance:=3+(I and 255)/16;
        Angle:=I*2.39996+Time*(0.1+1/Distance);
        SetModel(Translation(Distance*Sin(Angle),2.5+((I*37) and 255)/80,Distance*Cos(Angle))*
          RotationY(Time+I)*RotationX(Time*0.7+I));
        Red:=0.3+0.7*((I*7) and 15)/15;
        Green:=0.3+0.7*((I*3) and 15)/15;
        Blue:=0.3+0.7*((I*13) and 15)/15;
        Specular:=0.3;
      end;
  Renderer.DrawInstances(Box,Boxes,Number);
end;

begin
  Number:=StrToIntDef(ParamStr(3),5000);
  Last:=StrToIntDef(ParamStr(4),0);
  Scene:=nil;
  Box:=nil;
  Renderer:=TVulkanRenderer.CreateWindow('PARMA and Vulkan',
    StrToIntDef(ParamStr(1),960),StrToIntDef(ParamStr(2),540));
  try
    TVulkanRenderer(Renderer).VSync:=Last=0;
    Scene:=TScene.Create;
    Box:=TSoftMesh.CreateBox(0.08,0.08,0.08);
    Pictures:=0;
    Start:=GetTickCount64;
    while Renderer.HandleEvents and ((Last=0) or (Pictures<Last)) do
      begin
        Time:=(GetTickCount64-Start)/1000;
        Renderer.BeginFrame($8FB4D9);
        { this also sets the camera }
        Scene.Draw(Renderer,Time);
        DrawBoxes;
        Renderer.EndFrame;
        Inc(Pictures);
      end;
    if GetTickCount64>Start then
      WriteLn(TVulkanRenderer(Renderer).DeviceName,': ',Pictures,' pictures, ',
        Pictures*1000/(GetTickCount64-Start):0:1,' per second');
  finally
    Box.Free;
    Scene.Free;
    Renderer.Free;
  end;
end.

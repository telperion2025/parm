{
    Saves one picture of the example scene of the package softrender, drawn by the
    graphics chip, as a PNG file. Public domain.

    usage: vkstill [FILE [WIDTH HEIGHT [TIME]]]
}
program vkstill;

{$mode objfpc}{$H+}

uses
  {$ifdef unix}cthreads,{$endif}
  SysUtils, softrender, softrenderimg, fpwritepng, softscene, vulkanrender;

var
  Renderer : TVulkanRenderer;
  Scene : TScene;
  Name : String;
begin
  Name:=ParamStr(1);
  if Name='' then
    Name:='vkstill.png';
  Renderer:=TVulkanRenderer.Create(StrToIntDef(ParamStr(2),1280),StrToIntDef(ParamStr(3),720));
  Scene:=TScene.Create;
  try
    Renderer.BeginFrame($8FB4D9);
    Scene.Draw(Renderer,StrToFloatDef(ParamStr(4),1));
    Renderer.EndFrame;
    SavePicture(Renderer,Name);
    WriteLn(Name,': ',Renderer.DeviceName,', ',Renderer.DrawCalls,' calls');
  finally
    Scene.Free;
    Renderer.Free;
  end;
end.

{
    Saves one picture of the example scene as a PNG file. Public domain.

    usage: softstill [FILE [WIDTH HEIGHT [TIME]]]
}
program softstill;

{$mode objfpc}{$H+}

uses
  {$ifdef unix}cthreads,{$endif}
  SysUtils, Classes, softrender, softrenderimg, fpwritepng, softscene;

var
  Renderer : TSoftRenderer;
  Scene : TScene;
  Name : String;
begin
  Name:=ParamStr(1);
  if Name='' then
    Name:='softstill.png';
  Renderer:=TSoftRenderer.Create(StrToIntDef(ParamStr(2),1280),StrToIntDef(ParamStr(3),720));
  Scene:=TScene.Create;
  try
    Renderer.Threads:=TThread.ProcessorCount;
    Renderer.BeginFrame($8FB4D9);
    Scene.Draw(Renderer,StrToFloatDef(ParamStr(4),1));
    Renderer.EndFrame;
    SavePicture(Renderer,Name);
    WriteLn(Name,': ',Renderer.VisibleTriangles,' triangles');
  finally
    Scene.Free;
    Renderer.Free;
  end;
end.

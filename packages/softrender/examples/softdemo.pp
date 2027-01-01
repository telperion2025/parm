{
    Shows the example scene in a window until a key is pressed. Public domain.

    usage: softdemo [WIDTH HEIGHT [THREADS [PICTURES]]]

    PICTURES ends it after that many pictures.
}
program softdemo;

{$mode objfpc}{$H+}

uses
  {$ifdef unix}cthreads,{$endif}
  SysUtils, Classes, ptc, softrender, softscene;

var
  Console : IPTCConsole;
  Format : IPTCFormat;
  Timer : IPTCTimer;
  Renderer : TSoftRenderer;
  Scene : TScene;
  Width,Height,Pictures,Last : Integer;
  Start : Double;
begin
  Width:=StrToIntDef(ParamStr(1),960);
  Height:=StrToIntDef(ParamStr(2),540);
  Renderer:=nil;
  Scene:=nil;
  try
    try
      Renderer:=TSoftRenderer.Create(Width,Height);
      Renderer.Threads:=StrToIntDef(ParamStr(3),TThread.ProcessorCount);
      Scene:=TScene.Create;
      Last:=StrToIntDef(ParamStr(4),0);
      Format:=TPTCFormatFactory.CreateNew(32,$FF0000,$FF00,$FF);
      Console:=TPTCConsoleFactory.CreateNew;
      Console.Open('PARMA software renderer',Width,Height,Format);
      Timer:=TPTCTimerFactory.CreateNew;
      Timer.Start;
      Pictures:=0;
      Start:=Timer.Time;
      while not Console.KeyPressed and ((Last=0) or (Pictures<Last)) do
        begin
          Renderer.BeginFrame($8FB4D9);
          Scene.Draw(Renderer,Timer.Time-Start);
          Renderer.EndFrame;
          { the console can have another size than the picture }
          Console.Load(Renderer.Pixels,Width,Height,Width*4,Format,TPTCPaletteFactory.CreateNew);
          Console.Update;
          Inc(Pictures);
        end;
      if Timer.Time>Start then
        WriteLn(Pictures,' pictures, ',Pictures/(Timer.Time-Start):0:1,' per second, ',
          Renderer.Threads,' threads');
    finally
      if Assigned(Console) then
        Console.Close;
      Scene.Free;
      Renderer.Free;
    end;
  except
    on Error : TPTCError do
      Error.Report;
  end;
end.

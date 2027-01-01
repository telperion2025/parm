{
    Thousands of boxes that tumble inside a large box, drawn with Metal. This
    file is in the public domain.

    usage: metalobjects [OBJECTS [THREADS [PICTURES]]]

    PICTURES ends it after that many pictures, without waiting for the screen;
    otherwise the Escape key does.
}
program metalobjects;

{$mode objfpc}{$H+}
{$pointermath on}
{$R-}{$Q-}

uses
  cthreads, SysUtils, Classes, Math, matrix, softrender, metalrender;

const
  Room = 30;

type
  TObject3D = record
    X,Y,Z : Single;
    { per second }
    DX,DY,DZ : Single;
    Angle,Spin : Single;
    Size : Single;
    Red,Green,Blue : Single;
  end;

  { Moves every object and writes its place into the memory of the graphics chip }
  TMover = class(TThread)
  private
    FStart,FDone : PRTLEvent;
    FFirst,FLast : Integer;
  protected
    procedure Execute;override;
  public
    constructor Create(First,Last : Integer);
    destructor Destroy;override;
  end;

var
  Objects : array of TObject3D;
  Instances : PRenderInstance;
  TimeStep : Single;

const
  CLOCK_UPTIME_RAW = 8;

function clock_gettime_nsec_np(Clock : LongInt) : QWord;cdecl;external 'c';


procedure Bounce(var Place,Speed : Single);inline;
begin
  Place:=Place+Speed*TimeStep;
  if Place>Room then
    begin
      Place:=Room;
      Speed:=-Speed;
    end
  else if Place<-Room then
    begin
      Place:=-Room;
      Speed:=-Speed;
    end;
end;


procedure Move(First,Last : Integer);
var
  I : Integer;
  O : ^TObject3D;
  P : PRenderInstance;
  S,C : Single;
begin
  for I:=First to Last do
    begin
      O:=@Objects[I];
      P:=@Instances[I];
      Bounce(O^.X,O^.DX);
      Bounce(O^.Y,O^.DY);
      Bounce(O^.Z,O^.DZ);
      O^.Angle:=O^.Angle+O^.Spin*TimeStep;
      if O^.Angle>2*Pi then
        O^.Angle:=O^.Angle-2*Pi;
      SinCos(O^.Angle,S,C);
      { column after column: turned around the Y axis and then around the X axis }
      P^.Model[0]:=C*O^.Size;
      P^.Model[1]:=S*S*O^.Size;
      P^.Model[2]:=-S*C*O^.Size;
      P^.Model[3]:=0;
      P^.Model[4]:=0;
      P^.Model[5]:=C*O^.Size;
      P^.Model[6]:=S*O^.Size;
      P^.Model[7]:=0;
      P^.Model[8]:=S*O^.Size;
      P^.Model[9]:=-S*C*O^.Size;
      P^.Model[10]:=C*C*O^.Size;
      P^.Model[11]:=0;
      P^.Model[12]:=O^.X;
      P^.Model[13]:=O^.Y;
      P^.Model[14]:=O^.Z;
      P^.Model[15]:=1;
      P^.Red:=O^.Red;
      P^.Green:=O^.Green;
      P^.Blue:=O^.Blue;
      P^.Specular:=0.5;
    end;
end;


constructor TMover.Create(First,Last : Integer);
begin
  FFirst:=First;
  FLast:=Last;
  FStart:=RTLEventCreate;
  FDone:=RTLEventCreate;
  inherited Create(False);
end;


destructor TMover.Destroy;
begin
  Terminate;
  RTLEventSetEvent(FStart);
  inherited Destroy;
  RTLEventDestroy(FStart);
  RTLEventDestroy(FDone);
end;


procedure TMover.Execute;
begin
  repeat
    RTLEventWaitFor(FStart);
    if Terminated then
      break;
    Move(FFirst,FLast);
    RTLEventSetEvent(FDone);
  until False;
end;

var
  Renderer : TMetalRenderer;
  Box : TSoftMesh;
  Movers : array of TMover;
  Number,Threads,Last,Pictures,Share,I : Integer;
  Turn,Started,Busy,Before,T : Double;
  ClockStart : QWord;

function Clock : Double;
begin
  Result:=(clock_gettime_nsec_np(CLOCK_UPTIME_RAW)-ClockStart)*1e-9;
end;

begin
  Number:=Max(StrToIntDef(ParamStr(1),20000),1);
  Threads:=EnsureRange(StrToIntDef(ParamStr(2),1),1,Min(64,Number));
  Last:=StrToIntDef(ParamStr(3),0);
  SetLength(Objects,Number);
  for I:=0 to Number-1 do
    with Objects[I] do
      begin
        X:=(Random*2-1)*Room;
        Y:=(Random*2-1)*Room;
        Z:=(Random*2-1)*Room;
        DX:=(Random*2-1)*6;
        DY:=(Random*2-1)*6;
        DZ:=(Random*2-1)*6;
        Angle:=Random*2*Pi;
        Spin:=Random*3;
        Size:=0.2+Random*0.4;
        Red:=0.3+Random*0.7;
        Green:=0.3+Random*0.7;
        Blue:=0.3+Random*0.7;
      end;
  ClockStart:=clock_gettime_nsec_np(CLOCK_UPTIME_RAW);
  Box:=TSoftMesh.CreateBox(1,1,1);
  Renderer:=TMetalRenderer.CreateWindow('PARMA and Metal: '+IntToStr(Number)+' boxes',1280,720);
  Renderer.Samples:=4;
  Renderer.VSync:=Last=0;
  Share:=(Number+Threads-1) div Threads;
  SetLength(Movers,Threads-1);
  for I:=1 to Threads-1 do
    Movers[I-1]:=TMover.Create(Min(I*Share,Number),Min((I+1)*Share,Number)-1);
  Pictures:=0;
  Busy:=0;
  Started:=Clock;
  Before:=Started;
  while Renderer.HandleEvents and ((Last=0) or (Pictures<Last)) do
    begin
      T:=Clock;
      TimeStep:=Min(T-Before,0.1);
      Before:=T;
      Turn:=(T-Started)*0.1;
      Renderer.View:=LookAt(Vec3(65*Sin(Turn),20,65*Cos(Turn)),Vec3(0,0,0),Vec3(0,1,0));
      Renderer.BeginFrame($101820);
      T:=Clock;
      Instances:=Renderer.AllocInstances(Number);
      for I:=0 to High(Movers) do
        RTLEventSetEvent(Movers[I].FStart);
      Move(0,Min(Share,Number)-1);
      for I:=0 to High(Movers) do
        RTLEventWaitFor(Movers[I].FDone);
      Renderer.DrawInstances(Box,Instances,Number,nil,False);
      Busy:=Busy+Clock-T;
      Renderer.EndFrame;
      Inc(Pictures);
    end;
  Renderer.Finish;
  T:=Clock-Started;
  if Pictures>0 then
    begin
      WriteLn(Renderer.DeviceName,', ',Number,' boxes, ',Renderer.Width,'x',Renderer.Height,', ',Threads,' threads');
      WriteLn(Pictures/T:0:1,' pictures per second');
      WriteLn('moving the boxes: ',Busy/Pictures*1000:0:3,' ms per picture');
      WriteLn('graphics chip:    ',Renderer.GpuTime*1000:0:3,' ms for the last picture');
    end;
  for I:=0 to High(Movers) do
    Movers[I].Free;
  Box.Free;
  Renderer.Free;
end.

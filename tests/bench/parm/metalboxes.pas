{
  Thousands of moving boxes drawn with Metal, against the same program in C++
  (metalboxes.mm). Only for a Mac; draws into memory, so that no window limits it.

  usage: metalboxes BOXES PICTURES CALLS SINE

  CALLS  0: one draw call for all boxes, 1: one for every box
  SINE   0: sine and cosine of the library, 1: a polynomial, the same in both programs

  Prints the processor time per picture in ms for moving the boxes and for the calls
  of Metal (the fastest and the median), the time of the graphics chip (median), all
  pictures per second, and checksums of the last picture and of the boxes.
}
program metalboxes;

{$mode objfpc}{$H+}
{$modeswitch objectivec1}
{$pointermath on}
{$R-}{$Q-}

uses
  cthreads, SysUtils, Math, CocoaAll, metal;

const
  Width = 1280;
  Height = 720;
  Samples = 4;
  Room = 30;
  Step : Single = 1/60;
  FramesInWork = 3;
  Warmup = 10;
  CLOCK_UPTIME_RAW = 8;

  Shader : PAnsiChar =
    '#include <metal_stdlib>'#10+
    'using namespace metal;'#10+
    'struct Vertex { packed_float3 position; packed_float3 normal; };'#10+
    'struct Instance { float4x4 model; float4 color; };'#10+
    'struct Corner { float4 position [[position]]; float3 color; };'#10+
    'vertex Corner corner(uint v [[vertex_id]], uint i [[instance_id]],'#10+
    '  const device Vertex *vertices [[buffer(0)]], const device Instance *instances [[buffer(1)]])'#10+
    '{'#10+
    '  float4 p = instances[i].model*float4(float3(vertices[v].position),1);'#10+
    '  float3 n = normalize((instances[i].model*float4(float3(vertices[v].normal),0)).xyz);'#10+
    '  Corner o;'#10+
    '  o.position = float4(p.x*0.974279,p.y*1.732051,0.1,65-p.z);'#10+
    '  o.color = instances[i].color.rgb*(0.25+0.75*max(dot(n,float3(0.48,0.64,0.6)),0.0));'#10+
    '  return o;'#10+
    '}'#10+
    'fragment float4 pixel(Corner c [[stage_in]]) { return float4(c.color,0); }'#10;

type
  TBox = record
    X,Y,Z : Single;
    DX,DY,DZ : Single;
    Angle,Spin : Single;
    Size : Single;
    Red,Green,Blue : Single;
  end;
  PBox = ^TBox;

  TInstance = record
    Model : array[0..15] of Single;
    Red,Green,Blue,Specular : Single;
  end;
  PInstance = ^TInstance;

  TVertex = record
    Position,Normal : array[0..2] of Single;
  end;

  TTimes = array of Double;

var
  Boxes : array of TBox;
  Seed : LongWord = 2463534242;

function clock_gettime_nsec_np(Clock : LongInt) : QWord;cdecl;external 'c';

function Clock : Double;inline;
begin
  Result:=clock_gettime_nsec_np(CLOCK_UPTIME_RAW)*1e-6;
end;


function Random01 : Single;
begin
  Seed:=Seed xor (Seed shl 13);
  Seed:=Seed xor (Seed shr 17);
  Seed:=Seed xor (Seed shl 5);
  Result:=(Seed shr 8)*Single(1/16777216);
end;


procedure Bounce(var Place,Speed : Single);inline;
begin
  Place:=Place+Speed*Step;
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


{ for 0..2*Pi }
procedure QuickSinCos(A : Single;out S,C : Single);inline;
var
  X,Q : Single;
begin
  X:=A-Single(Pi);
  Q:=X*X;
  S:=-X*(Single(1)+Q*(Single(-1/6)+Q*(Single(1/120)+Q*(Single(-1/5040)+Q*(Single(1/362880)-Q*Single(1/39916800))))));
  C:=-(Single(1)+Q*(Single(-1/2)+Q*(Single(1/24)+Q*(Single(-1/720)+Q*(Single(1/40320)+Q*(Single(-1/3628800)+Q*Single(1/479001600)))))));
end;


procedure MoveBoxes(Box : PBox;P : PInstance;Count : Integer;Quick : Boolean);
var
  I : Integer;
  S,C : Single;
begin
  for I:=0 to Count-1 do
    begin
      Bounce(Box^.X,Box^.DX);
      Bounce(Box^.Y,Box^.DY);
      Bounce(Box^.Z,Box^.DZ);
      Box^.Angle:=Box^.Angle+Box^.Spin*Step;
      if Box^.Angle>Single(2*Pi) then
        Box^.Angle:=Box^.Angle-Single(2*Pi);
      if Quick then
        QuickSinCos(Box^.Angle,S,C)
      else
        SinCos(Box^.Angle,S,C);
      P^.Model[0]:=C*Box^.Size;
      P^.Model[1]:=S*S*Box^.Size;
      P^.Model[2]:=-S*C*Box^.Size;
      P^.Model[3]:=0;
      P^.Model[4]:=0;
      P^.Model[5]:=C*Box^.Size;
      P^.Model[6]:=S*Box^.Size;
      P^.Model[7]:=0;
      P^.Model[8]:=S*Box^.Size;
      P^.Model[9]:=-S*C*Box^.Size;
      P^.Model[10]:=C*C*Box^.Size;
      P^.Model[11]:=0;
      P^.Model[12]:=Box^.X;
      P^.Model[13]:=Box^.Y;
      P^.Model[14]:=Box^.Z;
      P^.Model[15]:=1;
      P^.Red:=Box^.Red;
      P^.Green:=Box^.Green;
      P^.Blue:=Box^.Blue;
      P^.Specular:=0.5;
      Inc(Box);
      Inc(P);
    end;
end;


procedure Check(OK : Boolean;const What : String);
begin
  if not OK then
    begin
      WriteLn('failed: ',What);
      Halt(1);
    end;
end;


function Checksum(P : PLongWord;Count : Integer) : LongWord;
var
  I : Integer;
begin
  Result:=2166136261;
  for I:=0 to Count-1 do
    Result:=(Result xor P[I])*16777619;
end;


{ sorts T }
function Median(var T : TTimes) : Double;
var
  I,J : Integer;
  H : Double;
begin
  for I:=1 to High(T) do
    begin
      H:=T[I];
      J:=I-1;
      while (J>=0) and (T[J]>H) do
        begin
          T[J+1]:=T[J];
          Dec(J);
        end;
      T[J+1]:=H;
    end;
  Result:=T[Length(T) div 2];
end;

var
  Device : MTLDeviceProtocol;
  Queue : MTLCommandQueueProtocol;
  Pipeline : MTLRenderPipelineStateProtocol;
  DepthState : MTLDepthStencilStateProtocol;
  Mesh,Indices : MTLBufferProtocol;
  Instances : array[0..FramesInWork-1] of MTLBufferProtocol;
  Running : array[0..FramesInWork-1] of MTLCommandBufferProtocol;
  Picture,Sampled,Depth : MTLTextureProtocol;

function MakeTexture(Format : NSUInteger;Count : Integer;Mode : NSUInteger) : MTLTextureProtocol;
var
  D : MTLTextureDescriptor;
begin
  D:=MTLTextureDescriptor.texture2DDescriptorWithPixelFormat_width_height_mipmapped(Format,Width,Height,False);
  D.setUsage(MTLTextureUsageRenderTarget);
  D.setStorageMode(Mode);
  if Count>1 then
    begin
      D.setTextureType(MTLTextureType2DMultisample);
      D.setSampleCount(Count);
    end;
  Result:=Device.newTextureWithDescriptor(D);
  Check(Assigned(Result),'texture');
end;


procedure Prepare(Count : Integer);
var
  Lib : MTLLibraryProtocol;
  PD : MTLRenderPipelineDescriptor;
  DD : MTLDepthStencilDescriptor;
  Error : NSError;
  V : ^TVertex;
  X : PWord;
  Axis,Side,I,J : Integer;
begin
  Device:=MTLCreateSystemDefaultDevice;
  Check(Assigned(Device),'device');
  Queue:=Device.newCommandQueue;
  Error:=nil;
  Lib:=Device.newLibraryWithSource_options_error(NSString.stringWithUTF8String(Shader),nil,@Error);
  Check(Assigned(Lib),'shader');
  PD:=MTLRenderPipelineDescriptor.alloc.init;
  PD.setVertexFunction(Lib.newFunctionWithName(NSString.stringWithUTF8String('corner')));
  PD.setFragmentFunction(Lib.newFunctionWithName(NSString.stringWithUTF8String('pixel')));
  PD.colorAttachments.objectAtIndexedSubscript(0).setPixelFormat(MTLPixelFormatBGRA8Unorm);
  PD.setDepthAttachmentPixelFormat(MTLPixelFormatDepth32Float);
  PD.setRasterSampleCount(Samples);
  Pipeline:=Device.newRenderPipelineStateWithDescriptor_error(PD,@Error);
  Check(Assigned(Pipeline),'pipeline');
  DD:=MTLDepthStencilDescriptor.alloc.init;
  DD.setDepthCompareFunction(MTLCompareFunctionGreater);
  DD.setDepthWriteEnabled(True);
  DepthState:=Device.newDepthStencilStateWithDescriptor(DD);
  Picture:=MakeTexture(MTLPixelFormatBGRA8Unorm,1,MTLStorageModePrivate);
  Sampled:=MakeTexture(MTLPixelFormatBGRA8Unorm,Samples,MTLStorageModeMemoryless);
  Depth:=MakeTexture(MTLPixelFormatDepth32Float,Samples,MTLStorageModeMemoryless);

  Mesh:=Device.newBufferWithLength_options(24*SizeOf(TVertex),MTLResourceStorageModeShared);
  Indices:=Device.newBufferWithLength_options(36*2,MTLResourceStorageModeShared);
  V:=Mesh.contents;
  X:=Indices.contents;
  for Axis:=0 to 2 do
    for Side:=0 to 1 do
      begin
        for I:=0 to 3 do
          with V[(Axis*2+Side)*4+I] do
            begin
              for J:=0 to 2 do
                Normal[J]:=0;
              Normal[Axis]:=1-2*Side;
              Position[Axis]:=0.5-Side;
              { anticlockwise, seen from outside }
              Position[(Axis+1) mod 3]:=((I and 1)-0.5)*(1-2*Side);
              Position[(Axis+2) mod 3]:=(I shr 1)-0.5;
            end;
        J:=(Axis*2+Side)*4;
        X[0]:=J; X[1]:=J+1; X[2]:=J+2;
        X[3]:=J+2; X[4]:=J+1; X[5]:=J+3;
        Inc(X,6);
      end;
  for I:=0 to FramesInWork-1 do
    Instances[I]:=Device.newBufferWithLength_options(Count*SizeOf(TInstance),MTLResourceStorageModeShared);
end;


function Draw(Buffer : MTLBufferProtocol;Count : Integer;PerBox : Boolean) : MTLCommandBufferProtocol;
var
  Pass : MTLRenderPassDescriptor;
  Encoder : MTLRenderCommandEncoderProtocol;
  I : Integer;
begin
  Pass:=MTLRenderPassDescriptor.renderPassDescriptor;
  with Pass.colorAttachments.objectAtIndexedSubscript(0) do
    begin
      setTexture(Sampled);
      setResolveTexture(Picture);
      setLoadAction(MTLLoadActionClear);
      setStoreAction(MTLStoreActionMultisampleResolve);
      setClearColor(MTLClearColorMake(0.1,0.15,0.2,0));
    end;
  with Pass.depthAttachment do
    begin
      setTexture(Depth);
      setLoadAction(MTLLoadActionClear);
      setStoreAction(MTLStoreActionDontCare);
      setClearDepth(0);
    end;
  Result:=Queue.commandBuffer;
  Encoder:=Result.renderCommandEncoderWithDescriptor(Pass);
  Encoder.setRenderPipelineState(Pipeline);
  Encoder.setDepthStencilState(DepthState);
  Encoder.setFrontFacingWinding(MTLWindingCounterClockwise);
  Encoder.setCullMode(MTLCullModeBack);
  Encoder.setVertexBuffer_offset_atIndex(Mesh,0,0);
  Encoder.setVertexBuffer_offset_atIndex(Buffer,0,1);
  if PerBox then
    for I:=0 to Count-1 do
      begin
        Encoder.setVertexBufferOffset_atIndex(NSUInteger(I)*SizeOf(TInstance),1);
        Encoder.drawIndexedPrimitives_indexCount_indexType_indexBuffer_indexBufferOffset(
          MTLPrimitiveTypeTriangle,36,MTLIndexTypeUInt16,Indices,0);
      end
  else
    Encoder.drawIndexedPrimitives_indexCount_indexType_indexBuffer_indexBufferOffset_instanceCount(
      MTLPrimitiveTypeTriangle,36,MTLIndexTypeUInt16,Indices,0,Count);
  Encoder.endEncoding;
  Result.commit;
  Result.retain;
end;


function ReadPicture : LongWord;
var
  Buffer : MTLBufferProtocol;
  Commands : MTLCommandBufferProtocol;
  Blit : MTLBlitCommandEncoderProtocol;
begin
  Buffer:=Device.newBufferWithLength_options(Width*Height*4,MTLResourceStorageModeShared);
  Commands:=Queue.commandBuffer;
  Blit:=Commands.blitCommandEncoder;
  Blit.copyFromTexture_sourceSlice_sourceLevel_sourceOrigin_sourceSize_toBuffer_destinationOffset_destinationBytesPerImage(
    Picture,0,0,MTLOriginMake(0,0,0),MTLSizeMake(Width,Height,1),Buffer,0,Width*4,Width*Height*4);
  Blit.endEncoding;
  Commands.commit;
  Commands.waitUntilCompleted;
  Result:=Checksum(Buffer.contents,Width*Height);
end;

var
  Pool,Inner : NSAutoreleasePool;
  Count,Pictures,I,Frame : Integer;
  Moving,Calling,Chip : TTimes;
  T0,T1,T2,Started,Total : Double;
  PerBox,Quick : Boolean;

procedure Wait(Nr : Integer);
begin
  if Running[Nr]=nil then
    exit;
  Running[Nr].waitUntilCompleted;
  Check(Running[Nr].status=MTLCommandBufferStatusCompleted,'picture');
  if Frame-FramesInWork>=Warmup then
    Chip[Frame-FramesInWork-Warmup]:=(Running[Nr].GPUEndTime-Running[Nr].GPUStartTime)*1000;
  Running[Nr].release;
  Running[Nr]:=nil;
end;

begin
  SetExceptionMask([exInvalidOp,exDenormalized,exZeroDivide,exOverflow,exUnderflow,exPrecision]);
  if ParamCount<4 then
    begin
      WriteLn('usage: metalboxes BOXES PICTURES CALLS SINE');
      Halt(1);
    end;
  Count:=StrToInt(ParamStr(1));
  Pictures:=StrToInt(ParamStr(2));
  PerBox:=StrToInt(ParamStr(3))=1;
  Quick:=StrToInt(ParamStr(4))=1;
  Pool:=NSAutoreleasePool.alloc.init;
  Prepare(Count);
  SetLength(Boxes,Count);
  for I:=0 to Count-1 do
    with Boxes[I] do
      begin
        X:=(Random01*2-1)*Room;
        Y:=(Random01*2-1)*Room;
        Z:=(Random01*2-1)*Room;
        DX:=(Random01*2-1)*6;
        DY:=(Random01*2-1)*6;
        DZ:=(Random01*2-1)*6;
        Angle:=Random01*6;
        Spin:=Random01*3;
        Size:=Single(0.2)+Random01*Single(0.4);
        Red:=Single(0.3)+Random01*Single(0.7);
        Green:=Single(0.3)+Random01*Single(0.7);
        Blue:=Single(0.3)+Random01*Single(0.7);
      end;
  SetLength(Moving,Pictures);
  SetLength(Calling,Pictures);
  SetLength(Chip,Pictures);
  Started:=0;
  Frame:=0;
  while Frame<Warmup+Pictures do
    begin
      if Frame=Warmup then
        Started:=Clock;
      Inner:=NSAutoreleasePool.alloc.init;
      Wait(Frame mod FramesInWork);
      T0:=Clock;
      MoveBoxes(@Boxes[0],Instances[Frame mod FramesInWork].contents,Count,Quick);
      T1:=Clock;
      Running[Frame mod FramesInWork]:=Draw(Instances[Frame mod FramesInWork],Count,PerBox);
      T2:=Clock;
      if Frame>=Warmup then
        begin
          Moving[Frame-Warmup]:=T1-T0;
          Calling[Frame-Warmup]:=T2-T1;
        end;
      Inner.release;
      Inc(Frame);
    end;
  for I:=1 to FramesInWork do
    begin
      Wait(Frame mod FramesInWork);
      Inc(Frame);
    end;
  Total:=Clock-Started;
  T0:=Median(Moving);
  T1:=Median(Calling);
  T2:=Median(Chip);
  WriteLn('move ',Moving[0]:0:3,' ',T0:0:3,'  calls ',Calling[0]:0:3,' ',T1:0:3,'  chip ',T2:0:3,
    '  pictures/s ',Pictures/Total*1000:0:1,'  ',HexStr(ReadPicture,8),' ',
    HexStr(Checksum(@Boxes[0],Count*SizeOf(TBox) div 4),8));
  Pool.release;
end.

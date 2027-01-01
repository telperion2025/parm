{
  What calls of Vulkan cost, against vkcalls.c: for each of many moving objects the
  matrix is calculated, and passed with vkCmdPushConstants. No picture is drawn.

  usage: vkcalls [OBJECTS [ROUNDS]]
  prints the nanoseconds per object of the fastest round, and a checksum
}
program vkcalls;

{$mode objfpc}{$H+}
{$pointermath on}

uses
  {$ifdef linux}linux,{$endif} unixtype, SysUtils, vulkan;

type
  TMatrix = array[0..15] of Single;
  TObjectState = record
    X,Y,Z,Scale,S,C,DS,DC : Single;
  end;

procedure Check(R : TVkResult);
begin
  if R<>VK_SUCCESS then
    begin
      WriteLn('Vulkan: error ',Ord(R));
      Halt(1);
    end;
end;


function Clock : QWord;
var
  T : timespec;
begin
  clock_gettime(CLOCK_MONOTONIC,@T);
  Result:=QWord(T.tv_sec)*1000000000+QWord(T.tv_nsec);
end;


{ Turns the object a little, and puts view*model into M }
procedure Move(var O : TObjectState;const V : TMatrix;out M : TMatrix);
var
  S,C,A,B : Single;
  I : Integer;
begin
  S:=O.S*O.DC+O.C*O.DS;
  C:=O.C*O.DC-O.S*O.DS;
  O.S:=S;
  O.C:=C;
  A:=C*O.Scale;
  B:=S*O.Scale;
  for I:=0 to 3 do
    begin
      M[I]:=V[I]*A-V[8+I]*B;
      M[4+I]:=V[4+I]*O.Scale;
      M[8+I]:=V[I]*B+V[8+I]*A;
      M[12+I]:=V[I]*O.X+V[4+I]*O.Y+V[8+I]*O.Z+V[12+I];
    end;
end;

const
  View : TMatrix = (0.8,0.1,0.2,0, -0.1,0.9,0.05,0, 0.3,-0.2,0.7,0, 1,2,-9,1);

var
  Instance : TVkInstance;
  GPU : TVkPhysicalDevice;
  Device : TVkDevice;
  Pool : TVkCommandPool;
  List : TVkCommandBuffer;
  Layout : TVkPipelineLayout;
  InstanceInfo : TVkInstanceCreateInfo;
  QueueInfo : TVkDeviceQueueCreateInfo;
  DeviceInfo : TVkDeviceCreateInfo;
  PoolInfo : TVkCommandPoolCreateInfo;
  ListInfo : TVkCommandBufferAllocateInfo;
  LayoutInfo : TVkPipelineLayoutCreateInfo;
  Range : TVkPushConstantRange;
  BeginInfo : TVkCommandBufferBeginInfo;
  Priority,Sum : Single;
  Number : LongWord;
  Count,Rounds,Round,I : Integer;
  Objects : array of TObjectState;
  M : TMatrix;
  Start,Time,Best : QWord;
begin
  Count:=StrToIntDef(ParamStr(1),20000);
  Rounds:=StrToIntDef(ParamStr(2),200);
  if not LoadVulkan then
    begin
      WriteLn('Vulkan is not installed');
      Halt(1);
    end;
  InstanceInfo:=TVkInstanceCreateInfo.Make;
  Check(vkCreateInstance(@InstanceInfo,nil,@Instance));
  LoadVulkanInstance(Instance);
  Number:=1;
  if vkEnumeratePhysicalDevices(Instance,@Number,@GPU)<VK_SUCCESS then
    Halt(1);
  Priority:=1;
  QueueInfo:=TVkDeviceQueueCreateInfo.Make;
  QueueInfo.queueCount:=1;
  QueueInfo.pQueuePriorities:=@Priority;
  DeviceInfo:=TVkDeviceCreateInfo.Make;
  DeviceInfo.queueCreateInfoCount:=1;
  DeviceInfo.pQueueCreateInfos:=@QueueInfo;
  Check(vkCreateDevice(GPU,@DeviceInfo,nil,@Device));
  LoadVulkanDevice(Device);
  PoolInfo:=TVkCommandPoolCreateInfo.Make;
  Check(vkCreateCommandPool(Device,@PoolInfo,nil,@Pool));
  ListInfo:=TVkCommandBufferAllocateInfo.Make;
  ListInfo.commandPool:=Pool;
  ListInfo.commandBufferCount:=1;
  Check(vkAllocateCommandBuffers(Device,@ListInfo,@List));
  Range.stageFlags:=VK_SHADER_STAGE_VERTEX_BIT;
  Range.offset:=0;
  Range.size:=64;
  LayoutInfo:=TVkPipelineLayoutCreateInfo.Make;
  LayoutInfo.pushConstantRangeCount:=1;
  LayoutInfo.pPushConstantRanges:=@Range;
  Check(vkCreatePipelineLayout(Device,@LayoutInfo,nil,@Layout));
  SetLength(Objects,Count);
  for I:=0 to Count-1 do
    with Objects[I] do
      begin
        X:=I mod 101;
        Y:=I mod 103;
        Z:=I mod 107;
        Scale:=1+(I mod 7)*0.125;
        S:=0;
        C:=1;
        DS:=0.0998334166;
        DC:=0.9950041653;
      end;
  BeginInfo:=TVkCommandBufferBeginInfo.Make;
  Best:=High(QWord);
  Sum:=0;
  for Round:=1 to Rounds do
    begin
      Check(vkResetCommandPool(Device,Pool,0));
      Start:=Clock;
      Check(vkBeginCommandBuffer(List,@BeginInfo));
      for I:=0 to Count-1 do
        begin
          Move(Objects[I],View,M);
          vkCmdPushConstants(List,Layout,VK_SHADER_STAGE_VERTEX_BIT,0,64,@M);
        end;
      Check(vkEndCommandBuffer(List));
      Time:=Clock-Start;
      Sum:=Sum+M[0]+M[13];
      if Time<Best then
        Best:=Time;
    end;
  WriteLn(Best/Count:0:2,' ns per object, checksum ',Sum:0:2);
  vkDestroyPipelineLayout(Device,Layout,nil);
  vkDestroyCommandPool(Device,Pool,nil);
  vkDestroyDevice(Device,nil);
  vkDestroyInstance(Instance,nil);
end.

{ The inline functions of the headers; included twice by metal.pas }

{$ifdef INTERFACE}
function MTLSizeMake(width, height, depth: NSUInteger): MTLSize;
function MTLOriginMake(x, y, z: NSUInteger): MTLOrigin;
function MTLRegionMake1D(x, width: NSUInteger): MTLRegion;
function MTLRegionMake2D(x, y, width, height: NSUInteger): MTLRegion;
function MTLRegionMake3D(x, y, z, width, height, depth: NSUInteger): MTLRegion;
function MTLClearColorMake(red, green, blue, alpha: double): MTLClearColor;
function MTLSamplePositionMake(x, y: single): MTLSamplePosition;
function MTLCoordinate2DMake(x, y: single): MTLCoordinate2D;
function MTLTextureSwizzleChannelsMake(r, g, b, a: MTLTextureSwizzle): MTLTextureSwizzleChannels;
function MTLIndirectCommandBufferExecutionRangeMake(location, length: cuint32): MTLIndirectCommandBufferExecutionRange;
function MTLPackedFloat3Make(x, y, z: single): MTLPackedFloat3;
function MTLPackedFloatQuaternionMake(x, y, z, w: single): MTLPackedFloatQuaternion;
function MTL4BufferRangeMake(bufferAddress: MTLGPUAddress; length: cuint64): MTL4BufferRange;
{$else}

function MTLSizeMake(width, height, depth: NSUInteger): MTLSize;
begin
  result.width:=width;
  result.height:=height;
  result.depth:=depth;
end;


function MTLOriginMake(x, y, z: NSUInteger): MTLOrigin;
begin
  result.x:=x;
  result.y:=y;
  result.z:=z;
end;


function MTLRegionMake1D(x, width: NSUInteger): MTLRegion;
begin
  result:=MTLRegionMake3D(x,0,0,width,1,1);
end;


function MTLRegionMake2D(x, y, width, height: NSUInteger): MTLRegion;
begin
  result:=MTLRegionMake3D(x,y,0,width,height,1);
end;


function MTLRegionMake3D(x, y, z, width, height, depth: NSUInteger): MTLRegion;
begin
  result.origin:=MTLOriginMake(x,y,z);
  result.size:=MTLSizeMake(width,height,depth);
end;


function MTLClearColorMake(red, green, blue, alpha: double): MTLClearColor;
begin
  result.red:=red;
  result.green:=green;
  result.blue:=blue;
  result.alpha:=alpha;
end;


function MTLSamplePositionMake(x, y: single): MTLSamplePosition;
begin
  result.x:=x;
  result.y:=y;
end;


function MTLCoordinate2DMake(x, y: single): MTLCoordinate2D;
begin
  result.x:=x;
  result.y:=y;
end;


function MTLTextureSwizzleChannelsMake(r, g, b, a: MTLTextureSwizzle): MTLTextureSwizzleChannels;
begin
  result.red:=r;
  result.green:=g;
  result.blue:=b;
  result.alpha:=a;
end;


function MTLIndirectCommandBufferExecutionRangeMake(location, length: cuint32): MTLIndirectCommandBufferExecutionRange;
begin
  result.location:=location;
  result.length:=length;
end;


function MTLPackedFloat3Make(x, y, z: single): MTLPackedFloat3;
begin
  result.x:=x;
  result.y:=y;
  result.z:=z;
end;


function MTLPackedFloatQuaternionMake(x, y, z, w: single): MTLPackedFloatQuaternion;
begin
  result.x:=x;
  result.y:=y;
  result.z:=z;
  result.w:=w;
end;


function MTL4BufferRangeMake(bufferAddress: MTLGPUAddress; length: cuint64): MTL4BufferRange;
begin
  result.bufferAddress:=bufferAddress;
  result.length:=length;
end;
{$endif}

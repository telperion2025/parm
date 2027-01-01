// The program metalboxes.pas in C++, step by step the same, to compare the
// compilers and the cost of calling Metal.
//
// clang++ -O3 -ffp-contract=off -fno-objc-arc metalboxes.mm -o metalboxes-cpp -framework Metal -framework Foundation
// usage: see metalboxes.pas
#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <ctime>
#include <vector>

constexpr int Width = 1280, Height = 720, Samples = 4, FramesInWork = 3, Warmup = 10;
constexpr float Room = 30, Step = 1.0f / 60, Pi = 3.14159265358979323846f;

static const char *Shader = R"(
#include <metal_stdlib>
using namespace metal;
struct Vertex { packed_float3 position; packed_float3 normal; };
struct Instance { float4x4 model; float4 color; };
struct Corner { float4 position [[position]]; float3 color; };
vertex Corner corner(uint v [[vertex_id]], uint i [[instance_id]],
  const device Vertex *vertices [[buffer(0)]], const device Instance *instances [[buffer(1)]])
{
  float4 p = instances[i].model*float4(float3(vertices[v].position),1);
  float3 n = normalize((instances[i].model*float4(float3(vertices[v].normal),0)).xyz);
  Corner o;
  o.position = float4(p.x*0.974279,p.y*1.732051,0.1,65-p.z);
  o.color = instances[i].color.rgb*(0.25+0.75*max(dot(n,float3(0.48,0.64,0.6)),0.0));
  return o;
}
fragment float4 pixel(Corner c [[stage_in]]) { return float4(c.color,0); }
)";

struct Box {
  float x, y, z, dx, dy, dz, angle, spin, size, red, green, blue;
};
struct Instance {
  float model[16], red, green, blue, specular;
};
struct Vertex {
  float position[3], normal[3];
};

static uint32_t seed = 2463534242u;

static inline double now() { return clock_gettime_nsec_np(CLOCK_UPTIME_RAW) * 1e-6; }

static float random01() {
  seed ^= seed << 13;
  seed ^= seed >> 17;
  seed ^= seed << 5;
  return (seed >> 8) * (1.0f / 16777216);
}

static inline void bounce(float &place, float &speed) {
  place += speed * Step;
  if (place > Room) {
    place = Room;
    speed = -speed;
  } else if (place < -Room) {
    place = -Room;
    speed = -speed;
  }
}

static inline void quickSinCos(float a, float &s, float &c) {
  float x = a - Pi, q = x * x;
  s = -x * (1.0f + q * (float(-1.0 / 6) + q * (float(1.0 / 120) + q * (float(-1.0 / 5040) + q * (float(1.0 / 362880) - q * float(1.0 / 39916800))))));
  c = -(1.0f + q * (-0.5f + q * (float(1.0 / 24) + q * (float(-1.0 / 720) + q * (float(1.0 / 40320) + q * (float(-1.0 / 3628800) + q * float(1.0 / 479001600)))))));
}

__attribute__((noinline)) static void moveBoxes(Box *box, Instance *p, int count, bool quick) {
  for (int i = 0; i < count; i++, box++, p++) {
    bounce(box->x, box->dx);
    bounce(box->y, box->dy);
    bounce(box->z, box->dz);
    box->angle += box->spin * Step;
    if (box->angle > 2 * Pi)
      box->angle -= 2 * Pi;
    float s, c;
    if (quick)
      quickSinCos(box->angle, s, c);
    else
      __sincosf(box->angle, &s, &c);
    p->model[0] = c * box->size;
    p->model[1] = s * s * box->size;
    p->model[2] = -s * c * box->size;
    p->model[3] = 0;
    p->model[4] = 0;
    p->model[5] = c * box->size;
    p->model[6] = s * box->size;
    p->model[7] = 0;
    p->model[8] = s * box->size;
    p->model[9] = -s * c * box->size;
    p->model[10] = c * c * box->size;
    p->model[11] = 0;
    p->model[12] = box->x;
    p->model[13] = box->y;
    p->model[14] = box->z;
    p->model[15] = 1;
    p->red = box->red;
    p->green = box->green;
    p->blue = box->blue;
    p->specular = 0.5f;
  }
}

static void check(bool ok, const char *what) {
  if (!ok) {
    printf("failed: %s\n", what);
    exit(1);
  }
}

static uint32_t checksum(const void *data, int count) {
  const uint32_t *p = (const uint32_t *)data;
  uint32_t r = 2166136261u;
  for (int i = 0; i < count; i++)
    r = (r ^ p[i]) * 16777619u;
  return r;
}

static id<MTLDevice> device;
static id<MTLCommandQueue> queue;
static id<MTLRenderPipelineState> pipeline;
static id<MTLDepthStencilState> depthState;
static id<MTLBuffer> mesh, indices, instances[FramesInWork];
static id<MTLCommandBuffer> running[FramesInWork];
static id<MTLTexture> picture, sampled, depth;

static id<MTLTexture> makeTexture(MTLPixelFormat format, int count, MTLStorageMode mode) {
  MTLTextureDescriptor *d = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:format width:Width height:Height mipmapped:NO];
  d.usage = MTLTextureUsageRenderTarget;
  d.storageMode = mode;
  if (count > 1) {
    d.textureType = MTLTextureType2DMultisample;
    d.sampleCount = count;
  }
  id<MTLTexture> t = [device newTextureWithDescriptor:d];
  check(t != nil, "texture");
  return t;
}

static void prepare(int count) {
  device = MTLCreateSystemDefaultDevice();
  check(device != nil, "device");
  queue = [device newCommandQueue];
  NSError *error = nil;
  id<MTLLibrary> lib = [device newLibraryWithSource:[NSString stringWithUTF8String:Shader] options:nil error:&error];
  check(lib != nil, "shader");
  MTLRenderPipelineDescriptor *pd = [[MTLRenderPipelineDescriptor alloc] init];
  pd.vertexFunction = [lib newFunctionWithName:@"corner"];
  pd.fragmentFunction = [lib newFunctionWithName:@"pixel"];
  pd.colorAttachments[0].pixelFormat = MTLPixelFormatBGRA8Unorm;
  pd.depthAttachmentPixelFormat = MTLPixelFormatDepth32Float;
  pd.rasterSampleCount = Samples;
  pipeline = [device newRenderPipelineStateWithDescriptor:pd error:&error];
  check(pipeline != nil, "pipeline");
  MTLDepthStencilDescriptor *dd = [[MTLDepthStencilDescriptor alloc] init];
  dd.depthCompareFunction = MTLCompareFunctionGreater;
  dd.depthWriteEnabled = YES;
  depthState = [device newDepthStencilStateWithDescriptor:dd];
  picture = makeTexture(MTLPixelFormatBGRA8Unorm, 1, MTLStorageModePrivate);
  sampled = makeTexture(MTLPixelFormatBGRA8Unorm, Samples, MTLStorageModeMemoryless);
  depth = makeTexture(MTLPixelFormatDepth32Float, Samples, MTLStorageModeMemoryless);

  mesh = [device newBufferWithLength:24 * sizeof(Vertex) options:MTLResourceStorageModeShared];
  indices = [device newBufferWithLength:36 * 2 options:MTLResourceStorageModeShared];
  Vertex *v = (Vertex *)mesh.contents;
  uint16_t *x = (uint16_t *)indices.contents;
  for (int axis = 0; axis < 3; axis++)
    for (int side = 0; side < 2; side++) {
      int first = (axis * 2 + side) * 4;
      for (int i = 0; i < 4; i++) {
        Vertex &w = v[first + i];
        for (int j = 0; j < 3; j++)
          w.normal[j] = 0;
        w.normal[axis] = 1 - 2 * side;
        w.position[axis] = 0.5f - side;
        w.position[(axis + 1) % 3] = ((i & 1) - 0.5f) * (1 - 2 * side);
        w.position[(axis + 2) % 3] = (i >> 1) - 0.5f;
      }
      const int order[6] = {0, 1, 2, 2, 1, 3};
      for (int i = 0; i < 6; i++)
        *x++ = first + order[i];
    }
  for (auto &b : instances)
    b = [device newBufferWithLength:count * sizeof(Instance) options:MTLResourceStorageModeShared];
}

__attribute__((noinline)) static id<MTLCommandBuffer> draw(id<MTLBuffer> buffer, int count, bool perBox) {
  MTLRenderPassDescriptor *pass = [MTLRenderPassDescriptor renderPassDescriptor];
  MTLRenderPassColorAttachmentDescriptor *color = pass.colorAttachments[0];
  color.texture = sampled;
  color.resolveTexture = picture;
  color.loadAction = MTLLoadActionClear;
  color.storeAction = MTLStoreActionMultisampleResolve;
  color.clearColor = MTLClearColorMake(0.1, 0.15, 0.2, 0);
  MTLRenderPassDepthAttachmentDescriptor *d = pass.depthAttachment;
  d.texture = depth;
  d.loadAction = MTLLoadActionClear;
  d.storeAction = MTLStoreActionDontCare;
  d.clearDepth = 0;
  id<MTLCommandBuffer> commands = [queue commandBuffer];
  id<MTLRenderCommandEncoder> encoder = [commands renderCommandEncoderWithDescriptor:pass];
  [encoder setRenderPipelineState:pipeline];
  [encoder setDepthStencilState:depthState];
  [encoder setFrontFacingWinding:MTLWindingCounterClockwise];
  [encoder setCullMode:MTLCullModeBack];
  [encoder setVertexBuffer:mesh offset:0 atIndex:0];
  [encoder setVertexBuffer:buffer offset:0 atIndex:1];
  if (perBox)
    for (int i = 0; i < count; i++) {
      [encoder setVertexBufferOffset:i * sizeof(Instance) atIndex:1];
      [encoder drawIndexedPrimitives:MTLPrimitiveTypeTriangle indexCount:36 indexType:MTLIndexTypeUInt16 indexBuffer:indices indexBufferOffset:0];
    }
  else
    [encoder drawIndexedPrimitives:MTLPrimitiveTypeTriangle indexCount:36 indexType:MTLIndexTypeUInt16 indexBuffer:indices indexBufferOffset:0 instanceCount:count];
  [encoder endEncoding];
  [commands commit];
  return [commands retain];
}

static uint32_t readPicture() {
  id<MTLBuffer> buffer = [device newBufferWithLength:Width * Height * 4 options:MTLResourceStorageModeShared];
  id<MTLCommandBuffer> commands = [queue commandBuffer];
  id<MTLBlitCommandEncoder> blit = [commands blitCommandEncoder];
  [blit copyFromTexture:picture sourceSlice:0 sourceLevel:0 sourceOrigin:MTLOriginMake(0, 0, 0) sourceSize:MTLSizeMake(Width, Height, 1)
               toBuffer:buffer destinationOffset:0 destinationBytesPerRow:Width * 4 destinationBytesPerImage:Width * Height * 4];
  [blit endEncoding];
  [commands commit];
  [commands waitUntilCompleted];
  return checksum(buffer.contents, Width * Height);
}

int main(int argc, char **argv) {
  if (argc < 5) {
    printf("usage: metalboxes-cpp BOXES PICTURES CALLS SINE\n");
    return 1;
  }
  int count = atoi(argv[1]), pictures = atoi(argv[2]);
  bool perBox = atoi(argv[3]) == 1, quick = atoi(argv[4]) == 1;
  NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
  prepare(count);
  std::vector<Box> boxes(count);
  for (Box &b : boxes) {
    b.x = (random01() * 2 - 1) * Room;
    b.y = (random01() * 2 - 1) * Room;
    b.z = (random01() * 2 - 1) * Room;
    b.dx = (random01() * 2 - 1) * 6;
    b.dy = (random01() * 2 - 1) * 6;
    b.dz = (random01() * 2 - 1) * 6;
    b.angle = random01() * 6;
    b.spin = random01() * 3;
    b.size = 0.2f + random01() * 0.4f;
    b.red = 0.3f + random01() * 0.7f;
    b.green = 0.3f + random01() * 0.7f;
    b.blue = 0.3f + random01() * 0.7f;
  }
  std::vector<double> moving(pictures), calling(pictures), chip(pictures);
  double started = 0;
  int frame = 0;
  auto wait = [&](int nr) {
    if (!running[nr])
      return;
    [running[nr] waitUntilCompleted];
    check(running[nr].status == MTLCommandBufferStatusCompleted, "picture");
    if (frame - FramesInWork >= Warmup)
      chip[frame - FramesInWork - Warmup] = (running[nr].GPUEndTime - running[nr].GPUStartTime) * 1000;
    [running[nr] release];
    running[nr] = nil;
  };
  for (; frame < Warmup + pictures; frame++) {
    if (frame == Warmup)
      started = now();
    NSAutoreleasePool *inner = [[NSAutoreleasePool alloc] init];
    int nr = frame % FramesInWork;
    wait(nr);
    double t0 = now();
    moveBoxes(boxes.data(), (Instance *)instances[nr].contents, count, quick);
    double t1 = now();
    running[nr] = draw(instances[nr], count, perBox);
    double t2 = now();
    if (frame >= Warmup) {
      moving[frame - Warmup] = t1 - t0;
      calling[frame - Warmup] = t2 - t1;
    }
    [inner release];
  }
  for (int i = 0; i < FramesInWork; i++, frame++)
    wait(frame % FramesInWork);
  double total = now() - started;
  for (auto *t : {&moving, &calling, &chip})
    std::sort(t->begin(), t->end());
  int m = pictures / 2;
  printf("move %.3f %.3f  calls %.3f %.3f  chip %.3f  pictures/s %.1f  %08X %08X\n", moving[0], moving[m], calling[0], calling[m],
         chip[m], pictures / total * 1000, readPicture(), checksum(boxes.data(), count * sizeof(Box) / 4));
  [pool release];
}

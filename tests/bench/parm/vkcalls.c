/* The same as vkcalls.pas in C. cc -O3 vkcalls.c -lvulkan */
#include <stdio.h>
#include <stdlib.h>
#include <time.h>
#define VK_NO_PROTOTYPES
#include <vulkan/vulkan.h>

typedef struct { float x, y, z, scale, s, c, ds, dc; } object;

extern PFN_vkVoidFunction vkGetInstanceProcAddr(VkInstance, const char *);
#define LOAD(name) PFN_##name name = (PFN_##name)vkGetInstanceProcAddr(instance, #name)
#define LOADDEVICE(name) PFN_##name name = (PFN_##name)vkGetDeviceProcAddr(device, #name)

static void check(VkResult r)
{
  if (r != VK_SUCCESS) { printf("Vulkan: error %d\n", r); exit(1); }
}

static unsigned long long now(void)
{
  struct timespec t;
  clock_gettime(CLOCK_MONOTONIC, &t);
  return t.tv_sec * 1000000000ull + t.tv_nsec;
}

static const float view[16] = {0.8f,0.1f,0.2f,0, -0.1f,0.9f,0.05f,0, 0.3f,-0.2f,0.7f,0, 1,2,-9,1};

static void move(object *o, const float *restrict v, float *restrict m)
{
  float s = o->s * o->dc + o->c * o->ds;
  float c = o->c * o->dc - o->s * o->ds;
  o->s = s;
  o->c = c;
  float a = c * o->scale, b = s * o->scale;
  for (int i = 0; i < 4; i++) {
    m[i] = v[i] * a - v[8 + i] * b;
    m[4 + i] = v[4 + i] * o->scale;
    m[8 + i] = v[i] * b + v[8 + i] * a;
    m[12 + i] = v[i] * o->x + v[4 + i] * o->y + v[8 + i] * o->z + v[12 + i];
  }
}

int main(int argc, char **argv)
{
  int count = argc > 1 ? atoi(argv[1]) : 20000, rounds = argc > 2 ? atoi(argv[2]) : 200;
  VkInstance instance = 0;
  LOAD(vkCreateInstance);
  VkInstanceCreateInfo ii = {VK_STRUCTURE_TYPE_INSTANCE_CREATE_INFO};
  check(vkCreateInstance(&ii, 0, &instance));
  LOAD(vkEnumeratePhysicalDevices); LOAD(vkCreateDevice); LOAD(vkGetDeviceProcAddr); LOAD(vkDestroyInstance);
  uint32_t number = 1;
  VkPhysicalDevice gpu;
  if (vkEnumeratePhysicalDevices(instance, &number, &gpu) < 0) return 1;
  float priority = 1;
  VkDeviceQueueCreateInfo qi = {VK_STRUCTURE_TYPE_DEVICE_QUEUE_CREATE_INFO};
  qi.queueCount = 1;
  qi.pQueuePriorities = &priority;
  VkDeviceCreateInfo di = {VK_STRUCTURE_TYPE_DEVICE_CREATE_INFO};
  di.queueCreateInfoCount = 1;
  di.pQueueCreateInfos = &qi;
  VkDevice device;
  check(vkCreateDevice(gpu, &di, 0, &device));
  LOADDEVICE(vkCreateCommandPool); LOADDEVICE(vkAllocateCommandBuffers); LOADDEVICE(vkCreatePipelineLayout);
  LOADDEVICE(vkResetCommandPool); LOADDEVICE(vkBeginCommandBuffer); LOADDEVICE(vkEndCommandBuffer);
  LOADDEVICE(vkCmdPushConstants); LOADDEVICE(vkDestroyPipelineLayout); LOADDEVICE(vkDestroyCommandPool);
  LOADDEVICE(vkDestroyDevice);
  VkCommandPoolCreateInfo pi = {VK_STRUCTURE_TYPE_COMMAND_POOL_CREATE_INFO};
  VkCommandPool pool;
  check(vkCreateCommandPool(device, &pi, 0, &pool));
  VkCommandBufferAllocateInfo li = {VK_STRUCTURE_TYPE_COMMAND_BUFFER_ALLOCATE_INFO};
  li.commandPool = pool;
  li.commandBufferCount = 1;
  VkCommandBuffer list;
  check(vkAllocateCommandBuffers(device, &li, &list));
  VkPushConstantRange range = {VK_SHADER_STAGE_VERTEX_BIT, 0, 64};
  VkPipelineLayoutCreateInfo yi = {VK_STRUCTURE_TYPE_PIPELINE_LAYOUT_CREATE_INFO};
  yi.pushConstantRangeCount = 1;
  yi.pPushConstantRanges = &range;
  VkPipelineLayout layout;
  check(vkCreatePipelineLayout(device, &yi, 0, &layout));
  object *objects = malloc(count * sizeof(object));
  for (int i = 0; i < count; i++) {
    object o = {i % 101, i % 103, i % 107, 1 + (i % 7) * 0.125f, 0, 1, 0.0998334166f, 0.9950041653f};
    objects[i] = o;
  }
  VkCommandBufferBeginInfo bi = {VK_STRUCTURE_TYPE_COMMAND_BUFFER_BEGIN_INFO};
  unsigned long long best = ~0ull;
  float sum = 0, m[16];
  for (int round = 0; round < rounds; round++) {
    check(vkResetCommandPool(device, pool, 0));
    unsigned long long start = now();
    check(vkBeginCommandBuffer(list, &bi));
    for (int i = 0; i < count; i++) {
      move(&objects[i], view, m);
      vkCmdPushConstants(list, layout, VK_SHADER_STAGE_VERTEX_BIT, 0, 64, m);
    }
    check(vkEndCommandBuffer(list));
    unsigned long long time = now() - start;
    sum = sum + m[0] + m[13];
    if (time < best) best = time;
  }
  printf("%.2f ns per object, checksum %.2f\n", (double)best / count, sum);
  vkDestroyPipelineLayout(device, layout, 0);
  vkDestroyCommandPool(device, pool, 0);
  vkDestroyDevice(device, 0);
  vkDestroyInstance(instance, 0);
  return 0;
}

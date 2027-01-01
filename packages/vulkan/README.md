# Vulkan for Pascal

* **vulkan**: everything that `vulkan.h` has, version 1.4.363, for all systems. Nothing is linked: `LoadVulkan`
  loads the library when the program runs.
* **vulkanrender**: `TVulkanRenderer` draws meshes with the graphics chip. It descends from `TRenderer3D` in
  the unit `softrender`, so the same program can also draw with the processor.

```pascal
uses softrender, vulkanrender;

var
  R : TRenderer3D;
  Mesh : TSoftMesh;
begin
  R:=TVulkanRenderer.CreateWindow('Hello',1280,720);
  Mesh:=TSoftMesh.CreateTorus(1,0.4,64,32);
  R.View:=LookAt(Vec3(0,2,5),Vec3(0,0,0),Vec3(0,1,0));
  while R.HandleEvents do
    begin
      R.BeginFrame($203040);
      R.DrawMesh(Mesh,RotationX(GetTickCount64/1000),Material(0.9,0.6,0.2,0.7));
      R.EndFrame;
    end;
  Mesh.Free;
  R.Free;
end.
```

For thousands of moving objects, fill the memory from `AllocInstances` and call `DrawInstances` once: see
`examples/vkdemo.pp`. `examples/vkstill.pp` draws into a PNG file without a window.

`CreateWindow` needs an X server. On Windows and with other libraries for windows, such as SDL and GLFW, make the
window there and pass its surface to `CreateForSurface`. macOS has no Vulkan of its own; `Create` can draw there
with MoltenVK, but the unit `metalrender` is the better choice.

To find mistakes, set `VulkanValidation:=True` before the first renderer is created. It needs Khronos' validation
layer (`vulkan-validationlayers` in Debian and Ubuntu).

## Making the units again

* `src/vulkan.pp` is made by `utils/vkgen.pp` from Vulkan's official description, `vk.xml`:
  `vkgen vk.xml ../src/vulkan.pp`. Run it from the directory `utils`, after compiling it there.
* `src/vkshaders.inc` is made by `utils/shaders.sh` from `src/shaders`.

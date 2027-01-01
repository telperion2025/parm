#version 450
// Pixels of the meshes of vulkanrender

layout(set = 0, binding = 0) uniform sampler2D image;

layout(location = 0) in vec2 texturePosition;
layout(location = 1) in vec4 light;

layout(location = 0) out vec4 color;

void main()
{
  color = vec4(texture(image, texturePosition).rgb * light.rgb + light.a, 1.0);
}

#version 450
// Corners of the meshes of vulkanrender. The light is calculated exactly as in the
// procedures Shade and Illuminate of the unit softrender.

layout(push_constant) uniform Constants {
  // rows of the matrix from the world to the camera
  vec4 view[3];
  // x and y scale of the projection, near plane, ambient light
  vec4 projection;
  // direction to the light, for the camera
  vec4 light;
};

layout(location = 0) in vec3 position;
layout(location = 1) in vec3 normal;
layout(location = 2) in vec2 texturePosition;
// one for each instance
layout(location = 3) in mat4 model;
// red, green, blue, specular
layout(location = 7) in vec4 material;

layout(location = 0) out vec2 outTexturePosition;
layout(location = 1) out vec4 outLight;

vec3 toCamera(vec4 v)
{
  return vec3(dot(view[0], v), dot(view[1], v), dot(view[2], v));
}

void main()
{
  const float base = 0.1;
  vec3 v = toCamera(model * vec4(position, 1.0));
  // no far plane, and the closest points have the greatest depth
  gl_Position = vec4(v.x * projection.x, v.y * projection.y, projection.z, -v.z);

  // the cofactors: right for every scaling
  vec3 a = toCamera(vec4(model[0].xyz, 0.0));
  vec3 b = toCamera(vec4(model[1].xyz, 0.0));
  vec3 c = toCamera(vec4(model[2].xyz, 0.0));
  vec3 bc = cross(b, c);
  vec3 n = bc * normal.x + cross(c, a) * normal.y + cross(a, b) * normal.z;
  // a mirrored mesh
  if (dot(a, bc) < 0.0)
    n = -n;
  n *= inversesqrt(dot(n, n) + 1e-30);

  float diffuse = max(dot(n, light.xyz), 0.0);
  float highlight = 0.0;
  if (material.a > 0.0) {
    vec3 h = light.xyz - v * inversesqrt(dot(v, v) + base);
    highlight = max(dot(n, h) * inversesqrt(dot(h, h) + base * base * base), base);
    // to the power of 32
    highlight *= highlight;
    highlight *= highlight;
    highlight *= highlight;
    highlight *= highlight;
    highlight *= highlight;
    highlight *= min(diffuse * 8.0, 1.0) * material.a;
  }
  outLight = vec4(min((diffuse + projection.w) * material.rgb, 1.0), highlight);
  outTexturePosition = texturePosition;
}

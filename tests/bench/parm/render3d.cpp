// The renderer of packages/softrender/src/softrender.pp in C++, step by step the
// same, to compare the compilers. Draws the scene written by "render3d record FILE".
//
// clang++ -O3 -ffp-contract=off render3d.cpp -o render3d-cpp -pthread
// usage: render3d-cpp FILE WIDTH HEIGHT THREADS ROUNDS
#include <algorithm>
#include <atomic>
#include <chrono>
#include <cmath>
#include <condition_variable>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <memory>
#include <mutex>
#include <thread>
#include <vector>

#define RESTRICT __restrict

constexpr int ChunkSize = 32, BandHeight = 32, FractionBits = 7, FractionOne = 1 << FractionBits;
constexpr float Magic = 12582912.0f;
constexpr int32_t LightMask = 511;
enum { atZ, atU, atV, atR, atG, atB, atS, Attributes };

struct Mat { float d[4][4]; };

struct Texture {
  int w, h;
  std::vector<std::vector<uint32_t>> data;
  void update() {
    int W = w, H = h;
    while (W > 1 || H > 1) {
      int sx = W > 1, sy = H > 1;
      std::vector<uint32_t> d;
      const uint32_t* s = data.back().data();
      for (int y = 0; y < H >> sy; y++) {
        const uint32_t *p0 = s + (y << sy) * W, *p1 = p0 + sy * W;
        for (int x = 0; x < W >> sx; x++) {
          uint32_t a = p0[x << sx], b = p0[(x << sx) + sx], c = p1[x << sx], e = p1[(x << sx) + sx];
          uint32_t rb = (a & 0xFF00FF) + (b & 0xFF00FF) + (c & 0xFF00FF) + (e & 0xFF00FF) + 0x20002;
          uint32_t g = (a & 0xFF00) + (b & 0xFF00) + (c & 0xFF00) + (e & 0xFF00) + 0x200;
          d.push_back(((rb >> 2) & 0xFF00FF) | ((g >> 2) & 0xFF00));
        }
      }
      data.push_back(std::move(d));
      W >>= sx;
      H >>= sy;
    }
  }
};

struct Mesh { std::vector<float> x, y, z, nx, ny, nz, u, v; std::vector<int32_t> idx; };
struct Material { float r, g, b, specular; const Texture* tex; };

// ---- corners

static void transform(float* RESTRICT d, const float* RESTRICT x, const float* RESTRICT y, const float* RESTRICT z,
                      float a, float b, float c, float e, int n) {
  for (int i = 0; i < n; i++) d[i] = x[i] * a + y[i] * b + z[i] * c + e;
}

static void normalize(float* RESTRICT x, float* RESTRICT y, float* RESTRICT z, float* RESTRICT t, int n) {
  for (int i = 0; i < n; i++) t[i] = 1.0f / std::sqrt(x[i] * x[i] + y[i] * y[i] + z[i] * z[i] + 1e-30f);
  for (int i = 0; i < n; i++) x[i] *= t[i];
  for (int i = 0; i < n; i++) y[i] *= t[i];
  for (int i = 0; i < n; i++) z[i] *= t[i];
}

static void project(float* RESTRICT sx, float* RESTRICT sy, float* RESTRICT iw, const float* RESTRICT x,
                    const float* RESTRICT y, const float* RESTRICT w, float nearp, float scale, float cx, float cy, int n) {
  for (int i = 0; i < n; i++) iw[i] = 1.0f / (w[i] < nearp ? nearp : w[i]);
  for (int i = 0; i < n; i++) sx[i] = x[i] * iw[i] * scale + cx;
  for (int i = 0; i < n; i++) sy[i] = cy - y[i] * iw[i] * scale;
}

static void shade(const float* RESTRICT nx, const float* RESTRICT ny, const float* RESTRICT nz, const float* RESTRICT vx,
                  const float* RESTRICT vy, const float* RESTRICT vw, float* RESTRICT t1, float* RESTRICT t2,
                  float* RESTRICT s, float lx, float ly, float lz, float specular, int n) {
  const float base = 0.1f;
  for (int i = 0; i < n; i++) {
    float h = nx[i] * lx + ny[i] * ly + nz[i] * lz;
    t1[i] = h < 0.0f ? 0.0f : h;
  }
  if (specular <= 0) {
    for (int i = 0; i < n; i++) s[i] = 0;
    return;
  }
  for (int i = 0; i < n; i++) t2[i] = 1.0f / std::sqrt(vx[i] * vx[i] + vy[i] * vy[i] + vw[i] * vw[i] + base);
  for (int i = 0; i < n; i++) {
    float hx = lx - vx[i] * t2[i], hy = ly - vy[i] * t2[i], hz = lz + vw[i] * t2[i];
    s[i] = (nx[i] * hx + ny[i] * hy + nz[i] * hz) / std::sqrt(hx * hx + hy * hy + hz * hz + base * base * base);
  }
  for (int i = 0; i < n; i++) {
    float h = s[i] < base ? base : s[i];
    h *= h; h *= h; h *= h; h *= h;
    s[i] = h * h;
  }
  for (int i = 0; i < n; i++) {
    float h = t1[i] * 8.0f;
    if (h > 1.0f) h = 1.0f;
    s[i] = s[i] * h * specular;
  }
}

static void illuminate(float* RESTRICT d, const float* RESTRICT t, float ambient, float factor, float limit, int n) {
  for (int i = 0; i < n; i++) {
    float h = (t[i] + ambient) * factor;
    d[i] = h > limit ? limit : h;
  }
}

// ---- pixels

typedef float FChunk[ChunkSize];
typedef int32_t IChunk[ChunkSize];
struct ColorChunk { IChunk u, v, r, g, b, s, mask; };

static inline int32_t bits(float f) { int32_t r; __builtin_memcpy(&r, &f, 4); return r; }

static int32_t depthChunk(int32_t* RESTRICT depth, float* RESTRICT w, int32_t* RESTRICT mask, float z, float dz,
                          float zmin, int n, int padded) {
  FChunk zs;
  for (int i = 0; i < padded; i++) {
    float h = z + dz * (float)i;
    zs[i] = h < zmin ? zmin : h;
  }
  int32_t any = 0;
  for (int i = 0; i < n; i++) {
    int32_t m = bits(zs[i]) > depth[i] ? -1 : 0;
    mask[i] = m;
    any |= m;
  }
  if (any) {
    for (int i = 0; i < n; i++) depth[i] = std::max(bits(zs[i]), depth[i]);
    for (int i = 0; i < padded; i++) w[i] = 1.0f / zs[i];
  }
  return any;
}

static void textureChunk(int32_t* RESTRICT d, const float* RESTRICT w, float a, float da, float size, int padded) {
  for (int i = 0; i < padded; i++) {
    float h = (a + da * (float)i) * w[i];
    h = h - ((h + Magic) - Magic);
    d[i] = bits(h * size + Magic);
  }
}

static void lightChunk(int32_t* RESTRICT d, const float* RESTRICT w, float a, float da, int padded) {
  for (int i = 0; i < padded; i++) d[i] = bits((a + da * (float)i) * w[i] + Magic);
}

static void storeChunk(int32_t* RESTRICT dest, const int32_t* RESTRICT color, const int32_t* RESTRICT mask, int n) {
  for (int i = 0; i < n; i++) dest[i] = (dest[i] & ~mask[i]) | (color[i] & mask[i]);
}

static void plainChunk(int32_t* RESTRICT dest, const ColorChunk& RESTRICT c, int n, int padded) {
  IChunk p;
  for (int i = 0; i < padded; i++) {
    int32_t r = std::min((((c.r[i] & LightMask) * 255) >> 8) + (c.s[i] & LightMask), 255);
    int32_t g = std::min((((c.g[i] & LightMask) * 255) >> 8) + (c.s[i] & LightMask), 255);
    int32_t b = std::min((((c.b[i] & LightMask) * 255) >> 8) + (c.s[i] & LightMask), 255);
    p[i] = (r << 16) | (g << 8) | b;
  }
  storeChunk(dest, p, c.mask, n);
}

static void texturedChunk(int32_t* RESTRICT dest, const int32_t* RESTRICT texels, int shiftX, intptr_t maskX,
                          intptr_t maskY, const ColorChunk& RESTRICT c, int n, int padded) {
  IChunk t00, t10, t01, t11, rb0, rb1, g0, g1, p;
  for (int i = 0; i < n; i++) {
    intptr_t x = (c.u[i] >> FractionBits) & maskX, x1 = (x + 1) & maskX;
    intptr_t y = (c.v[i] >> FractionBits) & maskY, y1 = ((y + 1) & maskY) << shiftX;
    y <<= shiftX;
    t00[i] = texels[y + x];
    t10[i] = texels[y + x1];
    t01[i] = texels[y1 + x];
    t11[i] = texels[y1 + x1];
  }
  for (int i = 0; i < padded; i++) {
    int32_t f = c.u[i] & (FractionOne - 1);
    rb0[i] = (((t00[i] & 0xFF00FF) * (FractionOne - f) + (t10[i] & 0xFF00FF) * f) >> FractionBits) & 0xFF00FF;
    rb1[i] = (((t01[i] & 0xFF00FF) * (FractionOne - f) + (t11[i] & 0xFF00FF) * f) >> FractionBits) & 0xFF00FF;
  }
  for (int i = 0; i < padded; i++) {
    int32_t f = c.u[i] & (FractionOne - 1);
    g0[i] = (((t00[i] >> 8) & 0xFF) * (FractionOne - f) + ((t10[i] >> 8) & 0xFF) * f) >> FractionBits;
    g1[i] = (((t01[i] >> 8) & 0xFF) * (FractionOne - f) + ((t11[i] >> 8) & 0xFF) * f) >> FractionBits;
  }
  for (int i = 0; i < padded; i++) {
    int32_t f = c.v[i] & (FractionOne - 1);
    rb0[i] = (rb0[i] * (FractionOne - f) + rb1[i] * f) >> FractionBits;
    g0[i] = (g0[i] * (FractionOne - f) + g1[i] * f) >> FractionBits;
  }
  for (int i = 0; i < padded; i++) {
    int32_t r = std::min(((((rb0[i] >> 16) & 0xFF) * (c.r[i] & LightMask)) >> 8) + (c.s[i] & LightMask), 255);
    int32_t g = std::min(((g0[i] * (c.g[i] & LightMask)) >> 8) + (c.s[i] & LightMask), 255);
    int32_t b = std::min((((rb0[i] & 0xFF) * (c.b[i] & LightMask)) >> 8) + (c.s[i] & LightMask), 255);
    p[i] = (r << 16) | (g << 8) | b;
  }
  storeChunk(dest, p, c.mask, n);
}

static inline int firstPixel(double v, int limit) {
  v -= 0.5;
  if (v <= 0) return 0;
  if (v >= limit) return limit;
  int r = (int)v;
  return r < v ? r + 1 : r;
}

// ---- renderer

struct Corner { double x, y, a[Attributes]; };
struct ViewCorner { float x, y, w, a[Attributes]; };
struct Gradient { double c, dx, dy; };
struct Triangle {
  double x0, y0, x1, y1, x2, y2, slopeLong, slopeTop, slopeBottom;
  bool longLeft;
  float zmin;
  Gradient g[Attributes];
  const Texture* tex;
};

class Renderer {
 public:
  int width, height;
  std::vector<uint32_t> pixels;
  Mat view;
  float light[3];

  Renderer(int w, int h, int threads)
      : width(w), height(h), pixels(size_t(w) * h), depth(size_t(w) * h), bands((h + BandHeight - 1) / BandHeight) {
    for (int i = 1; i < threads; i++) workers.emplace_back([this] { work(); });
  }
  ~Renderer() {
    { std::lock_guard<std::mutex> l(mutex); stop = true; }
    start.notify_all();
    for (auto& t : workers) t.join();
  }

  void beginFrame(uint32_t bg) {
    background = bg;
    triangles.clear();
    for (auto& b : bands) b.clear();
  }

  void drawMesh(const Mesh& mesh, const Mat& model, const Material& mat);

  void endFrame() {
    nextBand = 0;
    if (!workers.empty()) {
      { std::lock_guard<std::mutex> l(mutex); frame++; running = (int)workers.size(); }
      start.notify_all();
    }
    renderBands();
    if (!workers.empty()) {
      std::unique_lock<std::mutex> l(mutex);
      done.wait(l, [this] { return running == 0; });
    }
  }

 private:
  std::vector<int32_t> depth;  // the bits of floats
  uint32_t background;
  const float nearPlane = 0.1f, ambient = 0.25f;
  std::vector<Triangle> triangles;
  std::vector<std::vector<int32_t>> bands;
  std::vector<float> vx, vy, vw, nx, ny, nz, sx, sy, iw, cr, cg, cb, cs, t1, t2;
  std::atomic<int> nextBand{0};
  std::vector<std::thread> workers;
  std::mutex mutex;
  std::condition_variable start, done;
  int running = 0;
  unsigned frame = 0;
  bool stop = false;

  void work() {
    unsigned seen = 0;
    for (;;) {
      {
        std::unique_lock<std::mutex> l(mutex);
        start.wait(l, [&] { return stop || frame != seen; });
        if (stop) return;
        seen = frame;
      }
      renderBands();
      std::lock_guard<std::mutex> l(mutex);
      if (--running == 0) done.notify_one();
    }
  }
  void renderBands() {
    for (;;) {
      int nr = nextBand++;
      if (nr >= (int)bands.size()) return;
      int top = nr * BandHeight, bottom = std::min(top + BandHeight, height);
      std::fill(pixels.begin() + top * width, pixels.begin() + bottom * width, background);
      std::fill(depth.begin() + top * width, depth.begin() + bottom * width, 0);
      for (int i : bands[nr]) drawTriangle(triangles[i], top, bottom);
    }
  }
  void addTriangle(const Corner& p0, const Corner& p1, const Corner& p2, int frontSign, const Texture* tex);
  void drawTriangle(const Triangle& t, int top, int bottom);
};

void Renderer::drawMesh(const Mesh& mesh, const Mat& model, const Material& mat) {
  int count = (int)mesh.x.size();
  if (!count || mesh.idx.empty()) return;
  if ((int)vx.size() < count)
    for (auto* v : {&vx, &vy, &vw, &nx, &ny, &nz, &sx, &sy, &iw, &cr, &cg, &cb, &cs, &t1, &t2}) v->resize(count);
  Mat m;
  for (int i = 0; i < 4; i++)
    for (int j = 0; j < 4; j++)
      m.d[i][j] = view.d[i][0] * model.d[0][j] + view.d[i][1] * model.d[1][j] + view.d[i][2] * model.d[2][j] +
                  view.d[i][3] * model.d[3][j];
  const double half = (float)(M_PI / 3) / 2;
  const float scale = (float)(height / 2.0 / (std::sin(half) / std::cos(half)));
  const float cx = width / 2.0f, cy = height / 2.0f;
  const float *X = mesh.x.data(), *Y = mesh.y.data(), *Z = mesh.z.data();
  transform(vx.data(), X, Y, Z, m.d[0][0], m.d[0][1], m.d[0][2], m.d[0][3], count);
  transform(vy.data(), X, Y, Z, m.d[1][0], m.d[1][1], m.d[1][2], m.d[1][3], count);
  transform(vw.data(), X, Y, Z, -m.d[2][0], -m.d[2][1], -m.d[2][2], -m.d[2][3], count);
  {
    float xl = cx / scale * 1.001f, yl = cy / scale * 1.001f;
    int all = 31;
    for (int i = 0; i < count && all; i++) {
      int o = vw[i] < nearPlane;
      if (vx[i] > vw[i] * xl) o |= 2; else if (-vx[i] > vw[i] * xl) o |= 4;
      if (vy[i] > vw[i] * yl) o |= 8; else if (-vy[i] > vw[i] * yl) o |= 16;
      all &= o;
    }
    if (all) return;
  }
  float n[3][3], l[3];
  for (int i = 0; i < 3; i++)
    for (int j = 0; j < 3; j++)
      n[i][j] = m.d[(i + 1) % 3][(j + 1) % 3] * m.d[(i + 2) % 3][(j + 2) % 3] -
                m.d[(i + 1) % 3][(j + 2) % 3] * m.d[(i + 2) % 3][(j + 1) % 3];
  float det = m.d[0][0] * n[0][0] + m.d[0][1] * n[0][1] + m.d[0][2] * n[0][2], sign = det < 0 ? -1 : 1;
  const float *NX = mesh.nx.data(), *NY = mesh.ny.data(), *NZ = mesh.nz.data();
  transform(nx.data(), NX, NY, NZ, n[0][0] * sign, n[0][1] * sign, n[0][2] * sign, 0, count);
  transform(ny.data(), NX, NY, NZ, n[1][0] * sign, n[1][1] * sign, n[1][2] * sign, 0, count);
  transform(nz.data(), NX, NY, NZ, n[2][0] * sign, n[2][1] * sign, n[2][2] * sign, 0, count);
  normalize(nx.data(), ny.data(), nz.data(), t1.data(), count);
  for (int i = 0; i < 3; i++) l[i] = view.d[i][0] * light[0] + view.d[i][1] * light[1] + view.d[i][2] * light[2];
  shade(nx.data(), ny.data(), nz.data(), vx.data(), vy.data(), vw.data(), t1.data(), t2.data(), cs.data(), l[0], l[1],
        l[2], mat.specular * 255, count);
  illuminate(cr.data(), t1.data(), ambient, mat.r * 256, 256, count);
  illuminate(cg.data(), t1.data(), ambient, mat.g * 256, 256, count);
  illuminate(cb.data(), t1.data(), ambient, mat.b * 256, 256, count);
  project(sx.data(), sy.data(), iw.data(), vx.data(), vy.data(), vw.data(), nearPlane, scale, cx, cy, count);

  auto corner = [&](int i, Corner& p) {
    double z = iw[i];
    p.x = sx[i];
    p.y = sy[i];
    p.a[atZ] = z;
    p.a[atU] = mesh.u[i] * z;
    p.a[atV] = mesh.v[i] * z;
    p.a[atR] = cr[i] * z;
    p.a[atG] = cg[i] * z;
    p.a[atB] = cb[i] * z;
    p.a[atS] = cs[i] * z;
  };
  for (size_t i = 0; i < mesh.idx.size(); i += 3) {
    const int32_t* q = &mesh.idx[i];
    int behind = (vw[q[0]] < nearPlane) + (vw[q[1]] < nearPlane) + (vw[q[2]] < nearPlane);
    if (!behind) {
      Corner c[3];
      for (int k = 0; k < 3; k++) corner(q[k], c[k]);
      addTriangle(c[0], c[1], c[2], (int)sign, mat.tex);
    } else if (behind < 3) {
      ViewCorner v[3];
      Corner p[4];
      int number = 0;
      for (int k = 0; k < 3; k++) {
        int i = q[k];
        v[k] = {vx[i], vy[i], vw[i], {0, mesh.u[i], mesh.v[i], cr[i], cg[i], cb[i], cs[i]}};
      }
      auto add = [&](const ViewCorner& a, const ViewCorner& b, double t) {
        double w = a.w + (b.w - a.w) * t;
        if (w < nearPlane) w = nearPlane;
        double z = 1 / w;
        Corner& c = p[number++];
        c.x = (a.x + (b.x - a.x) * t) * z * scale + cx;
        c.y = cy - (a.y + (b.y - a.y) * t) * z * scale;
        c.a[atZ] = z;
        for (int k = atU; k <= atS; k++) c.a[k] = (a.a[k] + (b.a[k] - a.a[k]) * t) * z;
      };
      for (int k = 0; k < 3; k++) {
        const ViewCorner &a = v[k], &b = v[(k + 1) % 3];
        if (a.w >= nearPlane) add(a, a, 0);
        if (a.w >= nearPlane && b.w < nearPlane) add(a, b, ((double)a.w - nearPlane) / ((double)a.w - b.w));
        else if (a.w < nearPlane && b.w >= nearPlane) add(b, a, ((double)b.w - nearPlane) / ((double)b.w - a.w));
      }
      for (int k = 2; k < number; k++) addTriangle(p[0], p[k - 1], p[k], (int)sign, mat.tex);
    }
  }
}

void Renderer::addTriangle(const Corner& p0, const Corner& p1, const Corner& p2, int frontSign, const Texture* tex) {
  double x10 = p1.x - p0.x, y10 = p1.y - p0.y, x20 = p2.x - p0.x, y20 = p2.y - p0.y;
  double area = x10 * y20 - x20 * y10;
  if (area * frontSign > 0 || std::fabs(area) < 1e-6) return;
  const Corner *top = &p0, *middle = &p1, *bottom = &p2;
  if (middle->y < top->y) std::swap(top, middle);
  if (bottom->y < middle->y) {
    std::swap(bottom, middle);
    if (middle->y < top->y) std::swap(top, middle);
  }
  int first = firstPixel(top->y, height), last = firstPixel(bottom->y, height) - 1;
  if (first > last) return;
  double minx = std::min(std::min(p0.x, p1.x), p2.x), maxx = std::max(std::max(p0.x, p1.x), p2.x);
  if (firstPixel(minx, width) >= firstPixel(maxx, width)) return;
  triangles.emplace_back();
  Triangle& t = triangles.back();
  t.x0 = top->x; t.y0 = top->y;
  t.x1 = middle->x; t.y1 = middle->y;
  t.x2 = bottom->x; t.y2 = bottom->y;
  t.slopeLong = (t.x2 - t.x0) / (t.y2 - t.y0);
  t.slopeTop = t.y1 > t.y0 ? (t.x1 - t.x0) / (t.y1 - t.y0) : 0;
  t.slopeBottom = t.y2 > t.y1 ? (t.x2 - t.x1) / (t.y2 - t.y1) : 0;
  t.longLeft = (t.x1 - t.x0) * (t.y2 - t.y0) > (t.x2 - t.x0) * (t.y1 - t.y0);
  double f = 1 / area;
  for (int k = 0; k < Attributes; k++) {
    double d1 = (p1.a[k] - p0.a[k]) * f, d2 = (p2.a[k] - p0.a[k]) * f;
    t.g[k].dx = d1 * y20 - d2 * y10;
    t.g[k].dy = d2 * x10 - d1 * x20;
    t.g[k].c = p0.a[k] - t.g[k].dx * (p0.x - 0.5) - t.g[k].dy * (p0.y - 0.5);
  }
  t.zmin = (float)std::min(std::min(p0.a[atZ], p1.a[atZ]), p2.a[atZ]);
  t.tex = tex;
  for (int i = first / BandHeight; i <= last / BandHeight; i++) bands[i].push_back((int32_t)triangles.size() - 1);
}

void Renderer::drawTriangle(const Triangle& t, int top, int bottom) {
  FChunk w;
  ColorChunk c;
  double row[Attributes], value[Attributes];
  int y = std::max(firstPixel(t.y0, bottom), top), shift = 0;
  bottom = firstPixel(t.y2, bottom);
  if (t.tex)
    while (1 << shift < t.tex->w) shift++;
  for (; y < bottom; y++) {
    double yc = y + 0.5;
    double xlong = t.x0 + (yc - t.y0) * t.slopeLong;
    double xshort = yc < t.y1 ? t.x0 + (yc - t.y0) * t.slopeTop : t.x1 + (yc - t.y1) * t.slopeBottom;
    int x = firstPixel(t.longLeft ? xlong : xshort, width), xend = firstPixel(t.longLeft ? xshort : xlong, width);
    if (x >= xend) continue;
    for (int k = 0; k < Attributes; k++) row[k] = t.g[k].c + t.g[k].dy * y;
    int32_t* pixelRow = (int32_t*)&pixels[size_t(y) * width];
    int32_t* depthRow = &depth[size_t(y) * width];
    do {
      int n = std::min(xend - x, ChunkSize), padded = (n + 7) & ~7;
      if (depthChunk(depthRow + x, w, c.mask, (float)(row[atZ] + t.g[atZ].dx * x), (float)t.g[atZ].dx, t.zmin, n, padded)) {
        for (int k = 0; k < Attributes; k++) value[k] = row[k] + t.g[k].dx * x;
        lightChunk(c.r, w, (float)value[atR], (float)t.g[atR].dx, padded);
        lightChunk(c.g, w, (float)value[atG], (float)t.g[atG].dx, padded);
        lightChunk(c.b, w, (float)value[atB], (float)t.g[atB].dx, padded);
        lightChunk(c.s, w, (float)value[atS], (float)t.g[atS].dx, padded);
        if (t.tex) {
          double z = w[n / 2];
          double u = (value[atU] + t.g[atU].dx * (n / 2)) * z, v = (value[atV] + t.g[atV].dx * (n / 2)) * z;
          int w0 = t.tex->w, h0 = t.tex->h;
          double ux = (t.g[atU].dx - u * t.g[atZ].dx) * z * w0, vx = (t.g[atV].dx - v * t.g[atZ].dx) * z * h0;
          double uy = (t.g[atU].dy - u * t.g[atZ].dy) * z * w0, vy = (t.g[atV].dy - v * t.g[atZ].dy) * z * h0;
          double rho = std::max(ux * ux + vx * vx, uy * uy + vy * vy);
          int level = 0;
          while (rho > 2 && level < (int)t.tex->data.size() - 1) { rho *= 0.25; level++; }
          w0 = std::max(w0 >> level, 1);
          h0 = std::max(h0 >> level, 1);
          textureChunk(c.u, w, (float)(value[atU] - value[atZ] * 0.5 / w0), (float)(t.g[atU].dx - t.g[atZ].dx * 0.5 / w0),
                       (float)(w0 * FractionOne), padded);
          textureChunk(c.v, w, (float)(value[atV] - value[atZ] * 0.5 / h0), (float)(t.g[atV].dx - t.g[atZ].dx * 0.5 / h0),
                       (float)(h0 * FractionOne), padded);
          texturedChunk(pixelRow + x, (const int32_t*)t.tex->data[level].data(), std::max(shift - level, 0), w0 - 1, h0 - 1, c, n, padded);
        } else
          plainChunk(pixelRow + x, c, n, padded);
      }
      x += n;
    } while (x < xend);
  }
}

// ---- benchmark

static void get(void* p, size_t n, FILE* f) {
  if (fread(p, 1, n, f) != n) { fprintf(stderr, "the scene is incomplete\n"); exit(1); }
}
static uint32_t get32(FILE* f) { uint32_t r; get(&r, 4, f); return r; }
static long long now() {
  return std::chrono::duration_cast<std::chrono::nanoseconds>(std::chrono::steady_clock::now().time_since_epoch()).count();
}

int main(int argc, char** argv) {
  if (argc != 6) { fprintf(stderr, "usage: render3d-cpp FILE WIDTH HEIGHT THREADS ROUNDS\n"); return 1; }
  FILE* f = fopen(argv[1], "rb");
  if (!f) { perror(argv[1]); return 1; }
  struct Draw { const Mesh* mesh; Mat model; Material mat; };
  struct Frame { Mat view; std::vector<Draw> draws; };
  std::vector<std::unique_ptr<Mesh>> meshes;
  std::vector<std::unique_ptr<Texture>> textures;
  std::vector<Frame> frames(get32(f));
  Renderer r(atoi(argv[2]), atoi(argv[3]), atoi(argv[4]));
  get(r.light, 12, f);
  for (auto& fr : frames) {
    get(&fr.view, 64, f);
    fr.draws.resize(get32(f));
    for (auto& d : fr.draws) {
      uint32_t n = get32(f);
      if (n == meshes.size()) {
        meshes.push_back(std::make_unique<Mesh>());
        Mesh& m = *meshes.back();
        uint32_t v = get32(f);
        m.idx.resize(get32(f));
        for (auto* a : {&m.x, &m.y, &m.z, &m.nx, &m.ny, &m.nz, &m.u, &m.v}) { a->resize(v); get(a->data(), v * 4, f); }
        get(m.idx.data(), m.idx.size() * 4, f);
      }
      d.mesh = meshes[n].get();
      get(&d.model, 64, f);
      get(&d.mat, 16, f);
      d.mat.tex = nullptr;
      n = get32(f);
      if (n != 0xFFFFFFFF) {
        if (n == textures.size()) {
          textures.push_back(std::make_unique<Texture>());
          Texture& t = *textures.back();
          t.w = get32(f);
          t.h = get32(f);
          t.data.emplace_back(size_t(t.w) * t.h);
          get(t.data[0].data(), size_t(t.w) * t.h * 4, f);
          t.update();
        }
        d.mat.tex = textures[n].get();
      }
    }
  }
  fclose(f);
  uint32_t hash = 0;
  std::vector<long long> best(frames.size(), 1LL << 60), corners(frames.size(), 1LL << 60);
  for (int round = 0; round < atoi(argv[5]); round++)
    for (size_t i = 0; i < frames.size(); i++) {
      long long t0 = now();
      r.beginFrame(0x8FB4D9);
      r.view = frames[i].view;
      for (auto& d : frames[i].draws) r.drawMesh(*d.mesh, d.model, d.mat);
      long long t1 = now();
      r.endFrame();
      long long t2 = now();
      best[i] = std::min(best[i], t2 - t0);
      corners[i] = std::min(corners[i], t1 - t0);
      if (!round)
        for (uint32_t p : r.pixels) hash = (hash ^ p) * 16777619u;
    }
  double total = 0, c = 0;
  for (size_t i = 0; i < frames.size(); i++) { total += best[i]; c += corners[i]; }
  printf("%08X %.3f %.3f\n", hash, total / frames.size() / 1e6, c / frames.size() / 1e6);
}

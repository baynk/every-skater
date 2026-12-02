// As much of GLSL as cloth_kernels.gd uses, for clang (its vectors can be swizzled). kernels.py turns the kernels into C++ that includes this.
#pragma once
#include <math.h>
#include <stdint.h>
#include <string.h>
typedef unsigned int uint;
namespace glsl {
typedef float vec2 __attribute__((ext_vector_type(2)));
typedef float vec3 __attribute__((ext_vector_type(3)));
typedef float vec4 __attribute__((ext_vector_type(4)));
typedef int ivec2 __attribute__((ext_vector_type(2)));
typedef int ivec3 __attribute__((ext_vector_type(3)));
typedef int ivec4 __attribute__((ext_vector_type(4)));
#define FN static inline __attribute__((always_inline))
FN vec2 mk2(float a, float b) { return vec2{a, b}; }
FN vec3 mk3(float a) { return vec3{a, a, a}; }
FN vec3 mk3(float a, float b, float c) { return vec3{a, b, c}; }
FN vec4 mk4(float a) { return vec4{a, a, a, a}; }
FN vec4 mk4(vec3 a, float b) { return vec4{a.x, a.y, a.z, b}; }
FN vec4 mk4(vec2 a, vec2 b) { return vec4{a.x, a.y, b.x, b.y}; }
FN vec4 mk4(float a, float b, float c, float d) { return vec4{a, b, c, d}; }
FN ivec2 imk2(int a, int b) { return ivec2{a, b}; }
FN ivec3 imk3(int a, int b, int c) { return ivec3{a, b, c}; }
FN ivec3 imk3(vec3 a) { return ivec3{int(a.x), int(a.y), int(a.z)}; }
FN float uintBitsToFloat(uint a) { float f; memcpy(&f, &a, 4); return f; }
FN float min(float a, float b) { return b < a ? b : a; }
FN float max(float a, float b) { return a < b ? b : a; }
FN float abs(float a) { return a < 0.0f ? -a : a; }
FN vec2 abs(vec2 a) { return vec2{abs(a.x), abs(a.y)}; }
FN float clamp(float x, float a, float b) { return min(max(x, a), b); }
FN float step(float e, float x) { return x < e ? 0.0f : 1.0f; }
FN float smoothstep(float a, float b, float x) { float t = clamp((x - a) / (b - a), 0.0f, 1.0f); return t * t * (3.0f - 2.0f * t); }
FN float fract(float a) { return a - floorf(a); }
FN float sqrt(float a) { return __builtin_sqrtf(a); }
FN float exp(float a) { return expf(a); }
FN vec3 floor(vec3 a) { return vec3{floorf(a.x), floorf(a.y), floorf(a.z)}; }
FN float mix(float a, float b, float t) { return a * (1.0f - t) + b * t; }
FN vec3 mix(vec3 a, vec3 b, float t) { return a * (1.0f - t) + b * t; }
FN float dot(vec3 a, vec3 b) { return a.x * b.x + a.y * b.y + a.z * b.z; }
FN float dot(vec4 a, vec4 b) { return a.x * b.x + a.y * b.y + a.z * b.z + a.w * b.w; }
FN float length(vec3 a) { return __builtin_sqrtf(dot(a, a)); }
FN vec3 normalize(vec3 a) { return a * (1.0f / __builtin_sqrtf(dot(a, a))); }
FN vec3 cross(vec3 a, vec3 b) { return a.yzx * b.zxy - a.zxy * b.yzx; }
struct mat3 { vec3 a, b, c; };
FN mat3 mkm3(vec3 a, vec3 b, vec3 c) { return mat3{a, b, c}; }
FN vec3 operator*(const mat3 &m, vec3 v) { return m.a * v.x + m.b * v.y + m.c * v.z; }
}

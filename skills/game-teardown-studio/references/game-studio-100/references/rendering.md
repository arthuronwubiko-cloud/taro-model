# Rendering and lighting (skills 33-42)

33. **PBR materials** - Metallic is mostly 0 or 1, roughness carries the look, use real-world value ranges. Check: no pure black or pure white albedo.
34. **Lighting fundamentals** - Key/fill/rim, one dominant light direction, color temperature contrast, use GI or baked bounce. Check: the focal point is the brightest, highest-contrast area.
35. **Cycles vs Eevee** - Eevee for fast previews and stylized or real-time look; Cycles for physically accurate offline results. Recommend Eevee for iteration, Cycles for final stills. Check: choice matches deadline and look.
36. **Sampling and denoising** - Raise samples until noise is acceptable, then use a denoiser, clamp fireflies, limit light bounces. Check: render time recorded per setting change.
37. **Camera and composition** - Rule of thirds, leading lines, sensible focal length (35-85 mm), subtle depth of field. Check: subject is clear at a glance.
38. **Shaders** - Learn the vertex/fragment split; start from shader graph, drop to code (GLSL/HLSL/WGSL) for custom effects; outlines, dissolve, water, toon ramps. Check: runs within the target GPU budget.
39. **Post-processing and color** - Use a filmic/AgX-style view transform, then bloom, vignette, LUT grading sparingly. Check: whites are not clipped, blacks keep detail.
40. **LODs, culling, batching** - 3-4 LOD levels, occlusion/frustum culling, atlas textures, instancing to cut draw calls. Check: draw calls and triangles under budget on the weakest target device.
41. **Baking** - Bake lightmaps, AO, and probes for static scenes; reserve dynamic lights for moving objects. Check: no seams or light leaks at UV borders.
42. **VFX and particles** - Flipbooks, soft particles, GPU particles, short lifetimes, limit overdraw. Check: effects hold frame rate during peak use.

## Extended (83-92)

83. **Real-time global illumination** - Lumen, SDFGI, voxel GI, or baked probes depending on engine and hardware. Check: indirect light looks plausible in the darkest room.
84. **Shadows** - Cascaded shadow maps, bias tuning, contact shadows, soft vs hard by art style. Check: no peter-panning or acne.
85. **Ray and path tracing** - Hybrid ray-traced reflections/shadows when hardware supports it, with a fallback. Check: a non-RT mode exists and looks acceptable.
86. **Volumetrics and atmosphere** - Height fog, volumetric lights, sky models, time-of-day. Check: depth reads in the distance.
87. **Water and terrain** - Heightmap/clipmap terrain, splat or virtual texturing, water with depth color, foam, refraction. Check: no visible texture tiling from the player view.
88. **Stylized (NPR) rendering** - Toon ramps, outlines (inverted hull or post), painterly textures, rim lights. Check: style consistent on characters and environment.
89. **Reflections** - Screen-space reflections, reflection probes, planar reflections for mirrors. Check: no obvious SSR holes at screen edges.
90. **Passes and compositing** - Render passes (AOVs, depth, normal, cryptomatte), Blender compositor, glow and grading. Check: re-grade without re-rendering.
91. **Turntables and showcase renders** - Neutral HDRI, clay + textured, wireframe, 360 turntable. Check: assets look good in a portfolio at 1080p.
92. **GPU profiling and frame debugging** - RenderDoc/engine profilers, find overdraw, expensive shaders, bandwidth. Check: top three GPU costs identified and addressed.

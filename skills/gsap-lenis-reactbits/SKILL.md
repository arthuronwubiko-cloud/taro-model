---
name: gsap-lenis-reactbits
description: Use when building scroll-driven animations, kinetic typography, smooth scrolling, or interactive motion in React/web apps with GSAP, ScrollTrigger, Lenis, or React Bits. Don't use for static styling or non-animated layouts.
---
# GSAP + Lenis + React Bits

Build fluid, frame-locked scroll and motion interfaces using GSAP (`gsap`, `ScrollTrigger`), Lenis (`lenis`), and React Bits patterns.

## Trigger Cues
- **User asks:** "smooth scroll", "scroll animation", "parallax", "kinetic typography", "GSAP", "Lenis", "React Bits", "landing page motion"
- **Symptoms:** Jittery scroll triggers, animations breaking in React StrictMode, layout shift desyncing `ScrollTrigger`
- **Do NOT use when:** Static layout/styling only (use `web-app-development` or `human-made-design`).

## Core Integration Rules
1. **Frame-Lock Lenis to GSAP Ticker**:
   ```ts
   const lenis = new Lenis({ autoRaf: false });
   lenis.on('scroll', ScrollTrigger.update);
   gsap.ticker.add((time) => lenis.raf(time * 1000));
   gsap.ticker.lagSmoothing(0);
   ```
2. **React Lifecycle Safety**: Scope animations with `@gsap/react` (`useGSAP`) and container `ref`s; clean up `lenis.destroy()` and `gsap.ticker.remove(...)` on unmount.
3. **Performance & Accessibility Cues**:
   - Animate compositor-only properties (`transform`, `opacity`, `clip-path`)—never `top`, `left`, `width`, `height`.
   - Wrap motion in `gsap.matchMedia()` respecting `prefers-reduced-motion: reduce`.
   - Call `ScrollTrigger.refresh()` after async image/font loads.
   - Pair React Bits micro-interactions with restrained timing (150–400ms micro, 600–900ms reveals, `power3.out`/`expo.out`).
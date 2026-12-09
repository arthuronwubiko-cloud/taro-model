---
name: human-made-design
description: Use when a UI feels generic, templated, or "AI-generated" (neon purple gradients, uniform card grids, buzzword copy) and needs authentic typography, layout rhythm, and craft. Don't use for WCAG audits (use accessibility-review).
---
# Human-Made Design

Audit and rewrite frontend interfaces to strip out "AI-generated" design clichés and replace them with intentional visual craft.

## Trigger Cues
- **User asks:** "looks AI-generated", "make it feel human-made", "too generic/templated", "polish the UI", "redesign this landing page"
- **Visual Red Flags (Cues to Rewrite):**
  - Purple/indigo/cyan neon glow on dark slate (`#0f172a`)
  - Glassmorphism (`backdrop-blur`) and `rounded-2xl` cards everywhere
  - Symmetrical 3-column icon-in-circle feature grids
  - Buzzword copy ("Supercharge", "Elevate", "Seamless", "Next-gen", "Unlock") or emoji bullets

## Rewrite Process
1. **Diagnose**: Name the top 3–5 specific AI tells in the current UI.
2. **Pick a Concrete Aesthetic**: Choose one clear direction (editorial print, Swiss utility, tactile paper, crisp dev tool) with 1 neutral surface, 1 ink, and at most 1–2 purposeful accents.
3. **Break Uniformity**: Mix asymmetric splits, dense tables, tight prose, and generous whitespace instead of repetitive card grids.
4. **Sharpen Copy**: Replace vague marketing filler with concrete product language (pair with `ux-copy` if needed).
5. **Verify**: Check responsive layout and contrast (pair with `accessibility-review` if needed).
# Mode C: Deslop game UI/UX

"Slop" = generic, unconsidered UI that looks auto-generated: it works nowhere in particular and says nothing about the game.

## Slop signals (audit for these)
- Same gradient + glow + rounded-card look on every screen; glassmorphism with unreadable text.
- Default fonts, or three unrelated fonts; tiny text; low contrast.
- Mixed icon styles (outline + filled + emoji + clip art).
- Everything centered and the same size, so there is no hierarchy.
- Menus that ignore the game's fiction and tone; a fantasy game with a SaaS dashboard.
- Too many popups, confirmations, or currency counters; HUD clutter.
- Placeholder or inconsistent AI-generated art; fake depth shadows everywhere.
- No feedback states (hover, press, disabled, error, success); no controller/touch consideration.
- Walls of text; unclear primary action.

## Process
1. **Audit**: take the screens (screenshots or description). Score each 1-5: hierarchy, readability, consistency, theme fit, feedback, input support (mouse/touch/controller), accessibility.
2. **Find the voice**: pick 3 adjectives for the game's tone and a reference set (real games with strong UI in that tone; search, note sources, study structure not pixels).
3. **Define a mini system**: 1-2 typefaces, 5-7 color roles (background, surface, primary, accent, danger, success, text), spacing scale, icon style, corner/line language, motion rules.
4. **Fix hierarchy first**: one primary action per screen, group related info, cut anything that is not needed *right now*.
5. **Make it diegetic or fiction-aware** where it helps (HUD that exists in the world, menus in the game's materials/shapes).
6. **Add states and feedback**: hover/press/focus/disabled, sound and motion on key actions.
7. **Check inputs and accessibility**: focus order, 44 px touch targets, 4.5:1 text contrast, colorblind-safe cues, scalable text, no info by color alone.
8. **Playtest**: can a new player find the next action in 5 seconds?

## Output
A before/after list of changes by priority (high-impact first), the mini system as a small table, and, if the user wants it, a working HTML/CSS or engine-specific mock. Recommend one direction; show alternatives only if they truly differ.

## Checklist
- Every screen has a clear primary action.
- One icon style, one type system, one color-role table.
- States and input methods covered.
- Style supports the game's tone instead of generic polish.

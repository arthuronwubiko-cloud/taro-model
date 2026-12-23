# Accessibility Checklist (Game Accessibility Guidelines — Basic Tier)

Mapped against the [Game Accessibility Guidelines (Basic)](https://gameaccessibilityguidelines.com/full-list/) and [Xbox Accessibility Guidelines](https://learn.microsoft.com/en-us/xbox/accessibility/guidelines).

| Category | Guideline | Status | Implementation |
| :--- | :--- | :---: | :--- |
| **Motor** | Full control remapping (keyboard & gamepad) | Implemented | `SettingsSystem` + `HUDSettingsPanel` + Minecraft/Default keyboard presets + arrow-key movement |
| **Motor** | Hold vs. Toggle options for sprint, crouch, aim | Implemented | `pad_sprint_mode`, `pad_crouch_mode`, `pad_aim_mode`, `shift_lock_enabled` in `SettingsSystem` |
| **Motor** | Adjustable camera sensitivity & axis inversion | Implemented | `mouse_sensitivity`, `mouse_ads_sensitivity`, `controller_sensitivity`, `invert_x`, `invert_y` |
| **Motor** | Forgiving jump timing (coyote time & jump buffer) | Implemented | `COYOTE_TIME_SEC = 0.12`, `JUMP_BUFFER_SEC = 0.15` in `PlayerController` |
| **Vision** | High-contrast UI & WCAG 2.1 AA contrast | Implemented | `high_contrast_hud` toggle + automated `npm run verify:site` WCAG 2.1 AA contrast gate |
| **Vision** | Color-blind friendly palettes (non-color-only cues) | Implemented | `colorblind_mode` (`off`/`protanopia`/`deuteranopia`/`tritanopia`) in `SettingsSystem` + `MinimapWidget._a11y_color()` |
| **Vision** | Scalable UI & adjustable FOV | Implemented | `ui_scale_factor` (`0.85–1.35`, applied to `root.content_scale_factor`) & `camera_fov` (`60–110°`) |
| **Vision / Motion** | Reduced motion & camera shake intensity slider | Implemented | `reduced_motion` toggle + `camera_shake_enabled` + `camera_shake_scale` (`0.0–1.0`) |
| **Hearing** | Subtitles with speaker labels, sizing & backdrop opacity | Implemented | `subtitles_enabled`, `caption_text_size`, `subtitle_bg_opacity` (`0.35–0.95`), `directional_audio_captions` |
| **Hearing** | Independent volume sliders (Master/Music/SFX/Voice/Ambient) | Implemented | `AudioManager` 5-bus layout + `SettingsSystem` sliders |
| **Cognitive** | Guided onboarding & skip option | Implemented | Proving Grounds step-by-step checklists + first-run Singleplayer routing directly to Create World |
| **VR** | Experimental OpenXR comfort notes | Experimental | OpenXR action map + IK present; headset comfort suite (snap-turn/vignette) marked Experimental pending hardware QA |

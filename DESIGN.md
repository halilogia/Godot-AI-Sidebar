---
name: Godot AI Sidebar
version: 1.0.0
theme:
  mode: dark
  also_supports: light
  palette:
    canvas: "#12141C"
    surface: "#1C212B"
    surfaceHover: "#292E3D"
    input: "#1F242E"
    active: "#263857"
    borderSubtle: "#2E3647"
    borderHover: "#475470"
    primaryAccent: "#4D8CF2"
    accentFill: "#336BD6"
    textMain: "#E6EBF5"
    textSecondary: "#A6B3C7"
    textMuted: "#737A8C"
    success: "#40CC73"
    warning: "#E6B340"
    danger: "#E65959"
  light_palette:
    canvas: "#F2F5F7"
    surface: "#FFFFFF"
    surfaceHover: "#EDF1F7"
    borderSubtle: "#D1D9E3"
    primaryAccent: "#2E6BDB"
    textMain: "#1A1F29"
    textMuted: "#667080"
    success: "#1A8042"
    danger: "#BF2E2E"
typography:
  family: "Editor default sans (Godot ThemeDB fallback)"
  mono:
    - Cascadia Mono
    - Consolas
    - JetBrains Mono
    - SF Mono
    - Menlo
    - DejaVu Sans Mono
  sizes:
    micro: 9px
    small: 10px
    body: 11px
    subheader: 12px
    header: 13px
  form_sizes: { hint: 12px, body: 14px, title: 15px }
  numbers: tabular-nums
spacing:
  unit: 4px
  grid: 8pt
  scale: { xxs: 2px, xs: 4px, sm: 8px, md: 12px, lg: 16px, xl: 24px }
radii:
  sm: 4px
  md: 6px
  lg: 8px
  pill: 999px
motion:
  fast: 120ms
  base: 180ms
  pulse: 900ms
  easing: cubic-out
tokens_source: addons/godot_sidebar_ai/ui/theme/sidebar_theme.gd
motion_source: addons/godot_sidebar_ai/ui/theme/sidebar_motion.gd
---

# Design Specification — Godot AI Sidebar

The sidebar is an editor dock, not a standalone app. It must feel like a native
part of Godot: dark, quiet, dense, and subordinate to the scene viewport it sits
next to. Every visual value below already exists as a token in
`sidebar_theme.gd`; this document is the contract that prevents drift.

## 1. Visual Atmosphere & Philosophy

**Calm instrument panel.** The agent is doing heavy work — streaming tokens,
editing scripts, running the game. The UI stays flat and quiet so the *output*
carries the energy. No gradients, no glass, no decorative illustration.

**Density over air.** The dock lives at 320–420px wide. Body text is 11px, not
the 14px of a web app. Tight is correct; cramped is not. When in doubt, drop a
line of copy before adding a pixel of padding.

**One accent, earned.** `#4D8CF2` is reserved for the active model bar, filled
primary buttons, focus rings, and the running-agent indicator. Everything else
is neutral surface plus a semantic tint. If two things on screen are blue, one
of them is wrong.

**Meaning by tone, not by colour noise.** Cards tint by intent: warning amber
(`#E6B340`), error red (`#E65959`), info blue, success green (`#40CC73`). Tints
are 12–20% fills with a 0.7-alpha border, never saturated blocks.

**Motion is a whisper.** Only opacity moves. Layout never animates. 120ms for
reveals, 180ms for new cards, 900ms pulse for a busy badge. All motion routes
through `AISidebarMotion` and obeys the user's "UI animations" switch.

**Theme parity.** Light palette is a first-class citizen, selected from the
editor's own base colour. Adding a colour means adding it to both palettes.

## 2. Component Guidelines

**Cards (agent output).** `surface` background, 1px `borderSubtle`, radius 6,
8–12px inner padding. Active state swaps to `active` + `borderFocus`. Never
nest more than two card levels; flatten instead.

**Message bubbles.** User: `#24334D` fill, `#3F618C` border. Assistant:
`surface` fill, `borderSubtle` border. Command/slash: `#262438` with a violet
left accent `#BF8CF2`. All three share radius 8 and 10/8px padding.

**Clarification & approval cards.** Amber tone, max three option buttons, each
a full-width ghost button that becomes an accent fill on hover. The question
is a single sentence; the options are verbs.

**Buttons.** Primary = `accentFill` fill, white label, radius 6, no border.
Ghost = transparent, border appears only on hover. Destructive = `danger` fill
with an explicit confirmation. Icon-only buttons get a tooltip, always.

**Input composer.** `input` background, 1px `borderSubtle`, radius 4, focus
switches the border to `borderFocus` (no glow). Placeholder in `textMuted`.
Send is disabled — 45% opacity — until there is content.

**Status pills.** Radius 999, accent at 12% fill / 45% border, 10px label,
uppercase only for short states (`FULL AUTO`, `WAITING`).

**Telemetry & counters.** Context meter, token counts and diffs use the mono
stack so digits do not shift width while streaming. Numerals are tabular.

**Diff blocks.** `+` in `#A3BE8C`, `−` in `#BF616A`, gutter rules in `#4C566A`,
code surface `#151922`. Colour is additive; the `+`/`−` glyph always carries
the meaning too.

**Lists, headers, empty states.** Section headers 13px, semibold, one line.
Empty states are one muted sentence plus at most one action — never a slogan.

## 3. Do's & Don'ts

**Do**
- Read a value from `AISidebarTheme`; add a token before adding a literal.
- Scale every size through `fs()` / `px()` so high-DPI editors stay honest.
- Check contrast at 4.5:1 for text, 3:1 for borders and icons.
- Keep one vertical rhythm on the 2/4/8/12/16/24 scale.
- Truncate long paths and model names with an ellipsis, never wrap a toolbar.
- Verify both palettes before calling UI work done.

**Don't**
- Don't hardcode a hex value in a component (`bb()` exists for BBCode).
- Don't build a Tween outside `sidebar_motion.gd` — `test_ui_quality.gd` fails it.
- Don't animate `position`, `size` or `custom_minimum_size`; it causes jitter.
- Don't use colour alone to signal success, failure or selection.
- Don't add shadows, glows, gradients or multi-layer blur to gain depth.
- Don't invent a second accent, a second radius scale, or a second font size.
- Don't ship a screenshot-less UI change; capture it under `screenshots/`.

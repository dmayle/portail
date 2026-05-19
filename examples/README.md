# Portail Examples

Each example demonstrates a different design aesthetic achievable with portail. They use fictional service lists to showcase the visual range without exposing real network details.

## Examples

### default/
**No design system, just the built-in styling rules.**

Uses the project's default dark theme with acid chartreuse accent. Shows what you get out of the box -- no imported design system, no special prompting. Flat grid, ~6 services.

- Theme: dark
- Accent: #C8FF3E (default)
- Design system: none

---

### organic-coop/
**Earthy, warm, and inviting.**

Design system prompt: *"Verdant Table -- a community-supported organic grocery delivery service. The brand is warm, grounded, and inviting. Think terracotta, sage green, cream, sun-bleached wood textures. It should feel like a farmer's market website, not a tech company."*

Light theme with earthy palette, generous spacing. Services are named with nature-adjacent groupings to match the aesthetic.

- Theme: light
- Density: spacious
- Design system: imported (zip included)

---

### law-firm/
**Restrained, authoritative, and timeless.**

Design system prompt: *"Whitmore & Associates -- a 60-year-old corporate law firm. The aesthetic is restrained, authoritative, and timeless. Navy, charcoal, ivory, subtle gold accents. Serif-influenced headings. Nothing playful. Think wood-paneled library, not WeWork."*

Classical palette, compact density. Formal group names ("Document Management", "Internal Systems"). Shows the conservative end of the spectrum.

- Theme: dark
- Density: compact
- Design system: imported (zip included)

---

### minimalist-hifi/
**Brutally minimal, typography-driven.**

Design system prompt: *"Klangstuhl -- a Scandinavian audio furniture brand. Every product is a single piece of walnut holding a single driver. The design should be brutally minimal -- lots of whitespace, hairline borders, one accent color (maybe a warm amber or matte copper). Typography does most of the work. If Dieter Rams made a dashboard."*

Light theme, near-monochrome, spacious. Very few services (~4-5), ungrouped, large cards. Demonstrates that less is more.

- Theme: light
- Density: spacious
- Design system: imported (zip included)

---

### cyberpunk-gaming/
**Neon-on-black, expressive but tasteful.**

Design system prompt: *"NEON_FRAME -- a custom PC modding shop where every case has RGB addressable everything. The vibe is neon-on-black, glitch art, CRT scan lines, but tasteful -- more Blade Runner than Hot Topic. Electric cyan, magenta, dark backgrounds with subtle noise texture."*

Dark theme, high contrast, saturated accents. Gaming/media focused services. Shows the tool can do loud and expressive without being garish.

- Theme: dark
- Density: comfortable
- Design system: imported (zip included)

---

## What's in each example

| File | Description |
|------|-------------|
| `config/services.yaml` | Service list used for generation |
| `config/preferences.yaml` | Theme and layout preferences |
| `design-system.zip` | Imported design system (if used) |
| `output/index.html` | Generated dashboard |
| `output/screenshot.png` | Screenshot of the rendered result |
| `transcript.txt` | Edited chat transcript showing the generation process |

## Running an example

To try an example locally:

```bash
cp examples/<name>/config/* config/
# then ask the agent to regenerate
```

If the example uses a design system, import it first by providing the zip to the agent.

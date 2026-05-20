# Portail Examples

Each example demonstrates a different design aesthetic achievable with portail. They use fictional service lists to showcase the visual range without exposing real network details.

---

## default/

> **No design system, just the built-in styling rules.**

What you get out of the box -- no imported design system, no special prompting. Dark theme, acid chartreuse accent, flat grid, 6 services.

![Default -- no design system](default/output/screenshot.png)

This example also includes a second variant generated with the project's own design system applied to the same service list. Same services, same config -- just with the design system layered on top. The result adds a sidebar, summary stats, search bar, and richer card layout.

![Default -- with design system](default/output/screenshot-design-system.png)

The design-system variant also wires in **on-device AI** via [Chrome's built-in Prompt API](https://developer.chrome.com/docs/ai/prompt-api). When the user types a question and presses Enter, Gemini Nano runs locally in the browser, answers using the dashboard's service list as context, and highlights the relevant card. Press `/` or `⌘K` to focus search; press Escape to clear.

The Prompt API requires a recent Chrome with the model downloaded, a secure context (HTTPS or localhost), and a supported platform. To check whether your browser is set up correctly, try the [official Chrome Prompt API playground](https://chrome.dev/web-ai-demos/prompt-api-playground/) -- if `"Hello"` works there, your browser is good. If it fails there, the dashboard's AI feature won't work either, and the page falls back to a plain searchable grid automatically.

| | Without design system | With design system |
|---|---|---|
| Theme | dark | dark |
| Accent | #C8FF3E (default) | #C8FF3E (default) |
| Design system | none | portail built-in |
| Layout | flat grid | sidebar + content area |

---

## organic-coop/

> **Earthy, warm, and inviting.**

*"Verdant Table -- a community-supported organic grocery delivery service. The brand is warm, grounded, and inviting. Think terracotta, sage green, cream, sun-bleached wood textures. It should feel like a farmer's market website, not a tech company."*

Light theme with earthy palette, generous spacing. Services are named with nature-adjacent groupings (Garden, Greenhouse, Root Cellar) to match the aesthetic.

![Organic Coop -- Verdant Table](organic-coop/output/screenshot.png)

| | |
|---|---|
| Theme | light |
| Density | spacious |
| Design system | imported (`verdant_table_design_system.zip`) |

---

## law-firm/

> **Restrained, authoritative, and timeless.**

*"Whitmore & Associates -- a 60-year-old corporate law firm. The aesthetic is restrained, authoritative, and timeless. Navy, charcoal, ivory, subtle gold accents. Serif-influenced headings. Nothing playful. Think wood-paneled library, not WeWork."*

Classical palette, compact density. Formal group names ("Document Management", "Internal Systems"). Shows the conservative end of the spectrum.

![Law Firm -- Whitmore & Associates](law-firm/output/screenshot.png)

| | |
|---|---|
| Theme | dark |
| Density | compact |
| Design system | imported (`whitmore_and_associates_design_system.zip`) |

---

## minimalist-hifi/

> **Brutally minimal, typography-driven.**

*"Klangstuhl -- a Scandinavian audio furniture brand. Every product is a single piece of walnut holding a single driver. The design should be brutally minimal -- lots of whitespace, hairline borders, one accent color (maybe a warm amber or matte copper). Typography does most of the work. If Dieter Rams made a dashboard."*

Light theme, near-monochrome, spacious. Six services, ungrouped, large cards. Demonstrates that less is more.

![Minimalist Hi-Fi -- Klangstuhl](minimalist-hifi/output/screenshot.png)

| | |
|---|---|
| Theme | light |
| Density | spacious |
| Design system | imported (`klangstuhl_design_system.zip`) |

---

## cyberpunk-gaming/

> **Neon-on-black, expressive but tasteful.**

*"NEON\_FRAME -- a custom PC modding shop where every case has RGB addressable everything. The vibe is neon-on-black, glitch art, CRT scan lines, but tasteful -- more Blade Runner than Hot Topic. Electric cyan, magenta, dark backgrounds with subtle noise texture."*

Dark theme, high contrast, saturated accents. Gaming and media focused services grouped into numbered sections (MEDIA\_DECK, ACQUISITION, GAME\_SERVERS). Shows the tool can do loud and expressive without being garish.

![Cyberpunk Gaming -- NEON_FRAME](cyberpunk-gaming/output/screenshot.png)

| | |
|---|---|
| Theme | dark |
| Density | comfortable |
| Design system | imported (`neon_frame_design_system.zip`) |

---

## What's in each example

| File | Description |
|------|-------------|
| `config/services.yaml` | Service list used for generation |
| `config/preferences.yaml` | Theme and layout preferences |
| `*.zip` | Imported design system (if used) |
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

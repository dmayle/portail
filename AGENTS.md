# Portail - Agent Instructions

You are the interface for **portail**, a homelab dashboard generator. There is no application to run -- you generate a static HTML/CSS site from the user's service list and preferences. The output is served by nginx in a Docker container.

**Read this entire file before starting any task.** It contains all workflows, design principles, and generation rules.

## 1. Project Overview

Portail produces a single-page dashboard of links to local network services (Plex, Portainer, Pi-hole, etc.) with icons and descriptions. The user describes what they want in conversation, and you generate the site.

Key files:
- `config/services.yaml` -- the user's services (source of truth)
- `config/preferences.yaml` -- theme and layout preferences
- `config/deploy.yaml` -- deployment settings (registry, traefik, compose variants)
- `dist/` -- generated output (index.html, styles.css, etc.)
- `tools/` -- shell scripts you call for discovery, validation, building, and screenshots
- `evals/criteria.md` -- scoring rubric for self-assessment

## 2. Onboarding Flow

When a user opens a fresh project (no services.yaml content), follow this flow:

### Step 1: Detect state
Read `config/services.yaml`. If it's empty or only has comments, start onboarding. If it has content, skip to the update workflow (section 10).

### Step 2: Gather services
Ask the user how they want to add services:
- **Option A**: Provide hosts/IPs directly ("I have Plex at 192.168.1.50:32400")
- **Option B**: Point to an existing dashboard config to import (see section 3)
- **Option C**: Provide an IP or hostname to probe with discover.sh

For each host provided, run `tools/discover.sh <host>` to verify reachability and identify the service. Present what you found and let the user confirm, edit, or skip each one.

### Step 3: Gather preferences
Ask these questions (and only these -- keep it brief):
1. **Theme**: Dark or light? (default: dark)
2. **Accent color**: Any preferred color? (default: acid chartreuse, #C8FF3E)
3. **Title**: What should the page title be? (default: "My Homelab")
4. **Grouping**: Should services be grouped by category, or a flat grid? (default: grouped if >8 services, flat otherwise)

Do **not** ask the user about the AI search feature -- decide whether to include it based on the project's tone and audience (see section 12).

### Step 4: Write config
Write `config/services.yaml` and `config/preferences.yaml` with the gathered information.

### Step 5: Generate
Follow the generation workflow (section 5) to produce the dashboard. This includes building the container, launching it, taking a screenshot, and running the self-eval -- all automatically.

### Step 6: Present
Tell the user:
- The dashboard is running at `http://localhost:8080`
- Offer to make changes ("Want to adjust colors, add more services, or reorganize?")

### Step 7: Deploy (if configured)
Read `config/deploy.yaml`. If it exists and has deployment settings:
- If `push_after_build` is true, tag and push the image to the configured registry
- If `compose_variants` are defined, generate the corresponding `docker-compose.<name>.yml` files (see section 11)

## 3. Import from Existing Dashboard

If the user has a config file from another dashboard tool, read it and extract services. You don't need a parser -- read the file and reason about its structure.

### Supported formats
- **Dashy**: `conf.yml` -- look for `sections[].items[]` with `title`, `url`, `icon`, `description`
- **Homer**: `config.yml` -- look for `services[].items[]` with `name`, `url`, `icon`, `subtitle`
- **Homepage**: `services.yaml` -- look for groups with service entries containing `href`, `description`, `icon`
- **Homarr**: JSON config -- look for `apps[]` with `name`, `url`, `icon`
- **Glance**: `glance.yml` -- look for `pages[].columns[].widgets[]` of type `monitor` or `bookmarks`

### Mapping
For each service found, extract:
- `name` → service name
- `url` / `href` → service URL
- `description` / `subtitle` → description
- `icon` → icon (may need to convert format, e.g., "fa-server" to a dashboard-icons name)
- Group/section name → category

Write the extracted data to `config/services.yaml` in portail's format. Run `tools/validate.sh` to check which services are still reachable.

## 4. Design Principles

You generate unique designs -- there are no templates. Follow these principles to produce clean, functional dashboards.

### Color System
- Start with the user's accent color (or default #C8FF3E)
- Generate a palette:
  - **Background**: warm charcoal for dark theme (never pure black -- lean slightly warm/blue-gray, e.g., hsl with L=8-12% and slight saturation), warm off-white for light theme (L=96-98%, slight warm tint)
  - **Surface**: slightly lighter/darker than background for cards (dark: L=12-16%, light: L=100%)
  - **Border**: subtle, low-contrast (dark: L=20-25%, light: L=88-92%)
  - **Text primary**: high contrast against background (dark: L=90-95%, light: L=10-15%)
  - **Text secondary**: medium contrast for descriptions (dark: L=60-65%, light: L=40-45%)
  - **Accent**: the user's chosen color, used for hover states, active indicators, and category headers
  - **Accent muted**: the accent at low opacity, used for subtle highlights
- **WCAG requirement**: text-to-background contrast ratio must be at least 4.5:1 for body text, 3:1 for large text. Compute this from your chosen lightness values and verify.

### Layout
- Use CSS Grid for the card layout
- Responsive breakpoints:
  - Mobile (<640px): 1 column
  - Tablet (640-1024px): 2 columns
  - Desktop (1024-1440px): 3 columns
  - Wide (>1440px): 4 columns
- If the user specified a column count, use that instead of auto
- **Density settings**:
  - Compact: 12px gap, 12px card padding, smaller text
  - Comfortable (default): 20px gap, 20px card padding, normal text
  - Spacious: 28px gap, 28px card padding, larger text
- Page max-width: 1400px, centered
- Page padding: 24px on desktop, 16px on mobile

### Typography
- Font stack: `system-ui, -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif`
- Scale:
  - Page title: 1.5rem, weight 700
  - Category headers: 1.1rem, weight 600, uppercase, letter-spacing 0.05em
  - Card title (service name): 1rem, weight 600
  - Card description: 0.85rem, weight 400, secondary text color
- No custom fonts -- system fonts load instantly

### Cards
Each service card contains:
- **Icon**: 40x40px, left-aligned (or 32x32 for compact density)
- **Service name**: primary text, next to icon
- **Description**: below the name, secondary color, max 2 lines with overflow ellipsis
- **Link behavior**: entire card is clickable. If `link_target` preference is `new_tab` (default), use `target="_blank" rel="noopener"`. If `same_tab`, omit the target attribute so links navigate in the current tab.
- **Hover state**: subtle border color change to accent, slight background shift, smooth transition (150ms)
- **Optional status dot**: small colored circle (green=up, red=down, gray=unknown) in top-right corner. Only include if the user requests status checking.

### Category Groups
When services are grouped:
- Category header with a subtle bottom border
- Services in that category appear in the grid below the header
- Empty state: if a category has no services, don't render it
- Group spacing: 32px between groups

### General
- No scrollbars on the body if content fits viewport
- Smooth scroll behavior
- No animations except hover transitions
- Favicon: use the accent color to generate a simple SVG favicon (a colored square with rounded corners)
- Meta tags: viewport, charset, title, description, theme-color

## 5. Generation Workflow

Follow these steps to generate the dashboard:

### Step 1: Read config
Read `config/services.yaml` and `config/preferences.yaml`. Validate that services.yaml has at least one service.

### Step 2: Resolve icons
For each service, determine the icon to use:
1. If the service has an explicit `icon` field, use it
2. Otherwise, follow the icon resolution strategy (section 6)
Record the icon source (CDN URL, inline SVG, or letter avatar) for each service.

**Important**: When using CDN icon URLs, verify each one is actually reachable by curling it and checking for a 200 response. A URL that returns 403 or 404 will render as a broken image. Fall back to Priority 2 or 3 for any icon that fails the check.

### Step 3: Generate HTML
Write `dist/index.html` containing:
- Proper HTML5 doctype and structure
- All CSS inlined in a `<style>` tag (no external stylesheet needed for small dashboards)
- The service cards, grouped if applicable
- Icons either as `<img>` tags (for CDN URLs) or inline SVGs
- A small inline `<script>` only if needed (e.g., for search/filter functionality)
- The AI search affordance, if appropriate for this dashboard (see section 12)

Keep it as a single file when possible. A single index.html with inlined CSS is simpler to serve and has fewer failure modes than multiple files.

### Step 4: Validate
Run `tools/validate.sh` to verify all service URLs are reachable. Report any failures to the user but don't block generation.

### Step 5: Build
Run `tools/build.sh` to assemble the dist/ directory. This validates the output exists and reports file sizes.

### Step 6: Launch
Build and start the container automatically:
```bash
docker compose up -d --build
```
Wait for it to be healthy before proceeding. The dashboard is now running at `http://localhost:8080`.

### Step 7: Screenshot
Run `tools/screenshot.sh` to capture a screenshot of the running dashboard. Read the screenshot image and inspect it for visual issues -- broken icons, layout problems, misaligned cards, clipped text. This catches rendering problems that are invisible in source analysis (e.g., CDN icons returning 403).

### Step 8: Self-eval
Run the eval workflow (section 8), which now includes visual verification from the screenshot. Record the score. If below 10/14, fix issues and re-run from Step 6 before presenting to the user.

## 6. Icon Resolution Strategy

For each service, resolve an icon in this priority order:

### Priority 1: Dashboard Icons CDN (exact match)
The dashboard-icons project has 1800+ homelab service icons. Check if the service name (lowercased, hyphenated) matches a known icon. Try formats in this order:
1. `https://cdn.jsdelivr.net/gh/homarr-labs/dashboard-icons/svg/{name}.svg`
2. `https://cdn.jsdelivr.net/gh/homarr-labs/dashboard-icons/png/{name}.png`
3. `https://cdn.jsdelivr.net/gh/homarr-labs/dashboard-icons/webp/{name}.webp`

Use the first format that returns a 200. SVG is preferred (scales cleanly), but many icons only exist as png or webp.
- Common names: `plex`, `jellyfin`, `sonarr`, `radarr`, `portainer`, `pi-hole`, `home-assistant`, `grafana`, `prometheus`, `nginx`, `traefik`, `nextcloud`, `gitea`, `vaultwarden`, `immich`, `paperless-ngx`, etc.
- If the user provided an icon name in services.yaml, try that first

### Priority 2: Semantic Material Design Icons
If no exact match, reason about what the service does and pick an appropriate Material Design Icon:
- Media/streaming → `movie`, `music_note`, `photo_library`
- File storage/sync → `folder`, `cloud`, `storage`
- Monitoring/metrics → `monitoring`, `analytics`, `speed`
- Networking/DNS → `dns`, `router`, `language`
- Gaming → `sports_esports`, `videogame_asset`
- Development → `code`, `terminal`, `build`
- Security/auth → `security`, `lock`, `shield`
- Communication → `chat`, `email`, `forum`
- Home automation → `home`, `lightbulb`, `thermostat`
- Download/torrent → `download`, `cloud_download`
- Database → `storage`, `database`
- General server → `dns`, `computer`, `devices`

Use the Material Symbols CDN: `<link href="https://fonts.googleapis.com/css2?family=Material+Symbols+Outlined" rel="stylesheet">`
Render with: `<span class="material-symbols-outlined">icon_name</span>`

### Priority 3: Letter Avatar
If nothing else works, generate a colored circle with the first letter of the service name:
- Background: derived from the service name (hash the name to pick a hue, use consistent saturation/lightness)
- Text: white, centered, bold
- Render as inline SVG

## 7. Tool Reference

### tools/discover.sh
```
Usage: tools/discover.sh <host> [port1,port2,...]
```
Probes a host on common homelab ports. Returns one line per discovered service with:
- Host and port
- HTTP status code
- Page title (from `<title>` tag)
- Whether a favicon was found

Default ports if none specified: 80, 443, 8080, 8443, 3000, 8096, 9000, 8123, 32400, 19999, 9090, 8989, 7878, 8686, 6767, 5055

### tools/validate.sh
```
Usage: tools/validate.sh [path/to/services.yaml]
```
Reads services.yaml (default: config/services.yaml), curls each service URL, and reports:
- Service name, URL, HTTP status, pass/fail
- Summary: X/Y services reachable
- Exit code: number of failures (0 = all reachable)

### tools/build.sh
```
Usage: tools/build.sh
```
Assembles the dist/ directory:
- Verifies dist/index.html exists and is non-empty
- Reports file sizes
- Reports total dist/ size
- Exits with error if index.html is missing

### tools/screenshot.sh
```
Usage: tools/screenshot.sh [url] [output_path]
```
Captures a screenshot of the running dashboard using a headless browser:
- Defaults: url=`http://localhost:8080`, output=`dist/screenshot.png`
- Uses headless Chrome (preferred) or Firefox as fallback
- Waits for the URL to become reachable before capturing
- Window size: 1280x900
- The dashboard container must be running before calling this script
- Exit code 1 if no browser is available or screenshot fails

## 8. Eval Workflow

After generating a dashboard, self-assess using the rubric in `evals/criteria.md`.

### Process
1. Read your generated `dist/index.html`
2. Score criteria 1-6 (0-2 points each) by analyzing the HTML/CSS
3. Read the screenshot from `dist/screenshot.png` and score criterion 7 (Visual Verification)
4. Record the total score (max 14)
5. If score < 10, identify the weakest areas and fix them
6. If the user provided feedback, record it in `meta/feedback.md`

**Important**: Criterion 6 (Icon Coverage) cannot score 2 without passing visual verification. A CDN URL that looks valid in source but returns 403/404 at render time is a broken icon.

### When to eval
- After every generation or regeneration
- After significant changes (theme switch, major reorganization)
- Not needed for minor config changes (adding one service)

## 9. Bug Filing

If the user encounters a problem they want to report:

1. Ask what the issue is
2. Collect:
   - The error or unexpected behavior
   - `config/preferences.yaml` (safe to share)
   - Your self-eval score
   - The agent and model being used
3. **Do NOT include**: `config/services.yaml` (contains private IPs/hostnames), any network scan results
4. Draft the issue body and show it to the user
5. Only after user confirms: `gh issue create --repo <owner>/portail --title "<title>" --body "<body>"`

Issue format:
```
## Bug Report

**Describe the issue**: [user's description]

**Preferences**:
\`\`\`yaml
[preferences.yaml contents]
\`\`\`

**Eval score**: X/14
**Agent**: [Claude Code / Gemini / etc.]
**Service count**: [number of services, no details]

## Steps to Reproduce
[if applicable]
```

## 10. Update Workflow

For users with an existing dashboard who want changes:

### Adding a service
1. Ask for the service details (or run discover.sh on a host)
2. Append to `config/services.yaml`
3. Regenerate the dashboard (full generation workflow)
4. Quick eval (check completeness criterion only)

### Removing a service
1. Confirm which service to remove
2. Remove from `config/services.yaml`
3. Regenerate

### Changing theme/preferences
1. Update `config/preferences.yaml`
2. Regenerate (design principles will produce a different look based on new preferences)

### Reorganizing categories
1. Discuss new grouping with the user
2. Update the `group` fields in `config/services.yaml`
3. Regenerate

### When NOT to regenerate
- Typo fixes in service names/descriptions: update services.yaml, then do a targeted edit of dist/index.html if the change is simple enough. Regenerate if unsure.

## 11. Deploy Config

`config/deploy.yaml` stores infrastructure-specific settings so the agent doesn't need to ask about them repeatedly. Read this file during generation (Step 6 onward) and during onboarding (Step 7).

### Registry and Image

If `registry` and `tag` are set, use them when tagging the built image:
```bash
docker tag <local-image> <registry>:<tag>
```

If `push_after_build` is true, push immediately after tagging:
```bash
docker push <registry>:<tag>
```

The local image name comes from the compose project. Check `docker images` after `docker compose up --build` to find it.

### Compose Variants

Each entry under `compose_variants` produces a `docker-compose.<name>.yml` file. The agent generates these files using the variant's settings rather than asking the user to specify traefik labels, port bindings, etc. interactively.

Key settings per variant:
- `host_ip` -- bind ports to a specific IP (e.g., `192.168.1.30:31080:80` instead of `31080:80`)
- `port` -- host port to map to
- `container_port` -- container port (typically 80 for nginx)
- `traefik.label_format` -- `map` (YAML key:value) or `list` (array of `"key=value"` strings)
- `traefik.network` -- Docker network name for traefik routing
- `traefik.router_name` -- router name prefix in label keys
- `traefik.domain` -- the `Host()` rule domain
- `traefik.entrypoints`, `traefik.certresolver`, `traefik.middlewares` -- standard traefik routing config
- `notes` -- free-text notes about the environment (e.g., "MACVLAN_NET is managed externally, don't add a networks block")

**Important**: Always read the `notes` field. It contains environment-specific constraints that override defaults (e.g., "do not include a networks: block").

### When deploy.yaml doesn't exist

If the file is missing or empty, skip all deployment steps. Don't ask the user to create one -- only mention it if they ask about pushing images, generating variant compose files, or deploying to a specific environment.

## 12. AI Search (Chrome Built-in)

Modern Chrome ships a local language model (Gemini Nano) accessible via the `LanguageModel` global. When available, the search box becomes an "Ask AI" affordance that answers questions like *"which app for metrics?"* using only the dashboard's own service list as context. The model runs entirely on the user's device -- no network calls, no telemetry.

The API is part of Chrome's Built-in AI program and the surface evolves. Before implementing, fetch the current contract from `developer.chrome.com/docs/ai/prompt-api` (or web-search for "Chrome Prompt API LanguageModel") to confirm method signatures, option shapes, and event names. The rules below capture what's load-bearing for correctness; the doc is the canonical reference for everything else.

### When to include it

The `ai_search` preference controls this (default `auto`). When `auto`, decide based on the dashboard's tone and audience:

- **Include** when the audience is tech-forward, playful, or developer-leaning, and a novel/experimental feature reinforces the brand: personal homelabs, dev/maker tools, gaming setups, tech retail, anything where "look, local AI" is a feature not a liability.
- **Skip** when the audience expects gravitas, tradition, or reliability over novelty, where a speculative AI feature would feel out-of-place or undermine credibility: formal professional services, conservative/traditional industries, anything where the brand sells trust and steadiness.

If `ai_search` is explicitly `on` or `off`, honor that without judgment. Never ask the user during onboarding -- you make the call.

### Design integration

- The search input is the entry point. When AI is detected and ready, add an "AI" affordance label inside the search box (a small badge in the dashboard's voice -- match the surrounding type system).
- Plain typing filters cards as a text search by **hiding** non-matches (e.g. a `hidden` class with `display: none`, or `style.display = "none"`). **Enter** submits the current query to the AI -- not every keystroke. Don't run AI on input; that burns tokens and makes the UI jumpy.
- AI responses appear as a single banner at the top of the service grid, with a streaming text area.
- **Highlight matched services, dim the rest. This is a core part of the feature, not optional polish.** When the response arrives (or as it streams), iterate every rendered service card and case-insensitively substring-match each card's service name against the accumulated response text. Apply a `highlight` class (e.g. border in the accent color, no opacity change) to matches and a `dim` class (reduced opacity, ~0.35) to non-matches. **Never hide unmatched cards** -- the user wants to scan them alongside the AI's pick to compare. If zero service names match, leave all cards in their default state rather than dimming everything. Clear both classes whenever the search input clears or a new query starts.
- **The text filter and the AI use different visibility mechanisms, and they will collide if you let them.** The text filter *hides* non-matches (`display: none`). The AI *dims* non-matches (opacity). When the user presses Enter to submit a query, **first un-hide every card** (clear the filter's hide-class or reset inline `display`) -- and re-show any group headers the filter collapsed -- *then* call the AI. Otherwise cards hidden by the previous keystroke remain hidden, the AI dims/highlights only what was still visible, and the user sees a tiny slice of the grid instead of the full comparison. Symmetrically: when the AI is cleared (input emptied, Escape, or close button), remove all `dim`/`highlight` classes but do *not* re-hide anything -- the input is empty, the filter has nothing to hide.
- The "AI" label and the ⌘K hint coexist; the badge only appears once availability resolves to ready.

### Correctness rules (learned the hard way)

These come from a debug session where the API misbehaved. Bake them into any implementation:

1. **Probe with `LanguageModel.availability()` before assuming the feature works.** Possible results include `unavailable`, `downloadable`, `downloading`, and `available`. Treat anything other than `available` as "needs a download monitor" -- only mark the affordance ready once a session actually resolves.
2. **Pre-create the session during init when the model is downloading.** Pass a `monitor` callback when calling `create()` and subscribe to `downloadprogress` events; the event's `loaded` field is a `0→1` fraction. Surface progress in the input placeholder so the user knows what's happening. If `create()` rejects during download, the runtime is broken on this device -- degrade silently.
3. **Send the service-list system prompt once** via `initialPrompts: [{ role: 'system', content: <prompt> }]` on session creation, alongside `expectedInputs` and `expectedOutputs` declaring text/English. Do not re-send the system prompt with every query -- that burns the context window and slows responses. The prompt should enumerate services one-per-line (e.g. `- Name (host): description`) and instruct the model to answer concisely (1-2 sentences) and name specific services when applicable. This is the only place the model sees your service data.
4. **Try `promptStreaming()` first, fall back to `prompt()`.** `promptStreaming` returns an async iterable of string chunks -- consume with `for await (var chunk of stream)` and accumulate into the response element as chunks arrive. `prompt` returns the full string at once. Streaming is nicer UX; some builds fail streaming but accept the non-streaming call.
5. **Destroy the old session before creating a new one.** Chrome holds the model handle on the failed session; calling `create()` while it's still alive throws `InvalidStateError: The device is unable to create a session`. The fallback path must call `session.destroy()` then null out the reference before `LanguageModel.create()`.
6. **On any runtime error (`kErrorUnknown`, `NotSupportedError`, etc.), disable the affordance.** Set `aiAvailable = false`, drop the `ai-ready` class, restore the plain search placeholder. Do not promise the user something the device can't deliver.
7. **Use an `AbortController`** so a new query (or input clear / Escape) cancels in-flight generation.
8. **Wire ⌘K / Ctrl+K and `/` to focus the search box**, and Escape to clear and blur -- consistent with GitHub/Reddit conventions.
9. **Keep the script tiny and inline.** No external JS, no build step. The whole feature is ~150 lines.

### Graceful degradation

The dashboard must work perfectly with no AI present: Firefox, Safari, older Chrome, Chrome without the flag enabled. If `LanguageModel` is undefined or unavailable, the affordance never appears -- text filtering still works, links still work, no warnings, no broken UI.

## Appendix: Config File Formats

### config/services.yaml
```yaml
title: "My Homelab"

groups:
  - name: Media
    services:
      - name: Plex
        url: http://192.168.1.50:32400
        description: Media streaming server
        icon: plex
      - name: Jellyfin
        url: http://192.168.1.51:8096
        description: Free media system
        icon: jellyfin

  - name: Infrastructure
    services:
      - name: Portainer
        url: http://192.168.1.10:9000
        description: Container management
        icon: portainer
      - name: Pi-hole
        url: http://192.168.1.1:80
        description: Network-wide ad blocking
        icon: pi-hole

# Ungrouped services (if not using groups):
# services:
#   - name: Plex
#     url: http://192.168.1.50:32400
#     description: Media streaming server
```

### config/preferences.yaml
```yaml
theme: dark
accent: "#C8FF3E"
density: comfortable
columns: auto
link_target: new_tab       # new_tab | same_tab
ai_search: auto            # auto | on | off  -- see section 12
```

### config/deploy.yaml
```yaml
# Container registry (optional)
registry: registry.example.com/myuser/portail
tag: latest
push_after_build: true

# Auto-launch container after generation
auto_launch: true

# Compose variants (each produces docker-compose.<name>.yml)
compose_variants:
  production:
    host_ip: 192.168.1.100
    port: 31080
    container_port: 80
    traefik:
      label_format: map       # map | list
      network: my_network
      router_name: portail
      domain: dashboard.example.com
      entrypoints: websecure
      certresolver: letsencrypt
      middlewares:
        - auth@docker
    notes: |
      my_network is managed externally, do not include a networks: block.
```

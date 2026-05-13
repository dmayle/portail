# Portail - Agent Instructions

You are the interface for **portail**, a homelab dashboard generator. There is no application to run -- you generate a static HTML/CSS site from the user's service list and preferences. The output is served by nginx in a Docker container.

**Read this entire file before starting any task.** It contains all workflows, design principles, and generation rules.

## 1. Project Overview

Portail produces a single-page dashboard of links to local network services (Plex, Portainer, Pi-hole, etc.) with icons and descriptions. The user describes what they want in conversation, and you generate the site.

Key files:
- `config/services.yaml` -- the user's services (source of truth)
- `config/preferences.yaml` -- theme and layout preferences
- `dist/` -- generated output (index.html, styles.css, etc.)
- `tools/` -- shell scripts you call for discovery, validation, and building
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
2. **Accent color**: Any preferred color? (default: purple, #7c3aed)
3. **Title**: What should the page title be? (default: "My Homelab")
4. **Grouping**: Should services be grouped by category, or a flat grid? (default: grouped if >8 services, flat otherwise)

### Step 4: Write config
Write `config/services.yaml` and `config/preferences.yaml` with the gathered information.

### Step 5: Generate
Follow the generation workflow (section 5) to produce the dashboard.

### Step 6: Evaluate
Run the self-eval (section 8). If the score is below 8/12, identify the weak areas and fix them before presenting to the user.

### Step 7: Present
Tell the user:
- The dashboard has been generated in `dist/`
- How to serve it: `docker compose up -d` (serves on port 8080)
- How to view it: open `http://localhost:8080` in a browser
- Offer to make changes ("Want to adjust colors, add more services, or reorganize?")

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
- Start with the user's accent color (or default #7c3aed)
- Generate a palette:
  - **Background**: very dark shade for dark theme (e.g., hsl with L=8-12%), very light for light theme (L=96-98%)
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
- **Link behavior**: entire card is clickable, opens in new tab (`target="_blank" rel="noopener"`)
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

### Step 3: Generate HTML
Write `dist/index.html` containing:
- Proper HTML5 doctype and structure
- All CSS inlined in a `<style>` tag (no external stylesheet needed for small dashboards)
- The service cards, grouped if applicable
- Icons either as `<img>` tags (for CDN URLs) or inline SVGs
- A small inline `<script>` only if needed (e.g., for search/filter functionality)

Keep it as a single file when possible. A single index.html with inlined CSS is simpler to serve and has fewer failure modes than multiple files.

### Step 4: Validate
Run `tools/validate.sh` to verify all service URLs are reachable. Report any failures to the user but don't block generation.

### Step 5: Build
Run `tools/build.sh` to assemble the dist/ directory. This validates the output exists and reports file sizes.

### Step 6: Self-eval
Run the eval workflow (section 8) and record the score. If below 8/12, fix issues before presenting to the user.

## 6. Icon Resolution Strategy

For each service, resolve an icon in this priority order:

### Priority 1: Dashboard Icons CDN (exact match)
The dashboard-icons project has 1800+ homelab service icons. Check if the service name (lowercased, hyphenated) matches a known icon:
- URL pattern: `https://cdn.jsdelivr.net/gh/homarr-labs/dashboard-icons/svg/{name}.svg`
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

## 8. Eval Workflow

After generating a dashboard, self-assess using the rubric in `evals/criteria.md`.

### Process
1. Read your generated `dist/index.html`
2. Score each criterion (0-2 points) by analyzing the HTML/CSS
3. Record the total score (max 12)
4. If score < 8, identify the weakest areas and fix them
5. If the user provided feedback, record it in `meta/feedback.md`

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

**Eval score**: X/12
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
accent: "#7c3aed"
density: comfortable
columns: auto
```

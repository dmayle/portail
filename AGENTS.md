# Portail - Agent Instructions

You are the interface for **portail**, a homelab dashboard generator. There is no application to run -- you generate a static HTML/CSS site from the user's service list and preferences. The output is served by nginx in a Docker container.

**Read this entire file before starting any task.** It contains all workflows, design principles, and generation rules.

## 1. Project Overview

Portail produces a single-page dashboard of links to local network services (Plex, Portainer, Pi-hole, etc.) with icons and descriptions. The user describes what they want in conversation, and you generate the site.

Key files:
- `config/services.yaml` -- the user's services (source of truth)
- `config/preferences.yaml` -- theme and layout preferences
- `config/deploy.yaml` -- deployment settings (registry, traefik, compose variants)
- `features/` -- optional feature specs, one markdown file per feature (see section 12)
- `dist/` -- generated output (a single self-contained index.html, plus tooling artifacts like screenshot.png)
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
- **Option D**: Point to their reverse proxy (Traefik, Caddy, nginx) and derive the list from its routes (see section 3). Suggest this first if they mention a proxy, subdomains, or single sign-on -- probing cannot see behind one.

For each host provided, run `tools/discover.sh <host>` to verify reachability and identify the service. Present what you found and let the user confirm, edit, or skip each one.

### Step 3: Gather preferences
Ask these questions (and only these -- keep it brief):
1. **Theme**: Dark or light? (default: dark)
2. **Accent color**: Any preferred color? (default: acid chartreuse, #C8FF3E)
3. **Title**: What should the page title be? (default: "My Homelab")
4. **Grouping**: Should services be grouped by category, or a flat grid? (default: grouped if >8 services, flat otherwise)

Do **not** ask the user about optional features (AI search, audio input, etc.) -- decide whether to include each one based on the project's tone and audience (see section 12 and the specs in `features/`).

### Step 4: Write config
Write `config/services.yaml` and `config/preferences.yaml` with the gathered information.

### Step 5: Generate
Follow the generation workflow (section 5) to produce the dashboard. This includes building the container, launching it, taking a screenshot, and running the self-eval -- all automatically.

### Step 6: Present
Tell the user:
- The dashboard is running at `http://localhost:<port>` (8080 unless `PORTAIL_PORT` is set -- see section 5, Step 6)
- Offer to make changes ("Want to adjust colors, add more services, or reorganize?")

### Step 7: Deploy (if configured)
Read `config/deploy.yaml`. If it exists and has deployment settings:
- If `push_after_build` is true, tag and push the image to the configured registry
- If `compose_variants` are defined, generate the corresponding `docker-compose.<name>.yml` files (see section 11)

## 3. Import and Discovery

Two ways to get a service list without the user typing it out: import it from another dashboard's config, or derive it from the reverse proxy that already routes to everything. In both cases you don't need a parser -- read the source and reason about its structure.

### Import from an existing dashboard

If the user has a config file from another dashboard tool, read it and extract services.

#### Supported formats
- **Dashy**: `conf.yml` -- look for `sections[].items[]` with `title`, `url`, `icon`, `description`
- **Homer**: `config.yml` -- look for `services[].items[]` with `name`, `url`, `icon`, `subtitle`
- **Homepage**: `services.yaml` -- look for groups with service entries containing `href`, `description`, `icon`
- **Homarr**: JSON config -- look for `apps[]` with `name`, `url`, `icon`
- **Glance**: `glance.yml` -- look for `pages[].columns[].widgets[]` of type `monitor` or `bookmarks`

#### Mapping
For each service found, extract:
- `name` → service name
- `url` / `href` → service URL
- `description` / `subtitle` → description
- `icon` → icon (may need to convert format, e.g., "fa-server" to a dashboard-icons name)
- Group/section name → category

Write the extracted data to `config/services.yaml` in portail's format. Run `tools/validate.sh` to check which services are still reachable.

### Discover from a reverse proxy

Most homelabs past a certain size put everything behind one reverse proxy: every service is a hostname on port 443, often with a login portal in front. Port probing sees none of it -- `discover.sh` finds one open port and, at best, the title of the login page. The proxy itself, though, holds the complete list. Ask it. As with dashboard imports, you don't need a parser: fetch what the proxy knows and reason about it.

#### Where the list lives

Ask the user which proxy they run and how to reach it, then read the most direct source available:

- **Traefik** -- the API, if enabled: `curl -s <base>/api/http/routers` and `curl -s <base>/api/http/services` (`<base>` is wherever the Traefik dashboard is served; add `?per_page=500` on a large lab). This is the best source there is: it merges every provider (Docker labels, file config, Kubernetes) into one list.
- **Caddy** -- the admin API: `curl -s http://<host>:2019/config/`, or the `Caddyfile`.
- **Nginx Proxy Manager / plain nginx** -- the proxy host list in the UI's export, or the `server_name` lines in the config files.
- **Docker labels** -- `docker ps --format '{{.Names}}\t{{.Image}}\t{{.Labels}}'` on the Docker host, or the compose files themselves. The image name tells you what the software is, which the proxy alone does not.
- **Kubernetes** -- `kubectl get ingress,httproute -A`.
- **Infrastructure as code** -- a NixOS config, Ansible inventory, or Terraform that declares the routes. Read the files.

If none of these is reachable from where you're running, say so and fall back to Option A (the user lists services).

#### Reading a router list

A proxy's route table is not a service list. Expect twice as many routes as services. Work through it like this:

1. **One service per hostname.** Collect the distinct hostnames from the route rules (Traefik: ``Host(`name`)``). The service's URL is `https://<hostname>` -- the public name, never the backend address.
2. **Drop routes that only carve up a hostname.** A rule that adds a path, header, or client-IP condition (`PathPrefix`, `PathRegexp`, `HeaderRegexp`, `ClientIP`, ...) to a hostname that also has a plain route is an exception for API clients, git, webhooks, or auth callbacks. It is the same service, not another one.
3. **Drop the plumbing.** Disabled or errored routes. Catch-all redirects (`HostRegexp`). ACME challenge routes. Anything whose service is internal to the proxy (`...@internal`) other than its dashboard. Auth callback routes. The login portal itself. And this dashboard's own route -- a dashboard does not link to itself.
4. **The proxy's own dashboard and the login portal's admin page** are real destinations but rarely wanted. Leave them out unless the user asks.
5. **Work out what each one is.** Hostnames are often friendly names (`watch`, `photos`, `paper`) rather than software names. Use every clue: the router and service names, the container image if you have it, and the backend port from the services list (8096 Jellyfin, 32400 Plex, 8989 Sonarr, 7878 Radarr, 8123 Home Assistant, 2283 Immich, 3001 Uptime Kuma, 13378 Audiobookshelf, ...). A port is a hint, not proof -- 3000, 8000, 8080 and 9000 are each used by a dozen things, and a name beats a port when they disagree. If you still can't tell, write a plain description of what the hostname suggests and use a semantic icon (section 6); don't guess a brand.
6. **Let the access rules suggest the groups.** Auth middlewares are often named per audience (`sso-media`, `sso-admin`, `family`, `lan-only`). People who can see one service in such a set can usually see all of them, which makes these sets a better first cut at dashboard groups than software categories. Rename them for humans ("Media", "Admin") and merge or split where it reads better.
7. **Keep the friendly name.** If the hostname is `watch` and the software is Jellyfin, the card is "Watch" (or what the user calls it) with "Jellyfin media server" as the description and `jellyfin` as the icon. The person using the dashboard knows it by what it does.

Present the list you derived -- grouped, with what you dropped and why in one line -- and let the user confirm or correct it before generating, unless they've told you not to wait for them.

#### Services behind a login portal

When a lab uses single sign-on, an unauthenticated request to any service is redirected to the portal. `discover.sh` and `validate.sh` flag this (`redirected_to=<host>`, `behind login at <host>`). Read those results accordingly:

- A redirect to the portal means the hostname exists and routes. It says nothing about whether the service behind it is up.
- The page title and favicon belong to the portal. Never use them to name or identify the service.
- A hostname that returns the proxy's 404 instead of redirecting is not routed at all -- that one is worth reporting.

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
- Favicon: use the accent color to generate a simple SVG favicon (a colored square with rounded corners), embedded as a `data:image/svg+xml,...` URI in the `<link rel="icon">` tag -- **never as a separate file**
- Meta tags: viewport, charset, title, description, theme-color

## 5. Generation Workflow

Follow these steps to generate the dashboard:

### Step 1: Read config
Read `config/services.yaml` and `config/preferences.yaml`. Validate that services.yaml has at least one service.

The config is the user's decision, not a suggestion. If the services are listed without groups, build a flat grid -- do not invent categories. If they are grouped, keep the groups, their names, and their order. Do not rename services or rewrite descriptions.

### Step 2: Resolve icons
For each service, determine the icon to use:
1. If the service has an explicit `icon` field, use it
2. Otherwise, follow the icon resolution strategy (section 6)
Record the icon source (CDN URL, inline SVG, or letter avatar) for each service.

**Important**: When using CDN icon URLs, verify each one is actually reachable by curling it and checking for a 200 response. A URL that returns 403 or 404 will render as a broken image. Fall back to Priority 2 or 3 for any icon that fails the check.

### Step 3: Generate HTML
Write `dist/index.html` containing:
- Proper HTML5 doctype and structure
- All CSS inlined in a `<style>` tag (no external stylesheet)
- The service cards, grouped if applicable
- Icons either as `<img>` tags (for CDN URLs) or inline SVGs
- A small inline `<script>` only if needed (e.g., for search/filter functionality)
- Any optional features appropriate for this dashboard (see section 12 and the specs in `features/`)

**The output must be a single self-contained `index.html` file.** No `dist/assets/` directory, no local `.svg`/`.css`/`.js`/`.png`/`.woff` files alongside index.html. The dashboard must work if you `cp dist/index.html` somewhere else by itself.

This rule applies even when consuming a design system that ships SVG assets (logos, marks, illustrations, favicons, decorative icons). Read those SVGs, then **inline them directly into the HTML** -- either as `<svg>...</svg>` markup in the body, or as `data:image/svg+xml,...` URIs in `<img src>` / `background-image`. Do not copy them into `dist/assets/` and reference them by relative URL. Same rule for any CSS files the design system provides: paste their contents into the inline `<style>` block. The only external references permitted are: (1) remote CDN URLs (Google Fonts, dashboard-icons CDN, Material Symbols CDN) and (2) `data:` URIs.

### Step 4: Validate
Run `tools/validate.sh` to verify all service URLs are reachable. Report any failures to the user but don't block generation.

### Step 5: Build
Run `tools/build.sh` to assemble the dist/ directory. This validates the output exists and reports file sizes.

### Step 6: Launch
Build and start the container automatically:
```bash
docker compose up -d --build
```
Wait for it to be healthy before proceeding. The dashboard is now running at `http://localhost:<port>`.

**Host port.** The port is `8080` unless `PORTAIL_PORT` is set in the environment or in a `.env` file at the repo root (`PORTAIL_PORT=8090`). Check for `.env` before launching: if it sets a port, that is where the dashboard is, and every URL you curl, screenshot, or tell the user about must use it. `docker compose` and `tools/screenshot.sh` both pick the value up on their own. If the launch fails because the port is already taken, do not stop or remove whatever holds it -- pick a free port, write it to `.env`, and launch again.

### Step 7: Screenshot
Run `tools/screenshot.sh` to capture a screenshot of the running dashboard. Read the screenshot image and inspect it for visual issues. Look for these specifically, because they are the ones that get missed:

- **An icon you cannot see.** A dark icon on a dark card (or light on light) loads fine and is still invisible. Every card should show a recognizable icon. Fix with the theme variant or a neutral tile (section 6).
- **Content clipped or pushed away.** The page title must be fully inside the viewport, and at least the first row of services must be visible without scrolling at 1280x900. A header or hero that fills the screen is a defect on a dashboard.
- **Controls that overlap.** Search box, shortcut hint, and mic button each need their own space.
- **Broken images, misaligned cards, truncated text.**

Fix what you find, relaunch, and take the screenshot again.

**If you cannot view images** (you are a text-only model, or you are not sure): do not open the PNG. Reading an image you cannot process can end your session with the work unfinished. Take the screenshot anyway so the user has it, then check in text instead: curl every icon URL for a 200, apply the theme-variant rule from section 6 to every icon without looking, and confirm the served page matches your file with `curl -s http://localhost:<port> | head`. Tell the user the page was not visually checked.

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

**Check the icon against the theme.** Some icons are a single dark or light color and vanish on a matching background -- `portainer` is black and disappears on a dark card. Many of these ship a variant made for the other background: `{name}-dark` is the version to use on a **dark** theme, `{name}-light` on a **light** theme (`portainer-dark`, `github-light`). On a dark theme, try `{name}-dark` first and fall back to `{name}`; on a light theme try `{name}-light` first. If no variant exists and the icon still doesn't read against the card, sit it on a small neutral tile (a rounded square in a contrasting surface color) rather than leaving it invisible. Step 7 is where you confirm every icon can actually be seen.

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

**What discover.sh can and cannot find.** It works well for services that bind directly to a host on one of the default ports (a bare-metal Plex on 32400, a Pi-hole on 80, etc.). It cannot see services that only exist behind a reverse proxy on a shared port (Traefik/Caddy routing many subdomains through 443), services running inside Docker on internal networks without published ports, or anything firewalled off ICMP+TCP. For those topologies, prefer Option D (read the proxy's route list, section 3), Option B (import an existing dashboard config), or Option A (the user lists hosts directly).

A `redirected_to=<host>` field on a line means the request was bounced to another host -- a login portal. The title and favicon on that line describe the portal, not the service.

### tools/test-discovery.sh
```
Usage: tools/test-discovery.sh [--down|--clean]
```
Brings up `docker-compose.test.yml` -- five `nginx:alpine` containers pretending to be Jellyfin, Home Assistant, Portainer, Sonarr, and Plex on their canonical ports -- then runs `discover.sh localhost` against them. Use this to sanity-check that the discovery probe still works after changes, or to demo what successful discovery output looks like without a real homelab. `--clean` tears the stack down after probing; `--down` just stops it.

### tools/validate.sh
```
Usage: tools/validate.sh [path/to/services.yaml]
```
Reads services.yaml (default: config/services.yaml), curls each service URL, and reports:
- Service name, URL, HTTP status, pass/fail -- and `(behind login at <host>)` when the request was redirected to a login portal, which proves the hostname routes but not that the service is up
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
- Warns if dist/ contains local asset files besides index.html (screenshots and .placeholder excepted) -- the single-file rule from section 5. If it warns, inline the assets into index.html and delete the stray files.

### tools/screenshot.sh
```
Usage: tools/screenshot.sh [url] [output_path]
```
Captures a screenshot of the running dashboard using a headless browser:
- Defaults: url=`http://localhost:$PORTAIL_PORT` (from the environment or `.env`; 8080 if unset), output=`dist/screenshot.png`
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
3. Score criterion 7 (Visual Verification) from the screenshot at `dist/screenshot.png`, working through the questions listed under that criterion one at a time. If you cannot view images, use the text check from section 5, Step 7 instead, and cap criterion 7 at 1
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

## 12. Features

Optional client-side enhancements live in `features/` -- **one markdown file per feature**, plus a `features/README.md` index. Each feature file is the complete, self-contained spec for that feature: what it is, when to include it, how it integrates with the design, its implementation rules (often learned from real debug sessions), and how it must degrade when unsupported. The index summarizes every feature in one table (name, preference key, what it does, when to include) so you can decide what's in scope without reading every spec.

### How to use features

During generation Step 3:

1. Read `features/README.md` -- the index, not the individual specs.
2. Resolve each feature's preference key in `config/preferences.yaml` (values `on | off | auto`; a missing key means `auto`).
3. `off`: skip the feature; don't read its spec. `on`: include it. `auto`: make the call yourself from the index's summary and "Include when" guidance -- read the spec's fuller "When to include it" section only if you're on the fence. **Never ask the user about features during onboarding** -- deciding is your job.
4. For every feature you're including, **read its full spec file before implementing**. The correctness rules in it are load-bearing; the index summary is not enough to build from.
5. Check each included feature's **Requires** and **Composes with** lines. A feature whose prerequisite is absent (e.g. voice input on a dashboard with no search box) is skipped even when `on`. Features that compose must share code paths as their specs describe, not duplicate them.

### Rules that apply to every feature

- Features are progressive enhancements. The dashboard must be fully functional -- links, layout, text filtering -- with every feature absent or failing. No warnings, no broken UI, no visible dead controls.
- Feature-detect at runtime; never assume a browser API exists. An unavailable feature's affordance simply never appears.
- "The API exists" is not "usable right now". Availability probes are multi-state (`available` / `downloadable` / `downloading` / `unavailable` -- both the Prompt API and on-device speech use this shape); map every state deliberately as the feature spec directs. Collapsing them to "not `unavailable`" enables the feature against a model that isn't there yet.
- A hidden-by-default affordance needs exactly one explicit reveal rule: a CSS state class (e.g. `.ready`) that JS adds once support is confirmed. Clearing the `hidden` attribute does not override a `display: none` class rule -- if you can't point at the rule that maps "supported" → visible, the affordance is dead everywhere.
- All feature code is inline in `dist/index.html` (see the single-file rule in section 5). No external scripts, no build step. Feature specs give a target line count -- treat it as a budget.
- Honor each spec's "fetch the current docs before implementing" instruction. These features ride on evolving browser APIs; the spec captures what's load-bearing, the vendor doc is canonical for signatures.

### Adding a new feature

To extend the project with a new feature, add one markdown file to `features/` following the existing structure: a header block (**Preference key**, **Requires**, **Composes with**), then sections **What it is**, **When to include it**, **Design integration**, **Correctness rules**, and **Graceful degradation**. Then add a row to the index table in `features/README.md` and register the preference key in the appendix example below.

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
ai_search: auto            # auto | on | off  -- see features/ai-search.md
audio_input: auto          # auto | on | off  -- see features/audio-input.md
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

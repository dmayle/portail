<h1 align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://dmayle.github.io/portail/brand/logo-dark.svg">
    <img src="https://dmayle.github.io/portail/brand/logo-light.svg" alt="portail" width="360">
  </picture>
</h1>

<p align="center">
  <b>A spellbook that generates your homelab dashboard.</b><br>
  The repo is a page of instructions. Hand it to your own AI coding agent and get a hand-tuned, single-file dashboard back.
</p>

<p align="center">
  <a href="LICENSE"><img alt="MIT licence" src="https://img.shields.io/badge/licence-MIT-C8FF3E?style=flat-square&labelColor=14140f"></a>
  <img alt="Application code: none" src="https://img.shields.io/badge/application_code-none-C8FF3E?style=flat-square&labelColor=14140f">
  <img alt="Output: one HTML file" src="https://img.shields.io/badge/output-one_HTML_file-C8FF3E?style=flat-square&labelColor=14140f">
  <img alt="Tested with five agents" src="https://img.shields.io/badge/tested_with-5_agents-C8FF3E?style=flat-square&labelColor=14140f">
  <img alt="Telemetry: none" src="https://img.shields.io/badge/telemetry-none-C8FF3E?style=flat-square&labelColor=14140f">
</p>

<p align="center">
  <a href="https://dmayle.github.io/portail/"><b>Project site</b></a> ·
  <a href="https://dmayle.github.io/portail/#examples">Live examples</a> ·
  <a href="https://dmayle.github.io/portail/results/">Agent results</a> ·
  <a href="AGENTS.md">The instructions</a> ·
  <a href="#quick-start">Quick start</a>
</p>

<p align="center">
  <a href="https://dmayle.github.io/portail/results/fable__grouped-features/"><img src="https://dmayle.github.io/portail/results/fable__grouped-features/desktop.png" alt="A generated dashboard: nineteen services in six groups, with search and a microphone button" width="860"></a>
</p>

---

## Quick start

```bash
git clone https://github.com/dmayle/portail.git
cd portail
docker compose up -d --build     # welcome page at http://localhost:8080
```

Open the folder in your AI coding agent and say:

> **Create a dashboard for my homelab.**

That's the whole interface. The agent reads [`AGENTS.md`](AGENTS.md),
asks what you run (or finds out for itself), writes
`dist/index.html`, serves it, takes a screenshot, checks its own work
against a rubric, and shows you the result. Ask for changes in plain
words: *"add Immich"*, *"make it lighter"*, *"group the media stuff"*.

You need Git, Docker with Compose, an AI coding agent, and optionally
Chrome, Chromium or Firefox for the agent's screenshot check. Set
`PORTAIL_PORT` if 8080 is taken.

## What you get

| | |
|---|---|
| **One file** | A self-contained `dist/index.html` served by nginx. No framework, no build step, no telemetry, nothing fetched but icons from a CDN. |
| **Three ways to list your services** | Tell the agent, let it probe a host for common homelab ports, or point it at your reverse proxy's API and let it sort the real services from the plumbing routes. It can also import an existing Homer, Dashy or Homepage config. |
| **Your look, not a template's** | Give it a theme and an accent colour, or import a whole design system and get a dashboard in that brand. |
| **Voice and on-device AI search** | Optional. Ask *"where are my photos?"* or say *"open home assistant"*. Runs on Chrome's built-in model and speech recognition; with other browsers the extras simply don't appear. |
| **Real icons** | Matched from [dashboard-icons](https://github.com/homarr-labs/dashboard-icons), checked against your theme so none vanish into the background. |
| **A second opinion** | The agent screenshots the page and scores it against [`evals/criteria.md`](evals/criteria.md) before calling it done. |
| **Deployment variants** | Describe your registry, proxy labels and ports once; the agent writes a compose file for each environment. |

## Gallery

Every one of these came from the same repo and one conversation. Only
the service list, the preferences and the design system changed. Click
any of them to open the live page.

<table>
<tr>
<td width="33%" valign="top"><a href="https://dmayle.github.io/portail/examples/default/output/"><img src="https://dmayle.github.io/portail/examples/default/output/screenshot.png" alt="Default"></a><br><b>Default</b><br><sub>Dark theme, one accent colour, flat grid.</sub></td>
<td width="33%" valign="top"><a href="https://dmayle.github.io/portail/examples/default/output/index-design-system.html"><img src="https://dmayle.github.io/portail/examples/default/output/screenshot-design-system.png" alt="Default, designed"></a><br><b>Default, designed</b><br><sub>Same services with the project's own design system.</sub></td>
<td width="33%" valign="top"><a href="https://dmayle.github.io/portail/examples/minimalist-hifi/output/"><img src="https://dmayle.github.io/portail/examples/minimalist-hifi/output/screenshot.png" alt="Klangstuhl"></a><br><b>Klangstuhl</b><br><sub>"If Dieter Rams made a dashboard."</sub></td>
</tr>
<tr>
<td width="33%" valign="top"><a href="https://dmayle.github.io/portail/examples/organic-coop/output/"><img src="https://dmayle.github.io/portail/examples/organic-coop/output/screenshot.png" alt="Verdant Table"></a><br><b>Verdant Table</b><br><sub>"Farmer's market website, not a tech company."</sub></td>
<td width="33%" valign="top"><a href="https://dmayle.github.io/portail/examples/law-firm/output/"><img src="https://dmayle.github.io/portail/examples/law-firm/output/screenshot.png" alt="Whitmore &amp; Associates"></a><br><b>Whitmore &amp; Associates</b><br><sub>"Wood-paneled library, not WeWork."</sub></td>
<td width="33%" valign="top"><a href="https://dmayle.github.io/portail/examples/cyberpunk-gaming/output/"><img src="https://dmayle.github.io/portail/examples/cyberpunk-gaming/output/screenshot.png" alt="NEON_FRAME"></a><br><b>NEON_FRAME</b><br><sub>"More Blade Runner than Hot Topic."</sub></td>
</tr>
</table>

The prompts, configs and design-system bundles behind each one are on
the [project site](https://dmayle.github.io/portail/#examples).

## Does it work with my agent?

Anything that reads an `AGENTS.md` file works in principle. To find out
how well, the same instructions went to five agents, each starting from
a fresh clone with no earlier dashboard to copy, across five scenarios.
A judge scored every result out of 14 from screenshots.

| Scenario | Claude Fable 5.2 | Claude Opus 5.6 | Qwen4 35B<br><sub>local</sub> | Muse Glimmer 15<br><sub>local</sub> | Qwen Flash Next<br><sub>local</sub> |
|---|:-:|:-:|:-:|:-:|:-:|
| Six services, defaults | 14 | 14 | 13 | 13 | 12 |
| With a design system | 14 | 14 | 13 | 12 | 12 |
| 19 services, voice and AI search | 14 | 14 | 10 | 11 | 13 |
| Discover by probing a host | 14 | 14 | 12 | 13 | 13 |
| Discover from a Traefik API | 14 | 14 | 13 | 12 | 13 |

- **All 25 runs produced a working, served, single-file dashboard.**
- **Every agent found exactly the right services** in both discovery
  scenarios, including telling 13 real services from 10 plumbing routes
  in a Traefik route list.
- **Local models lose points on what you only catch by looking**: an
  icon that disappears against the theme, a heading that touches the
  edge. One run skipped voice and AI search altogether.
- **The judge was a Claude model**, so discount the Claude columns as
  you see fit.

The Claude models ran in Claude Code; the local models ran in OpenCode
against a llama.cpp server on a single GPU. Gemini CLI and Codex CLI
read the same file but weren't part of this round.

**[See every dashboard, prompt, score and cost →](https://dmayle.github.io/portail/results/)**

The harness is in [`evals/`](evals/README.md) if you want to put your own
agent through the same scenarios.

## How it works

```
┌────────────────┐   reads    ┌──────────────┐   writes   ┌───────────────┐
│   you + AI     │ ─────────▶ │  AGENTS.md   │ ─────────▶ │  config/*.yml │
│  coding agent  │            │ (the spec)   │            │  dist/index.  │
└────────────────┘            └──────────────┘            │     html      │
                                                          └───────┬───────┘
                                                                  │ COPY
                                                          ┌───────▼───────┐
                                                          │ nginx:alpine  │
                                                          │  :8080 → /    │
                                                          └───────────────┘
```

`AGENTS.md` is the contract. It tells the agent how to run onboarding,
how to build a palette from your accent colour, how to lay out cards
responsively, how to resolve icons, how to check its own work, and how
to import an existing dashboard config or a design system.
`CLAUDE.md` and `GEMINI.md` are thin shims that point at it.

The agent does the work of a frontend developer, so the page is written
for your services and your preferences instead of being filled into a
template. When something turns out wrong, the fix goes into the
instructions, not into code.

## Using a design system

The surest way to get something that doesn't look like every other
homelab dashboard is to import a design system. Generate one in
[Claude Design](https://claude.ai/design) (*"design system for [your
brand description]"*), download the `.zip`, drop it in the repo root,
and say:

> **Regenerate using the design system at design_system.zip.**

The agent unpacks the bundle, reads the tokens, layout patterns and
asset guidelines, and builds the dashboard from them. The
[examples](https://dmayle.github.io/portail/#examples) each include the bundle that produced
them and the prompt that produced the bundle.

## Voice and AI search

Both are optional and controlled in `config/preferences.yaml`
(`on`, `off`, or `auto` to let the agent decide from the tone of your
dashboard).

- **AI search** uses the language model built into Chrome. Press Enter
  on a question and it answers from your own service list and
  highlights the match; give it a command and it opens the service.
  Nothing leaves the browser.
- **Voice** adds a microphone to the search box using the browser's
  speech recognition, on-device where the browser has the model.

In testing against Chrome's real on-device model, pages built by four
agents handled 38 of 40 questions and commands correctly. Both features
are progressive enhancements: where the browser lacks them, they never
appear, and the dashboard works exactly as before. The full recipes are
in [`features/`](features/README.md).

## Tooling

Everything in `tools/` is a shell script that's safe to run by hand or
via the agent. Most users never invoke these directly — the agent does.

| Script                       | What it does |
|------------------------------|--------------|
| `tools/discover.sh <host>`   | Probes a host on common homelab ports, reports `<title>` and favicon for each one that responds. Useful when you have an IP and want to know what's on it. It can't see services behind a reverse proxy; for those, point the agent at the proxy's API instead (Traefik and similar) and it works out the service list from the routes. |
| `tools/test-discovery.sh`    | Brings up `docker-compose.test.yml` (five mock services on standard homelab ports) and exercises `discover.sh` against them. Lets you sanity-check discovery without a real homelab. |
| `tools/validate.sh`          | Curls each URL in `config/services.yaml` and reports status. Exit code = number of failures. |
| `tools/build.sh`             | Verifies `dist/index.html` exists, reports file sizes, sanity-checks the doctype, and warns about stray files that violate the single-file output rule. |
| `tools/screenshot.sh`        | Headless-browser screenshot of the running dashboard. Used by the agent for visual verification (criterion 7 in `evals/criteria.md`). |

## Deployment

The shipped `docker-compose.yml` runs nginx on `:8080` with `dist/`
volume-mounted in. For real deployment — your own registry, traefik
labels, a different host port — drop a `config/deploy.yaml` describing
your environment and the agent will generate a
`docker-compose.<variant>.yml` for each compose variant you define
(see [AGENTS.md §11](AGENTS.md#11-deploy-config) for the schema).

## Repository layout

```
AGENTS.md                  Canonical spec (read first)
CLAUDE.md, GEMINI.md       Thin per-agent shims
README.md                  This file
Dockerfile                 nginx:alpine + your dist/ + welcome page fallback
docker-compose.yml         The default :8080 deployment
docker-compose.test.yml    Mock services for exercising discover.sh
config/
  services.yaml            Your services (source of truth)
  preferences.yaml         Theme, accent color, density, title
  deploy.yaml              (optional) registry + compose variants
features/
  README.md                Index of optional features (AI search, audio input, …)
  <feature>.md             One self-contained spec per feature
assets/
  welcome.html             Default page served when dist/ is empty
  nginx.conf               Serves dist/index.html, falls back to welcome.html
dist/
  index.html               Generated dashboard (gitignored)
  screenshot.png           Captured by tools/screenshot.sh (gitignored)
evals/criteria.md          Self-evaluation rubric (the agent scores itself out of 14)
evals/                     Harness for testing the spec against multiple agents
LICENSE                    MIT
tools/                     discover.sh, test-discovery.sh, validate.sh, build.sh, screenshot.sh
```

## Filing bugs

If the agent produces something broken or surprising, ask it *"file a
bug."* It will collect the relevant non-sensitive context
(preferences, eval score, agent + model, service count — never your
hostnames or IPs), draft an issue, show it to you, and only file after
you approve. See [AGENTS.md §9](AGENTS.md#9-bug-filing).

## Licence

[MIT](LICENSE).

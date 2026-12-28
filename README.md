# portail

> A homelab dashboard with no code in it. The repo is a page of
> instructions: hand it to your own AI coding agent and get a hand-tuned
> static dashboard back.

There is no application to run, no UI to configure, no template to pick.
The repository is a specification (`AGENTS.md`) that any modern AI coding
agent can read, plus a handful of shell tools and a `Dockerfile`. You
clone it, open it in [Claude Code](https://docs.claude.com/en/docs/claude-code),
[Gemini CLI](https://github.com/google-gemini/gemini-cli), Codex CLI,
OpenCode, or your agent of choice, and say *"create a dashboard for my
homelab."* The agent walks you through onboarding, generates a unique
single-file HTML dashboard for you, runs it in a container, screenshots
it, scores its own work, and offers to iterate.

The output is a single self-contained `dist/index.html` served by nginx
on `localhost:8080` (set `PORTAIL_PORT` to use another port). No
JavaScript framework, no build step, no telemetry, no external
dependencies beyond CDN icons.

---

## What it looks like

Each example below is the result of one conversation with an AI agent
from the same starting repo — the only thing that changed is the
service list, the preferences, and (sometimes) an imported design
system. Each one is a live page on the [project site](https://dmayle.github.io/portail/), with the
exact prompts and configs used.

### Default — no design system

What you get out of the box: dark theme, acid chartreuse accent, flat
grid.

![Default dashboard](https://dmayle.github.io/portail/examples/default/output/screenshot.png)

### Default — with the project's own design system applied

Same service list, same config — with the project's design system
imported. Adds a sidebar, summary stats, search bar, richer cards, and
on-device AI search via Chrome's Prompt API.

![Default with design system](https://dmayle.github.io/portail/examples/default/output/screenshot-design-system.png)

### Cyberpunk gaming — *NEON_FRAME*

> "Neon-on-black, glitch art, CRT scan lines, but tasteful — more Blade
> Runner than Hot Topic."

![NEON_FRAME](https://dmayle.github.io/portail/examples/cyberpunk-gaming/output/screenshot.png)

### Organic co-op — *Verdant Table*

> "Warm, grounded, inviting. Terracotta, sage green, cream,
> sun-bleached wood. Farmer's market website, not a tech company."

![Verdant Table](https://dmayle.github.io/portail/examples/organic-coop/output/screenshot.png)

### Law firm — *Whitmore & Associates*

> "Restrained, authoritative, timeless. Navy, charcoal, ivory, subtle
> gold. Wood-paneled library, not WeWork."

![Whitmore & Associates](https://dmayle.github.io/portail/examples/law-firm/output/screenshot.png)

### Minimalist hi-fi — *Klangstuhl*

> "Brutally minimal — lots of whitespace, hairline borders, one accent
> color. If Dieter Rams made a dashboard."

![Klangstuhl](https://dmayle.github.io/portail/examples/minimalist-hifi/output/screenshot.png)

---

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

`AGENTS.md` is the contract. It tells the agent how to do onboarding,
how to pick a palette from your accent color, how to lay out cards
responsively, how to resolve icons (CDN match → semantic Material
Symbol → letter avatar), how to verify its own work against a rubric,
and how to handle the import of an existing dashboard config or a
[Claude Design](https://claude.ai/design) design system.

The agent is doing the work of a frontend developer. Because every
dashboard is generated rather than templated, you get a unique result
each time — there is no "portail look."

---

## Quick start

You need:
- Git
- Docker + Docker Compose
- An AI coding agent (Claude Code, Gemini CLI, OpenCode, Codex CLI, …)
- A headless browser for screenshots (Chrome/Chromium or Firefox) —
  optional but used by the self-eval loop

```bash
git clone https://github.com/dmayle/portail.git
cd portail
docker compose up -d --build     # serves the welcome page at :8080
```

Open the repo in your AI agent and say:

> *"Create a dashboard for my homelab."*

The agent will read `AGENTS.md`, ask a few onboarding questions
(services, theme, accent color, title), populate `config/services.yaml`
and `config/preferences.yaml`, generate `dist/index.html`, rebuild and
launch the container, take a screenshot, score itself against
`evals/criteria.md`, and present the result.

If you want to skip the conversation, edit `config/services.yaml` by
hand (see the example formats in [AGENTS.md §Appendix](AGENTS.md#appendix-config-file-formats))
and tell the agent to *"regenerate the dashboard."*

---

## Does it work with my agent?

Anything that reads an `AGENTS.md` file works in principle. To find out
how well, the same instructions were handed to five agents, each starting
from a fresh clone with no earlier dashboard to copy, across five
scenarios. A judge scored each result out of 14 from screenshots, using
the rubric in `evals/criteria.md`. The judge was a Claude model, so read
the Claude columns with that in mind.

| Scenario | Claude Fable 5.2 | Claude Opus 5.6 | Qwen4 35B (local) | Muse Glimmer 15 (local) | Qwen Flash Next (local) |
|---|---|---|---|---|---|
| Six services, defaults | 14 | 14 | 13 | 13 | 12 |
| With a design system | 14 | 14 | 13 | 12 | 12 |
| 19 services, voice and AI search | 14 | 14 | 10 | 11 | 13 |
| Discover by probing a host | 14 | 14 | 12 | 13 | 13 |
| Discover from a Traefik API | 14 | 14 | 13 | 12 | 13 |

The Claude models ran in Claude Code; the local models ran in OpenCode
against a llama.cpp server on one GPU. Every agent produced a working,
served, single-file dashboard in every scenario, and every one found
exactly the right services in both discovery scenarios. The local models
lose points mostly on things you only catch by looking: an icon that
disappears against the theme, a heading that touches the edge. One run
skipped the voice and AI search features altogether.

[Every dashboard, prompt, score and cost is on the project site.](https://dmayle.github.io/portail/results/)
The harness that produced them is in `evals/` (see `evals/README.md`) if
you want to try your own agent.

Gemini CLI and Codex CLI read the same file (`GEMINI.md` and `CLAUDE.md`
are thin shims that point at `AGENTS.md`) but were not part of this
round.

---

## Using a design system

The cleanest way to get something that doesn't look like every other
homelab dashboard is to import a design system. Generate one in
[Claude Design](https://claude.ai/design) (the prompt is *"design system
for [your brand description]"*), download the `.zip`, drop it in the
repo root, and tell the agent:

> *"Regenerate using the design system at design_system.zip."*

The agent unpacks the bundle, reads the tokens, layout patterns, and
asset guidelines, and produces a dashboard that uses them end-to-end.
The [examples on the project site](https://dmayle.github.io/portail/#examples)
for the cyberpunk, co-op, law firm, and hi-fi dashboards each include
the design system bundle that produced them and the prompt that
produced the design system — useful as reference material.

---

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

---

## Deployment

The shipped `docker-compose.yml` runs nginx on `:8080` with `dist/`
volume-mounted in. For real deployment — your own registry, traefik
labels, a different host port — drop a `config/deploy.yaml` describing
your environment and the agent will generate a
`docker-compose.<variant>.yml` for each compose variant you define
(see [AGENTS.md §11](AGENTS.md#11-deploy-config) for the schema).

---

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

---

## Filing bugs

If the agent produces something broken or surprising, ask it *"file a
bug."* It will collect the relevant non-sensitive context
(preferences, eval score, agent + model, service count — never your
hostnames or IPs), draft an issue, show it to you, and only file after
you approve. See [AGENTS.md §9](AGENTS.md#9-bug-filing).

---

## License

[MIT](LICENSE).

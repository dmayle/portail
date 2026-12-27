# portail

> The first AI-powered, open-source dashboard generator — no code, no
> templates. Talk to your AI coding agent, get a hand-tuned static
> dashboard for your homelab.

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
on `localhost:8080`. No JavaScript framework, no build step, no
telemetry, no external dependencies beyond CDN icons.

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

## Supported AI agents

Anything that reads an `AGENTS.md` file works in principle. Tested:

| Agent           | Config file in this repo |
|-----------------|--------------------------|
| Claude Code     | `CLAUDE.md` (delegates to `AGENTS.md`) |
| Gemini CLI      | `GEMINI.md` (delegates to `AGENTS.md`) |
| OpenCode        | reads `AGENTS.md` directly |
| Codex CLI       | reads `AGENTS.md` directly |

The agent-specific files are thin shims — the spec is `AGENTS.md`.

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
| `tools/discover.sh <host>`   | Probes a host on common homelab ports, reports `<title>` and favicon for each one that responds. Useful when you have an IP and want to know what's on it. **Doesn't see services behind a reverse proxy or inside a Docker network with no published ports.** |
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

The repo includes one example: `docker-compose.truenas.yml`, a TrueNAS
SCALE deployment behind Traefik with Authelia auth.

---

## Repository layout

```
AGENTS.md                  Canonical spec (read first)
CLAUDE.md, GEMINI.md       Thin per-agent shims
README.md                  This file
Dockerfile                 nginx:alpine + your dist/ + welcome page fallback
docker-compose.yml         The default :8080 deployment
docker-compose.test.yml    Mock services for exercising discover.sh
docker-compose.truenas.yml Example real-deployment variant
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

MIT.

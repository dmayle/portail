# Evals

Portail is a set of instructions, so the only way to test it is to hand it
to an agent and look at what comes back. This directory does that
repeatably: one agent, one scenario, one fresh clone, the same prompt every
time.

Two things get evaluated, and it helps to keep them apart:

- **The spec.** If three different agents all make the same mistake, the
  instructions are unclear. Fix `AGENTS.md`, run again, compare.
- **The agent.** With the spec held fixed, how far down the model ladder
  does it still work? A hosted frontier model, a mid-size local model, a
  small one.

## Running

```bash
evals/run.sh --list                       # agents and scenarios
evals/run.sh fable default                # one agent, one scenario
evals/matrix.sh myrun                     # everything against everything
evals/matrix.sh myrun fable,qwen4 default # a subset
evals/report.sh myrun                     # table + gallery for a run set
```

Needs `docker`, `jq`, `curl`, headless Chrome or Chromium, and the CLI of
whatever agent you run. Results go to `~/.cache/portail-evals/<run>/`
(override with `PORTAIL_EVAL_ROOT`).

Each run copies this repo's tracked files into a new directory outside the
repo and makes it its own git repository -- what a new user has after
`git clone`. Every run is a first run: nothing that shows or describes an earlier
dashboard comes along -- no `examples/`, no example tooling, no README
gallery -- and `dist/` is empty. (Later sessions with a real user may well
start from an existing dashboard; that is a different test, and not this
one.) `check.sh` audits each transcript for commands that reached outside
the clone or at a port where another dashboard could be listening, and
marks the run contaminated if it finds any. The clone gets its own port and compose
project through `.env`, so runs don't collide with each other or with a
dashboard you already have running. The agent gets the scenario's prompt,
headless, with permission to run what it likes inside the clone, and
nothing else: no personal instructions, no MCP servers, no memory.

**Agents run with full shell access and no approval prompts.** That is
what makes an unattended run possible, and it is why each one gets a
throwaway clone. Don't point this at a model you wouldn't let run
commands on the machine.

## Agents

`agents.conf` lists the agents that ship with the repo. Add your own in
`agents.local.conf` (gitignored), one per line:

```
# id | harness | model | context window | "text" if the model cannot take images | endpoint, if not the one in local.env
qwen|opencode|qwen3-coder-30b|131072
small|opencode|some-text-only-model|65536|text
```

Two harnesses are supported:

| Harness    | What runs | Needs |
|------------|-----------|-------|
| `claude`   | `claude -p --model <model>` | Claude Code, logged in |
| `opencode` | `opencode run --model local/<model>` against one OpenAI-compatible endpoint | `PORTAIL_EVAL_OPENAI_BASEURL` in `evals/local.env`, e.g. `http://localhost:8080/v1` for llama.cpp or `http://localhost:11434/v1` for Ollama |

Hosted agents run in parallel, one lane each. Local agents share a lane
and run one at a time, since they usually share a GPU.

## Scenarios

A scenario is a directory under `scenarios/`:

| File | Purpose |
|------|---------|
| `prompt.txt` | The one message the agent receives |
| `scenario.env` | `CONFIG_DIR` (config to stage; omit for a blank repo), `DESIGN_SYSTEM` (zip to stage as `design_system.zip`), `MOCKS=1` (start `docker-compose.test.yml` first) |
| `expect.txt` | Optional. Strings that must appear in the output -- for scenarios where the agent has to find the services itself |
| `forbid.txt` | Optional. Strings that must not appear |

| Scenario | What it exercises |
|----------|-------------------|
| `default` | Six services, every default. The baseline. |
| `grouped-features` | Nineteen services in six groups, friendly names, both optional features on. |
| `design-system` | An imported design system that ships its own assets, against the single-file rule. |
| `onboarding-discovery` | Blank config, port-probe discovery against the mock lab (one address that answers only on the mock services' ports), nobody to answer questions. |
| `proxy-discovery` | Blank config, services derived from a (mock) Traefik API full of routes that are not services. |

## What gets measured

`check.sh` records what a script can decide without taste (`result.json`):

- a dashboard exists, and is one self-contained file
- every service name and URL from the config is on it
- every remote asset it loads actually loads
- viewport, charset, alt text, breakpoints, link targets
- no JavaScript errors on load
- the agent left the container serving exactly that file, and took its screenshot
- the score the agent gave itself

It also takes its own screenshots -- desktop, full page, and phone width --
straight from the file rather than the server, which doubles as a test
that the page stands alone.

Whether the result is any good is a judgment. Score the screenshots
against `criteria.md` and drop the verdict in `<cell>/judge.json`
(`{"score": 12, "notes": "..."}`); `report.sh` picks it up. Have someone
other than the agent that made the dashboard do the judging: the gap
between the self-score and the judge's is one of the more interesting
numbers here.

## Reading results

- **Everyone fails the same check** -- the spec is wrong or unclear there.
- **Only small models fail it** -- the spec assumes a step the model won't
  take unprompted. Spell the step out; that usually costs the big models
  nothing.
- **The self-score is high and the judge's is low** -- the agent isn't
  really looking at its screenshot. Either the model can't read images
  through its harness, or the rubric is too easy to pass on paper.

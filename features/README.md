# Features

Features are optional client-side enhancements for generated dashboards -- things like AI-powered search or voice input. Each one lives in its own markdown file in this directory, and that file is the complete specification: what the feature is, when to include it, how it integrates with the design, the implementation rules (often learned from real debug sessions), and how it must degrade when the browser doesn't support it.

Features are always progressive enhancements. A dashboard must be fully functional -- links, layout, text filtering -- with every feature absent or failing. If your browser doesn't support one, its UI simply never appears.

## Feature index

| Feature | Preference key | What it does | Include when (`auto`) |
|---------|---------------|--------------|----------------------|
| [AI Search](ai-search.md) | `ai_search` | The search box gains an "Ask AI" mode: press Enter and Chrome's built-in on-device model (Gemini Nano) answers questions like *"which app for metrics?"* from your service list, highlighting the matches -- or navigates straight to a service on clear intent (*"go to jellyfin"*). Fully local, no network calls. Requires a search input. | Tech-forward, playful, or developer-leaning audience where "look, local AI" is a feature. Skip for formal/conservative brands that sell trust and steadiness. |
| [Audio Input](audio-input.md) | `audio_input` | A microphone button in the search box: speak, and the Web Speech API transcribes into the search input. The final transcript filters cards or submits to AI Search if present. Requires a search input and HTTPS/localhost. | Tech-forward, hands-free, or kiosk-style setups (wall displays, kitchen dashboards). Skip on plain-HTTP LAN deployments (mic can never work) and for privacy-toned projects if only cloud-backed recognition is available. |

## Controlling features

Each feature is controlled by its preference key in `config/preferences.yaml`, with values `on | off | auto` (a missing key means `auto`):

- `on` -- include it, no judgment
- `off` -- omit it, no judgment
- `auto` -- the generating agent decides, using the "Include when" guidance above

## For agents

Start here, not with the individual specs. During generation:

1. Read this index and resolve each feature's preference key.
2. `off` → skip the feature; don't read its spec.
3. `on` or `auto`-decided-in → read the feature's full spec file **before implementing** -- the correctness rules in it are load-bearing, and the index summary is not enough to build from.
4. For `auto`, decide from the index's "What it does" and "Include when" columns. If you're genuinely on the fence, read the spec's "When to include it" section for the full guidance.

Never ask the user about features during onboarding -- deciding `auto` cases is your job.

## Adding a new feature

Add one markdown file to this directory following the existing structure: a header block (**Preference key**, **Requires**, **Composes with**), then sections **What it is**, **When to include it**, **Design integration**, **Correctness rules**, and **Graceful degradation**. Then add a row to the index table above and register the preference key in the `config/preferences.yaml` example in `AGENTS.md`'s appendix.

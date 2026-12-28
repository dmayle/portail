# Feature: AI Search (Chrome Built-in)

- **Preference key**: `ai_search` in `config/preferences.yaml` (`auto | on | off`, default `auto`)
- **Requires**: a search input in the dashboard
- **Composes with**: [audio-input](audio-input.md) -- a final voice transcript submits through the same path as pressing Enter

## What it is

Modern Chrome ships a local language model (Gemini Nano) accessible via the `LanguageModel` global. When available, the search box becomes an "Ask AI" affordance that answers questions like *"which app for metrics?"* using only the dashboard's own service list as context. The model runs entirely on the user's device -- no network calls, no telemetry.

The AI can also **act**: a query with clear navigation intent (*"go to jellyfin"*, *"open the media server"*) navigates straight to that service instead of just highlighting it. See "Query routing and navigation" below.

The API is part of Chrome's Built-in AI program and the surface evolves. Before implementing, fetch the current contract from `developer.chrome.com/docs/ai/prompt-api` (or web-search for "Chrome Prompt API LanguageModel") to confirm method signatures, option shapes, and event names. The rules below capture what's load-bearing for correctness; the doc is the canonical reference for everything else.

## When to include it

When the preference is `auto`, decide based on the dashboard's tone and audience:

- **Include** when the audience is tech-forward, playful, or developer-leaning, and a novel/experimental feature reinforces the brand: personal homelabs, dev/maker tools, gaming setups, tech retail, anything where "look, local AI" is a feature not a liability.
- **Skip** when the audience expects gravitas, tradition, or reliability over novelty, where a speculative AI feature would feel out-of-place or undermine credibility: formal professional services, conservative/traditional industries, anything where the brand sells trust and steadiness.

If `ai_search` is explicitly `on` or `off`, honor that without judgment. Never ask the user during onboarding -- you make the call.

## Design integration

- The search input is the entry point. When AI is detected and ready, add an "AI" affordance label inside the search box (a small badge in the dashboard's voice -- match the surrounding type system).
- Plain typing filters cards as a text search by **hiding** non-matches (e.g. a `hidden` class with `display: none`, or `style.display = "none"`). **Enter** submits the current query to the AI -- not every keystroke. Don't run AI on input; that burns tokens and makes the UI jumpy.
- AI responses appear as a single banner at the top of the service grid, with a streaming text area.
- **Highlight matched services, dim the rest. This is a core part of the feature, not optional polish.** When the response arrives (or as it streams), iterate every rendered service card and case-insensitively substring-match each card's service name against the accumulated response text. Apply a `highlight` class (e.g. border in the accent color, no opacity change) to matches and a `dim` class (reduced opacity, ~0.35) to non-matches. **Never hide unmatched cards** -- the user wants to scan them alongside the AI's pick to compare. If zero service names match, leave all cards in their default state rather than dimming everything. Clear both classes whenever the search input clears or a new query starts.
- **The text filter and the AI use different visibility mechanisms, and they will collide if you let them.** The text filter *hides* non-matches (`display: none`). The AI *dims* non-matches (opacity). When the user presses Enter to submit a query, **first un-hide every card** (clear the filter's hide-class or reset inline `display`) -- and re-show any group headers the filter collapsed -- *then* call the AI. Otherwise cards hidden by the previous keystroke remain hidden, the AI dims/highlights only what was still visible, and the user sees a tiny slice of the grid instead of the full comparison. Symmetrically: when the AI is cleared (input emptied, Escape, or close button), remove all `dim`/`highlight` classes but do *not* re-hide anything -- the input is empty, the filter has nothing to hide.
- The "AI" label and the ⌘K hint coexist; the badge only appears once availability resolves to ready.

## Query routing and navigation

Every submitted query is first **routed** with a cheap structured-output call, then either navigates or falls through to the streaming answer path above.

### The router

1. At init, build a navigation map from the rendered cards: lowercased service name → URL. This map is the only source of navigation targets.
2. **Deterministic prefilter: questions never reach the router.** If the trimmed query begins with an interrogative -- which / what / where / who / whose / why / how, or an auxiliary like does / do / did / is / are / was / were (word list in the dashboard's language) -- skip routing entirely and go straight to the answer path. A question can never navigate, and a lexical check is free, instant, and immune to model drift. Do not ask a probabilistic model something the query's first word already answers: in testing, a small model routed "where can I find my documents" to navigation because *where* reads as a location request, despite instructions and examples saying otherwise.
3. Otherwise, classify the query with a **dedicated router session -- never the answer session**:
   ```js
   const route = JSON.parse(await routerSession.prompt('Query: "' + q + '"', { responseConstraint: schema }));
   ```
   Session history is why this separation is mandatory: every prompt/response pair persists in a session's context, so a router running on the answer session fills that conversation with its own JSON replies -- and after the first routed query the model starts answering *everything* as JSON. The symptom is unmistakable: raw `{"action": ...}` text in the answer banner. Create the router session once at init with the routing instructions and few-shot examples as its system prompt (`initialPrompts`, sent once); each per-query prompt is then just the query. If a router call fails, destroy the router session, null it, and recreate it lazily on the next query -- a router failure degrades to the answer path, it never disables the feature.

   `schema` is a JSON Schema like:
   ```json
   { "type": "object",
     "properties": {
       "action":  { "type": "string", "enum": ["navigate", "answer"] },
       "service": { "type": "string", "enum": ["<exact service names from the page>"] }
     },
     "required": ["action"] }
   ```
   The `service` enum is the load-bearing part: the model is grammar-constrained to the services actually on the page and cannot invent a target. The router prompt decides whether this feature works at all -- build it per "The router prompt" below.
4. `action == "navigate"` with a `service` that resolves in the map: navigate. Honor the `link_target` preference -- `new_tab` → `window.open(url, "_blank", "noopener")`, `same_tab` → `location.assign(url)`. Show a brief banner ("Opening Jellyfin →") and apply the `highlight` class to that card so the action is legible, especially when opening in a new tab.
5. Anything else -- `action == "answer"`, an unresolvable service name, `JSON.parse` failure, or the router call rejecting -- falls through to the normal streaming answer path. Navigation **fails closed**: never guess a target, never navigate to a URL that didn't come from the map.

### The router prompt

A bare "does the user want to navigate or ask?" instruction fails in practice: under schema-constrained decoding, a small on-device model finds a plausible `service` for almost any query ("documents" matches the document app) and drifts toward `navigate` for everything -- every question becomes an unwanted page jump and the highlight behavior never runs. These instructions live in the router session's system prompt (see step 2 above), and must contain all four of:

- **The criterion: questions get answers, intents get navigation.** Interrogative phrasing ("which...", "what...", "where...", "does...") is `answer` even when exactly one service matches -- the user asked to *know*, not to *go*. `navigate` is for imperative or desire phrasing ("go to...", "open...", "I want to watch a movie") that resolves to one obvious service. Note the activity-intent case: the user doesn't have to name the service for `navigate` to be right.
- **The tie-breaker: when unsure, `answer`.** The costs are asymmetric -- a misrouted answer costs one click on a highlighted card; a misrouted navigation hijacks the page.
- **The service list, with descriptions**, one per line as `- Name: description`. The schema's `service` enum gives the router only names, and on a dashboard with friendly names the name alone does not say what the service is: "take me to the editor" cannot reach a card called *Workbench*, and "open home assistant" cannot reach one called *Lights and Heating*, unless the router has read "Lights and Heating: Home Assistant automation". Without the list the router still returns a valid name, just the wrong one, and the page opens the wrong service.
- **Few-shot examples covering both classes**, written with the dashboard's actual service names. At minimum these four patterns:
  - "which site has my documents?" → `{"action":"answer"}`
  - "where can I find my documents?" → `{"action":"answer"}`
  - "what can I use for backups?" → `{"action":"answer"}`
  - "go to jellyfin" → `{"action":"navigate","service":"Jellyfin"}`
  - "I want to watch a movie" → `{"action":"navigate","service":"Jellyfin"}`

  The prefilter (step 2) already catches leading interrogatives; the question examples still matter for interrogatives the prefilter can't see ("ok, so where is my music?").

  The examples do more of the work than the instructions. The case the model gets wrong without them is a *question* that names or implies exactly one service ("which site has documents?") -- the first example exists precisely for that. Do not skip them.

### Navigation safety rules

- Navigate only from an explicitly submitted query (Enter, or a final voice transcript from [audio-input](audio-input.md)) -- never from passive typing or interim transcripts.
- The model never sees or produces URLs; it only selects a service *name*, and the page resolves that name through the map it built itself.
- The `responseConstraint` schema counts against the input quota; the docs describe an `omitResponseConstraintInput` option that skips that cost if you also describe the expected JSON in the prompt -- check the current docs and use it if available.

### Why not the `tools` API?

The Prompt API spec does define tool calling -- `LanguageModel.create({ tools: [{ name, description, inputSchema, async execute(args) {...} }] })` -- and a `navigate` tool would be the natural fit. Do not rely on it yet. As of mid-2026 it is experimental (documented in the webmachinelearning spec, absent from Chrome's stable docs), and it cannot be feature-detected: unknown dictionary members are silently dropped, so on an unsupported build `create({tools})` succeeds and the tool is simply never called -- navigation would silently break with no error to catch. The router above achieves the same capability on the documented stable surface, with the target list grammar-enforced. Re-check the current docs when implementing; if tool calling has reached stable *and* is detectable, it is a reasonable replacement for the router -- keep the map-only URL resolution and fail-closed rules either way.

These come from a debug session where the API misbehaved. Bake them into any implementation:

1. **Probe with `LanguageModel.availability()` before assuming the feature works.** Possible results include `unavailable`, `downloadable`, `downloading`, and `available`. Treat anything other than `available` as "needs a download monitor" -- only mark the affordance ready once a session actually resolves.
2. **Pre-create the session during init when the model is downloading.** Pass a `monitor` callback when calling `create()` and subscribe to `downloadprogress` events; the event's `loaded` field is a `0→1` fraction. Surface progress in the input placeholder so the user knows what's happening. If `create()` rejects during download, the runtime is broken on this device -- degrade silently.
3. **Send the service-list system prompt once** via `initialPrompts: [{ role: 'system', content: <prompt> }]` on session creation, alongside `expectedInputs` and `expectedOutputs` declaring text/English. Do not re-send the system prompt with every query -- that burns the context window and slows responses. The prompt enumerates services one-per-line as `- Name: description`, says that each line is "Name: what it is", and asks for 1-2 sentences of plain text with no markdown. **It must also make the model say the card's name, because the highlight depends on finding that name in the reply.** Left alone, the on-device model answers with whatever is most descriptive: given `Name (host)` it says "the photos.home.local service", and given `Files: Nextcloud shared files` it says "your documents are in Nextcloud". Either way the card called *Files* is never named and nothing is highlighted. Three things together fix this (10 of 10 test questions named the right card, against 7 of 10 with a bare "refer to each service by its name"): leave hostnames out of the list; instruct "always say the service's Name exactly as written before the colon; you may add what it is in brackets"; and include one worked example in the prompt, such as `"where are my photos?" -> "Photos (Immich photo library) has them."`. Also tell it not to mention the dashboard itself: a dashboard titled *Lighthouse Row* otherwise lights up a card called *Lighthouse* on every answer. Match names as whole words, so *Code* does not also match inside *Code Review*. The banner shows the reply as text, so strip `*`, `_` and backticks from the accumulated text before displaying it, since the model does not always obey the plain-text instruction. This is the only place the answer session sees your service data.
4. **Try `promptStreaming()` first, fall back to `prompt()`.** `promptStreaming` returns an async iterable of string chunks -- consume with `for await (var chunk of stream)` and accumulate into the response element as chunks arrive. `prompt` returns the full string at once. Streaming is nicer UX; some builds fail streaming but accept the non-streaming call.
5. **`LanguageModel.create()` returns a promise. Await it before calling anything on the session**, for the router session as much as the answer session. A helper that returns `LanguageModel.create(...)` hands back a promise; calling `.prompt()` on it throws a `TypeError`, the router's own catch swallows it, and every "open ..." query quietly falls through to the answer path: navigation never works and nothing reports why. Trace one navigation query through the code by hand and confirm the object `.prompt()` is called on is a resolved session.
6. **Destroy the old session before creating a new one.** Chrome holds the model handle on the failed session; calling `create()` while it's still alive throws `InvalidStateError: The device is unable to create a session`. The fallback path must call `session.destroy()` then null out the reference before `LanguageModel.create()`.
7. **On any runtime error (`kErrorUnknown`, `NotSupportedError`, etc.), disable the affordance.** Set `aiAvailable = false`, drop the `ai-ready` class, restore the plain search placeholder. Do not promise the user something the device can't deliver.
8. **Use an `AbortController`** so a new query (or input clear / Escape) cancels in-flight generation -- the router call and the streaming answer both.
9. **Wire ⌘K / Ctrl+K and `/` to focus the search box**, and Escape to clear and blur -- consistent with GitHub/Reddit conventions.
10. **Keep the script tiny and inline.** No external JS, no build step. The whole feature is ~200 lines including the router.

## Graceful degradation

The dashboard must work perfectly with no AI present: Firefox, Safari, older Chrome, Chrome without the flag enabled. If `LanguageModel` is undefined or unavailable, the affordance never appears -- text filtering still works, links still work, no warnings, no broken UI.

**The screenshot eval cannot verify this feature.** Headless Chrome has no provisioned on-device model, so the screenshot always shows the no-AI state -- a broken affordance and a correctly hidden one look identical. After generating, verify by source review: check that each `availability()` state maps to the behavior in correctness rule 1, that the badge has an explicit reveal rule (the `ai-ready` class), that the router falls through to the answer path on every failure, and that the router prompt contains the question-vs-intent criterion, the answer-by-default tie-breaker, and the few-shot examples, and that the router runs on its own session -- JSON appearing in the answer banner means router turns are leaking into the answer session's history.

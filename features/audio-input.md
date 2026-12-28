# Feature: Audio Input (Voice Search)

- **Preference key**: `audio_input` in `config/preferences.yaml` (`auto | on | off`, default `auto`)
- **Requires**: a search input in the dashboard -- if the design has no search affordance, skip this feature regardless of preference
- **Composes with**: [ai-search](ai-search.md) -- a final voice transcript submits through the AI path when that feature is present

## What it is

A microphone button inside the search box. The user clicks it (or tabs to it), speaks, and the browser's Web Speech API (`SpeechRecognition`) transcribes their speech into the search input. The final transcript behaves exactly as if the user had typed it: it filters the cards, and when AI search is included and ready, it submits to the AI the same way pressing Enter does.

The API surface is uneven across browsers and evolving in Chrome (notably on-device recognition). Before implementing, fetch the current contract from MDN's `SpeechRecognition` page and `developer.chrome.com` (web-search "SpeechRecognition processLocally on-device") to confirm property names, availability probes, and event shapes. The rules below capture what's load-bearing; the docs are canonical for everything else.

## When to include it

When the preference is `auto`, decide based on tone and audience -- the same instincts as AI search, with two extra considerations:

- **Include** for tech-forward, playful, or accessibility-minded dashboards: personal homelabs, kitchen/wall-mounted displays, kiosk-style setups, anything used hands-free or at a distance.
- **Skip** when the dashboard will realistically be served over plain HTTP on a LAN IP (see correctness rule 2 -- the mic can never work there, so the code is dead weight), or when the brand voice is formal enough that a mic button reads as gimmick.
- **Privacy caveat**: Chrome's default recognizer may send audio to a server. If local processing isn't available and the project's tone emphasizes privacy or self-hosting, prefer to omit the feature rather than ship a cloud-backed mic (see rule 3).

If `audio_input` is explicitly `on` or `off`, honor that without judgment. Never ask the user during onboarding -- you make the call.

## Design integration

- A microphone icon button inside the search input, on the right (coexisting with the ⌘K hint and the AI badge if present). Use a real `<button>` with `aria-label="Search by voice"` so it's keyboard-reachable.
- Three visual states: **idle** (secondary text color), **listening** (accent color with a subtle pulse animation -- this is the one place an animation beyond hover is justified), and **unavailable** (the button simply doesn't render; there is no disabled state). Visibility must be driven by an explicit `ready` class (correctness rule 3), not the `hidden` attribute.
- While listening, stream interim transcripts into the search input's value so the user sees recognition happening live; the text filter runs on them like normal typing.
- Clicking the mic while listening stops recognition. Escape stops recognition, then clears the input as usual.
- Only claim locality in the UI (e.g. a "local" hint in a tooltip or placeholder) if local processing is actually confirmed (rule 3). Never label a server-backed recognizer as private.

## Correctness rules

1. **Feature-detect `window.SpeechRecognition || window.webkitSpeechRecognition`.** Chrome still ships it prefixed. If neither exists (Firefox, some WebViews), never render the mic button.
2. **Check `window.isSecureContext` first.** Speech recognition needs microphone access, which browsers only grant on HTTPS or localhost. Homelab dashboards are very often served over `http://192.168.x.x` -- there the mic can never work. If the context isn't secure, don't render the button; no warnings, no broken UI.
3. **Reveal the button with an explicit CSS state class, not by clearing `hidden`.** If the button is hidden with a class rule (`.mic { display: none }`), setting `micBtn.hidden = false` does nothing -- that only removes the HTML `hidden` attribute, and the class rule still wins. Ship the pair `.mic { display: none }` / `.mic.ready { display: inline-flex }` and add `ready` from JS only once support is confirmed (API present + secure context) -- the same pattern as the AI badge's `ai-ready` class. Review check: a hidden-by-default affordance must have exactly one rule that maps "support confirmed" → visible; if you can't point at it, the feature is dead in every browser, including supported ones.
4. **Prefer on-device recognition -- but only force it when the model is actually ready.** `SpeechRecognition.available({ langs: [...], processLocally: true })` is a four-state probe (`available` / `downloadable` / `downloading` / `unavailable`, mirroring the Prompt API -- verify names against current docs). Map each state deliberately:
   - `available` → the local model is present: set `processLocally = true` (private, offline).
   - `downloadable` → use server-based recognition *this* session (leave `processLocally` unset) and, if `SpeechRecognition.install()` exists, call `install({ langs, processLocally: true })` **from inside the mic's click handler** so recognition is local on the next visit. Chrome rejects `install()` outside a user gesture (`NotAllowedError`), and it rejects through the returned promise, so a `try/catch` around the call does not catch it: attach `.catch(function(){})`. Called at page load it fails every time and leaves an uncaught error in the console.
   - `downloading`, `unavailable`, or anything else → leave `processLocally` unset (server-based).

   **This probe only decides whether to set `processLocally`. It never decides whether the button shows.** `unavailable` here means there is no on-device model for that language, not that speech recognition is missing: the server-based recognizer still works, so the mic is revealed in every state, and also when the probe itself rejects.

   Never set `processLocally = true` when the state is merely `downloadable`/`downloading`: that forces local-only recognition against a model that isn't there, `start()` fails, and the mic dies on exactly the desktops that support the API but haven't fetched the model yet -- while phones (which often ship the model) work fine. "Not `unavailable`" is not "ready". If only server-backed recognition is available, never present the feature as local/private, and lean toward omitting it entirely for privacy-toned projects.
5. **Configure the session**: `continuous = false` (one utterance per click), `interimResults = true` (live feedback), `lang` matching the dashboard's language (default `en-US`).
6. **Guard `start()`.** Calling it while a recognition is already running throws `InvalidStateError`. Track a listening flag; the mic click toggles between `start()` and `stop()`.
7. **Handle the error event by name**: `not-allowed` (permission denied -- hide the button for the rest of the session; do not re-trigger the permission prompt), `audio-capture` (no microphone hardware -- hide the button), `network` (server-backed recognizer failed -- hide for the session), `no-speech` (silence timeout -- reset quietly to idle, keep the button).
8. **`onend` is the single reset point.** It fires after `stop()`, after errors, and after the silence timeout -- restore the idle mic state there, not in each individual handler.
9. **Route the final transcript through the normal search path.** On a result with `isFinal`, set the input value and dispatch the same handling as typing; if AI search is included and ready, submit exactly like an Enter press -- including the un-hide-all-cards step described in [ai-search](ai-search.md). Do not build a parallel query path.
10. **Keep the script tiny and inline.** No external JS, no build step, no icon font just for the mic (inline SVG). The whole feature is ~60-80 lines.

## Graceful degradation

The dashboard must work perfectly with no speech support: Firefox, insecure contexts, machines without microphones, users who deny permission. In every one of those cases the mic button either never appears or silently disappears -- typing, filtering, and AI search (if present) are completely unaffected.

**The screenshot eval cannot verify this feature.** Headless Chrome has no microphone and no provisioned on-device model, so the screenshot shows at most an idle mic button; it cannot tell a recognizer that works from one that is wired wrong. After generating, verify by source review instead: point at the one CSS rule that maps "support confirmed" → visible (rule 3), and check that every `available()` state maps to the behavior in rule 4 rather than being collapsed into a boolean.

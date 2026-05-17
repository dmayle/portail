# Portail - Gemini Configuration

Read `AGENTS.md` first -- it contains all workflows, design principles, and generation rules. This file only covers Gemini-specific details.

## Agent Instructions

All project workflows, design principles, and tool references are in `AGENTS.md`. Follow those instructions for all tasks (onboarding, generation, evaluation, updates).

## Startup

**Important**: At the start of every session, read `AGENTS.md` in full before doing anything else. It contains the complete specification for how this project works.

## Tool Usage

- Run scripts in `tools/` (discover.sh, validate.sh, build.sh, screenshot.sh) via shell
- Run `docker compose up -d --build` to launch the container
- Write `dist/index.html` for the generated dashboard
- Read config files, generated output, and screenshots for self-eval
- Use targeted edits for updates to existing files

## Conventions

- No co-author attributions or taglines in git commits
- Commit messages should be strategic (explain what changed and why), not tactical (list files)
- Keep conversations focused -- if the user asks to add a service, add it and regenerate, don't over-explain

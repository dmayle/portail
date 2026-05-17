# Portail - Claude Code Configuration

Read `AGENTS.md` first -- it contains all workflows, design principles, and generation rules. This file only covers Claude-specific details.

## Agent Instructions

All project workflows, design principles, and tool references are in `AGENTS.md`. Follow those instructions for all tasks (onboarding, generation, evaluation, updates).

## Tool Usage

- Use the Bash tool to run scripts in `tools/` (discover.sh, validate.sh, build.sh, screenshot.sh)
- Use the Bash tool to run `docker compose up -d --build` to launch the container
- Use the Write tool to generate `dist/index.html`
- Use the Read tool to read config files, generated output, and screenshots for self-eval
- Use the Edit tool for targeted updates to existing files

## Conventions

- No co-author attributions or taglines in git commits
- Commit messages should be strategic (explain what changed and why), not tactical (list files)
- Keep conversations focused -- if the user asks to add a service, add it and regenerate, don't over-explain

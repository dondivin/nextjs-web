# Claude Code — TalkBie

**Start here:** `docs/NEXT-STEPS.md` (where the work stands, rules, the task list to continue), then `docs/HANDOFF.md` (requirements, fixed decisions, environment), then `docs/ARCHITECTURE.md`,
then the latest entries in `docs/PROGRESS.md`. The approved design is `design/prototype/oddsclub-prototype.html`.

Mobile app: **Flutter with Stacked** (MVVM; not Expo). Before touching it read `docs/MOBILE-APP-DESIGN.md` (design files grouped by theme in
`design/mobile/screens/`), then `docs/CHAT-MOBILE-API.md` and `docs/CHAT-MOBILE-SCREENS.md`.
Architecture rule (owner): **foundations first** (skill `foundations-first-architecture`, plan in
`docs/MOBILE-APP-DESIGN.md` §7): shared theme, widgets, helpers, services, models and the API client before any screen;
features only import them; nothing built twice. Applies to new server modules too.

Rules: use pnpm only; Claude cannot install packages (ask the owner to run `pnpm add …`); type-check with
`pnpm typecheck` or per app `cd apps/api && node ../../node_modules/typescript/bin/tsc --noEmit -p .` (same in
`apps/web`); the code lives in `apps/api` (backend), `apps/web` (website) and `packages/shared`; log every session in `docs/PROGRESS.md`.

This project uses the Payload CMS skill at `.claude/skills/payload/`.
Start with `.claude/skills/payload/SKILL.md` for a quick reference, then see `.claude/skills/payload/reference/` for detailed docs.

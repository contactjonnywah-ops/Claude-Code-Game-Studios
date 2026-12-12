# Technical Preferences

<!-- project.yaml at the repo root is the machine-readable source of truth for
     engine, specialists, naming, performance, platform, and testing.framework.
     This file is the human-readable LEGACY FALLBACK: agents and skills resolve
     each key from project.yaml first and fall back here only when the
     project.yaml key is absent. /setup-engine dual-writes both.
     Forbidden patterns and allowed libraries are NOT migrated — they live only
     in this file. Populated by /setup-engine; updated as decisions are made. -->

## Engine & Language

- **Engine**: Web (Vite 8.3.4, three.js 0.186.1)
- **Language**: TypeScript
- **Rendering**: three.js (WebGL)
- **Physics**: none

## Input & Platform

<!-- Written by /setup-engine. Read by /ux-design, /ux-review, /test-setup, /team-ui, and /dev-story -->
<!-- to scope interaction specs, test helpers, and implementation to the correct input methods. -->

- **Target Platforms**: PC (browser) first, mobile second
- **Input Methods**: Keyboard/Mouse, Gamepad, Touch
- **Primary Input**: Keyboard/Mouse (WASD to move, point-and-click to build and assign jobs)
- **Gamepad Support**: Partial
- **Touch Support**: Full
- **Platform Notes**: Mobile comes after the core loop is proven on PC. Building and job assignment must work by tap as well as click; no hover-only interactions. Movement is tap-to-move on mobile.

## Naming Conventions

- **Classes**: PascalCase (classes, types and interfaces, e.g. `GameHook`)
- **Variables**: camelCase (variables and functions, e.g. `newState()`)
- **Signals/Events**: `on<Event>` handlers
- **Files**: kebab-case (e.g. `rules.ts`)
- **Scenes/Prefabs**: snake_case
- **Constants**: SCREAMING_SNAKE (module-level, e.g. `STEP`)

## Performance Budgets

- **Target Framerate**: 60 fps
- **Frame Budget**: 16.6 ms
- **Draw Calls**: about 300 per frame (mobile browser headroom; use instancing for creatures and tiles)
- **Memory Ceiling**: [TO BE CONFIGURED]

## Testing

- **Framework**: Vitest (unit, `tests/unit/`) and Playwright (integration, `tests/integration/`)
- **Minimum Coverage**: [TO BE CONFIGURED]
- **Required Tests**: Balance formulas, gameplay systems, networking (if applicable)

## Forbidden Patterns

<!-- Add patterns that should never appear in this project's codebase -->
- [None configured yet — add as architectural decisions are made]

## Allowed Libraries / Addons

<!-- Add approved third-party dependencies here -->
- three 0.186.1 (with @types/three 0.186.0): the renderer

## Architecture Decisions Log

<!-- Quick reference linking to full ADRs in docs/architecture/ -->
- [No ADRs yet — use /architecture-decision to create one]

## Engine Specialists

<!-- Written by /setup-engine when engine is configured. -->
<!-- Read by /code-review, /architecture-decision, /architecture-review, and team skills -->
<!-- to know which specialist to spawn for engine-specific validation. -->

- **Primary**: lead-programmer (Web has no engine specialist agent)
- **Language/Code Specialist**: lead-programmer
- **Shader Specialist**: lead-programmer
- **UI Specialist**: lead-programmer
- **Additional Specialists**: none
- **Routing Notes**: Engine work and API checks go to lead-programmer, checked against `docs/engine-reference/web/` (three.js page included).

### File Extension Routing

<!-- Skills use this table to select the right specialist per file type. -->
<!-- If a row says [TO BE CONFIGURED], fall back to Primary for that file type. -->

| File Extension / Type | Specialist to Spawn |
|-----------------------|---------------------|
| Game code (primary language) | [TO BE CONFIGURED] |
| Shader / material files | [TO BE CONFIGURED] |
| UI / screen files | [TO BE CONFIGURED] |
| Scene / prefab / level files | [TO BE CONFIGURED] |
| Native extension / plugin files | [TO BE CONFIGURED] |
| General architecture review | Primary |

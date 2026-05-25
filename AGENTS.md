# LLMWIKI Project Boundary

This repository is an isolated Codex workspace. Use only project-local tools,
knowledge, indexes, scripts, and configuration unless the user explicitly asks
to import from another project.

## Installed Project Apps

- LLM Wiki v2 assets: `pi-wiki@2.0.0` plus the runnable `llm-wiki-compiler`.
- GitNexus: local dependency, index stored in `.gitnexus/`.
- Graphify: Python package installed into `.venv`, output stored in `graphify-out/`.

## Operating Rules

- Do not write global Codex, Claude, Cursor, or MCP config from this project by
  default.
- Keep generated knowledge artifacts inside this repository.
- Treat `sources/`, `wiki/`, `.llmwiki/`, `.gitnexus/`, and `graphify-out/` as
  rebuildable local state.
- Keep reusable project logic under `tools/`, `skills/`, `knowledge/`, and
  `docs/` so the folder can be copied to another machine and reconstructed.
- Prefer `npm run ...` and `tools/*.ps1` wrappers over global commands.

## Common Commands

- `npm run doctor`
- `npm run llmwiki -- --help`
- `npm run gitnexus:analyze`
- `npm run graphify -- .`
- `npm run obsidian:sync`
- `npm run obsidian:publish-intelligence`
- `npm run learn:all`

## Project Learning Skill

Use `skills/self-learning-code-intelligence/SKILL.md` when a task should improve
this project's ability to learn, correct itself, understand code, or maintain a
local knowledge base. It coordinates LLM Wiki, GitNexus, and Graphify without
writing global config.

Use `npm run learn:all` as the one-click automatic digestion entry. It syncs the
Obsidian inbox, regenerates imported global digests, compiles LLM Wiki in review
mode, refreshes GitNexus and Graphify, publishes intelligence notes to Obsidian,
and records a project-local learning note.

## Imported Global Assets

Global project assets copied from `C:\Users\QF100\Documents\New project` belong
under `project-imports/global-new-project/`. Treat them as reference material or
candidate skills. LLMWIKI-local skills, `AGENTS.md`, `.env`, and
`self-learning-code-intelligence` take precedence unless the user explicitly
promotes an imported skill.

Use `docs/IMPORTED_GLOBAL_DIGEST.md` before reading raw imported skills. It
summarizes imported domains, promotion candidates, and correction patterns.
Regenerate it with `npm run digest:imported` after re-importing global assets.

## Obsidian Bridge

The active Obsidian vault bridge uses `D:\SHY-OBSIDIAN\MOBAN\LLMWIKI\inbox-to-codex`
as a human-facing inbox. Run `npm run obsidian:sync` to copy Markdown notes into
`sources/obsidian-inbox/` with provenance frontmatter. Do not scan or import the
entire vault unless the user explicitly asks.

## graphify

This project has a knowledge graph at graphify-out/ with god nodes, community structure, and cross-file relationships.

When the user types `/graphify`, invoke the `skill` tool with `skill: "graphify"` before doing anything else.

Rules:
- For codebase questions, first run `graphify query "<question>"` when graphify-out/graph.json exists. Use `graphify path "<A>" "<B>"` for relationships and `graphify explain "<concept>"` for focused concepts. These return a scoped subgraph, usually much smaller than GRAPH_REPORT.md or raw grep output.
- If graphify-out/wiki/index.md exists, use it for broad navigation instead of raw source browsing.
- Read graphify-out/GRAPH_REPORT.md only for broad architecture review or when query/path/explain do not surface enough context.
- After modifying code, run `graphify update .` to keep the graph current (AST-only, no API cost).

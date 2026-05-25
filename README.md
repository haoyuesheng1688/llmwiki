# LLMWIKI isolated workspace

This project installs LLM Wiki v2 style wiki tooling, GitNexus, and Graphify in
a project-local layout. The goal is to give coding agents a local memory and
code-understanding layer without cross-project contamination.

## Layout

- `sources/`: raw material for the project wiki.
- `wiki/`: compiled LLM Wiki pages.
- `.llmwiki/`: compiler state, review queue, schema, embeddings.
- `.gitnexus/`: GitNexus code graph index.
- `graphify-out/`: Graphify knowledge graph exports.
- `.venv/`: project-local Python runtime for Graphify.
- `node_modules/`: project-local Node tools.
- `tools/`: portable PowerShell wrappers.
- `docs/`: setup, migration, and operating notes.
- `skills/` and `knowledge/`: project-local reusable capability packs.

Generated runtime folders are intentionally gitignored so the project can stay
portable. Rebuild them with the commands below.

## First run

```powershell
npm install
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install --upgrade pip
.\.venv\Scripts\python.exe -m pip install graphifyy
npm run doctor
```

## Daily commands

```powershell
npm run llmwiki -- --help
npm run llmwiki -- schema init
npm run llmwiki -- compile --review --lang zh-CN
npm run gitnexus:analyze
npm run graphify -- .
```

## Isolation promise

The wrappers in `tools/` resolve paths relative to this repository. They do not
modify global agent config. If a future workflow needs global MCP registration,
document it in `docs/PORTABILITY.md` first and keep a reversible install note.

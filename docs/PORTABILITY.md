# Portability guide

Copy the whole repository to another machine, then rebuild generated runtime
state from source.

## Required runtime

- Git
- Python 3.10 or newer
- Node.js 22 or newer for install; the project also installs `node@24` locally
  to run `llm-wiki-compiler`, which requires Node 24.

## Rebuild commands

```powershell
npm install
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install --upgrade pip
.\.venv\Scripts\python.exe -m pip install graphifyy
npm run doctor
```

## Rebuild generated knowledge

```powershell
npm run llmwiki -- compile --review --lang zh-CN
npm run gitnexus:analyze
npm run graphify -- .
```

Graphify's Codex hook is stored in `.codex/hooks.json` and calls
`tools/graphify-hook.ps1`, so it remains portable after the virtual environment
is rebuilt.

## What to copy

Copy source-controlled files and optional raw knowledge in `sources/`. Do not
copy `.venv/`, `node_modules/`, `.gitnexus/`, `.llmwiki/`, `wiki/`, or
`graphify-out/` unless you intentionally want to preserve a snapshot.

## Global configuration

This project is designed to avoid global MCP or agent config changes. Use
project-local commands first. If global registration becomes necessary, record:

- exact command,
- target config file,
- rollback command,
- reason it cannot stay project-local.

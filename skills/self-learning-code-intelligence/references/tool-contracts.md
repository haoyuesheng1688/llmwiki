# Tool Contracts

## LLM Wiki

Use LLM Wiki for durable knowledge. Inputs should be high-signal Markdown files
under `sources/`. Compile with review mode when model credentials are available:

```powershell
npm run llmwiki -- compile --review --lang zh-CN
```

Use `npm run llmwiki:status` as the safe no-credential health check.

## GitNexus

Use GitNexus before and after code changes. It is the project-local code
dependency and impact index.

```powershell
npm run gitnexus:status
npm run gitnexus:analyze
```

Do not run `gitnexus setup` unless the user explicitly wants global MCP/editor
registration.

## Graphify

Use Graphify first for narrow codebase questions because it returns a scoped
subgraph.

```powershell
npm run graphify -- query "<question>"
npm run graphify -- explain "<node>"
npm run graphify -- path "<A>" "<B>"
npm run graphify -- update .
```

Do not use `--global` or global installers unless the user asks to export or
share the graph outside this project.

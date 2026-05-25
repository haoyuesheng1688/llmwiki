# Operating model

Use three layers together:

1. LLM Wiki compiles raw project knowledge from `sources/` into durable pages in
   `wiki/`.
2. GitNexus indexes the codebase into `.gitnexus/` for dependency, impact, and
   code graph queries.
3. Graphify exports a browsable multi-modal project graph into `graphify-out/`.

## Growth loop

- Capture: save decisions, references, specs, and session summaries into
  `sources/`.
- Compile: run LLM Wiki in review mode before promoting generated pages.
- Index: run GitNexus after meaningful code changes.
- Graph: run Graphify after code or knowledge structure changes.
- Verify: run `npm run doctor` before considering the workspace healthy.

## Modular migration

Reusable workflows belong in `skills/`; project-specific facts belong in
`knowledge/`; tool wrappers belong in `tools/`. A module is portable when it has
its own README, inputs, outputs, and no absolute dependency on another project.

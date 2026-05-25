# Obsidian Bridge

Active vault: `D:\SHY-OBSIDIAN\MOBAN`

Use this bridge when the user wants to feed Obsidian material into LLMWIKI.

## Inbox

Put source notes here in Obsidian:

`LLMWIKI/inbox-to-codex/`

Then run:

```powershell
npm run obsidian:sync
```

This copies Markdown notes into:

`sources/obsidian-inbox/`

Run with index refresh:

```powershell
npm run obsidian:sync:refresh
```

## Rules

- Obsidian remains the human-facing writing surface.
- LLMWIKI reads copied Markdown sources, not the whole vault.
- Only the inbox is imported by default.
- Imported notes are wrapped with provenance frontmatter.
- LLMWIKI local rules and project skills still take priority.
- The machine-sync inbox path is ASCII to avoid Windows PowerShell 5.1 path
  encoding issues.

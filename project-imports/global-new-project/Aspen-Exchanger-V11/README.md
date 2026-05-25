# Aspen Exchanger V11

This repository stores reusable Codex skill assets for Aspen Exchanger Design and Rating V11.

## Included Skill

- `aspen-edr-shell-tube-verify`
  - Connects to a local Aspen EDR V11 session on Windows
  - Opens an official shell-and-tube sample case
  - Reruns the sample
  - Captures evidence screenshots for the run, warnings page, and overall summary

## Repository Layout

```text
skills/
  aspen-edr-shell-tube-verify/
    SKILL.md
    agents/openai.yaml
    scripts/run_shell_tube_sample.py
install-skill.ps1
```

## Install On Another Computer

1. Clone this repository.
2. Open PowerShell in the repository root.
3. Run:

```powershell
.\install-skill.ps1
```

By default the script installs to:

- `$env:CODEX_HOME\skills` when `CODEX_HOME` is set
- `$env:USERPROFILE\.codex\skills` otherwise

After installation, the skill will be available as:

```text
$aspen-edr-shell-tube-verify
```

## Manual Install

If you prefer a manual install, copy:

```text
skills\aspen-edr-shell-tube-verify
```

into one of these directories:

```text
%CODEX_HOME%\skills
%USERPROFILE%\.codex\skills
```

## Usage Example

Ask Codex something like:

```text
Use $aspen-edr-shell-tube-verify to open a shell-and-tube sample in Aspen EDR and verify it runs successfully.
```

## Notes

- The included automation assumes Aspen Exchanger Design and Rating V11 is installed in the default AspenTech Windows path.
- The sample verification flow prefers Aspen's official built-in sample:

```text
C:\Program Files\AspenTech\Aspen Exchanger Design and Rating V11.0\Examples\Shell&Tube\Liquid-Liquid_AEL.EDR
```

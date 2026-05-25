# 200smart-V28

This repository packages a portable Codex skill for Siemens S7-200 SMART / STEP 7-Micro/WIN SMART V2.8 on Windows.

It is built around the verified V2.8 workflow on this machine:

- attach to an already-open `MWSmart` session
- use `Ctrl+F1` to import the active block
- use `Ctrl+F3` to export the active block
- use `Ctrl+F6` to compile
- read the output window and confirm zero errors
- keep exported or edited block files in local `ANSI/GBK` when reimporting

## Repository Layout

- `skills/s7-200smart/`
  - `SKILL.md` - installed skill instructions
  - `agents/openai.yaml` - UI metadata
  - `assets/` - bundled example AWL
  - `references/` - case notes and troubleshooting
  - `scripts/` - reusable PowerShell helpers
- `scripts/install-skill.ps1` - install the skill into Codex on a new computer
- `scripts/smoke-test-skill.ps1` - structural validation for the packaged skill

## Verified Target

- Software: STEP 7-Micro/WIN SMART V2.8
- Process: `MWSmart`
- Verified shortcuts:
  - `Ctrl+F1` import active block
  - `Ctrl+F3` export active block
  - `Ctrl+F6` compile project
- Verified encoding for exported block files: local `ANSI/GBK`

## Install On Another Computer

```powershell
git clone https://github.com/haoyuesheng88/200smart-V28.git
cd 200smart-V28
.\scripts\install-skill.ps1
```

By default the installer copies the packaged skill to:

```text
%USERPROFILE%\.codex\skills\s7-200smart
```

If `%CODEX_HOME%` is set, it installs to:

```text
%CODEX_HOME%\skills\s7-200smart
```

## Validate The Package

```powershell
.\scripts\smoke-test-skill.ps1
```

## Direct Script Usage

Prepare a subroutine AWL for safe reimport:

```powershell
.\skills\s7-200smart\scripts\prepare_200smart_awl_file.ps1 `
  -SourcePath C:\path\to\edited.awl `
  -BlockDisplayName 脉冲气动 `
  -OutputPath C:\path\to\脉冲气动.awl
```

Export the active block:

```powershell
.\skills\s7-200smart\scripts\export_active_block_200smart_v28.ps1 `
  -OutputPath C:\path\to\故障报警.awl
```

Import the active block and compile:

```powershell
.\skills\s7-200smart\scripts\import_active_block_and_compile_200smart_v28.ps1 `
  -AwlPath C:\path\to\脉冲气动.awl `
  -ScreenshotPath .\mwsmart_active_block_result.png
```

Import the bundled OB1 example and compile:

```powershell
.\skills\s7-200smart\scripts\import_and_compile_200smart_v28.ps1 `
  -UseBundledBagPulse4 `
  -ScreenshotPath .\mwsmart_v28_result.png
```

## Notes

- For active-block shortcuts, the foreground editor tab matters more than tree selection.
- A compile summary of zero errors does not guarantee the LAD editor can render every network.
- If compile shows a missing-subroutine call and the block list shows `SBR_15 (SBR15)`, the imported subroutine display name drifted; reimport a prepared ANSI file with the intended Chinese block name.

param(
  [Parameter(Mandatory = $true)]
  [string]$AwlPath,

  [int]$WaitSeconds = 3,
  [string]$ScreenshotPath,
  [switch]$SkipCompile
)

$ErrorActionPreference = "Stop"
. "$PSScriptRoot\mwsmart_v28_common.ps1"

if (-not (Test-Path -LiteralPath $AwlPath)) {
  throw "AWL file not found: $AwlPath"
}

$AwlPath = (Resolve-Path -LiteralPath $AwlPath).Path
$proc = Get-MWSmartProcess

Set-MWSmartForeground -Handle $proc.MainWindowHandle
Start-Sleep -Milliseconds 300
Invoke-MWSmartShortcut -Shortcut "Esc"
Start-Sleep -Milliseconds 200

$importOutput = @()
Invoke-MWSmartShortcut -Shortcut "Ctrl+F1"
Start-Sleep -Milliseconds 900

$importDialog = Get-MWSmartVisibleDialogs -ProcessId $proc.Id -ExcludeHandle $proc.MainWindowHandle | Select-Object -First 1
if (-not $importDialog) {
  throw "Import dialog not found after Ctrl+F1. Make sure the target block tab is active in 200SMART."
}

Set-MWSmartForeground -Handle $importDialog.Handle
Start-Sleep -Milliseconds 200
Set-MWSmartDialogPath -Path $AwlPath
[System.Windows.Forms.SendKeys]::SendWait("{ENTER}")
Start-Sleep -Seconds $WaitSeconds

$followupDialog = Get-MWSmartVisibleDialogs -ProcessId $proc.Id -ExcludeHandle $proc.MainWindowHandle | Select-Object -First 1
if ($followupDialog) {
  if (-not (Invoke-MWSmartDialogButton -DialogHandle $followupDialog.Handle -NameRegex "^(纭畾|OK|O)")) {
    [System.Windows.Forms.SendKeys]::SendWait("{ENTER}")
  }
}

Start-Sleep -Milliseconds 800
$importOutput = Get-MWSmartOutputWindowLines

$compileOutput = @()
if (-not $SkipCompile) {
  Set-MWSmartForeground -Handle $proc.MainWindowHandle
  Start-Sleep -Milliseconds 200
  Invoke-MWSmartShortcut -Shortcut "Esc"
  Start-Sleep -Milliseconds 150
  Invoke-MWSmartShortcut -Shortcut "Ctrl+F6"
  Start-Sleep -Seconds $WaitSeconds
  $compileOutput = Get-MWSmartOutputWindowLines
}

if ($ScreenshotPath) {
  Save-MWSmartWindowScreenshot -Handle $proc.MainWindowHandle -OutputPath $ScreenshotPath | Out-Null
}

$compileText = $compileOutput -join "`n"

[PSCustomObject]@{
  ProcessId = $proc.Id
  WindowTitle = $proc.MainWindowTitle
  AwlPath = $AwlPath
  ImportOutput = $importOutput
  ImportSucceeded = (($importOutput -join "`n") -match "\u5BFC\u5165\u6210\u529F|import succeeded|success")
  CompileOutput = $compileOutput
  CompileHasZeroErrors = ($compileText -match "\u9519\u8BEF\u603B\u8BA1\uFF1A0|0\s*\u4E2A\u9519\u8BEF|0\s+errors?")
  ScreenshotPath = $ScreenshotPath
}

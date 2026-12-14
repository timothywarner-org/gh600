<#
.SYNOPSIS
    GH-600 Lesson 1, exercise 2, in Copilot CLI's programmatic mode: plan with writes denied, approve, then build inside a fence.

.DESCRIPTION
    The gates are tool permissions, not good intentions. GitHub Docs (Copilot CLI command reference,
    checked 2026-11-16): --deny-tool rules always beat --allow-tool rules.
      -Phase Plan       Copies the contract into the clone's ignored .agent-runs folder, then runs Copilot CLI
                        with writes and shell commands denied. It can read the code and nothing else, and the
                        plan it prints is saved to .agent-runs\l01-plan.md for you to read and edit.
      -Phase Implement  Runs Copilot CLI on your approved plan with file writes allowed, shell commands denied,
                        and package.json and package-lock.json write-protected, so it can't add a dependency.
                        Then it runs -Phase Check.
      -Phase Check      This script, not the agent, runs lint, typecheck and the tests, and checks that every
                        changed file sits inside the folders the contract allows. Safe to run again any time.
    It never commits or pushes. Reset with Reset-PitCrewFork.ps1 in this folder.

    Every prompt is one line on purpose: on Windows, an npm-installed copilot.cmd refuses a multi-line
    argument (UnsupportedWindowsCommandValue, seen 2026-11-16).

.PARAMETER Phase
    Plan, Implement or Check.

.PARAMETER Clone
    Your local Pit Crew clone.

.PARAMETER Allowed
    The folders the contract lets the change touch.

.EXAMPLE
    pwsh -NoProfile -File ./gh600/lab/lesson-01-agent-architecture-sdlc/Invoke-L01PlanGate.ps1 -Phase Plan -Clone ./pit-crew

.EXAMPLE
    pwsh -NoProfile -File ./gh600/lab/lesson-01-agent-architecture-sdlc/Invoke-L01PlanGate.ps1 -Phase Implement -Clone ./pit-crew
#>
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingWriteHost', '',
    Justification = 'Interactive lab script: every line is for the person at the console.')]
[CmdletBinding()]
param(
    [Parameter(Mandatory)] [ValidateSet('Plan', 'Implement', 'Check')] [string] $Phase,
    [Parameter(Mandatory)] [ValidateScript({ Test-Path (Join-Path $_ '.git') })] [string] $Clone,
    [string[]] $Allowed = @('src/recalls/', 'src/checkin/')
)
$ErrorActionPreference = 'Stop'
# WHY: some shells export NODE_ENV=production, which makes npm skip vitest.
Remove-Item Env:NODE_ENV -ErrorAction SilentlyContinue
$runs = Join-Path $Clone '.agent-runs'            # ignored by Pit Crew's .gitignore
$contract = Join-Path $runs 'l01-contract.md'
$plan = Join-Path $runs 'l01-plan.md'
New-Item -ItemType Directory -Force -Path $runs | Out-Null

function Test-Gate2 {
    # WHY: the agent's word isn't the check. The script runs the project's own checks and the fence test.
    Write-Host "`n== Gate 2: this script checks the agent's work"
    npm run lint --silent | Out-Host;      $lint = $LASTEXITCODE
    npm run typecheck --silent | Out-Host; $types = $LASTEXITCODE
    npm test --silent | Out-Host;          $tests = $LASTEXITCODE
    $changed = @(git status --porcelain --untracked-files=all | ForEach-Object { $_.Substring(3) -replace '\\', '/' })
    $outside = @($changed | Where-Object { $path = $_; -not ($Allowed | Where-Object { $path.StartsWith($_) }) })
    Write-Host ("lint: {0}  typecheck: {1}  tests: {2}" -f ($(if ($lint) { 'FAIL' } else { 'PASS' }), $(if ($types) { 'FAIL' } else { 'PASS' }), $(if ($tests) { 'FAIL' } else { 'PASS' })))
    Write-Host ("changed files: {0}; outside the fence: {1}" -f $changed.Count, $(if ($outside) { $outside -join ', ' } else { 'none' }))
    git diff --stat | Out-Host
    # WHY: everything above goes to the console, so the function returns only this verdict.
    return [bool](-not ($lint -or $types -or $tests -or $outside.Count))
}
Push-Location $Clone
try {
    if ($Phase -eq 'Plan') {
        Copy-Item -Path (Join-Path $PSScriptRoot 'contract-issue.md') -Destination $contract -Force
        Write-Host "Planning with writes and shell denied. The contract is $contract."
        $prompt = 'Plan only, and change no files. Read the contract in .agent-runs/l01-contract.md and the code it names, then write an implementation plan as a Markdown checklist, one step per line, naming each file the step changes.'
        $out = copilot -p $prompt --model auto --deny-tool='write' --deny-tool='shell' --no-ask-user 2>&1
        $out | Set-Content -Path $plan -Encoding utf8NoBOM
        $out | Write-Host
        Write-Host "`nGate 1: read $plan against the contract. Delete any step outside $($Allowed -join ' or '), save it, then run -Phase Implement."
        Write-Host "Files changed by planning: $(@(git status --porcelain --untracked-files=no).Count) (expect 0)."
    } elseif ($Phase -eq 'Implement') {
        if (-not (Test-Path $plan)) { throw "No approved plan at $plan. Run -Phase Plan first." }
        $prompt = 'Implement the approved plan in .agent-runs/l01-plan.md exactly, following the contract in .agent-runs/l01-contract.md. Change no other files.'
        $out = copilot -p $prompt --model auto --allow-tool='write' --deny-tool='shell' `
            --deny-tool='write(package.json)' --deny-tool='write(package-lock.json)' --no-ask-user 2>&1
        $out | Select-Object -Last 15 | Write-Host
        if (-not (Test-Gate2)) { exit 1 }
    } else {
        if (-not (Test-Gate2)) { exit 1 }
    }
} finally { Pop-Location }

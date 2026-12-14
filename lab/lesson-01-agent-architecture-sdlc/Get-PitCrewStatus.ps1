<#
.SYNOPSIS
    Reads back where your Pit Crew fork stands and compares it with the Lesson 1 starting point. Read only.

.DESCRIPTION
    Every Lesson 1 exercise starts from the same place, and a script, not your memory, says whether
    you're there. This reads your GitHub CLI sign-in, your fork on GitHub, and your local clone, and
    prints one line per check. Each line starts with PASS or DIFF, so the result never depends on color.

    The Lesson 1 starting point:
      - Your fork's main matches the course repository's main (contoso-automotive/pit-crew).
      - Issues are turned on in your fork (GitHub turns them off in new forks).
      - No open issues or pull requests, and no branch besides main.
      - No repository custom agent yet (Exercise 3 adds .github/agents/implementation-planner.agent.md).
      - Your clone is on main, clean, even with your fork, and holds no .agent-runs folder.

    It changes nothing. Reset-PitCrewFork.ps1 brings you back to the starting point.

.PARAMETER Repo
    Your fork, as owner/name. For example: your-github-account/pit-crew

.PARAMETER Clone
    The folder of your local clone of that fork.

.PARAMETER Upstream
    The course repository your fork came from. Leave the default.

.EXAMPLE
    pwsh -NoProfile -File ./Get-PitCrewStatus.ps1 -Repo your-github-account/pit-crew -Clone ./pit-crew

.OUTPUTS
    Exit 0 when every line is PASS, exit 1 when any line is DIFF, exit 2 when GitHub CLI isn't signed in.
#>
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingWriteHost', '',
    Justification = 'Interactive lab script: every line is for the person at the console.')]
[CmdletBinding()]
param(
    [Parameter(Mandatory)] [ValidatePattern('^[A-Za-z0-9-]+/[A-Za-z0-9._-]+$')] [string] $Repo,
    [Parameter(Mandatory)] [ValidateScript({ Test-Path (Join-Path $_ '.git') })] [string] $Clone,
    [ValidatePattern('^[A-Za-z0-9-]+/[A-Za-z0-9._-]+$')] [string] $Upstream = 'contoso-automotive/pit-crew'
)
$ErrorActionPreference = 'Continue'
$lines = [System.Collections.Generic.List[string]]::new()
$diffs = 0

function Add-Check([string] $Name, [string] $Actual, [string] $Expected) {
    # WHY: a word, not a color, carries the verdict.
    $verdict = if ($Actual -eq $Expected) { 'PASS' } else { 'DIFF'; $script:diffs++ }
    $shown = if ($Actual -eq $Expected) { $Actual } else { "$Actual  (expected: $Expected)" }
    $script:lines.Add(('{0}  {1,-24} {2}' -f $verdict, $Name, $shown))
}

# WHY: every check below calls GitHub, so a missing sign-in is reported once, plainly, instead of as ten DIFFs.
$account = gh api user --jq .login 2>$null
if ($LASTEXITCODE -ne 0 -or -not $account) {
    Write-Host 'GitHub CLI is not signed in. Run: gh auth login'
    exit 2
}

$lines.Add('Pit Crew status, ' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz') + ", signed in as $account")
$parent = gh api "repos/$Repo" --jq '.parent.full_name' 2>$null
Add-Check 'fork of' $(if ($parent) { $parent } else { 'not a fork, or not found' }) $Upstream
Add-Check 'issues turned on' ([string](gh api "repos/$Repo" --jq .has_issues 2>$null)) 'true'

# WHY: compare commit IDs, not dates or messages: main is at the starting point only if it is the course's main.
$forkMain = gh api "repos/$Repo/commits/main" --jq .sha 2>$null
$courseMain = gh api "repos/$Upstream/commits/main" --jq .sha 2>$null
Add-Check 'fork main' $(if ($forkMain -and $forkMain -eq $courseMain) { 'same as the course' } else { 'differs from the course' }) 'same as the course'

Add-Check 'open issues' ([string](gh issue list -R $Repo --state open --json number --jq length 2>$null)) '0'
Add-Check 'open pull requests' ([string](gh pr list -R $Repo --state open --json number --jq length 2>$null)) '0'
$branches = gh api "repos/$Repo/branches" --paginate --jq '.[].name' 2>$null | Where-Object { $_ -ne 'main' }
Add-Check 'branches besides main' $(if ($branches) { $branches -join ', ' } else { 'none' }) 'none'
gh api "repos/$Repo/contents/.github/agents/implementation-planner.agent.md" --jq .name 2>$null | Out-Null
Add-Check 'repository agent' $(if ($LASTEXITCODE -eq 0) { 'present' } else { 'absent' }) 'absent'

git -C $Clone fetch origin --quiet 2>$null
Add-Check 'clone branch' ([string](git -C $Clone branch --show-current)) 'main'
Add-Check 'clone vs your fork' ([string](git -C $Clone rev-list --left-right --count 'HEAD...@{u}' 2>$null) -replace '\s+', ' ') '0 0'
Add-Check 'clone changed files' ([string]@(git -C $Clone status --porcelain).Count) '0'
Add-Check 'agent run files' $(if (Test-Path (Join-Path $Clone '.agent-runs')) { 'present' } else { 'none' }) 'none'

$lines.Add($(if ($diffs -eq 0) { 'RESULT: PASS, at the Lesson 1 starting point.' }
             else { "RESULT: DIFF on $diffs line(s). Run Reset-PitCrewFork.ps1 -ReadOnly to see what a reset would change." }))
$lines | ForEach-Object { Write-Host $_ }
exit $(if ($diffs -eq 0) { 0 } else { 1 })

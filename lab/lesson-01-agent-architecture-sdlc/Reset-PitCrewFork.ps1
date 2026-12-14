<#
.SYNOPSIS
    Returns your Pit Crew fork and clone to the Lesson 1 starting point, so you can run an exercise again.

.DESCRIPTION
    A reset is a script, so you reset the same way every time.
      1. Reads what's out of place: open issues and pull requests in your fork, branches besides main,
         whether your fork's main has moved off the course's main, and changed files in your clone.
      2. Saves your clone's changes to a patch file in the folder above the clone, so a reset never loses
         work silently.
      3. Stops until you type RESET L01.
      4. Closes your open pull requests and deletes their branches, closes open issues as not planned,
         deletes any other branch besides main, moves your fork's main back to the course's main (a force
         push to your fork only, which removes the repository custom agent from Exercise 3), and returns
         your clone to that main.
      5. Runs Get-PitCrewStatus.ps1 and exits with its result.

    It only ever changes the fork you name and your clone. It never touches the course repository.
    Closed issues and pull requests can be reopened on GitHub, and a pull request's page offers Restore
    branch. The force push can't be undone from this script, which is why it asks first.

.PARAMETER Repo
    Your fork, as owner/name. For example: your-github-account/pit-crew

.PARAMETER Clone
    The folder of your local clone of that fork.

.PARAMETER Upstream
    The course repository your fork came from. Leave the default.

.PARAMETER ReadOnly
    Show what a reset would change, and change nothing.

.EXAMPLE
    pwsh -NoProfile -File ./Reset-PitCrewFork.ps1 -Repo your-github-account/pit-crew -Clone ./pit-crew -ReadOnly
#>
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingWriteHost', '',
    Justification = 'Interactive lab script: every line is for the person at the console.')]
[CmdletBinding()]
param(
    [Parameter(Mandatory)] [ValidatePattern('^[A-Za-z0-9-]+/[A-Za-z0-9._-]+$')] [string] $Repo,
    [Parameter(Mandatory)] [ValidateScript({ Test-Path (Join-Path $_ '.git') })] [string] $Clone,
    [ValidatePattern('^[A-Za-z0-9-]+/[A-Za-z0-9._-]+$')] [string] $Upstream = 'contoso-automotive/pit-crew',
    [switch] $ReadOnly
)
$ErrorActionPreference = 'Stop'
$status = Join-Path $PSScriptRoot 'Get-PitCrewStatus.ps1'

function Invoke-Checked([string] $What, [scriptblock] $Command) {
    $result = & $Command
    if ($LASTEXITCODE -ne 0) { throw "$What failed (exit $LASTEXITCODE). Nothing after this step ran." }
    return $result
}

# WHY: refuse anything but a fork of the course repository, so a typo in -Repo can't reset some other project.
$parent = gh api "repos/$Repo" --jq '.parent.full_name' 2>$null
if ($parent -ne $Upstream) { throw "$Repo isn't a fork of $Upstream (GitHub says its parent is '$parent'). Nothing changed." }

Write-Host '== What a reset would change (read only)'
$prs      = @(gh pr list -R $Repo --state open --json number,headRefName,title --jq '.[] | "\(.number)\t\(.headRefName)\t\(.title)"')
$issues   = @(gh issue list -R $Repo --state open --json number,title --jq '.[] | "\(.number)\t\(.title)"')
$prHeads  = @($prs | ForEach-Object { ($_ -split "`t")[1] })
$branches = @(gh api "repos/$Repo/branches" --paginate --jq '.[].name' | Where-Object { $_ -ne 'main' -and $prHeads -notcontains $_ })
$courseMain = Invoke-Checked 'read the course main' { gh api "repos/$Upstream/commits/main" --jq .sha }
$forkMain   = Invoke-Checked 'read your fork main' { gh api "repos/$Repo/commits/main" --jq .sha }
$moveMain = $forkMain -ne $courseMain
$changed  = @(git -C $Clone status --porcelain)
git -C $Clone fetch --quiet origin
$ahead    = [int](git -C $Clone rev-list --count 'origin/main..HEAD')
# WHY: local commits wouldn't be in the saved patch, so a reset that would drop them stops instead.
if ($ahead -gt 0) { throw "Your clone has $ahead commit(s) that aren't on your fork's main. Push or save them first. Nothing changed." }
$runs    = Join-Path $Clone '.agent-runs'     # ignored by Pit Crew's .gitignore, so the reset removes it itself
$hasRuns  = Test-Path $runs

$prs      | ForEach-Object { $f = $_ -split "`t"; Write-Host "  close pull request #$($f[0]) and delete branch $($f[1]): $($f[2])" }
$issues   | ForEach-Object { Write-Host "  close issue #$(($_ -split "`t")[0]) as not planned: $(($_ -split "`t")[1])" }
$branches | ForEach-Object { Write-Host "  delete branch $_" }
if ($moveMain) { Write-Host "  move your fork's main back to the course's main ($($courseMain.Substring(0, 7))), a force push to $Repo" }
if ($changed.Count) { Write-Host "  save and discard $($changed.Count) changed file(s) in $Clone" }
if ($hasRuns) { Write-Host "  remove the agent run files in $runs" }
if (-not ($prs.Count + $issues.Count + $branches.Count + $changed.Count) -and -not $moveMain -and -not $hasRuns) {
    Write-Host 'Nothing to reset.'; & $status -Repo $Repo -Clone $Clone -Upstream $Upstream; exit $LASTEXITCODE
}
if ($ReadOnly) { Write-Host 'ReadOnly: nothing changed.'; exit 0 }

$expected = 'RESET L01'
$typed = Read-Host "Type '$expected' to make the changes above"
if ($typed -cne $expected) { Write-Host 'Stopped. Nothing changed.'; exit 1 }

if ($changed.Count) {
    # WHY: save before discarding, so a reset never loses work silently. The patch sits beside the clone, not in it.
    $patch = Join-Path (Split-Path -Parent (Resolve-Path $Clone)) ('pit-crew-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.patch')
    git -C $Clone add --intent-to-add --all
    git -C $Clone diff | Set-Content -Path $patch -Encoding utf8NoBOM
    Write-Host "saved your clone's changes: $patch"
}
foreach ($line in $prs) {
    $number = ($line -split "`t")[0]
    Invoke-Checked "close pull request #$number" { gh pr close $number -R $Repo --delete-branch }
}
foreach ($line in $issues) {
    $number = ($line -split "`t")[0]
    Invoke-Checked "close issue #$number" { gh issue close $number -R $Repo --reason 'not planned' }
}
foreach ($branch in $branches) {
    Invoke-Checked "delete branch $branch" { gh api -X DELETE "repos/$Repo/git/refs/heads/$branch" }
}
if ($moveMain) {
    # WHY: the course's main is the starting point. Fetch it by its full commit ID, then point your fork's main at it.
    Invoke-Checked 'fetch the course main' { git -C $Clone fetch --quiet "https://github.com/$Upstream.git" main }
    Invoke-Checked "move $Repo main" { git -C $Clone push --quiet --force origin "${courseMain}:refs/heads/main" }
}
Invoke-Checked 'fetch your fork' { git -C $Clone fetch --quiet origin }
Invoke-Checked 'checkout main' { git -C $Clone checkout --quiet main }
Invoke-Checked 'restore tracked files' { git -C $Clone reset --quiet --hard origin/main }
Invoke-Checked 'remove untracked files (ignored files such as node_modules stay)' { git -C $Clone clean -fd --quiet }
if ($hasRuns) { Remove-Item -LiteralPath $runs -Recurse -Force }

Write-Host "`n== Read back"
& $status -Repo $Repo -Clone $Clone -Upstream $Upstream
exit $LASTEXITCODE

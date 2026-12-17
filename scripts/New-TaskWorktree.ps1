param(
  [Parameter(Mandatory=$true)][string]$TaskId,
  [Parameter(Mandatory=$true)][string]$Slug,
  [ValidateSet("feat", "fix", "slice", "test", "chore")][string]$Prefix = "feat",
  [string]$BaseBranch = "develop",
  [string]$WorktreeParent = ".."
)
$ErrorActionPreference = "Stop"
$branch = "$Prefix/$TaskId-$Slug"
$folder = Join-Path $WorktreeParent ("wt-" + $TaskId.ToLower())

git fetch --all --prune
git switch $BaseBranch
git pull --ff-only
git worktree add $folder -b $branch $BaseBranch

Write-Host "Created:"
Write-Host "  Branch: $branch"
Write-Host "  Worktree: $folder"
Write-Host "Open this folder in a NEW AI Worker thread."

param(
  [string]$InitialBranch = "main"
)
$ErrorActionPreference = "Stop"

if (-not (Test-Path ".git")) {
  git init -b $InitialBranch
  git add .
  git commit -m "chore: bootstrap AI coding workflow repo"
} else {
  Write-Host "Git repository already exists. Skip git init."
}

$branches = git branch --format="%(refname:short)"
if ($branches -notcontains "develop") {
  git branch develop
  Write-Host "Created develop branch."
} else {
  Write-Host "develop branch already exists."
}

Write-Host "Local Git bootstrap finished."
Write-Host "Configure your GitHub remote when ready, then push main and develop."

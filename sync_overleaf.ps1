# sync_overleaf.ps1
# One-way sync: mirrors the local output/ folder (figures + tables) into the
# Overleaf project as output/. Tex files edited in Overleaf are never touched.
# Usage (from the repo root):  powershell -ExecutionPolicy Bypass -File .\sync_overleaf.ps1

$repo   = $PSScriptRoot
$clone  = Join-Path $repo '.overleaf'          # local clone of the Overleaf project (gitignored)
$url    = 'https://git@git.overleaf.com/6b082b953678a7465b3d4263'
$source = Join-Path $repo 'output'
$target = 'output'                              # folder name inside the Overleaf project

function Check($msg) { if ($LASTEXITCODE -ne 0) { Write-Error $msg; exit 1 } }

# 1. Clone once, afterwards pull the latest Overleaf state
if (-not (Test-Path (Join-Path $clone '.git'))) {
    git clone $url $clone;                  Check 'Clone from Overleaf failed (token?).'
} else {
    git -C $clone pull --no-edit;           Check 'Pull from Overleaf failed.'
}

# 2. Mirror output/ -> .overleaf/output/ (deletes files there that no longer exist locally)
robocopy $source (Join-Path $clone $target) /MIR /XF .gitkeep /NFL /NDL /NJH /NJS /NP | Out-Null
if ($LASTEXITCODE -ge 8) { Write-Error "robocopy failed ($LASTEXITCODE)"; exit 1 }

# 3. Commit and push only if something changed
git -C $clone add -A -- $target
git -C $clone diff --cached --quiet
if ($LASTEXITCODE -eq 0) { Write-Host 'Overleaf is already up to date.'; exit 0 }

$sha = git -C $repo rev-parse --short HEAD
git -C $clone commit -m "Sync output/ from GitHub repo ($sha)"; Check 'Commit failed.'
git -C $clone push origin HEAD;                                  Check 'Push to Overleaf failed.'
Write-Host 'Pushed output/ to Overleaf.'

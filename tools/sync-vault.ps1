# Copies the notes from Earl's Riftfall Vault into vault/ on the earl/vault-sync branch.
# Works in a temporary clone, so it never touches the Riftfall Game folder.
# The vault itself is only read. Merge earl/vault-sync into main with a pull request.
param(
    [string]$Vault = (Join-Path ([Environment]::GetFolderPath('Desktop')) 'Auto Battler\Riftfall Vault'),
    [string]$Repo = 'https://github.com/mewiify/riftfall.git'
)
$branch = 'earl/vault-sync'

function Invoke-Git {
    & git @args
    if ($LASTEXITCODE -ne 0) { throw "git $($args -join ' ') failed" }
}

if (-not (Test-Path -LiteralPath (Join-Path $Vault '08 Decisions'))) {
    throw "No Riftfall Vault found at $Vault"
}

$clone = Join-Path ([IO.Path]::GetTempPath()) ("riftfall-vault-" + [guid]::NewGuid().ToString('N'))
Invoke-Git clone -q --filter=blob:none --no-checkout $Repo $clone
Push-Location $clone
try {
    Invoke-Git sparse-checkout set --cone vault
    # Keep line endings exactly as they are in the vault, and use the same commit
    # name and email as the Riftfall Game folder next to it.
    Invoke-Git config core.autocrlf false
    $game = Join-Path (Split-Path -Parent $Vault) 'Riftfall Game'
    foreach ($key in 'user.name', 'user.email') {
        $value = git -C $game config $key
        if ($value) { Invoke-Git config $key $value }
    }
    # Build on the open sync branch if there is one, otherwise start from main.
    if (git ls-remote --heads origin $branch) {
        Invoke-Git checkout -q -b $branch "origin/$branch"
        Invoke-Git merge -q --no-edit origin/main
    } else {
        Invoke-Git checkout -q -b $branch origin/main
    }

    # Mirror everything except the hero art. /XF keeps this folder's own README.
    robocopy $Vault (Join-Path $clone 'vault') /MIR /XD (Join-Path $Vault '05 Art and Audio\Assets') /XF README.md workspace.json workspace-mobile.json /NFL /NDL /NJH /NJS /NP | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "Copying the vault failed (robocopy $LASTEXITCODE)" }

    Invoke-Git add -A vault
    git diff --cached --quiet
    if ($LASTEXITCODE -eq 0) {
        Write-Host 'The notes on GitHub already match the vault.'
    } else {
        Invoke-Git commit -q -m "Sync vault notes $(Get-Date -Format yyyy-MM-dd)"
        Write-Host 'Notes updated. Open a pull request if there is not one yet:'
        Write-Host "https://github.com/mewiify/riftfall/compare/main...$branch"
    }
    Invoke-Git push -q -u origin $branch
} finally {
    Pop-Location
    Remove-Item -LiteralPath $clone -Recurse -Force
}

#requires -Version 5.1
[CmdletBinding()]
param(
    [string]$RepoRoot = (Split-Path -Parent $PSScriptRoot),
    [ValidatePattern('^[A-Za-z0-9_][A-Za-z0-9_.-]*$')]
    [string]$Remote = 'origin',
    [string]$Branch = 'gh-pages',
    [switch]$NoPush
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$RepoRoot = (Resolve-Path -LiteralPath $RepoRoot).ProviderPath
$web = Join-Path $RepoRoot 'build\web'
$required = @('index.html', 'index.js', 'index.wasm', 'index.pck')
$optional = @('index.audio.worklet.js', 'index.audio.position.worklet.js',
              'index.icon.png', 'index.apple-touch-icon.png', 'index.png')
foreach ($name in $required) {
    $path = Join-Path $web $name
    if (!(Test-Path -LiteralPath $path -PathType Leaf) -or (Get-Item -LiteralPath $path).Length -eq 0) {
        throw "Missing or empty Web export file: $name"
    }
}

# An inherited Git directory or index could redirect writes to the caller's checkout.
if ($env:GIT_DIR -or $env:GIT_WORK_TREE -or $env:GIT_INDEX_FILE) {
    throw 'Run outside a Git hook with no Git directory, worktree or index overrides.'
}
if ($Branch.StartsWith('-') -or $Branch.StartsWith('@{')) { throw 'Invalid branch.' }
git check-ref-format --branch $Branch | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'Invalid branch.' }
$ref = "refs/heads/$Branch"
if (!$NoPush) {
    # Never persist a remote URL. Accept plain HTTPS, SSH or local paths only.
    $url = git -C $RepoRoot remote get-url --push $Remote
    if ($LASTEXITCODE -ne 0 -or !$url) { throw 'Cannot resolve push remote.' }
    if ($url -notmatch '^(https://[\w.-]+(:\d+)?/|ssh://([\w.-]+@)?[\w.-]+(:\d+)?/|[\w.-]+@[\w.-]+:|[A-Za-z]:[\\/]|/)' -or
        $url -match '[?#]') { throw 'Use a credential-free remote and a Git credential helper.' }
}

$stage = Join-Path ([IO.Path]::GetTempPath()) ("runeline-" + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $stage | Out-Null
try {
    # Only exact runtime names are copied. In particular, never stage *.import.
    foreach ($name in ($required + $optional)) {
        $path = Join-Path $web $name
        if (Test-Path -LiteralPath $path -PathType Leaf) {
            Copy-Item -LiteralPath $path -Destination $stage
        }
    }
    New-Item -ItemType File -Path (Join-Path $stage '.nojekyll') | Out-Null
    git -C $stage init --quiet --initial-branch=$Branch
    if ($LASTEXITCODE -ne 0) { throw 'Cannot initialize staging repository.' }
    if (!$NoPush) {
        # Start orphaned on first publication. Preserve Pages history on later runs.
        $existing = git -C $stage ls-remote --heads $url $ref
        if ($LASTEXITCODE -ne 0) { throw 'Cannot check Pages branch.' }
        if ($existing) {
            git -C $stage fetch --quiet --depth=1 --no-tags $url $ref
            if ($LASTEXITCODE -ne 0) { throw 'Cannot fetch Pages history.' }
            git -C $stage update-ref HEAD FETCH_HEAD
            if ($LASTEXITCODE -ne 0) { throw 'Cannot attach Pages history.' }
        }
    }
    git -C $stage -c core.autocrlf=false add --force -- .
    if ($LASTEXITCODE -ne 0) { throw 'Cannot stage runtime.' }
    git -C $stage commit --quiet --allow-empty -m 'Publish RuneLine Web release'
    if ($LASTEXITCODE -ne 0) { throw 'Cannot commit Web release. Check your Git identity.' }
    if ($NoPush) {
        Write-Output 'Temporary Pages commit verified. No push requested.'
    } else {
        git -C $stage -c http.version=HTTP/1.1 -c http.postBuffer=524288000 -c http.lowSpeedLimit=0 -c http.lowSpeedTime=999999 push --quiet $url "HEAD:$ref"
        if ($LASTEXITCODE -ne 0) { throw 'Pages push failed.' }
        Write-Output "Published to $Remote/$Branch."
    }
} finally {
    Remove-Item -LiteralPath $stage -Recurse -Force
}

[Console]::OutputEncoding = [Text.Encoding]::UTF8
oh-my-posh init pwsh --config 'C:/Users/Admin/OneDrive/Documents/DevTools/jarvis.omp.json' | Invoke-Expression
#f45873b3-b655-43a6-b217-97c00aa0db58 PowerToys CommandNotFound module

Import-Module -Name Microsoft.WinGet.CommandNotFound
#f45873b3-b655-43a6-b217-97c00aa0db58

function wt {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$true)]
        [ValidateSet('feature','hotfix','bugfix','spike','chore','review','release')]
        [string]$Type,

        [Parameter(Mandatory=$true)]
        [ValidatePattern('^[a-z0-9]+(-[a-z0-9]+)*$')]
        [string]$Slug,

        [Parameter(Mandatory=$false)]
        [ValidatePattern('^[A-Z]+-\d+$')]
        [string]$Ticket
    )

    Set-StrictMode -Version Latest
    $ErrorActionPreference = 'Stop'

    # Must be inside a git repo
    $repoRoot = (git rev-parse --show-toplevel 2>$null)
    if (-not $repoRoot) { throw "Not inside a git repository." }

    $repoRoot = $repoRoot.Trim()
    $repoName = Split-Path $repoRoot -Leaf

    # Optional ticket prefix in slug: ABC-123-my-topic
    $finalSlug = if ($Ticket) { ("$Ticket-$Slug").ToLowerInvariant() } else { $Slug.ToLowerInvariant() }

    $branch     = "$Type/$finalSlug"
    $folderName = "$repoName--$Type-$finalSlug"
    $folderPath = Join-Path (Split-Path $repoRoot -Parent) $folderName

    # Refuse if folder already exists
    if (Test-Path -LiteralPath $folderPath) {
        throw "Target folder already exists: $folderPath"
    }

    # Refuse if branch already exists (local or remote)
    git show-ref --verify --quiet "refs/heads/$branch"
    $localExists = ($LASTEXITCODE -eq 0)

    git show-ref --verify --quiet "refs/remotes/origin/$branch"
    $remoteExists = ($LASTEXITCODE -eq 0)

    if ($localExists -or $remoteExists) {
        throw "Branch already exists (local or origin): $branch"
    }

    Write-Host "Creating worktree (strict):"
    Write-Host "  Repo   : $repoName"
    Write-Host "  Branch : $branch"
    Write-Host "  Folder : $folderPath"

    # Create branch + worktree
    git worktree add -b $branch $folderPath
    if ($LASTEXITCODE -ne 0) { throw "git worktree add failed." }

    # Sanity check (robust): normalize absolute paths and compare
    $expected = [System.IO.Path]::GetFullPath($folderPath)
    $expectedNorm = ($expected -replace '\\','/').ToLowerInvariant().TrimEnd('/')

    $worktreePaths = @(
        (git worktree list --porcelain) |
        Where-Object { $_ -like 'worktree *' } |
        ForEach-Object {
            $p = $_.Substring(9).Trim()
            $full = [System.IO.Path]::GetFullPath($p)
            ($full -replace '\\','/').ToLowerInvariant().TrimEnd('/')
        }
    )

    if ($worktreePaths -notcontains $expectedNorm) {
        throw "Worktree created but not found in 'git worktree list'. Expected: $expected"
    }

    Write-Host "OK. Open in Rider: $folderPath"
}

function wt-attach {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$Branch
    )

    Set-StrictMode -Version Latest
    $ErrorActionPreference = 'Stop'

    $repoRoot = git rev-parse --show-toplevel 2>$null
    if (-not $repoRoot) { throw "Not inside a git repository." }

    $repoRoot = $repoRoot.Trim()
    $repoName = Split-Path $repoRoot -Leaf
    $parent   = Split-Path $repoRoot -Parent

    $isRemote = $Branch -like 'origin/*'
    $branchShort = if ($isRemote) { $Branch.Substring(7) } else { $Branch }

    if ($branchShort -notmatch '^[^/]+/.+$') {
        throw "Branch must be <type>/<slug> (got '$Branch')"
    }

    $folderName = ($branchShort -replace '/', '-')
    $folderPath = Join-Path $parent "$repoName--$folderName"

    if (Test-Path -LiteralPath $folderPath) { throw "Folder exists: $folderPath" }

    # refuse if already attached
    $attached = @(
        git worktree list --porcelain |
        Where-Object { $_ -like 'branch refs/heads/*' } |
        ForEach-Object { $_.Replace('branch refs/heads/','').Trim() }
    )
    if ($attached -contains $branchShort) { throw "Branch already attached: $branchShort" }

    Write-Host "Attach:"
    Write-Host "  Branch : $branchShort"
    Write-Host "  Folder : $folderPath"

    if ($isRemote) {
        # key point: create local branch tracking origin/* so NOT detached
        git worktree add -b $branchShort $folderPath $Branch
    } else {
        git worktree add $folderPath $branchShort
    }

    if ($LASTEXITCODE -ne 0) { throw "git worktree add failed." }
}


function wt-ls {
    [CmdletBinding()]
    param()

    Set-StrictMode -Version Latest
    $ErrorActionPreference = 'Stop'

    $repoRoot = git rev-parse --show-toplevel 2>$null
    if (-not $repoRoot) { throw "Not inside a git repository." }

    $repoRoot = [System.IO.Path]::GetFullPath($repoRoot.Trim())

    $porcelain = git worktree list --porcelain

    $current = @{}
    $rows = @()

    foreach ($line in $porcelain) {
        if ($line -like 'worktree *') {
            if ($current.Count -gt 0) {
                if (-not $current.ContainsKey('Branch') -or [string]::IsNullOrWhiteSpace($current.Branch)) {
                    $current.Branch = '(detached)'
                }
                $rows += [pscustomobject]$current
                $current = @{}
            }

            $path = $line.Substring(9).Trim()
            $fullPath = [System.IO.Path]::GetFullPath($path)

            $current.Path   = $fullPath
            $current.IsMain = ($fullPath -eq $repoRoot)
        }
        elseif ($line -like 'branch *') {
            $raw = $line.Substring(7).Trim()

            # Prefer clean extraction from refs/*
            if ($raw -match '^refs/(heads|remotes)/(.+)$') {
                $current.Branch = $Matches[2]
            } else {
                # fallback (rare): keep raw
                $current.Branch = $raw
            }
        }
        elseif ($line -like 'HEAD *') {
            $sha = $line.Substring(5).Trim()
            $current.Head = if ($sha.Length -ge 7) { $sha.Substring(0,7) } else { $sha }
        }
    }

    if ($current.Count -gt 0) {
        if (-not $current.ContainsKey('Branch') -or [string]::IsNullOrWhiteSpace($current.Branch)) {
            $current.Branch = '(detached)'
        }
        $rows += [pscustomobject]$current
    }

    $rows |
        Sort-Object @{ Expression = 'IsMain'; Descending = $true }, Branch |
        Select-Object `
            @{ Name = 'Worktree'; Expression = { if ($_.IsMain) { '[main] ' + $_.Path } else { $_.Path } } },
            @{ Name = 'Branch';   Expression = { $_.Branch } },
            @{ Name = 'HEAD';     Expression = { $_.Head } }
}

function wt-rm {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$Branch
    )

    Set-StrictMode -Version Latest
    $ErrorActionPreference = 'Stop'

    # Strict: refuse paths
    if ($Branch -match '^[.\\/]|[:\\/]') {
        throw "wt-rm expects a branch name (e.g. 'feature/xyz'), not a path. Example: wt-rm feature/yct-1234-kyc-income-proof"
    }

    $porcelain = git worktree list --porcelain

    $target = $null
    $current = @{}

    foreach ($line in $porcelain) {
        if ($line -like 'worktree *') {
            $current = @{ Path = $line.Substring(9).Trim() }
        }
        elseif ($line -like 'branch refs/heads/*') {
            $current.Branch = $line.Replace('branch refs/heads/','').Trim()
            if ($current.Branch -eq $Branch) {
                $target = $current
                break
            }
        }
    }

    if (-not $target) {
        throw "No worktree found for branch: $Branch"
    }

    Write-Host "Removing worktree:"
    Write-Host "  Branch : $Branch"
    Write-Host "  Path   : $($target.Path)"

    git worktree remove $($target.Path)
    if ($LASTEXITCODE -ne 0) { throw "git worktree remove failed." }
}

function wt-rm-detached {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path
    )

    Set-StrictMode -Version Latest
    $ErrorActionPreference = 'Stop'

    git worktree remove $Path
    if ($LASTEXITCODE -ne 0) {
        throw "Failed to remove worktree: $Path"
    }

    Write-Host "Detached worktree removed:"
    Write-Host "  $Path"
}


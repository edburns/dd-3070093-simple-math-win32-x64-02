[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$experimentRoot = $PSScriptRoot
$requestsDirectory = Join-Path $experimentRoot 'requests'
$responsesDirectory = Join-Path $experimentRoot 'responses'
$clonesDirectory = Join-Path $experimentRoot 'clones'

foreach ($directory in @($requestsDirectory, $responsesDirectory, $clonesDirectory)) {
    if (Test-Path -LiteralPath $directory) {
        throw "Experiment output already exists: $directory"
    }
    New-Item -ItemType Directory -Path $directory | Out-Null
}

foreach ($command in @('gh', 'git')) {
    if (-not (Get-Command $command -ErrorAction SilentlyContinue)) {
        throw "Required command was not found: $command"
    }
}

$login = (& gh api user --jq '.login').Trim()
if ($LASTEXITCODE -ne 0 -or -not $login) {
    throw 'Could not determine the authenticated GitHub login.'
}

$timestamp = (Get-Date).ToUniversalTime().ToString('yyyyMMdd-HHmmss')
$prefix = "dd-3070264-object-format-$timestamp"
$startedAt = (Get-Date).ToUniversalTime().ToString('o')
$gitVersion = (& git --version).Trim()
$ghVersion = ((& gh version) -join "`n").Trim()

$probeDirectory = Join-Path $experimentRoot '.local-format-probe'
if (Test-Path -LiteralPath $probeDirectory) {
    throw "Local format probe already exists: $probeDirectory"
}
& git init --quiet $probeDirectory
if ($LASTEXITCODE -ne 0) {
    throw 'Could not initialize the local Git object-format probe.'
}
try {
    $localDefaultObjectFormat = (& git -C $probeDirectory rev-parse --show-object-format).Trim()
    if ($LASTEXITCODE -ne 0) {
        throw 'Could not determine the local default Git object format.'
    }
}
finally {
    Remove-Item -LiteralPath $probeDirectory -Recurse -Force
}

$environment = [ordered]@{
    workItem = 3070264
    startedAtUtc = $startedAt
    githubLogin = $login
    githubCliVersion = $ghVersion
    gitVersion = $gitVersion
    localDefaultObjectFormat = $localDefaultObjectFormat
    machine = $env:COMPUTERNAME
    operatingSystem = [System.Environment]::OSVersion.VersionString
    repositoryPrefix = $prefix
}
$environment |
    ConvertTo-Json -Depth 5 |
    Set-Content -LiteralPath (Join-Path $experimentRoot 'environment.json') -Encoding utf8NoBOM

$matrix = @(
    [pscustomobject]@{ Sequence = 1; Condition = 'readme-only'; Replicate = 'a'; License = $null },
    [pscustomobject]@{ Sequence = 2; Condition = 'readme-plus-mit'; Replicate = 'a'; License = 'mit' },
    [pscustomobject]@{ Sequence = 3; Condition = 'readme-plus-mit'; Replicate = 'b'; License = 'mit' },
    [pscustomobject]@{ Sequence = 4; Condition = 'readme-only'; Replicate = 'b'; License = $null }
)

$observations = foreach ($entry in $matrix) {
    $name = "$prefix-$($entry.Sequence)-$($entry.Condition)-$($entry.Replicate)"
    $repository = "$login/$name"
    $requestPath = Join-Path $requestsDirectory "$($entry.Sequence)-$($entry.Condition)-$($entry.Replicate).json"
    $responsePath = Join-Path $responsesDirectory "$($entry.Sequence)-$($entry.Condition)-$($entry.Replicate).txt"
    $clonePath = Join-Path $clonesDirectory $name

    $request = [ordered]@{
        name = $name
        description = "Disposable Git object-format experiment for DevDiv work item 3070264"
        private = $true
        auto_init = $true
        has_issues = $false
        has_projects = $false
        has_wiki = $false
    }
    if ($entry.License) {
        $request['license_template'] = $entry.License
    }
    $request |
        ConvertTo-Json -Depth 5 |
        Set-Content -LiteralPath $requestPath -Encoding utf8NoBOM

    $createdAtClient = (Get-Date).ToUniversalTime().ToString('o')
    & gh api --include --method POST user/repos --input $requestPath |
        Set-Content -LiteralPath $responsePath -Encoding utf8NoBOM
    if ($LASTEXITCODE -ne 0) {
        throw "Repository creation failed for $repository. See $responsePath."
    }

    $responseText = [System.IO.File]::ReadAllText($responsePath)
    $requestIdMatch = [regex]::Match(
        $responseText,
        '(?im)^x-github-request-id:\s*(?<id>\S+)\s*$'
    )
    $requestId = if ($requestIdMatch.Success) {
        $requestIdMatch.Groups['id'].Value
    }
    else {
        $null
    }

    $repositoryMetadata = & gh api "repos/$repository" | ConvertFrom-Json
    if ($LASTEXITCODE -ne 0) {
        throw "Could not read repository metadata for $repository."
    }
    $branchMetadata = & gh api "repos/$repository/branches/$($repositoryMetadata.default_branch)" |
        ConvertFrom-Json
    if ($LASTEXITCODE -ne 0) {
        throw "Could not read default branch metadata for $repository."
    }
    $apiHead = [string]$branchMetadata.commit.sha

    & gh repo clone $repository $clonePath -- --quiet
    if ($LASTEXITCODE -ne 0) {
        throw "Could not clone $repository."
    }
    $cloneObjectFormat = (& git -C $clonePath rev-parse --show-object-format).Trim()
    $cloneHead = (& git -C $clonePath rev-parse HEAD).Trim()
    $cloneHeadType = (& git -C $clonePath cat-file -t HEAD).Trim()
    if ($LASTEXITCODE -ne 0) {
        throw "Could not inspect the clone of $repository."
    }
    if ($cloneHead -ne $apiHead) {
        throw "API and clone HEAD disagree for ${repository}: '$apiHead' versus '$cloneHead'."
    }

    [pscustomobject][ordered]@{
        sequence = $entry.Sequence
        condition = $entry.Condition
        replicate = $entry.Replicate
        licenseTemplate = $entry.License
        repository = $repository
        repositoryId = $repositoryMetadata.id
        createdAtClientUtc = $createdAtClient
        createdAtGitHubUtc = $repositoryMetadata.created_at
        githubRequestId = $requestId
        defaultBranch = $repositoryMetadata.default_branch
        apiHead = $apiHead
        apiHeadLength = $apiHead.Length
        cloneObjectFormat = $cloneObjectFormat
        cloneHead = $cloneHead
        cloneHeadType = $cloneHeadType
        initialFiles = @(
            (& gh api "repos/$repository/contents" --jq '.[].name')
        )
        requestArtifact = [System.IO.Path]::GetRelativePath($experimentRoot, $requestPath)
        responseArtifact = [System.IO.Path]::GetRelativePath($experimentRoot, $responsePath)
        clonePath = [System.IO.Path]::GetRelativePath($experimentRoot, $clonePath)
    }
}

$completedAt = (Get-Date).ToUniversalTime().ToString('o')
$result = [ordered]@{
    workItem = 3070264
    startedAtUtc = $startedAt
    completedAtUtc = $completedAt
    observations = @($observations)
}
$result |
    ConvertTo-Json -Depth 8 |
    Set-Content -LiteralPath (Join-Path $experimentRoot 'observations.json') -Encoding utf8NoBOM

$observations |
    Select-Object sequence, condition, replicate, repository, apiHeadLength, cloneObjectFormat |
    Format-Table -AutoSize

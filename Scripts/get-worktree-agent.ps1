# ------------------------------------------------
# Script para consultar os worktrees de um projeto Git e exibir informações sobre cada agente.
# ------------------------------------------------
param(
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[a-zA-Z0-9._-]+$')]
    [string]$ProjectName
)

$ErrorActionPreference = "Stop"

#--------------------------------------------------
# 1. Define caminhos e variáveis
#--------------------------------------------------
$developmentRoot = Split-Path -Parent $PSScriptRoot
$repoPath = Join-Path $developmentRoot "Projetos\$ProjectName"

#--------------------------------------------------
# 2. Função auxiliar para executar comandos Git
#--------------------------------------------------
function Invoke-Git {
    param(
        [string]$Path,
        [string[]]$Arguments
    )

    $stderrFile = [System.IO.Path]::GetTempFileName()
    $previousPreference = $ErrorActionPreference

    try {
        $ErrorActionPreference = "Continue"

        $output = & git -C $Path @Arguments 2> $stderrFile
        $exitCode = $LASTEXITCODE

        $stderr = Get-Content -Raw $stderrFile -ErrorAction SilentlyContinue
    }
    finally {
        $ErrorActionPreference = $previousPreference
        Remove-Item $stderrFile -Force -ErrorAction SilentlyContinue
    }

    if ($exitCode -ne 0) {
        throw "Comando Git falhou: git $($Arguments -join ' ')`n$stderr"
    }

    return @{
        Output = @($output)
        ExitCode = $exitCode
    }
}

Write-Host "=== Agent Worktrees ===" -ForegroundColor Cyan

#--------------------------------------------------
# 3. Validacoes iniciais
#--------------------------------------------------
if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    throw "Git nao encontrado no PATH."
}

if (-not (Test-Path $repoPath)) {
    throw "Repositorio nao encontrado: $repoPath"
}

if (-not (Test-Path (Join-Path $repoPath ".git"))) {
    throw "O caminho informado nao parece ser um repositorio Git."
}

# Normaliza o caminho do repositorio principal
$mainPath = [System.IO.Path]::GetFullPath($repoPath)

#--------------------------------------------------
# 4. Listagem de Worktrees
#--------------------------------------------------
$result = Invoke-Git -Path $repoPath -Arguments @(
    "worktree", "list", "--porcelain"
)

# Interpreta os registros retornados pelo Git
$worktrees = @()
$currentWorktree = $null

foreach ($line in $result.Output) {
    if ($line -match '^worktree (.+)$') {
        if ($null -ne $currentWorktree) {
            $worktrees += $currentWorktree
        }

        $currentWorktree = @{
            Path = $Matches[1]
            Branch = $null
            Commit = $null
        }
    }
    elseif ($line -match '^branch (.+)$' -and $null -ne $currentWorktree) {
        $currentWorktree.Branch = $Matches[1] -replace '^refs/heads/', ''
    }
    elseif ($line -match '^HEAD (.+)$' -and $null -ne $currentWorktree) {
        $currentWorktree.Commit = $Matches[1]
    }
}

if ($null -ne $currentWorktree) {
    $worktrees += $currentWorktree
}

#--------------------------------------------------
# 5. Montando o relatorio de Worktrees
#--------------------------------------------------
$report = foreach ($worktree in $worktrees) {
    $currentPath = [System.IO.Path]::GetFullPath($worktree.Path)

    $isMain = $currentPath -eq $mainPath

    $agentName = if ($isMain) {
        "Principal"
    }
    else {
        Split-Path -Leaf $currentPath
    }

    $branchName = if ($worktree.Branch) {
        $worktree.Branch
    }
    else {
        "Detached HEAD"
    }

    $directoryExists = Test-Path $currentPath

    if (-not $directoryExists) {
        $status = "Diretorio ausente"
        $pendingChanges = "-"
    }
    else {
        $statusResult = Invoke-Git -Path $currentPath -Arguments @(
            "status", "--porcelain"
        )

        $changes = @(
            $statusResult.Output |
            Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
        )

        $pendingChanges = $changes.Count

        if ($pendingChanges -eq 0) {
            $status = "Limpo"
        }
        else {
            $status = "Alteracoes pendentes"
        }
    }

    [PSCustomObject]@{
        Projeto = $ProjectName
        Agente = $agentName
        Branch = $branchName
        Estado = $status
        Alteracoes = $pendingChanges
        Diretorio = $currentPath
    }
}

#--------------------------------------------------
# 6. Exibindo o relatorio
#--------------------------------------------------
Write-Host ""
Write-Host "Projeto: $ProjectName" -ForegroundColor Cyan
Write-Host "Worktrees encontrados: $($report.Count)"
Write-Host ""

$report | Format-Table Projeto, Agente, Branch, Estado, Alteracoes -AutoSize

Write-Host ""
Write-Host "Diretorios:"
$report | ForEach-Object {
    Write-Host "[$($_.Agente)] $($_.Diretorio)"
}

Write-Host ""
Write-Host "=== Consulta finalizada ===" -ForegroundColor Green

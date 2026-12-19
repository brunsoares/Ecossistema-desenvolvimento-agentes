# ------------------------------------------------
# Script para remover um worktree de um agente específico em um projeto Git.
# ------------------------------------------------
param(
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[a-zA-Z0-9._-]+$')]
    [string]$ProjectName,

    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[a-zA-Z0-9_-]+$')]
    [string]$Agent
)

$ErrorActionPreference = "Stop"

#--------------------------------------------------
# 1. Define caminhos e variáveis
#--------------------------------------------------
$developmentRoot = Split-Path -Parent $PSScriptRoot

$repoPath = Join-Path $developmentRoot "Projetos\$ProjectName"
$worktreePath = Join-Path $developmentRoot "Worktrees\$ProjectName\agents\$Agent"

#--------------------------------------------------
# 2. Função auxiliar para executar comandos Git
#--------------------------------------------------
function Invoke-Git {
    param(
        [string]$Path,
        [string[]]$Arguments,
        [switch]$AllowFailure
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

    if ($exitCode -ne 0 -and -not $AllowFailure) {
        throw "Comando Git falhou: git $($Arguments -join ' ')`n$stderr"
    }

    return @{
        Output = $output
        ExitCode = $exitCode
        ErrorOutput = $stderr
    }
}

Write-Host "=== Agent Worktree Removal ===" -ForegroundColor Cyan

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
    throw "O caminho informado nao parece ser um repositorio Git: $repoPath"
}

if (-not (Test-Path $worktreePath)) {
    throw "Diretorio do Worktree nao encontrado: $worktreePath"
}

#--------------------------------------------------
# 4. Listagem de Worktrees e identificacao do alvo
#--------------------------------------------------
$result = Invoke-Git -Path $repoPath -Arguments @(
    "worktree", "list", "--porcelain"
)

#--------------------------------------------------
# 5. Processamento da lista de Worktrees
#--------------------------------------------------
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
        }
    }
    elseif ($line -match '^branch (.+)$' -and $null -ne $currentWorktree) {
        $currentWorktree.Branch = $Matches[1]
    }
}

if ($null -ne $currentWorktree) {
    $worktrees += $currentWorktree
}

#--------------------------------------------------
# 6. Identificacao do Worktree alvo
#--------------------------------------------------

# Localiza o Worktree correspondente ao agente
$targetPath = [System.IO.Path]::GetFullPath($worktreePath)

$targetWorktree = $worktrees | Where-Object {
    [System.IO.Path]::GetFullPath($_.Path) -eq $targetPath
} | Select-Object -First 1

if ($null -eq $targetWorktree) {
    throw "O diretorio existe, mas nao esta registrado como Worktree neste repositorio."
}

# Identifica a branch associada
$branchName = $null

if ($targetWorktree.Branch) {
    $branchName = $targetWorktree.Branch -replace '^refs/heads/', ''
}

Write-Host ""
Write-Host "Projeto: $ProjectName"
Write-Host "Agente: $Agent"
Write-Host "Worktree: $worktreePath"
Write-Host "Branch: $(if ($branchName) { $branchName } else { 'Detached HEAD' })"
Write-Host ""

#--------------------------------------------------
# 7. Remocao do Worktree e da Branch (se aplicavel)
#--------------------------------------------------
Write-Host "Removendo Worktree..." -ForegroundColor Yellow

Invoke-Git -Path $repoPath -Arguments @(
    "worktree", "remove", $worktreePath
) | Out-Null

Write-Host "Worktree removido com sucesso." -ForegroundColor Green

# Tenta remover a branch sem forcar a exclusao
if ($branchName) {
    Write-Host "Removendo branch..." -ForegroundColor Yellow

    $branchResult = Invoke-Git -Path $repoPath -Arguments @(
        "branch", "-d", $branchName
    ) -AllowFailure

    if ($branchResult.ExitCode -eq 0) {
        Write-Host "Branch removida: $branchName" -ForegroundColor Green
    }
    else {
        Write-Warning "O Worktree foi removido, mas a branch foi preservada."
        Write-Warning "Motivo: $($branchResult.ErrorOutput)"
        Write-Host "Branch preservada: $branchName"
    }
}

#--------------------------------------------------
# 8. Finalizacao
#--------------------------------------------------
Write-Host ""
Write-Host "=== Remocao finalizada ===" -ForegroundColor Green
Write-Host ""
Write-Host "Worktrees registrados:"

Invoke-Git -Path $repoPath -Arguments @(
    "worktree", "list"
) | ForEach-Object {
    $_.Output
}

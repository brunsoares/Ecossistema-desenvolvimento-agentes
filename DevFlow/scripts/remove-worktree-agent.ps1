# ------------------------------------------------------------
# Remove uma Worktree vinculada a um agente e tarefa específicos.
#
# Estrutura:
#   Worktrees/<Projeto>/agent/<agente>/<tarefa>
#
# Branch:
#   agent/<agente>/<tarefa>
#
# Pode ser executado manualmente (Human) ou pelo DevFlow (Json).
# ------------------------------------------------------------
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Medium')]
param(
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[a-zA-Z0-9._-]+$')]
    [string]$ProjectName,

    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[a-zA-Z0-9._-]+$')]
    [string]$Agent,

    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[a-zA-Z0-9._-]+$')]
    [string]$Task,

    [ValidateSet('Human', 'Json')]
    [string]$OutputFormat = 'Human'
)

$ErrorActionPreference = 'Stop'
$Agent = $Agent.ToLowerInvariant()

# -----------------------------------------------------------------------------
# Define caminhos e variáveis
# -----------------------------------------------------------------------------
$developmentRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$repoPath = Join-Path $developmentRoot "Projetos\$ProjectName"
$worktreePath = Join-Path $developmentRoot "Worktrees\$ProjectName\agent\$Agent\$Task"
$expectedBranch = "agent/$Agent/$Task"

# -----------------------------------------------------------------------------
# Função auxiliar para executar comandos Git com tratamento de erros
# -----------------------------------------------------------------------------
function Invoke-Git {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string[]]$Arguments,
        [switch]$AllowFailure
    )

    $stderrFile = [System.IO.Path]::GetTempFileName()
    $previousPreference = $ErrorActionPreference

    try {
        $ErrorActionPreference = 'Continue'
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

    [pscustomobject]@{
        Output = @($output)
        ExitCode = $exitCode
        ErrorOutput = [string]$stderr
    }
}

# -----------------------------------------------------------------------------
# Função auxiliar para exibir resultados no formato desejado (Human ou Json)
# -----------------------------------------------------------------------------
function Write-Result {
    param([Parameter(Mandatory = $true)][object]$Result)

    if ($OutputFormat -eq 'Json') {
        $Result | ConvertTo-Json -Depth 8 -Compress
        return
    }

    if ($Result.simulated) {
        Write-Host "`n=== Simulação concluída: nenhuma Worktree foi removida ===" -ForegroundColor Yellow
    }
    elseif ($Result.success) {
        Write-Host "`n=== Remoção finalizada ===" -ForegroundColor Green
    }
    else {
        Write-Host "`n=== Falha ao remover Worktree ===" -ForegroundColor Red
        Write-Host $Result.error -ForegroundColor Red
        return
    }

    Write-Host "Projeto:       $($Result.project)"
    Write-Host "Agente:        $($Result.agent)"
    Write-Host "Tarefa:        $($Result.task)"
    Write-Host "Branch:        $($Result.branch)"
    Write-Host "Diretório:     $($Result.worktreePath)"
    if ($Result.branchRemoved -eq $true) {
        Write-Host 'Branch removida.' -ForegroundColor Green
    }
    elseif ($Result.branchRemoved -eq $false) {
        Write-Host 'Branch preservada (não foi possível excluí-la com segurança).' -ForegroundColor Yellow
        if ($Result.branchRemovalError) { Write-Host $Result.branchRemovalError -ForegroundColor Yellow }
    }
}

# -----------------------------------------------------------------------------
# Execução principal
# -----------------------------------------------------------------------------
$result = [ordered]@{
    success = $false
    simulated = [bool]$WhatIfPreference
    project = $ProjectName
    agent = $Agent
    task = $Task
    branch = $expectedBranch
    worktreePath = $worktreePath
    branchRemoved = $null
    branchRemovalError = $null
    error = $null
}

try {
    # Validações iniciais
    if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
        throw 'Git não encontrado no PATH.'
    }
    if (-not (Test-Path -LiteralPath $repoPath -PathType Container)) {
        throw "Repositório não encontrado: $repoPath"
    }
    if (-not (Test-Path -LiteralPath (Join-Path $repoPath '.git'))) {
        throw "O caminho informado não parece ser um repositório Git: $repoPath"
    }
    if (-not (Test-Path -LiteralPath $worktreePath -PathType Container)) {
        throw "Diretório da Worktree não encontrado: $worktreePath"
    }

    $listResult = Invoke-Git -Path $repoPath -Arguments @('worktree', 'list', '--porcelain')
    $worktrees = @()
    $current = $null

    foreach ($line in $listResult.Output) {
        if ($line -match '^worktree (.+)$') {
            if ($null -ne $current) { $worktrees += [pscustomobject]$current }
            $current = @{ Path = $Matches[1]; Branch = $null }
        }
        elseif ($line -match '^branch (.+)$' -and $null -ne $current) {
            $current.Branch = $Matches[1] -replace '^refs/heads/', ''
        }
    }
    if ($null -ne $current) { $worktrees += [pscustomobject]$current }

    $targetFullPath = [System.IO.Path]::GetFullPath($worktreePath).TrimEnd('\', '/')
    $target = $worktrees | Where-Object {
        [System.IO.Path]::GetFullPath($_.Path).TrimEnd('\', '/') -eq $targetFullPath
    } | Select-Object -First 1

    if ($null -eq $target) {
        throw 'O diretório existe, mas não esta registrado como Worktree neste repositório.'
    }

    $result.branch = if ($target.Branch) { $target.Branch } else { 'Detached HEAD' }

    # Bloqueia qualquer alteração rastreada ou não rastreada. Nada é descartado.
    $status = Invoke-Git -Path $worktreePath -Arguments @('status', '--porcelain', '--untracked-files=all')
    if (@($status.Output | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }).Count -gt 0) {
        throw 'A Worktree possui alterações pendentes (incluindo arquivos não rastreados). Faça commit ou stash e tente novamente. Nenhum arquivo foi removido.'
    }

    $description = "Remover Worktree $($result.branch)"
    # Remove a Worktree e, se possível, a branch associada
    if ($PSCmdlet.ShouldProcess($worktreePath, $description)) {
        Invoke-Git -Path $repoPath -Arguments @('worktree', 'remove', $worktreePath) | Out-Null

        if ($target.Branch) {
            $branchResult = Invoke-Git -Path $repoPath -Arguments @('branch', '-d', $target.Branch) -AllowFailure
            if ($branchResult.ExitCode -eq 0) {
                $result.branchRemoved = $true
            }
            else {
                $result.branchRemoved = $false
                $result.branchRemovalError = $branchResult.ErrorOutput.Trim()
            }
        }

        $result.success = $true
        $result.simulated = $false
    }
}
catch {
    $result.error = $_.Exception.Message
}

Write-Result -Result ([pscustomobject]$result)

if (-not $result.success -and -not $result.simulated) {
    exit 1
}
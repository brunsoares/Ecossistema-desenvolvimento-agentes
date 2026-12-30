# ------------------------------------------------------------
# Busca informações sobre as Worktrees de um projeto, filtrando por agente e tarefa.
#
# Pode ser executado manualmente (Human) ou pelo DevFlow (Json).
# ------------------------------------------------------------
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[a-zA-Z0-9._-]+$')]
    [string]$ProjectName,

    [ValidatePattern('^[a-zA-Z0-9._-]+$')]
    [string]$Agent,

    [ValidatePattern('^[a-zA-Z0-9._-]+$')]
    [string]$Task,

    [ValidateSet('Human', 'Json')]
    [string]$OutputFormat = 'Human'
)

$ErrorActionPreference = 'Stop'

# -----------------------------------------------------------------------------
# Define caminhos e variáveis
# -----------------------------------------------------------------------------
$developmentRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$repoPath = Join-Path $developmentRoot "Projetos\$ProjectName"
$worktreesRoot = Join-Path $developmentRoot "Worktrees\$ProjectName\agent"

# -----------------------------------------------------------------------------
# Função auxiliar para executar comandos Git com tratamento de erros
# -----------------------------------------------------------------------------
function Invoke-Git {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path,

        [Parameter(Mandatory = $true)]
        [string[]]$Arguments
    )

    $stderrFile = [System.IO.Path]::GetTempFileName()
    $previousPreference = $ErrorActionPreference

    try {
        $ErrorActionPreference = 'Continue'
        $output = @(& git -C $Path @Arguments 2> $stderrFile)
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

    return $output
}

# -----------------------------------------------------------------------------
# Função auxiliar para normalizar caminhos
# -----------------------------------------------------------------------------
function Get-NormalizedPath {
    param([string]$Path)

    return [System.IO.Path]::GetFullPath($Path).TrimEnd('\', '/')
}

# -----------------------------------------------------------------------------
# Função auxiliar para exibir resultados no formato desejado (Human ou Json)
# -----------------------------------------------------------------------------
function Write-OutputResult {
    param(
        [object[]]$Items,
        [string]$ErrorMessage
    )

    if ($OutputFormat -eq 'Json') {
        if ($ErrorMessage) {
            [PSCustomObject]@{
                success = $false
                project = $ProjectName
                error = $ErrorMessage
                worktrees = @()
            } | ConvertTo-Json -Depth 8 -Compress
        }
        else {
            [PSCustomObject]@{
                success = $true
                project = $ProjectName
                count = @($Items).Count
                worktrees = @($Items)
            } | ConvertTo-Json -Depth 8 -Compress
        }
        return
    }

    if ($ErrorMessage) {
        Write-Host "`n=== Falha ao consultar Worktrees ===" -ForegroundColor Red
        Write-Host $ErrorMessage -ForegroundColor Red
        return
    }

    Write-Host "`n=== Agent Worktrees ===" -ForegroundColor Cyan
    Write-Host "Projeto: $ProjectName" -ForegroundColor Cyan
    Write-Host "Worktrees encontradas: $(@($Items).Count)"

    if (@($Items).Count -eq 0) {
        Write-Host "Nenhuma Worktree corresponde aos filtros informados."
        return
    }

    @($Items) |
        Select-Object Projeto, Agente, Tarefa, Branch, Estado, Alteracoes, Bloqueada, Diretorio |
        Format-Table -AutoSize -Wrap

    Write-Host "`n=== Consulta finalizada ===" -ForegroundColor Green
}

# -----------------------------------------------------------------------------
# Início do processamento principal
# -----------------------------------------------------------------------------
try {
    # Validações iniciais
    if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
        throw 'Git nao encontrado no PATH.'
    }

    if (-not (Test-Path -LiteralPath $repoPath -PathType Container)) {
        throw "Repositorio nao encontrado: $repoPath"
    }

    if (-not (Test-Path -LiteralPath (Join-Path $repoPath '.git'))) {
        throw "O caminho informado nao parece ser um repositorio Git: $repoPath"
    }

    $mainPath = Get-NormalizedPath $repoPath
    $rawWorktrees = Invoke-Git -Path $repoPath -Arguments @('worktree', 'list', '--porcelain')

    # Interpreta a saida de git worktree list
    $worktrees = [System.Collections.Generic.List[object]]::new()
    $currentWorktree = $null

    foreach ($line in $rawWorktrees) {
        if ([string]::IsNullOrWhiteSpace($line)) {
            if ($null -ne $currentWorktree) {
                $worktrees.Add($currentWorktree)
                $currentWorktree = $null
            }
            continue
        }

        if ($line -match '^worktree (.+)$') {
            if ($null -ne $currentWorktree) {
                $worktrees.Add($currentWorktree)
            }

            $currentWorktree = [ordered]@{
                Path = $Matches[1]
                Branch = $null
                Commit = $null
                Locked = $false
                Prunable = $false
            }
        }
        elseif ($null -ne $currentWorktree -and $line -match '^branch (.+)$') {
            $currentWorktree.Branch = $Matches[1] -replace '^refs/heads/', ''
        }
        elseif ($null -ne $currentWorktree -and $line -match '^HEAD (.+)$') {
            $currentWorktree.Commit = $Matches[1]
        }
        elseif ($null -ne $currentWorktree -and $line -eq 'locked') {
            $currentWorktree.Locked = $true
        }
        elseif ($null -ne $currentWorktree -and $line -match '^prunable(?: .*)?$') {
            $currentWorktree.Prunable = $true
        }
    }

    if ($null -ne $currentWorktree) {
        $worktrees.Add($currentWorktree)
    }

    # Monta relatorio com identificacao do agente e da tarefa
    $report = foreach ($worktree in $worktrees) {
        $currentPath = Get-NormalizedPath $worktree.Path
        $isMain = $currentPath.Equals($mainPath, [System.StringComparison]::OrdinalIgnoreCase)
        $directoryExists = Test-Path -LiteralPath $currentPath -PathType Container

        $agentName = $null
        $taskName = $null

        if ($worktree.Branch -match '^agent/([^/]+)/([^/]+)$') {
            $agentName = $Matches[1].ToLowerInvariant()
            $taskName = $Matches[2]
        }
        elseif (-not $isMain -and $currentPath -match '[\\/]agent[\\/]([^\\/]+)[\\/]([^\\/]+)$') {
            $agentName = $Matches[1].ToLowerInvariant()
            $taskName = $Matches[2]
        }

        if ($isMain) {
            $agentLabel = 'Principal'
            $taskLabel = '-'
        }
        else {
            $agentLabel = if ($agentName) { $agentName } else { 'Desconhecido' }
            $taskLabel = if ($taskName) { $taskName } else { '-' }
        }

        if (-not $directoryExists) {
            $status = if ($worktree.Prunable) { 'Removivel (diretorio ausente)' } else { 'Diretorio ausente' }
            $pendingChanges = $null
        }
        else {
            $statusOutput = Invoke-Git -Path $currentPath -Arguments @('status', '--porcelain', '--untracked-files=all')
            $changes = @($statusOutput | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
            $pendingChanges = $changes.Count
            $status = if ($pendingChanges -eq 0) { 'Limpo' } else { 'Alteracoes pendentes' }
        }

        [PSCustomObject]@{
            Projeto = $ProjectName
            Agente = $agentLabel
            Tarefa = $taskLabel
            Branch = if ($worktree.Branch) { $worktree.Branch } else { 'Detached HEAD' }
            Commit = $worktree.Commit
            Estado = $status
            Alteracoes = $pendingChanges
            Bloqueada = [bool]$worktree.Locked
            DiretorioAusente = (-not $directoryExists)
            Principal = $isMain
            Diretorio = $currentPath
        }
    }

    # Filtros opcionais
    if ($PSBoundParameters.ContainsKey('Agent')) {
        $normalizedAgent = $Agent.ToLowerInvariant()
        $report = @($report | Where-Object { $_.Agente -eq $normalizedAgent })
    }

    if ($PSBoundParameters.ContainsKey('Task')) {
        $report = @($report | Where-Object { $_.Tarefa -eq $Task })
    }

    Write-OutputResult -Items @($report)
}
catch {
    Write-OutputResult -Items @() -ErrorMessage $_.Exception.Message
    if ($OutputFormat -eq 'Human') {
        exit 1
    }
}

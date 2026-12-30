# ------------------------------------------------------------
# Cria uma Worktree isolada para um agente e uma tarefa.
#
# Estrutura:
#   Worktrees/<Projeto>/agent/<agente>/<tarefa>
#
# Branch:
#   agent/<agente>/<tarefa>
#
# Pode ser executado manualmente (Human) ou pelo DevFlow (Json).
# ------------------------------------------------------------

[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[a-zA-Z0-9._-]+$')]
    [string]$ProjectName,

    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[a-zA-Z0-9._-]+$')]
    [string]$Agent,

    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[a-zA-Z0-9_-]+$')]
    [string]$Task,

    [Parameter(Mandatory = $false)]
    [string]$BaseBranch,

    [Parameter(Mandatory = $false)]
    [ValidateSet('Human', 'Json')]
    [string]$OutputFormat = 'Human'
)

$ErrorActionPreference = 'Stop'
$worktreeCreated = $false
$worktreePath = $null
$branchName = $null
$repositoryPath = $null
$resolvedBaseBranch = $null

# ------------------------------------------------------------
# Função para exibir resultados no formato desejado (Human ou Json)
# ------------------------------------------------------------
function Write-Result {
    param(
        [Parameter(Mandatory = $true)]
        [object]$Result
    )

    if ($OutputFormat -eq 'Json') {
        $Result | ConvertTo-Json -Depth 8 -Compress
        return
    }

    if ($Result.simulated) {
        Write-Host "`n=== Simulação concluída: nenhuma Worktree foi criada ===" -ForegroundColor Yellow
        Write-Host "Projeto:       $($Result.project)"
        Write-Host "Agente:        $($Result.agent)"
        Write-Host "Tarefa:        $($Result.task)"
        Write-Host "Branch:        $($Result.branch)"
        Write-Host "Branch base:   $($Result.baseBranch)"
        Write-Host "Diretório:     $($Result.worktreePath)"
        return
    }

    if ($Result.success) {
        Write-Host "`n=== Worktree criada com sucesso ===" -ForegroundColor Green
        Write-Host "Projeto:       $($Result.project)"
        Write-Host "Agente:        $($Result.agent)"
        Write-Host "Tarefa:        $($Result.task)"
        Write-Host "Branch:        $($Result.branch)"
        Write-Host "Branch base:   $($Result.baseBranch)"
        Write-Host "Diretório:     $($Result.worktreePath)"
        Write-Host "Identidade:    $($Result.gitIdentity.name) <$($Result.gitIdentity.email)>"
    }
    else {
        Write-Host "`n=== Falha ao criar Worktree ===" -ForegroundColor Red
        Write-Host $Result.error -ForegroundColor Red

        if ($Result.rollbackAttempted) {
            Write-Host "Rollback: $($Result.rollbackStatus)"
        }
    }
}

#------------------------------------------------------------
# Função auxiliar para executar comandos Git
#------------------------------------------------------------
function Invoke-Git {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path,

        [Parameter(Mandatory = $true)]
        [string[]]$Arguments,

        [switch]$AllowFailure
    )

    if (-not (Test-Path $Path -PathType Container)) {
        throw "Diretório Git não encontrado: $Path"
    }

    $previousPreference = $ErrorActionPreference

    # Captura a saída de erro do Git para exibir detalhes em caso de falha.
    try {
        $ErrorActionPreference = 'Continue'
        $output = & git -C $Path @Arguments 2>&1
        $exitCode = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $previousPreference
    }

    if ($exitCode -ne 0 -and -not $AllowFailure) {
        $details = ($output | ForEach-Object { "$_" }) -join [Environment]::NewLine
        throw "Comando Git falhou (exit code $exitCode): git $($Arguments -join ' ')`n$details"
    }

    [PSCustomObject]@{
        Output   = @($output)
        ExitCode = $exitCode
    }
}

#------------------------------------------------------------
# Função auxiliar para obter saída de texto do Git
#------------------------------------------------------------
function Get-GitText {
    param(
        [string]$Path,
        [string[]]$Arguments
    )

    $result = Invoke-Git -Path $Path -Arguments $Arguments
    return (($result.Output | ForEach-Object { "$_" }) -join "`n").Trim()
}

#------------------------------------------------------------
# Função auxiliar para remover diretórios vazios recursivamente até um ponto de parada
#------------------------------------------------------------
function Remove-EmptyParentDirectories {
    param(
        [string]$Path,
        [string]$StopAt
    )

    $current = Split-Path -Parent $Path
    $stop = [System.IO.Path]::GetFullPath($StopAt).TrimEnd('\', '/')

    while ($current) {
        $currentFull = [System.IO.Path]::GetFullPath($current).TrimEnd('\', '/')

        if ([string]::Equals(
            $currentFull,
            $stop,
            [System.StringComparison]::OrdinalIgnoreCase
        )) {
            break
        }

        if (-not (Test-Path $currentFull -PathType Container)) {
            break
        }

        $children = @(Get-ChildItem -LiteralPath $currentFull -Force)
        if ($children.Count -gt 0) {
            break
        }

        Remove-Item -LiteralPath $currentFull -Force
        $current = Split-Path -Parent $currentFull
    }
}

#------------------------------------------------------------
# Execução principal do script
# Cria uma Worktree isolada para um agente e uma tarefa, configurando identidade Git específica.
#------------------------------------------------------------
try {
    # Define caminhos e variáveis
    $developmentRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
    $repositoryPath = Join-Path $developmentRoot "Projetos\$ProjectName"

    $agentKey = $Agent.ToLowerInvariant()
    $agentDisplayName = 'Agent ' + (Get-Culture).TextInfo.ToTitleCase($agentKey)
    $agentEmail = "agent-$agentKey@agents.local"

    $worktreePath = Join-Path $developmentRoot "Worktrees\$ProjectName\agent\$agentKey\$Task"
    $branchName = "agent/$agentKey/$Task"

    # Validações iniciais
    if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
        throw 'Git não encontrado no PATH.'
    }

    if (-not (Test-Path $repositoryPath -PathType Container)) {
        throw "Diretório do repositório não encontrado: $repositoryPath"
    }

    $repoRoot = Get-GitText -Path $repositoryPath -Arguments @('rev-parse', '--show-toplevel')
    $repoRoot = [System.IO.Path]::GetFullPath($repoRoot).TrimEnd('\', '/')
    $expectedRoot = [System.IO.Path]::GetFullPath($repositoryPath).TrimEnd('\', '/')

    if (-not [string]::Equals(
        $repoRoot,
        $expectedRoot,
        [System.StringComparison]::OrdinalIgnoreCase
    )) {
        throw "O diretório especificado não e a raiz do repositório Git: $repositoryPath"
    }

    # Resolve a branch base. Se não for fornecida, tenta determinar a branch padrao do remoto.
    if ([string]::IsNullOrWhiteSpace($BaseBranch)) {
        $remoteHead = Invoke-Git -Path $repositoryPath -Arguments @(
            'symbolic-ref', '--quiet', '--short', 'refs/remotes/origin/HEAD'
        ) -AllowFailure

        if ($remoteHead.ExitCode -eq 0 -and $remoteHead.Output.Count -gt 0) {
            $resolvedBaseBranch = ([string]$remoteHead.Output[0]).Trim() -replace '^origin/', ''
        }
        else {
            $resolvedBaseBranch = Get-GitText -Path $repositoryPath -Arguments @(
                'branch', '--show-current'
            )
        }

        if ([string]::IsNullOrWhiteSpace($resolvedBaseBranch)) {
            throw 'Não foi possível identificar a branch base. Informe -BaseBranch explicitamente.'
        }
    }
    else {
        $resolvedBaseBranch = $BaseBranch.Trim()
    }

    $null = Invoke-Git -Path $repositoryPath -Arguments @(
        'rev-parse', '--verify', "$resolvedBaseBranch^{commit}"
    )

    # Habilita configuração específica por Worktree, se ainda não estiver habilitada.
    $worktreeConfig = Invoke-Git -Path $repositoryPath -Arguments @(
        'config', '--local', '--get', 'extensions.worktreeConfig'
    ) -AllowFailure

    $configValue = if ($worktreeConfig.Output.Count -gt 0) {
        ([string]$worktreeConfig.Output[0]).Trim()
    } else {
        ''
    }

    if ($worktreeConfig.ExitCode -ne 0 -or $configValue -ne 'true') {
        $null = Invoke-Git -Path $repositoryPath -Arguments @(
            'config', '--local', 'extensions.worktreeConfig', 'true'
        )
    }

    # Validaçoes de pré-existência de Worktree e branch
    if (Test-Path -LiteralPath $worktreePath) {
        throw "Diretório da Worktree já existe: $worktreePath"
    }

    $branchCheck = Invoke-Git -Path $repositoryPath -Arguments @(
        'show-ref', '--verify', '--quiet', "refs/heads/$branchName"
    ) -AllowFailure

    if ($branchCheck.ExitCode -eq 0) {
        throw "A branch '$branchName' já existe no repositório."
    }

    if ($branchCheck.ExitCode -ne 1) {
        throw "Erro ao verificar a existencia da branch '$branchName'. Exit code: $($branchCheck.ExitCode)"
    }

    $branchValidation = Invoke-Git -Path $repositoryPath -Arguments @(
        'check-ref-format', '--branch', $branchName
    ) -AllowFailure

    if ($branchValidation.ExitCode -ne 0) {
        throw "Nome de branch inválido: $branchName"
    }

    # Criação da Worktree e configuração da identidade Git
    if ($PSCmdlet.ShouldProcess($worktreePath, "Criar Worktree na branch $branchName")) {
        $worktreeParent = Split-Path -Parent $worktreePath
        New-Item -ItemType Directory -Force -Path $worktreeParent | Out-Null

        $null = Invoke-Git -Path $repositoryPath -Arguments @(
            'worktree', 'add', '-b', $branchName, $worktreePath, $resolvedBaseBranch
        )
        $worktreeCreated = $true

        $null = Invoke-Git -Path $worktreePath -Arguments @(
            'config', '--worktree', 'user.name', $agentDisplayName
        )

        $null = Invoke-Git -Path $worktreePath -Arguments @(
            'config', '--worktree', 'user.email', $agentEmail
        )

        $configuredName = Get-GitText -Path $worktreePath -Arguments @(
            'config', '--worktree', 'user.name'
        )
        $configuredEmail = Get-GitText -Path $worktreePath -Arguments @(
            'config', '--worktree', 'user.email'
        )
        $currentBranch = Get-GitText -Path $worktreePath -Arguments @(
            'branch', '--show-current'
        )

        if ($configuredName -ne $agentDisplayName -or
            $configuredEmail -ne $agentEmail -or
            $currentBranch -ne $branchName) {
            throw "Validação final da Worktree falhou. Nome='$configuredName'; Email='$configuredEmail'; Branch='$currentBranch'."
        }

        $result = [PSCustomObject]@{
            success      = $true
            operation    = 'create-worktree'
            project      = $ProjectName
            task         = $Task
            agent        = $agentKey
            branch       = $currentBranch
            baseBranch   = $resolvedBaseBranch
            worktreePath = $worktreePath
            gitIdentity  = [PSCustomObject]@{
                name  = $configuredName
                email = $configuredEmail
            }
            createdAt    = (Get-Date).ToString('o')
        }

        if ($OutputFormat -eq 'Human') {
            Write-Host "`nWorktrees registradas no repositório:" -ForegroundColor Cyan
            & git -C $repositoryPath worktree list
        }

        Write-Result -Result $result
    }
    else {
        $result = [PSCustomObject]@{
            success      = $true
            operation    = 'create-worktree'
            simulated    = $true
            project      = $ProjectName
            task         = $Task
            agent        = $agentKey
            branch       = $branchName
            baseBranch   = $resolvedBaseBranch
            worktreePath = $worktreePath
        }

        Write-Result -Result $result
    }
}
# Trata exceções e realiza rollback se necessário
catch {
    $errorMessage = $_.Exception.Message
    $rollbackAttempted = $false
    $rollbackStatus = 'NotRequired'

    # O rollback só atua sobre recursos criados nesta execução.
    # Nunca remove uma Worktree ou branch preexistente.
    if ($worktreeCreated -and $repositoryPath -and $worktreePath) {
        $rollbackAttempted = $true
        $rollbackErrors = [System.Collections.Generic.List[string]]::new()

        try {
            if (Test-Path -LiteralPath $worktreePath -PathType Container) {
                $removeResult = Invoke-Git -Path $repositoryPath -Arguments @(
                    'worktree', 'remove', $worktreePath
                ) -AllowFailure

                if ($removeResult.ExitCode -ne 0) {
                    $details = ($removeResult.Output | ForEach-Object { "$_" }) -join "`n"
                    $rollbackErrors.Add("Falha ao remover Worktree: $details")
                }
            }
        }
        catch {
            $rollbackErrors.Add("Falha ao remover Worktree: $($_.Exception.Message)")
        }

        if ($branchName) {
            try {
                $branchRemove = Invoke-Git -Path $repositoryPath -Arguments @(
                    'branch', '-d', $branchName
                ) -AllowFailure

                if ($branchRemove.ExitCode -ne 0) {
                    $details = ($branchRemove.Output | ForEach-Object { "$_" }) -join "`n"
                    $rollbackErrors.Add("Falha ao remover branch: $details")
                }
            }
            catch {
                $rollbackErrors.Add("Falha ao remover branch: $($_.Exception.Message)")
            }
        }

        if ($rollbackErrors.Count -eq 0) {
            $rollbackStatus = 'Completed'
            try {
                $worktreesRoot = Join-Path $developmentRoot "Worktrees\$ProjectName"
                Remove-EmptyParentDirectories -Path $worktreePath -StopAt $worktreesRoot
            }
            catch {
                # A limpeza de diretórios vazios e complementar
            }
        }
        else {
            $rollbackStatus = 'PartialFailure'
            $errorMessage += ' | Rollback: ' + ($rollbackErrors -join ' | ')
        }
    }

    $failure = [PSCustomObject]@{
        success           = $false
        operation         = 'create-worktree'
        project           = $ProjectName
        task              = $Task
        agent             = if ($Agent) { $Agent.ToLowerInvariant() } else { $null }
        branch            = $branchName
        baseBranch        = $resolvedBaseBranch
        worktreePath      = $worktreePath
        error             = $errorMessage
        rollbackAttempted = $rollbackAttempted
        rollbackStatus    = $rollbackStatus
        timestamp         = (Get-Date).ToString('o')
    }

    Write-Result -Result $failure
    exit 1
}
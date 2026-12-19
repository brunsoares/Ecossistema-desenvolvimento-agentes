
# ------------------------------------------------
# Script para criar um novo worktree para um agente específico em um projeto Git.
# ------------------------------------------------
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[a-zA-Z0-9._-]+$')]
    [string]$ProjectName,

    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[a-zA-Z0-9_-]+$')]
    [string]$Agent,

    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[a-zA-Z0-9_-]+$')]
    [string]$Task,

    [Parameter(Mandatory = $false)]
    [string]$BaseBranch = "master"
)

$ErrorActionPreference = "Stop"

# --------------------------------------------------
# 1. Define caminhos e variáveis
# --------------------------------------------------

$developmentRoot = Split-Path -Parent $PSScriptRoot

$repositoryPath = Join-Path $developmentRoot "Projetos\$ProjectName"

$worktreePath = Join-Path $developmentRoot "Worktrees\$ProjectName\agents\$Agent"

$branchName = "agent/$Agent/$Task"

$agentDisplayName = "Agent " + (
    (Get-Culture).TextInfo.ToTitleCase($Agent.ToLower())
)

$agentEmail = "agent-$($Agent.ToLower())@agents.local"

# --------------------------------------------------
# 2. Função auxiliar para executar comandos Git
# --------------------------------------------------

function Invoke-Git {
    param(
        [string]$Path,
        [string[]]$Arguments,
        [switch]$AllowFailure
    )

    # Preserva a preferência de erros do PowerShell
    $previousPreference = $ErrorActionPreference

    try {
        # Evita que mensagens stderr de executáveis nativos
        # interrompam operações Git bem-sucedidas.
        $ErrorActionPreference = "Continue"

        $output = & git -C $Path @Arguments 2>&1
        $exitCode = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $previousPreference
    }

    if ($exitCode -ne 0 -and -not $AllowFailure) {
        throw "Comando Git falhou: git $($Arguments -join ' ')`n$($output -join "`n")"
    }

    return @{
        Output = $output
        ExitCode = $exitCode
    }
}

# --------------------------------------------------
# 3. Validação inicial
# --------------------------------------------------

Write-Host "`n=== Agent Worktree Setup ===" -ForegroundColor Cyan

if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    throw "Git nao encontrado no PATH."
}

if (-not (Test-Path $repositoryPath -PathType Container)) {
    throw "Diretorio do repositorio nao encontrado: $repositoryPath"
}

$repoRoot = (Invoke-Git $repositoryPath @("rev-parse", "--show-toplevel")).Output |
    Select-Object -First 1

$repoRoot = [System.IO.Path]::GetFullPath([string]$repoRoot).TrimEnd('\')

$expectedRoot = [System.IO.Path]::GetFullPath($repositoryPath).TrimEnd('\')

if (-not [string]::Equals(
    $repoRoot,
    $expectedRoot,
    [System.StringComparison]::OrdinalIgnoreCase
)) {
    throw "O diretorio especificado nao e a raiz do repositorio Git: $repositoryPath"
}

# Valida e ativa a configuração de worktrees, se necessário no repositório principal
Write-Host "`nVerificando configuracao de Worktrees..." -ForegroundColor Yellow

$worktreeConfig = Invoke-Git $repositoryPath @(
    "config",
    "--local",
    "--get",
    "extensions.worktreeConfig"
) -AllowFailure

$configValue = $worktreeConfig.Output |
    Select-Object -First 1

if ($worktreeConfig.ExitCode -ne 0 -or $configValue -ne "true") {

    Write-Host "Habilitando configuracao de Worktrees..." -ForegroundColor Yellow

    $null = Invoke-Git $repositoryPath @(
        "config",
        "--local",
        "extensions.worktreeConfig",
        "true"
    )
    
    Write-Host "Configuracao atualizada com sucesso." -ForegroundColor Green
}
else {
    Write-Host "Configuracao de Worktrees ja esta habilitada." -ForegroundColor Green
}


$null = Invoke-Git $repositoryPath @(
    "rev-parse",
    "--verify",
    "$BaseBranch^{commit}"
)

if (Test-Path $worktreePath) {
    throw "Diretorio do worktree ja existe: $worktreePath"
}

$branchCheck = Invoke-Git $repositoryPath @(
    "show-ref",
    "--verify",
    "--quiet",
    "refs/heads/$branchName"
) -AllowFailure

if ($branchCheck.ExitCode -eq 0) {
    throw "Branch '$branchName' ja existe no repositório. Escolha outro nome de branch ou remova a existente."
}

if ($branchCheck.ExitCode -ne 1) {
    throw "Erro ao verificar a existencia da branch '$branchName'. Codigo de saida: $($branchCheck.ExitCode)"
}

$branchValidation = Invoke-Git $repositoryPath @(
    "check-ref-format",
    "--branch",
    $branchName
) -AllowFailure

if ($branchValidation.ExitCode -ne 0) {
    throw "Nome de branch invalido: $branchName"
}

# --------------------------------------------------
# 4. Criar worktree
# --------------------------------------------------

Write-Host "`nCriando Worktree..." -ForegroundColor Yellow

$worktreeParent = Split-Path -Parent $worktreePath

New-Item -ItemType Directory -Force -Path $worktreeParent |
    Out-Null

$null = Invoke-Git $repositoryPath @(
    "worktree",
    "add",
    "-b",
    $branchName,
    $worktreePath,
    $BaseBranch
)

# --------------------------------------------------
# 5. Configurar identidade do agente
# --------------------------------------------------

Write-Host "Configurando identidade do agente..." -ForegroundColor Yellow

$null = Invoke-Git $worktreePath @(
    "config",
    "--worktree",
    "user.name",
    $agentDisplayName
)

$null = Invoke-Git $worktreePath @(
    "config",
    "--worktree",
    "user.email",
    $agentEmail
)

# --------------------------------------------------
# 6. Validar configuração final
# --------------------------------------------------

$configuredName = (Invoke-Git $worktreePath @(
    "config", "user.name"
)).Output | Select-Object -First 1

$configuredEmail = (Invoke-Git $worktreePath @(
    "config", "user.email"
)).Output | Select-Object -First 1

$currentBranch = (Invoke-Git $worktreePath @(
    "branch", "--show-current"
)).Output | Select-Object -First 1

if ($configuredName -ne $agentDisplayName -or
    $configuredEmail -ne $agentEmail -or
    $currentBranch -ne $branchName) {

    throw "Falha na configuracao do worktree. Verifique os detalhes abaixo:
    Nome configurado: $configuredName
    Email configurado: $configuredEmail
    Branch atual: $currentBranch"
}

# --------------------------------------------------
# 7. Exibir informações finais
# --------------------------------------------------

Write-Host "`n=== Worktree criado com sucesso ===" -ForegroundColor Green

Write-Host "Projeto:       $ProjectName"
Write-Host "Agent:         $agentDisplayName"
Write-Host "Branch:        $currentBranch"
Write-Host "Email:         $configuredEmail"
Write-Host "Diretorio:     $worktreePath"

Write-Host "`nWorktree list:" -ForegroundColor Cyan

& git -C $repositoryPath worktree list

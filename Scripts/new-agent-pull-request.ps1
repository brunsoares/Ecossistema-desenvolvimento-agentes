# ------------------------------------------------
# Script para criar um Pull Request para um agente específico em um projeto Git.
# ------------------------------------------------
param(
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[a-zA-Z0-9._-]+$')]
    [string]$ProjectName,

    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[a-zA-Z0-9_-]+$')]
    [string]$Agent,

    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string]$CommitMessage,

    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string]$Title,

    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string]$Body,

    [string]$BaseBranch = "master"
)

$ErrorActionPreference = "Stop"

#--------------------------------------------------
# 1. Define caminhos e variáveis
#--------------------------------------------------
$developmentRoot = Split-Path -Parent $PSScriptRoot
$ghPath = "C:\Program Files\GitHub CLI\gh.exe"
$repoPath = Join-Path $developmentRoot "Projetos\$ProjectName"
$worktreePath = Join-Path $developmentRoot "Worktrees\$ProjectName\agents\$Agent"

#--------------------------------------------------
# 2. Função auxiliar para executar comandos externos
#--------------------------------------------------
function Invoke-ExternalCommand {
    param(
        [string]$Command,
        [string[]]$Arguments,
        [string]$WorkingDirectory,
        [switch]$AllowFailure
    )

    $stderrFile = [System.IO.Path]::GetTempFileName()
    $previousPreference = $ErrorActionPreference

    try {
        $ErrorActionPreference = "Continue"

        Push-Location $WorkingDirectory

        try {
            $output = & $Command @Arguments 2> $stderrFile
            $exitCode = $LASTEXITCODE
            $stderr = Get-Content -Raw $stderrFile -ErrorAction SilentlyContinue
        }
        finally {
            Pop-Location
        }
    }
    finally {
        $ErrorActionPreference = $previousPreference
        Remove-Item $stderrFile -Force -ErrorAction SilentlyContinue
    }

    if ($exitCode -ne 0 -and -not $AllowFailure) {
        throw "Comando falhou: $Command $($Arguments -join ' ')`n$stderr"
    }

    return @{
        Output = @($output)
        ExitCode = $exitCode
        ErrorOutput = $stderr
    }
}

Write-Host "=== Agent Pull Request ===" -ForegroundColor Cyan

#--------------------------------------------------
# 3. Validações iniciais
#--------------------------------------------------
if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    throw "Git nao encontrado no PATH."
}

if (-not (Test-Path $ghPath)) {
    throw "GitHub CLI nao encontrado em: $ghPath"
}

if (-not (Test-Path $repoPath)) {
    throw "Repositorio nao encontrado: $repoPath"
}

if (-not (Test-Path $worktreePath)) {
    throw "Worktree do agente nao encontrado: $worktreePath"
}

# Confirma autenticacao GitHub
Invoke-ExternalCommand -Command $ghPath -Arguments @(
    "auth", "status"
) -WorkingDirectory $repoPath | Out-Null

# Identifica a branch atual
$branchResult = Invoke-ExternalCommand -Command "git" -Arguments @(
    "branch", "--show-current"
) -WorkingDirectory $worktreePath

$branchName = ($branchResult.Output -join "").Trim()

if (-not $branchName) {
    throw "Nao foi possivel identificar a branch atual."
}

#--------------------------------------------------
# 4. Validações específicas do agente
#--------------------------------------------------
$expectedPrefix = "agent/$Agent/"

if (-not $branchName.StartsWith(
    $expectedPrefix,
    [System.StringComparison]::OrdinalIgnoreCase
)) {
    throw "A branch '$branchName' nao pertence ao agente '$Agent'."
}

# Verifica identidade Git
$nameResult = Invoke-ExternalCommand -Command "git" -Arguments @(
    "config", "user.name"
) -WorkingDirectory $worktreePath

$emailResult = Invoke-ExternalCommand -Command "git" -Arguments @(
    "config", "user.email"
) -WorkingDirectory $worktreePath

$gitName = ($nameResult.Output -join "").Trim()
$gitEmail = ($emailResult.Output -join "").Trim()

if ($gitName -ne "Agent $Agent" -or $gitEmail -ne "agent-$Agent@agents.local") {
    throw "Identidade Git inesperada. Verifique a configuracao do agente."
}

#--------------------------------------------------
# 5. Exibe informações iniciais
#--------------------------------------------------
Write-Host ""
Write-Host "Projeto: $ProjectName"
Write-Host "Agente: $Agent"
Write-Host "Branch: $branchName"
Write-Host "Identidade: $gitName <$gitEmail>"
Write-Host ""

#--------------------------------------------------
# 6. Verifica alterações e cria commit se necessário
#--------------------------------------------------
Write-Host "Verificando alteracoes..."

$statusResult = Invoke-ExternalCommand -Command "git" -Arguments @(
    "status", "--porcelain"
) -WorkingDirectory $worktreePath

$changes = @(
    $statusResult.Output |
    Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
)

if ($changes.Count -gt 0) {
    Write-Host ""
    Write-Host "Arquivos com alteracoes:" -ForegroundColor Yellow

    $changes | ForEach-Object {
        Write-Host $_
    }

    # Adiciona as alteracoes para preparar o commit
    Invoke-ExternalCommand -Command "git" -Arguments @(
        "add", "-A"
    ) -WorkingDirectory $worktreePath | Out-Null

    # Exibe o resumo do que sera commitado
    $diffResult = Invoke-ExternalCommand -Command "git" -Arguments @(
        "diff", "--cached", "--stat"
    ) -WorkingDirectory $worktreePath

    Write-Host ""
    Write-Host "Alteracoes preparadas para commit:" -ForegroundColor Cyan
    $diffResult.Output | ForEach-Object {
        Write-Host $_
    }

    # Confirma se existem alteracoes preparadas
    $stagedResult = Invoke-ExternalCommand -Command "git" -Arguments @(
        "diff", "--cached", "--quiet"
    ) -WorkingDirectory $worktreePath -AllowFailure

    if ($stagedResult.ExitCode -ne 1 -and $stagedResult.ExitCode -ne 0) {
        throw "Nao foi possivel verificar as alteracoes preparadas."
    }

    if ($stagedResult.ExitCode -eq 1) {
        Write-Host ""
        $confirmation = Read-Host "Deseja criar o commit com essas alteracoes? (S/N)"

        if ($confirmation -notmatch '^(S|s|SIM|sim)$') {
            Write-Warning "Operacao cancelada. Nenhum commit foi criado."
            return
        }

        Invoke-ExternalCommand -Command "git" -Arguments @(
            "commit", "-m", $CommitMessage
        ) -WorkingDirectory $worktreePath | Out-Null

        Write-Host "Commit criado com sucesso." -ForegroundColor Green
    }
}
else {
    Write-Host "Nenhuma alteracao local encontrada."
}

#--------------------------------------------------
# 7. Atualiza a branch base e verifica commits novos
#--------------------------------------------------
Write-Host ""
Write-Host "Atualizando branch base..."

Invoke-ExternalCommand -Command "git" -Arguments @(
    "fetch",
    "origin",
    "+refs/heads/${BaseBranch}:refs/remotes/origin/${BaseBranch}"
) -WorkingDirectory $worktreePath | Out-Null

$commitResult = Invoke-ExternalCommand -Command "git" -Arguments @(
    "rev-list",
    "--count",
    "origin/${BaseBranch}..HEAD"
) -WorkingDirectory $worktreePath

$commitCount = [int](($commitResult.Output -join "").Trim())

if ($commitCount -eq 0) {
    throw "Nao existem commits novos em relacao a origin/$BaseBranch."
}

Write-Host "Commits encontrados: $commitCount" -ForegroundColor Green

#--------------------------------------------------
# 8. Envia a branch para o GitHub e cria o Pull Request
#--------------------------------------------------
Write-Host ""
Write-Host "Enviando branch para o GitHub..."

Invoke-ExternalCommand -Command "git" -Arguments @(
    "push", "-u", "origin", $branchName
) -WorkingDirectory $worktreePath | Out-Null

Write-Host "Push realizado com sucesso." -ForegroundColor Green

# Verifica se ja existe um PR aberto
Write-Host ""
Write-Host "Verificando Pull Requests existentes..."

$existingPr = Invoke-ExternalCommand -Command $ghPath -Arguments @(
    "pr", "list",
    "--head", $branchName,
    "--state", "open",
    "--json", "url",
    "--limit", "1"
) -WorkingDirectory $repoPath

$existingPrData = ($existingPr.Output -join "`n") | ConvertFrom-Json

if ($existingPrData.Count -gt 0) {
    $existingUrl = $existingPrData[0].url

    Write-Warning "Ja existe um Pull Request aberto para esta branch."
    Write-Host "PR existente: $existingUrl"

    return
}

# Cria o Pull Request
Write-Host ""
Write-Host "Criando Pull Request..."

$prResult = Invoke-ExternalCommand -Command $ghPath -Arguments @(
    "pr", "create",
    "--base", $BaseBranch,
    "--head", $branchName,
    "--title", $Title,
    "--body", $Body
) -WorkingDirectory $repoPath

$prUrl = ($prResult.Output -join "`n").Trim()

#--------------------------------------------------
# 9. Exibe informações finais
#--------------------------------------------------
Write-Host ""
Write-Host "=== Pull Request criado ===" -ForegroundColor Green
Write-Host "Projeto: $ProjectName"
Write-Host "Agente: $Agent"
Write-Host "Branch: $branchName"
Write-Host "Base: $BaseBranch"
Write-Host "Commits: $commitCount"
Write-Host "URL: $prUrl"
Write-Host ""
Write-Host "O merge continua sendo responsabilidade do desenvolvedor."

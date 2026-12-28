# ------------------------------------------------------------
# Criar Pull Request para alterações em Worktree de agente
#
# Estrutura:
#   Worktrees/<Projeto>/agent/<agente>/<tarefa>
# Branch:
#   agent/<agente>/<tarefa>
#
# Pode ser executado manualmente (Human) ou pelo DevFlow (Json).
# ------------------------------------------------------------
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Medium')]
param(
    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string]$ProjectName,

    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string]$Agent,

    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string]$Task,

    [string]$CommitMessage,
    [string]$PullRequestTitle,
    [string]$PullRequestBody = 'Pull request criada automaticamente pelo DevFlow.',
    [string]$BaseBranch,

    [ValidateSet('Interactive', 'Automatic')]
    [string]$Mode = 'Interactive',

    [ValidateSet('Human', 'Json')]
    [string]$OutputFormat = 'Human'
)

$ErrorActionPreference = 'Stop'
$Agent = $Agent.Trim().ToLowerInvariant()
$Task = $Task.Trim()
$ExpectedBranch = "agent/$Agent/$Task"

#-------------------------------------------------------------------------------
# Função auxiliar para executar comandos externos com tratamento de erros
#-------------------------------------------------------------------------------
function Invoke-ExternalCommand {
    param(
        [Parameter(Mandatory = $true)][string]$Command,
        [Parameter(Mandatory = $true)][string[]]$Arguments,
        [switch]$AllowFailure
    )

    # Executa o comando externo e captura saída e código de erro
    $previousErrorActionPreference = $ErrorActionPreference
    try {
        $ErrorActionPreference = 'Continue'
        $output = @(& $Command @Arguments 2>&1)
        $exitCode = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $previousErrorActionPreference
    }
    $text = ($output | ForEach-Object { $_.ToString() }) -join [Environment]::NewLine

    if ($exitCode -ne 0 -and -not $AllowFailure) {
        $commandLine = "$Command $($Arguments -join ' ')"
        $detail = if ([string]::IsNullOrWhiteSpace($text)) { '(sem detalhes retornados pelo comando)' } else { $text.Trim() }
        throw "Falha ao executar: $commandLine`nCódigo de saída: $exitCode`nDetalhes: $detail"
    }

    return [pscustomobject]@{
        ExitCode = $exitCode
        Output   = $text.Trim()
    }
}

#-------------------------------------------------------------------------------
# Função auxiliar para exibir resultados no formato desejado (Human ou Json)
#-------------------------------------------------------------------------------
function Write-Result {
    param([Parameter(Mandatory = $true)][object]$Result)

    if ($OutputFormat -eq 'Json') {
        $Result | ConvertTo-Json -Depth 8 -Compress
        return
    }

    if ($Result.success -and $Result.simulated) {
        Write-Host "`n=== Simulação concluída: nenhuma alteração foi realizada ===" -ForegroundColor Yellow
    }
    elseif ($Result.success) {
        Write-Host "`n=== Pull Request processado ===" -ForegroundColor Green
    }
    else {
        Write-Host "`n=== Falha ao criar Pull Request ===" -ForegroundColor Red
        if (-not [string]::IsNullOrWhiteSpace([string]$Result.error)) {
            Write-Host $Result.error -ForegroundColor Red
        }
    }

    Write-Host "Projeto:       $($Result.project)"
    Write-Host "Agente:        $($Result.agent)"
    Write-Host "Tarefa:        $($Result.task)"
    Write-Host "Branch:        $($Result.branch)"
    if ($Result.baseBranch) { Write-Host "Branch base:   $($Result.baseBranch)" }
    if ($Result.commit) { Write-Host "Commit:        $($Result.commit)" }
    if ($Result.pullRequestUrl) { Write-Host "Pull Request:  $($Result.pullRequestUrl)" }
    if ($Result.pullRequestState) { Write-Host "Estado do PR:  $($Result.pullRequestState)" }
    if ($Result.pushed -ne $null) { Write-Host "Push:          $($Result.pushed)" }
    foreach ($warning in @($Result.warnings)) {
        if (-not [string]::IsNullOrWhiteSpace([string]$warning)) {
            Write-Host "Aviso:         $warning" -ForegroundColor Yellow
        }
    }
}

#-------------------------------------------------------------------------------
# Função auxiliar para verificar se um caminho é potencialmente sensível
#-------------------------------------------------------------------------------
function Test-SensitivePath {
    param([Parameter(Mandatory = $true)][string]$Path)

    $normalized = $Path.Replace('\', '/')
    $name = [System.IO.Path]::GetFileName($normalized)

    if ($name -match '^\.env($|\.)' -and $name -notin @('.env.example', '.env.sample', '.env.template')) { return $true }
    if ($name -match '(?i)(^|\.)credentials?(\.|$)|(^|\.)secrets?(\.|$)') { return $true }
    if ($name -match '(?i)\.(pem|key|p12|pfx|keystore|jks)$') { return $true }
    if ($normalized -match '(?i)(^|/)(secrets?|private-keys?)/') { return $true }

    return $false
}

#-------------------------------------------------------------------------------
# Função auxiliar para obter caminhos alterados no repositório Git
#-------------------------------------------------------------------------------
function Get-ChangedPaths {
    param([Parameter(Mandatory = $true)][string]$GitCommand)

    $status = Invoke-ExternalCommand -Command $GitCommand -Arguments @('status', '--porcelain=v1', '--untracked-files=all')
    $lines = @($status.Output -split "`r?`n" | Where-Object { $_.Length -ge 4 })
    $paths = foreach ($line in $lines) {
        $path = $line.Substring(3).Trim()
        if ($path -match ' -> ') { $path = ($path -split ' -> ', 2)[-1] }
        $path
    }
    return @($paths)
}

$result = [ordered]@{
    success             = $false
    simulated           = [bool]$WhatIfPreference
    project             = $ProjectName
    agent               = $Agent
    task                = $Task
    branch              = $ExpectedBranch
    baseBranch          = $null
    commit              = $null
    pullRequestUrl      = $null
    pullRequestState    = $null
    existingPullRequest = $false
    pushed              = $null
    committedThisRun    = $false
    warnings            = @()
    error               = $null
    stage               = 'Inicialização'
}

try {
    # Identificação do repositório e validações iniciais
    $gitCommand = Get-Command git -ErrorAction SilentlyContinue
    if (-not $gitCommand) { throw 'Git não foi encontrado no PATH.' }
    $ghCommand = Get-Command gh -ErrorAction SilentlyContinue
    if (-not $ghCommand) { throw 'GitHub CLI (gh) não foi encontrado no PATH.' }

    $git = $gitCommand.Source
    $gh = $ghCommand.Source

    $result.stage = 'Identificação do repositório'
    $repoResult = Invoke-ExternalCommand -Command $git -Arguments @('rev-parse', '--show-toplevel')
    $repoRoot = $repoResult.Output
    if (-not (Test-Path -LiteralPath $repoRoot -PathType Container)) {
        throw 'Não foi possível identificar a raiz da Worktree/repositório.'
    }

    $result.stage = 'Validação da branch'
    $branchResult = Invoke-ExternalCommand -Command $git -Arguments @('branch', '--show-current')
    $currentBranch = $branchResult.Output
    if ($currentBranch -ne $ExpectedBranch) {
        throw "A branch atual é '$currentBranch', mas era esperada '$ExpectedBranch'. Execute o script dentro da Worktree correta."
    }

    $result.stage = 'Autenticação GitHub'
    $authResult = Invoke-ExternalCommand -Command $gh -Arguments @('auth', 'status') -AllowFailure
    if ($authResult.ExitCode -ne 0) {
        throw "GitHub CLI não está autenticado. Execute 'gh auth login'.`n$($authResult.Output)"
    }

    if (-not $BaseBranch) {
        $remoteHead = Invoke-ExternalCommand -Command $git -Arguments @('symbolic-ref', '--quiet', '--short', 'refs/remotes/origin/HEAD') -AllowFailure
        if ($remoteHead.ExitCode -eq 0 -and $remoteHead.Output -match '^origin/(.+)$') {
            $BaseBranch = $Matches[1]
        }
        else {
            $repoInfo = Invoke-ExternalCommand -Command $gh -Arguments @('repo', 'view', '--json', 'defaultBranchRef', '--jq', '.defaultBranchRef.name')
            $BaseBranch = $repoInfo.Output
        }
    }
    if ([string]::IsNullOrWhiteSpace($BaseBranch)) {
        throw 'Não foi possível determinar a branch base do Pull Request.'
    }
    $result.baseBranch = $BaseBranch

    if (-not $CommitMessage) { $CommitMessage = "chore(agent): $Agent - $Task" }
    if (-not $PullRequestTitle) { $PullRequestTitle = "[$Agent][$Task] $ProjectName" }

    $result.stage = 'Verificação de alterações'
    $changedPaths = @(Get-ChangedPaths -GitCommand $git)
    $sensitivePaths = @($changedPaths | Where-Object { Test-SensitivePath -Path $_ })
    if ($sensitivePaths.Count -gt 0) {
        throw "Foram encontrados arquivos potencialmente sensíveis. Remova-os do conjunto de alterações antes de continuar: $($sensitivePaths -join ', ')"
    }

    $stagedCheck = Invoke-ExternalCommand -Command $git -Arguments @('diff', '--cached', '--quiet') -AllowFailure
    if ($stagedCheck.ExitCode -gt 1) {
        throw "Não foi possível verificar o staging do Git: $($stagedCheck.Output)"
    }

    if ($WhatIfPreference) {
        $result.success = $true
        $result.simulated = $true
        if ($changedPaths.Count -gt 0) {
            $result.warnings += "Seria criado um commit com as alterações atuais e depois executado push e criação/verificação do PR. Arquivos: $($changedPaths -join ', ')"
        }
        else {
            $result.warnings += "Nenhuma alteração local pendente. O script verificaria commits existentes, faria push se necessário e criaria/verificaria o PR."
        }
        Write-Result -Result ([pscustomobject]$result)
        return
    }

    if ($Mode -eq 'Interactive') {
        if ($changedPaths.Count -gt 0) {
            Write-Host "`nArquivos que serão incluídos:" -ForegroundColor Cyan
            $changedPaths | ForEach-Object { Write-Host "  $_" }
        }
        else {
            Write-Host "`nNenhuma alteração local pendente. O script continuará a partir dos commits já existentes." -ForegroundColor Yellow
        }
        Write-Host "`nBranch: $ExpectedBranch"
        Write-Host "Destino: $BaseBranch"
        if ($changedPaths.Count -gt 0) { Write-Host "Commit: $CommitMessage" }
        $confirmation = Read-Host 'Deseja continuar com o push e a criação/verificação do Pull Request? (S/N)'
        if ($confirmation -notmatch '^(S|SIM)$') { throw 'Operação cancelada pelo usuário.' }
    }

    # Cria commit com alterações locais, se houver
    if ($changedPaths.Count -gt 0) {
        $result.stage = 'Staging dos arquivos'
        $null = Invoke-ExternalCommand -Command $git -Arguments @('add', '-A')

        $stagedNames = Invoke-ExternalCommand -Command $git -Arguments @('diff', '--cached', '--name-only')
        $stagedPaths = @($stagedNames.Output -split "`r?`n" | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
        $sensitiveStaged = @($stagedPaths | Where-Object { Test-SensitivePath -Path $_ })
        if ($sensitiveStaged.Count -gt 0) {
            $null = Invoke-ExternalCommand -Command $git -Arguments @('reset')
            throw "Arquivos potencialmente sensíveis foram staged; o staging foi desfeito. Revise: $($sensitiveStaged -join ', ')"
        }
        if ($stagedPaths.Count -gt 0) {
            $result.stage = 'Criação do commit'
            $null = Invoke-ExternalCommand -Command $git -Arguments @('commit', '-m', $CommitMessage)
            $result.committedThisRun = $true
        }
    }

    $commitResult = Invoke-ExternalCommand -Command $git -Arguments @('rev-parse', '--short', 'HEAD')
    $result.commit = $commitResult.Output

    $result.stage = 'Atualização da branch base (fetch)'
    $fetchResult = Invoke-ExternalCommand -Command $git -Arguments @('fetch', 'origin', $BaseBranch)
    if (-not [string]::IsNullOrWhiteSpace($fetchResult.Output)) {
        $result.warnings += "Atualização da referência origin/${BaseBranch}: $($fetchResult.Output -replace "`r?`n", ' | ')"
    }

    $result.stage = 'Verificação de commits à frente'
    $aheadResult = Invoke-ExternalCommand -Command $git -Arguments @('rev-list', '--count', "origin/$BaseBranch..HEAD")
    $aheadCount = 0
    if (-not [int]::TryParse($aheadResult.Output, [ref]$aheadCount)) {
        throw "Não foi possível interpretar a quantidade de commits à frente de origin/$BaseBranch. Retorno: '$($aheadResult.Output)'"
    }
    if ($aheadCount -le 0) {
        throw "A branch '$ExpectedBranch' não possui commits à frente de origin/$BaseBranch. Não há conteúdo novo para abrir o Pull Request."
    }

    # Executa push da branch atual para o repositório remoto, criando a referência remota se necessário.
    $result.stage = 'Envio da branch (push)'
    $pushResult = Invoke-ExternalCommand -Command $git -Arguments @('push', '--set-upstream', 'origin', $ExpectedBranch)
    $result.pushed = $true
    if (-not [string]::IsNullOrWhiteSpace($pushResult.Output)) {
        $result.warnings += "Retorno do push: $($pushResult.Output -replace "`r?`n", ' | ')"
    }

    $result.stage = 'Verificação de Pull Request existente'
    $existingResult = Invoke-ExternalCommand -Command $gh -Arguments @('pr', 'list', '--head', $ExpectedBranch, '--state', 'all', '--json', 'number,url,state', '--jq', '.[0] // empty')
    if (-not [string]::IsNullOrWhiteSpace($existingResult.Output)) {
        $existing = $existingResult.Output | ConvertFrom-Json
        $result.pullRequestUrl = $existing.url
        $result.pullRequestState = $existing.state
        $result.existingPullRequest = $true
        $result.success = $true
        $result.warnings += 'Já existe um Pull Request para esta branch; nenhum PR duplicado foi criado.'
    }
    else {
        $result.stage = 'Criação do Pull Request'
        $prResult = Invoke-ExternalCommand -Command $gh -Arguments @('pr', 'create', '--base', $BaseBranch, '--head', $ExpectedBranch, '--title', $PullRequestTitle, '--body', $PullRequestBody)
        $result.pullRequestUrl = $prResult.Output
        $result.pullRequestState = 'OPEN'
        $result.success = $true
    }
}
catch {
    $result.error = "Etapa: $($result.stage)`n$($_.Exception.Message)"
}

Write-Result -Result ([pscustomobject]$result)
if (-not $result.success) { exit 1 }

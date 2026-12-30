# --------------------------------------------------------------
# Serviço para limpeza geral dos recursos locais gerenciados pelo DevFlow
# --------------------------------------------------------------
function Invoke-CleanupGit {
    param(
        [Parameter(Mandatory = $true)]
        [string]$RepositoryPath,

        [Parameter(Mandatory = $true)]
        [string[]]$Arguments
    )

    $PreviousPreference = $ErrorActionPreference

    try {
        $ErrorActionPreference = 'Continue'
        $Output = @(& git -C $RepositoryPath @Arguments 2>&1)
        $ExitCode = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $PreviousPreference
    }

    return [PSCustomObject]@{
        Output   = @($Output)
        ExitCode = $ExitCode
        Details  = (($Output | ForEach-Object { "$_" }) -join [Environment]::NewLine).Trim()
    }
}

#--------------------------------------------------------------
# Funções auxiliares para validação de paths e descoberta de Worktrees
#--------------------------------------------------------------
function Test-CleanupPathWithin {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$BasePath
    )

    $FullPath = [System.IO.Path]::GetFullPath($Path).TrimEnd('\', '/')
    $FullBase = [System.IO.Path]::GetFullPath($BasePath).TrimEnd('\', '/')
    $Prefix = $FullBase + [System.IO.Path]::DirectorySeparatorChar

    return $FullPath.StartsWith($Prefix, [System.StringComparison]::OrdinalIgnoreCase)
}

#--------------------------------------------------------------
# Funções principais para descoberta e limpeza de Worktrees, branches e registros JSON
#--------------------------------------------------------------
function Get-CleanupWorktrees {
    param(
        [Parameter(Mandatory = $true)]
        [string]$RepositoryPath,

        [Parameter(Mandatory = $true)]
        [string]$ManagedWorktreesRoot
    )

    $Result = Invoke-CleanupGit -RepositoryPath $RepositoryPath -Arguments @(
        'worktree', 'list', '--porcelain'
    )

    if ($Result.ExitCode -ne 0) {
        throw "Não foi possível consultar as Worktrees de '$RepositoryPath': $($Result.Details)"
    }

    $Records = [System.Collections.Generic.List[object]]::new()
    $Current = $null

    foreach ($Line in $Result.Output) {
        $Text = [string]$Line

        if ($Text -match '^worktree (.+)$') {
            if ($null -ne $Current) {
                $Records.Add([PSCustomObject]$Current)
            }

            $Current = @{
                Path   = $Matches[1]
                Branch = $null
            }
        }
        elseif ($null -ne $Current -and $Text -match '^branch (.+)$') {
            $Current.Branch = $Matches[1] -replace '^refs/heads/', ''
        }
    }

    if ($null -ne $Current) {
        $Records.Add([PSCustomObject]$Current)
    }

    $Managed = @(
        foreach ($Record in $Records) {
            if (
                (Test-CleanupPathWithin -Path $Record.Path -BasePath $ManagedWorktreesRoot) -and
                $Record.Branch -match '^agent/[a-zA-Z0-9._-]+/TASK-\d+$'
            ) {
                $Record
            }
        }
    )

    return $Managed
}

#--------------------------------------------------------------
# Funções principais para validação de tarefas ativas antes da limpeza
#--------------------------------------------------------------
function Test-CleanupActiveTasks {
    param(
        [Parameter(Mandatory = $true)]
        [object[]]$Tasks
    )

    $ActiveTasks = @($Tasks | Where-Object {
        $_.status -in @('Queued', 'Running', 'Delivering')
    })

    foreach ($Task in $ActiveTasks) {
        $ProcessId = 0

        if (
            !$Task.execution -or
            !$Task.execution.workerProcessId -or
            ![int]::TryParse([string]$Task.execution.workerProcessId, [ref]$ProcessId)
        ) {
            throw "A tarefa $($Task.id) está com status '$($Task.status)', mas não possui um PID válido. Verifique a tarefa antes de executar a limpeza."
        }

        try {
            $Process = Get-CimInstance -ClassName Win32_Process `
                -Filter "ProcessId = $ProcessId" `
                -ErrorAction Stop
        }
        catch {
            throw "Não foi possível verificar o Worker da tarefa $($Task.id): $($_.Exception.Message)"
        }

        if (
            $Process -and
            $Process.CommandLine -match 'task-worker\.ps1' -and
            $Process.CommandLine -match [regex]::Escape([string]$Task.id)
        ) {
            throw "A tarefa $($Task.id) ainda está em execução (PID $ProcessId). Aguarde ou cancele a tarefa antes da limpeza."
        }
    }
}

#--------------------------------------------------------------
# Função principal para execução da limpeza geral de recursos locais
#--------------------------------------------------------------
function Invoke-DevFlowCleanup {
    param(
        [Parameter(Mandatory = $true)]
        [string]$DevFlowRoot,

        [Parameter(Mandatory = $true)]
        [string]$TasksPath,

        [Parameter(Mandatory = $true)]
        [string]$LogsPath
    )

    $DevelopmentRoot = Split-Path -Parent ([System.IO.Path]::GetFullPath($DevFlowRoot))
    $ProjectsRoot = Join-Path $DevelopmentRoot 'Projetos'
    $WorktreesRoot = Join-Path $DevelopmentRoot 'Worktrees'

    if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
        throw 'Git não encontrado no PATH.'
    }

    # Carrega e valida todos os registros antes de executar qualquer remoção.
    $TaskFiles = @()
    if (Test-Path -LiteralPath $TasksPath -PathType Container) {
        $TaskFiles = @(Get-ChildItem -LiteralPath $TasksPath -Filter '*.json' -File -Recurse)
    }

    $Tasks = @()
    foreach ($File in $TaskFiles) {
        try {
            $Task = Get-Content -LiteralPath $File.FullName -Raw | ConvertFrom-Json -ErrorAction Stop
        }
        catch {
            throw "O arquivo '$($File.FullName)' contém JSON inválido. A limpeza foi interrompida: $($_.Exception.Message)"
        }

        if ($Task.project -and $Task.id) {
            $Tasks += $Task
        }
    }

    # Não iniciar a limpeza se algum Worker ainda estiver ativo ou não puder ser verificado.
    Test-CleanupActiveTasks -Tasks $Tasks

    # Descobre projetos a partir dos registros e da pasta externa de Worktrees.
    $ProjectNames = @(
        $Tasks | ForEach-Object { [string]$_.project }
    )

    if (Test-Path -LiteralPath $WorktreesRoot -PathType Container) {
        $ProjectNames += @(
            Get-ChildItem -LiteralPath $WorktreesRoot -Directory |
                ForEach-Object { $_.Name }
        )
    }

    $ProjectNames = @($ProjectNames | Where-Object { $_ } | Sort-Object -Unique)

    $ProjectData = [System.Collections.Generic.List[object]]::new()
    $Branches = [System.Collections.Generic.List[object]]::new()
    $Errors = [System.Collections.Generic.List[string]]::new()

    foreach ($ProjectName in $ProjectNames) {
        if ($ProjectName -notmatch '^[a-zA-Z0-9._-]+$') {
            $Errors.Add("Nome de projeto inválido encontrado: $ProjectName")
            continue
        }

        $RepositoryPath = Join-Path $ProjectsRoot $ProjectName
        $ManagedWorktreesRoot = Join-Path $WorktreesRoot "$ProjectName\agent"

        if (-not (Test-Path -LiteralPath $RepositoryPath -PathType Container)) {
            $Errors.Add("Repositório do projeto '$ProjectName' não encontrado: $RepositoryPath")
            continue
        }

        $RepoRootResult = Invoke-CleanupGit -RepositoryPath $RepositoryPath -Arguments @(
            'rev-parse', '--show-toplevel'
        )

        if ($RepoRootResult.ExitCode -ne 0) {
            $Errors.Add("O caminho '$RepositoryPath' não é um repositório Git válido.")
            continue
        }

        $RepoRoot = [System.IO.Path]::GetFullPath(([string]$RepoRootResult.Output[0]).Trim()).TrimEnd('\', '/')
        $ExpectedRepoRoot = [System.IO.Path]::GetFullPath($RepositoryPath).TrimEnd('\', '/')

        if (-not $RepoRoot.Equals($ExpectedRepoRoot, [System.StringComparison]::OrdinalIgnoreCase)) {
            $Errors.Add("A raiz Git de '$ProjectName' não corresponde ao caminho esperado: $RepoRoot")
            continue
        }

        try {
            $Worktrees = @(Get-CleanupWorktrees `
                -RepositoryPath $RepositoryPath `
                -ManagedWorktreesRoot $ManagedWorktreesRoot)
        }
        catch {
            $Errors.Add($_.Exception.Message)
            continue
        }

        $ProjectData.Add([PSCustomObject]@{
            Name       = $ProjectName
            Repository = $RepositoryPath
            Worktrees  = $Worktrees
        })

        foreach ($Worktree in $Worktrees) {
            if (-not ($Branches | Where-Object {
                $_.Project -eq $ProjectName -and $_.Name -eq $Worktree.Branch
            })) {
                $Branches.Add([PSCustomObject]@{
                    Project = $ProjectName
                    Name    = $Worktree.Branch
                })
            }
        }

        # Descobre também branches locais antigas que já não possuem Worktree ou JSON.
        $LocalBranchesResult = Invoke-CleanupGit -RepositoryPath $RepositoryPath -Arguments @(
            'for-each-ref', '--format=%(refname:short)', 'refs/heads/agent/'
        )

        if ($LocalBranchesResult.ExitCode -ne 0) {
            $Errors.Add("Não foi possível consultar branches locais de '$ProjectName': $($LocalBranchesResult.Details)")
            continue
        }

        foreach ($LocalBranch in $LocalBranchesResult.Output) {
            $BranchName = ([string]$LocalBranch).Trim()

            if (
                $BranchName -match '^agent/[a-zA-Z0-9._-]+/TASK-\d+$' -and
                -not ($Branches | Where-Object {
                    $_.Project -eq $ProjectName -and $_.Name -eq $BranchName
                })
            ) {
                $Branches.Add([PSCustomObject]@{
                    Project = $ProjectName
                    Name    = $BranchName
                })
            }
        }

        # Inclui branches registradas nos JSONs, mesmo quando a Worktree já não existe.
        foreach ($Task in @($Tasks | Where-Object { $_.project -eq $ProjectName })) {
            $ExpectedBranch = "agent/$($Task.agent)/$($Task.id)"

            if (
                $Task.agent -match '^[a-zA-Z0-9._-]+$' -and
                $Task.id -match '^TASK-\d+$' -and
                (!$Task.branch -or $Task.branch -eq $ExpectedBranch)
            ) {
                if (-not ($Branches | Where-Object {
                    $_.Project -eq $ProjectName -and $_.Name -eq $ExpectedBranch
                })) {
                    $Branches.Add([PSCustomObject]@{
                        Project = $ProjectName
                        Name    = $ExpectedBranch
                    })
                }
            }
        }
    }

    $LogFiles = @()
    if (Test-Path -LiteralPath $LogsPath -PathType Container) {
        $LogFiles = @(Get-ChildItem -LiteralPath $LogsPath -Filter '*.log' -File -Recurse)
    }

    $WorktreeCount = @($ProjectData | ForEach-Object { $_.Worktrees }).Count
    $BranchCount = $Branches.Count

    Write-Host ''
    Write-Host '================================' -ForegroundColor Cyan
    Write-Host '          DevFlow Cleanup' -ForegroundColor Cyan
    Write-Host '================================' -ForegroundColor Cyan
    Write-Host ''
    Write-Host "Worktrees encontradas:       $WorktreeCount"
    Write-Host "Branches locais identificadas: $BranchCount"
    Write-Host "Registros JSON encontrados:  $($TaskFiles.Count)"
    Write-Host "Arquivos de log encontrados: $($LogFiles.Count)"

    if ($Errors.Count -gt 0) {
        Write-Host ''
        Write-Host 'Foram encontrados problemas de validação:' -ForegroundColor Red
        foreach ($ErrorMessage in $Errors) {
            Write-Host " - $ErrorMessage" -ForegroundColor Red
        }
        throw 'A limpeza foi interrompida durante a validação. Nenhum recurso foi removido.'
    }

    Write-Host ''
    Write-Host 'ATENÇÃO: Worktrees podem conter alterações não entregues.' -ForegroundColor Yellow
    Write-Host 'A limpeza forçada descartará esses arquivos e commits locais não preservados em outro lugar.' -ForegroundColor Yellow
    Write-Host 'Branches remotas e Pull Requests não serão removidos.' -ForegroundColor Yellow
    Write-Host ''

    $Confirmation = Read-Host 'Digite LIMPAR para confirmar a remoção de todos os recursos locais'
    if ($Confirmation -cne 'LIMPAR') {
        Write-Host 'Operação cancelada. Nenhum recurso foi removido.' -ForegroundColor Yellow
        return
    }

    # Remove Worktrees gerenciadas pelo DevFlow.
    foreach ($Project in $ProjectData) {
        foreach ($Worktree in $Project.Worktrees) {
            if (Test-Path -LiteralPath $Worktree.Path -PathType Container) {
                $RemoveResult = Invoke-CleanupGit -RepositoryPath $Project.Repository -Arguments @(
                    'worktree', 'remove', '--force', $Worktree.Path
                )

                if ($RemoveResult.ExitCode -ne 0) {
                    $Errors.Add("Falha ao remover Worktree '$($Worktree.Path)': $($RemoveResult.Details)")
                }
            }
        }

        # Remove registros prunable deixados por Worktrees que já não existem.
        $PruneResult = Invoke-CleanupGit -RepositoryPath $Project.Repository -Arguments @(
            'worktree', 'prune', '--expire', 'now'
        )

        if ($PruneResult.ExitCode -ne 0) {
            $Errors.Add("Falha ao limpar registros obsoletos de Worktree em '$($Project.Name)': $($PruneResult.Details)")
        }
    }

    # Remove somente branches locais no namespace de agentes do DevFlow.
    foreach ($Branch in $Branches) {
        $Project = $ProjectData | Where-Object { $_.Name -eq $Branch.Project } | Select-Object -First 1
        if (-not $Project) {
            continue
        }

        $BranchCheck = Invoke-CleanupGit -RepositoryPath $Project.Repository -Arguments @(
            'show-ref', '--verify', '--quiet', "refs/heads/$($Branch.Name)"
        )

        if ($BranchCheck.ExitCode -eq 1) {
            continue
        }

        if ($BranchCheck.ExitCode -ne 0) {
            $Errors.Add("Não foi possível verificar a branch '$($Branch.Name)' em '$($Branch.Project)'.")
            continue
        }

        $BranchRemoval = Invoke-CleanupGit -RepositoryPath $Project.Repository -Arguments @(
            'branch', '-D', $Branch.Name
        )

        if ($BranchRemoval.ExitCode -ne 0) {
            $Errors.Add("Falha ao remover branch local '$($Branch.Name)': $($BranchRemoval.Details)")
        }
    }

    if ($Errors.Count -gt 0) {
        Write-Host ''
        Write-Host 'A limpeza Git terminou parcialmente. JSONs e logs foram preservados para diagnóstico.' -ForegroundColor Red
        foreach ($ErrorMessage in $Errors) {
            Write-Host " - $ErrorMessage" -ForegroundColor Red
        }
        throw 'Limpeza incompleta. Corrija os problemas acima e execute cleanup novamente.'
    }

    # Só apaga registros e logs quando a limpeza de Worktrees e branches foi concluída.
    $RemovedTasks = 0
    foreach ($File in $TaskFiles) {
        Remove-Item -LiteralPath $File.FullName -Force -ErrorAction Stop
        $RemovedTasks++
    }

    $RemovedLogs = 0
    foreach ($File in $LogFiles) {
        Remove-Item -LiteralPath $File.FullName -Force -ErrorAction Stop
        $RemovedLogs++
    }

    Write-Host ''
    Write-Host 'Limpeza concluída com sucesso.' -ForegroundColor Green
    Write-Host "Worktrees processadas:       $WorktreeCount"
    Write-Host "Branches locais processadas: $BranchCount"
    Write-Host "JSONs removidos:             $RemovedTasks"
    Write-Host "Logs removidos:              $RemovedLogs"
    Write-Host 'Branches remotas e PRs preservados.'
}

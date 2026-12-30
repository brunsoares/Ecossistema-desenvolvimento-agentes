#--------------------------------------------------------------
# DevFlow - Script principal
#--------------------------------------------------------------
[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [ValidateSet('run', 'list', 'show', 'cancel', 'help', 'cleanup')]
    [string]$Command = 'run',

    [string]$Model,
    [string]$Description,
    [string]$Id
)

$ErrorActionPreference = 'Stop'
# Configuração de codificação
[Console]::InputEncoding = New-Object System.Text.UTF8Encoding($false)
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)
$OutputEncoding = [Console]::OutputEncoding
#--------------------------------------------------------------
# Configuração do caminho do DevFlow e importação de funções utilitárias
#--------------------------------------------------------------
$DevFlowRoot = $PSScriptRoot
. (Join-Path $DevFlowRoot "src/utils/project.ps1")
. (Join-Path $DevFlowRoot "src/utils/task.ps1")
. (Join-Path $DevFlowRoot "src/service/worktree-service.ps1")
. (Join-Path $DevFlowRoot "src/service/opencode-service.ps1")
. (Join-Path $DevFlowRoot "src/service/ollama-service.ps1")
. (Join-Path $DevFlowRoot "src/service/cleanup-service.ps1")
. (Join-Path $DevFlowRoot "src/utils/menu.ps1")
$TasksPath = Join-Path $DevFlowRoot "tasks"
$LogsPath = Join-Path $DevFlowRoot "logs"

#--------------------------------------------------------------
# Execução do comando selecionado
#--------------------------------------------------------------
switch ($Command) {
    'run' {
        # Modo interativo quando modelo e descrição não foram informados
        if (
            [string]::IsNullOrWhiteSpace($Model) -and
            [string]::IsNullOrWhiteSpace($Description)
        ) {
            $Model = Show-ModelMenu

            do {
                $Description = Read-Host "`nDescreva a tarefa que deseja delegar"

                if ([string]::IsNullOrWhiteSpace($Description)) {
                    Write-Host "A descrição não pode estar vazia." -ForegroundColor Yellow
                }

            } while ([string]::IsNullOrWhiteSpace($Description))
        }

        $ProjectContext = Get-ProjectContext
        $TaskInput = Get-TaskInput `
            -Model $Model `
            -Description $Description

        Write-Host "`n=== Resumo da tarefa ==="
        Write-Host "Projeto: $($ProjectContext.Name)"
        Write-Host "Diretório: $($ProjectContext.Path)"
        Write-Host "Agente: $($TaskInput.Agent)"
        Write-Host "Modelo: $($TaskInput.Model)"
        Write-Host "Descrição: $($TaskInput.Description)"

        # Gerar um novo ID de tarefa
        $Task = Save-Task `
            -TasksPath $TasksPath `
            -ProjectContext $ProjectContext `
            -TaskInput $TaskInput
        
        Write-Host "`n=== Tarefa registrada ===" -ForegroundColor Green
        Write-Host "ID: $($Task.id)"
        Write-Host "Projeto: $($Task.project)"
        Write-Host "Agente: $($Task.agent)"
        Write-Host "Modelo: $($Task.model)"
        Write-Host "Status: $($Task.status)"
        Write-Host "Arquivo: $TasksPath\$($Task.id).json"
 
        try {
            # Preparar diretório de logs
            if (!(Test-Path $LogsPath)) {
                New-Item -ItemType Directory -Path $LogsPath -Force | Out-Null
            }

            $LogPath = Join-Path $LogsPath "$($Task.id).log"
            $ErrorLogPath = Join-Path $LogsPath "$($Task.id)-error.log"

            $WorkerPath = Join-Path $DevFlowRoot "src/service/task-worker.ps1"

            # Atualizar status
            $Task = Update-Task `
                -TasksPath $TasksPath `
                -TaskId $Task.id `
                -Status "Queued"

            Write-Host "`nIniciando tarefa em segundo plano..."

            # Argumentos do processo independente
            $WorkerArguments = @(
                "-NoProfile"
                "-ExecutionPolicy"
                "Bypass"
                "-File"
                "`"$WorkerPath`""
                "-TaskId"
                $Task.id
                "-TasksPath"
                "`"$TasksPath`""
                "-DevFlowRoot"
                "`"$DevFlowRoot`""
            )

            # Iniciar processo independente
            $WorkerProcess = Start-Process `
                -FilePath "powershell.exe" `
                -ArgumentList $WorkerArguments `
                -WorkingDirectory $DevFlowRoot `
                -WindowStyle Hidden `
                -RedirectStandardOutput $LogPath `
                -RedirectStandardError $ErrorLogPath `
                -PassThru

            # Registrar PID e log
            $Task = Update-Task `
                -TasksPath $TasksPath `
                -TaskId $Task.id `
                -WorkerProcessId $WorkerProcess.Id `
                -LogPath $LogPath

            Write-Host "`n=== Tarefa iniciada ===" -ForegroundColor Green
            Write-Host "ID: $($Task.id)"
            Write-Host "PID: $($WorkerProcess.Id)"
            Write-Host "Status: $($Task.status)"
            Write-Host "Log: $LogPath"
        }
        catch {
            $OriginalError = $_.Exception.Message

            try {
                Update-Task `
                    -TasksPath $TasksPath `
                    -TaskId $Task.id `
                    -Status "Failed" `
                    -Error $OriginalError | Out-Null
            }
            catch {
                Write-Warning "Falha ao atualizar tarefa: $($_.Exception.Message)"
            }

            Write-Host "`nFalha ao iniciar tarefa." -ForegroundColor Red
            Write-Host $OriginalError -ForegroundColor Red
        }
    }
    
    'list' {
        $Tasks = Get-Tasks -TasksPath $TasksPath

        if ($Tasks.Count -eq 0) {
            Write-Host "Nenhuma tarefa encontrada."
            break
        }

        Write-Host "`n=== Tarefas registradas ===" -ForegroundColor Cyan

        $Tasks |
            Select-Object `
                @{Name = "ID"; Expression = { $_.id } },
                @{Name = "Projeto"; Expression = { $_.project } },
                @{Name = "Agente"; Expression = { $_.agent } },
                @{Name = "Modelo"; Expression = { $_.model } },
                @{Name = "Status"; Expression = { $_.status } },
                @{Name = "Criada em"; Expression = { $_.createdAt } } |
            Format-Table -AutoSize
    }

    'show' {
        if ([string]::IsNullOrWhiteSpace($Id)) {
            throw "Informe o ID da tarefa. Exemplo: devflow.ps1 show -Id TASK-006"
        }

        $Task = Get-Task `
            -TasksPath $TasksPath `
            -TaskId $Id

        Write-Host "`n=== Detalhes da tarefa ===" -ForegroundColor Cyan

        Write-Host "`nIdentificação"
        Write-Host "ID:          $($Task.id)"
        Write-Host "Projeto:     $($Task.project)"
        Write-Host "Agente:      $($Task.agent)"
        Write-Host "Modelo:      $($Task.model)"
        Write-Host "Status:      $($Task.status)"

        Write-Host "`nDescrição"
        Write-Host $Task.description

        Write-Host "`nAmbiente"
        Write-Host "Projeto:     $($Task.projectPath)"
        Write-Host "Worktree:    $($Task.worktreePath)"
        Write-Host "Branch:      $($Task.branch)"

        Write-Host "`nDatas"
        Write-Host "Criada em:   $($Task.createdAt)"
        Write-Host "Atualizada:  $($Task.updatedAt)"

        Write-Host "`nExecução"

        if ($Task.execution) {
            Write-Host "PID:         $($Task.execution.workerProcessId)"
            Write-Host "Iniciada em: $($Task.execution.startedAt)"
            Write-Host "Finalizada:  $($Task.execution.finishedAt)"
            Write-Host "Exit Code:   $($Task.execution.exitCode)"
            Write-Host "Log:         $($Task.execution.logPath)"

            if ($Task.execution.error) {
                Write-Host "Erro:        $($Task.execution.error)" -ForegroundColor Red
            }
        }
        else {
            Write-Host "Informações de execução ainda não disponíveis."
        }
    }

    'cancel' {
        if ([string]::IsNullOrWhiteSpace($Id)) {
            throw "Informe o ID da tarefa. Exemplo: devflow.ps1 cancel -Id TASK-006"
        }

        try {
            $Task = Stop-DevFlowTask `
                -TasksPath $TasksPath `
                -TaskId $Id

            Write-Host "`nTarefa cancelada com sucesso" -ForegroundColor Green
            Write-Host "ID: $($Task.id)"
            Write-Host "Status: $($Task.status)"
        }
        catch {
            Write-Host "`nFalha ao cancelar tarefa." -ForegroundColor Red
            Write-Host $_.Exception.Message -ForegroundColor Red
        }
    }

    'cleanup' {
        Invoke-DevFlowCleanup `
            -DevFlowRoot $DevFlowRoot `
            -TasksPath $TasksPath `
            -LogsPath $LogsPath
    }

    'help' {
        Show-Help
        #--------------------------------------------------------------
        # Verificação do ambiente
        #--------------------------------------------------------------
        Write-Host "`n=== Ambiente DevFlow - Externo ==="

        $OpenCode = Test-OpenCode
        $Notification = Test-Notification
        Write-Host "OpenCode disponível: $($OpenCode.Available)"
        Write-Host "OpenCode encontrado: $($OpenCode.Path)"
        Write-Host "Versão: $($OpenCode.Version)"
        Write-Host "`n"
        Write-Host "Notificações disponíveis: $($Notification.Available)"
        Write-Host "Módulo: $($Notification.Name)"
        Write-Host "Versão: $($Notification.Version)"
        Write-Host "`n ================================="
    }
}
#--------------------------------------------------------------
# DevFlow - Script principal
#--------------------------------------------------------------
[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [ValidateSet('run', 'list', 'show', 'cancel', 'help')]
    [string]$Command = 'help',

    [string]$Model,
    [string]$Description,
    [string]$Id
)

$ErrorActionPreference = 'Stop'

#--------------------------------------------------------------
# Configuração do caminho do DevFlow e importação de funções utilitárias
#--------------------------------------------------------------
$DevFlowRoot = $PSScriptRoot
. (Join-Path $DevFlowRoot "src/utils/project.ps1")
. (Join-Path $DevFlowRoot "src/utils/task.ps1")
. (Join-Path $DevFlowRoot "src/service/worktree-service.ps1")
. (Join-Path $DevFlowRoot "src/service/opencode-service.ps1")
$TasksPath = Join-Path $DevFlowRoot "tasks"
$LogsPath = Join-Path $DevFlowRoot "logs"

#--------------------------------------------------------------
# Execução do comando selecionado
#--------------------------------------------------------------
switch ($Command) {
    'run' {
        $ProjectContext = Get-ProjectContext
        $TaskInput = Get-TaskInput `
            -Model $Model `
            -Description $Description

        Write-Host "`n=== Resumo da tarefa ==="
        Write-Host "Projeto: $($ProjectContext.Name)"
        Write-Host "Diretorio: $($ProjectContext.Path)"
        Write-Host "Agente: $($TaskInput.Agent)"
        Write-Host "Modelo: $($TaskInput.Model)"
        Write-Host "Descricao: $($TaskInput.Description)"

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
        Write-Host "Comando LIST selecionado."
    }

    'show' {
        Write-Host "Comando SHOW selecionado."
        Write-Host "ID: $Id"
    }

    'cancel' {
        Write-Host "Comando CANCEL selecionado."
        Write-Host "ID: $Id"
    }

    'help' {
        Show-Help
        #--------------------------------------------------------------
        # Verificação do ambiente
        #--------------------------------------------------------------
        Write-Host "`n=== Ambiente DevFlow - Externo ==="

        $OpenCode = Test-OpenCode
        $Notification = Test-Notification
        Write-Host "OpenCode disponivel: $($OpenCode.Available)"
        Write-Host "OpenCode encontrado: $($OpenCode.Path)"
        Write-Host "Versao: $($OpenCode.Version)"
        Write-Host "`n"
        Write-Host "Notificacoes disponiveis: $($Notification.Available)"
        Write-Host "Modulo: $($Notification.Name)"
        Write-Host "Versao: $($Notification.Version)"
        Write-Host "`n ================================="
    }
}
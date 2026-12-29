
#--------------------------------------------------------------
# Worker de execução de tarefas
#--------------------------------------------------------------
param(
    [Parameter(Mandatory = $true)]
    [string]$TaskId,

    [Parameter(Mandatory = $true)]
    [string]$TasksPath,

    [Parameter(Mandatory = $true)]
    [string]$DevFlowRoot
)

$ErrorActionPreference = 'Stop'

# Importar dependências
. (Join-Path $DevFlowRoot "src/utils/project.ps1")
. (Join-Path $DevFlowRoot "src/utils/task.ps1")
. (Join-Path $DevFlowRoot "src/service/worktree-service.ps1")
. (Join-Path $DevFlowRoot "src/service/opencode-service.ps1")
. (Join-Path $DevFlowRoot "src/service/notification-service.ps1")

try {
    # Recuperar tarefa
    $TaskFile = Join-Path $TasksPath "$TaskId.json"

    if (!(Test-Path $TaskFile)) {
        throw "Tarefa não encontrada: $TaskId"
    }

    # Aguardar o registro do PID pelo processo principal
    $Timeout = (Get-Date).AddSeconds(10)

    do {
        Start-Sleep -Milliseconds 100

        $Task = Get-Content $TaskFile -Raw | ConvertFrom-Json

        if ($Task.execution.workerProcessId -eq $PID) {
            break
        }

    } while ((Get-Date) -lt $Timeout)

    if ($Task.execution.workerProcessId -ne $PID) {
        throw "Não foi possível confirmar o registro do processo Worker."
    }

    $Task = Get-Content $TaskFile -Raw | ConvertFrom-Json

    # Registrar início da execução
    $Task = Update-Task `
        -TasksPath $TasksPath `
        -TaskId $TaskId `
        -Status "Running" `
        -StartedAt (Get-Date -Format "o")

    # Preparar Worktree
    Write-Host "Preparando ambiente..."

    $Worktree = New-TaskWorktree `
        -ProjectName $Task.project `
        -Agent $Task.agent `
        -TaskId $Task.id

    $Task = Update-Task `
        -TasksPath $TasksPath `
        -TaskId $TaskId `
        -WorktreePath $Worktree.worktreePath `
        -Branch $Worktree.branch

    # Executar OpenCode
    Write-Host "Iniciando OpenCode..."

    $ExecutionResult = Start-OpenCode `
        -WorktreePath $Task.worktreePath `
        -Model $Task.model `
        -Description $Task.description

    if (!$ExecutionResult.Success) {
        throw "OpenCode não concluiu a execução."
    }

    # Finalizar tarefa
    Update-Task `
        -TasksPath $TasksPath `
        -TaskId $TaskId `
        -Status "Completed" `
        -FinishedAt (Get-Date -Format "o") `
        -ExitCode $ExecutionResult.ExitCode | Out-Null

    Write-Host "Tarefa concluída com sucesso."
    
    # Enviar notificação de conclusão
    Send-TaskNotification `
        -TaskId $Task.id `
        -Status "Completed" `
        -Model $Task.model
}
catch {
    $ErrorMessage = $_.Exception.Message

    Write-Host "Falha na execução: $ErrorMessage" -ForegroundColor Red

    try {
        Update-Task `
            -TasksPath $TasksPath `
            -TaskId $TaskId `
            -Status "Failed" `
            -FinishedAt (Get-Date -Format "o") `
            -Error $ErrorMessage | Out-Null
        
        # Enviar notificação de falha
        Send-TaskNotification `
            -TaskId $Task.id `
            -Status "Failed" `
            -Model $Task.model `
            -Description $ErrorMessage
    }
    catch {
        Write-Warning "Não foi possível atualizar a tarefa: $($_.Exception.Message)"
    }

    exit 1
}

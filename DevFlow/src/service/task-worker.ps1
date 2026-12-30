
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
# Configuração de codificação
[Console]::InputEncoding = [System.Text.UTF8Encoding]::new($false)
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
$OutputEncoding = [System.Text.UTF8Encoding]::new($false)

# Importar dependências
. (Join-Path $DevFlowRoot "src/utils/project.ps1")
. (Join-Path $DevFlowRoot "src/utils/task.ps1")
. (Join-Path $DevFlowRoot "src/service/worktree-service.ps1")
. (Join-Path $DevFlowRoot "src/service/opencode-service.ps1")
. (Join-Path $DevFlowRoot "src/service/notification-service.ps1")
. (Join-Path $DevFlowRoot "src/service/delivery-service.ps1")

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
    # Iniciar processo de entrega
    $Task = Update-Task `
        -TasksPath $TasksPath `
        -TaskId $TaskId `
        -Status "Delivering" `
        -ExitCode $ExecutionResult.ExitCode

    Write-Host "OpenCode concluído. Iniciando entrega..."

    try {
        # Consultar Worktree
        $Worktree = Get-TaskWorktree `
            -ProjectName $Task.project `
            -Agent $Task.agent `
            -TaskId $Task.id `
            -WorktreePath $Task.worktreePath

        # Validar ambiente
        $Validation = Test-TaskDelivery -Worktree $Worktree

        if (!$Validation.CanDeliver) {
            throw $Validation.Reason
        }

        # Criar commit, push e Pull Request
        $Delivery = New-TaskDelivery `
            -ProjectName $Task.project `
            -Agent $Task.agent `
            -TaskId $Task.id `
            -WorktreePath $Task.worktreePath `
            -Description $Task.description

        if (!$Delivery.success -or !$Delivery.pullRequestUrl) {
            throw "O script não confirmou a criação do Pull Request."
        }

        # Registrar informações da entrega
        $DeliveryInfo = [PSCustomObject]@{
            commit           = $Delivery.commit
            pullRequestUrl   = $Delivery.pullRequestUrl
            pullRequestState = $Delivery.pullRequestState
            pushed           = $Delivery.pushed
            worktreeRemoved  = $false
            cleanupError     = $null
        }

        # Registrar entrega confirmada antes da limpeza
        $Task = Update-Task `
            -TasksPath $TasksPath `
            -TaskId $TaskId `
            -Status "Delivered" `
            -FinishedAt (Get-Date -Format "o") `
            -Delivery $DeliveryInfo

        Write-Host "Pull Request criado: $($Delivery.pullRequestUrl)"

        # Remover Worktree após confirmar o PR
        try {
            $Removal = Remove-TaskWorktree `
                -ProjectName $Task.project `
                -Agent $Task.agent `
                -TaskId $Task.id `
                -Delivery $Delivery

            $DeliveryInfo.worktreeRemoved = $Removal.success -and $Removal.branchRemoved

            if (!$Removal.success) {
                throw $Removal.error
            }

            Write-Host "Worktree removida com sucesso."
        }
        catch {
            $DeliveryInfo.cleanupError = $_.Exception.Message
            Write-Warning "PR criado, mas não foi possível remover a Worktree: $($_.Exception.Message)"
        }

        # Atualizar resultado final
        $Task = Update-Task `
            -TasksPath $TasksPath `
            -TaskId $TaskId `
            -Status "Delivered" `
            -Delivery $DeliveryInfo

        # Notificar conclusão
        Send-TaskNotification `
            -TaskId $Task.id `
            -Status "Completed" `
            -Model $Task.model `
            -Description "Pull Request: $($Delivery.pullRequestUrl)" `
            -PullRequestUrl $Delivery.pullRequestUrl
    }
    catch {
        $DeliveryError = $_.Exception.Message

        Update-Task `
            -TasksPath $TasksPath `
            -TaskId $TaskId `
            -Status "DeliveryFailed" `
            -FinishedAt (Get-Date -Format "o") `
            -Error $DeliveryError | Out-Null

        Write-Host "Falha na entrega: $DeliveryError" -ForegroundColor Red

        Send-TaskNotification `
            -TaskId $Task.id `
            -Status "Failed" `
            -Model $Task.model `
            -Description $DeliveryError
    }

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
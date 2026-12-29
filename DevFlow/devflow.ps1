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
$OpenCode = Test-OpenCode

Write-Host "OpenCode encontrado: $($OpenCode.Path)"
Write-Host "Versão: $($OpenCode.Version)"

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
            # Preparar o ambiente para a tarefa
            Write-Host "`nPreparando ambiente..."

            $Worktree = New-TaskWorktree `
                -ProjectName $Task.project `
                -Agent $Task.agent `
                -TaskId $Task.id

            $Task = Update-Task `
                -TasksPath $TasksPath `
                -TaskId $Task.id `
                -WorktreePath $Worktree.worktreePath `
                -Branch $Worktree.branch

            Write-Host "`n=== Ambiente preparado com sucesso ===" -ForegroundColor Green
            Write-Host "Tarefa:    $($Task.id)"
            Write-Host "Agente:    $($Task.agent)"
            Write-Host "Branch:    $($Task.branch)"
            Write-Host "Worktree:  $($Task.worktreePath)"
            Write-Host "Status:    $($Task.status)"

            # Inicia o OpenCode com os parâmetros fornecidos
            Write-Host "`nIniciando agente..."
            $ExecutionResult = Start-OpenCode `
                -WorktreePath $Task.worktreePath `
                -Model $Task.model `
                -Description $Task.description

            if ($ExecutionResult.Success) {
                $Task = Update-Task `
                    -TasksPath $TasksPath `
                    -TaskId $Task.id `
                    -Status "Completed"

                Write-Host "`nTarefa concluida com sucesso!" -ForegroundColor Green
                Write-Host "Status: $($Task.status)"
            }
        }
        catch {
            $OriginalError = $_.Exception.Message

            try {
                Update-Task `
                    -TasksPath $TasksPath `
                    -TaskId $Task.id `
                    -Status "Failed" | Out-Null
            }
            catch {
                Write-Warning "Nao foi possivel atualizar o status da tarefa: $($_.Exception.Message)"
            }

            Write-Host "`nFalha na preparacao ou inicializacao do agente." -ForegroundColor Red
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
    }
}

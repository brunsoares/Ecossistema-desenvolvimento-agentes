# --------------------------------------------------------------
# Função utiltária para criar um worktree para a tarefa - Script - new-worktree-agent.ps1
# --------------------------------------------------------------
function New-TaskWorktree {
    param(
        [Parameter(Mandatory = $true)]
        [string]$ProjectName,

        [Parameter(Mandatory = $true)]
        [string]$Agent,

        [Parameter(Mandatory = $true)]
        [string]$TaskId
    )

    $ScriptPath = Join-Path (Split-Path $DevFlowRoot -Parent) "Scripts/new-worktree-agent.ps1"

    if (!(Test-Path $ScriptPath)) {
        throw "Script de criação de Worktree nao encontrado: $ScriptPath"
    }

    try {
        $Output = & $ScriptPath `
            -ProjectName $ProjectName `
            -Agent $Agent `
            -Task $TaskId `
            -OutputFormat Json

        $Result = ($Output -join "`n") | ConvertFrom-Json

        if (!$Result.success) {
            throw $Result.error
        }

        return $Result
    }
    catch {
        throw "Falha ao criar Worktree: $($_.Exception.Message)"
    }
}

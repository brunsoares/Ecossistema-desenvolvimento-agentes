# --------------------------------------------------------------
# Função utilitária para consultar a Worktree de uma tarefa
# --------------------------------------------------------------
function Get-TaskWorktree {
    param(
        [Parameter(Mandatory = $true)]
        [string]$ProjectName,

        [Parameter(Mandatory = $true)]
        [string]$Agent,

        [Parameter(Mandatory = $true)]
        [string]$TaskId,

        [Parameter(Mandatory = $true)]
        [string]$WorktreePath
    )

    $ScriptPath = Join-Path (Split-Path $DevFlowRoot -Parent) "Scripts/get-worktree-agent.ps1"

    if (!(Test-Path -LiteralPath $ScriptPath)) {
        throw "Script de consulta da Worktree nao encontrado: $ScriptPath"
    }

    try {
        # Consultar Worktree pelo script existente
        $Output = & $ScriptPath `
            -ProjectName $ProjectName `
            -Agent $Agent `
            -Task $TaskId `
            -OutputFormat Json

        $Result = ($Output -join "`n") | ConvertFrom-Json

        if (!$Result.success) {
            throw $Result.error
        }

        # Localizar a Worktree correspondente à tarefa
        $Worktrees = @($Result.worktrees)

        if ($Worktrees.Count -ne 1) {
            throw "Era esperada uma Worktree para a tarefa $TaskId, mas foram encontradas $($Worktrees.Count)."
        }

        $Worktree = $Worktrees[0]

        # Validar se o caminho retornado corresponde ao registrado na tarefa
        $ExpectedPath = [System.IO.Path]::GetFullPath($WorktreePath).TrimEnd('\', '/')
        $ReturnedPath = [System.IO.Path]::GetFullPath($Worktree.Diretorio).TrimEnd('\', '/')

        if (!$ExpectedPath.Equals($ReturnedPath, [System.StringComparison]::OrdinalIgnoreCase)) {
            throw "O caminho da Worktree consultada nao corresponde ao caminho registrado na tarefa."
        }

        return $Worktree
    }
    catch {
        throw "Falha ao consultar Worktree da tarefa ${TaskId}: $($_.Exception.Message)"
    }
}

#--------------------------------------------------------------
# Função utilitária para verificar se a tarefa pode ser entregue
#--------------------------------------------------------------
function Test-TaskDelivery {
    param(
        [Parameter(Mandatory = $true)]
        [PSCustomObject]$Worktree
    )

    if ($Worktree.DiretorioAusente) {
        return [PSCustomObject]@{
            CanDeliver = $false
            Reason     = "Diretorio da Worktree nao encontrado."
        }
    }

    if ($Worktree.Bloqueada) {
        return [PSCustomObject]@{
            CanDeliver = $false
            Reason     = "Worktree bloqueada."
        }
    }

    return [PSCustomObject]@{
        CanDeliver = $true
        Reason     = "Worktree validada para entrega."
    }
}


#--------------------------------------------------------------
# Função utilitária para criar uma entrega (Pull Request) da tarefa
#--------------------------------------------------------------
function New-TaskDelivery {
    param(
        [Parameter(Mandatory = $true)]
        [string]$ProjectName,

        [Parameter(Mandatory = $true)]
        [string]$Agent,

        [Parameter(Mandatory = $true)]
        [string]$TaskId,

        [Parameter(Mandatory = $true)]
        [string]$WorktreePath,

        [Parameter(Mandatory = $true)]
        [string]$Description
    )

    $ScriptPath = Join-Path (Split-Path $DevFlowRoot -Parent) "Scripts/new-agent-pull-request.ps1"

    if (!(Test-Path -LiteralPath $ScriptPath)) {
        throw "Script de criacao de PR nao encontrado: $ScriptPath"
    }

    if (!(Test-Path -LiteralPath $WorktreePath)) {
        throw "Diretorio da Worktree nao encontrado: $WorktreePath"
    }

    try {
        Push-Location $WorktreePath

        $Output = & $ScriptPath `
            -ProjectName $ProjectName `
            -Agent $Agent `
            -Task $TaskId `
            -PullRequestBody $Description `
            -Mode Automatic `
            -OutputFormat Json

        $Result = ($Output -join "`n") | ConvertFrom-Json

        if (!$Result.success) {
            throw $Result.error
        }

        return $Result
    }
    catch {
        throw "Falha na entrega da tarefa ${TaskId}: $($_.Exception.Message)"
    }
    finally {
        Pop-Location
    }
}

#--------------------------------------------------------------
# Função utilitária para remover a Worktree de uma tarefa
#--------------------------------------------------------------
function Remove-TaskWorktree {
    param(
        [Parameter(Mandatory = $true)]
        [string]$ProjectName,

        [Parameter(Mandatory = $true)]
        [string]$Agent,

        [Parameter(Mandatory = $true)]
        [string]$TaskId,

        [Parameter(Mandatory = $true)]
        [PSCustomObject]$Delivery
    )

    # Impedir remocao sem confirmacao da entrega
    if (!$Delivery.success -or !$Delivery.pullRequestUrl) {
        throw "A Worktree nao pode ser removida: PR nao confirmado."
    }

    $ScriptPath = Join-Path (Split-Path $DevFlowRoot -Parent) "Scripts/remove-worktree-agent.ps1"

    if (!(Test-Path -LiteralPath $ScriptPath)) {
        throw "Script de remocao da Worktree nao encontrado: $ScriptPath"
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
        throw "Falha ao remover Worktree da tarefa ${TaskId}: $($_.Exception.Message)"
    }
}



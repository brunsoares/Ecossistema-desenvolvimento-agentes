# --------------------------------------------------------------
# Função utiltária para iniciar o OpenCode com os parametros da tarefa
# --------------------------------------------------------------
function Start-OpenCode {
    param(
        [Parameter(Mandatory = $true)]
        [string]$WorktreePath,

        [Parameter(Mandatory = $true)]
        [string]$Model,

        [Parameter(Mandatory = $true)]
        [string]$Description
    )

    if (!(Test-Path $WorktreePath)) {
        throw "Diretorio da Worktree nao encontrado: $WorktreePath"
    }

    $OpenCodeModel = "ollama/$Model"

    Push-Location $WorktreePath

    try {
        Write-Host "`nIniciando OpenCode..." -ForegroundColor Cyan
        Write-Host "Diretorio: $WorktreePath"
        Write-Host "Modelo: $OpenCodeModel"
        Write-Host "Agente: coordinator"
        Write-Host "Descricao: $Description"

        & opencode run `
            --model $OpenCodeModel `
            --agent coordinator `
            $Description

        $ExitCode = $LASTEXITCODE

        if ($ExitCode -ne 0) {
            throw "OpenCode encerrou com codigo de erro: $ExitCode"
        }

        return [PSCustomObject]@{
            Success  = $true
            ExitCode = $ExitCode
        }
    }
    finally {
        Pop-Location
    }
}

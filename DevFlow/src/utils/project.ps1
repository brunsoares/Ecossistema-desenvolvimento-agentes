# --------------------------------------------------------------
# Função utiltária para procurar o nome do projeto e diretório
# --------------------------------------------------------------
function Get-ProjectContext {
    param(
        [string]$CurrentPath = (Get-Location).Path
    )

    $GitRoot = git -C $CurrentPath rev-parse --show-toplevel 2>$null

    if ($LASTEXITCODE -ne 0 -or !$GitRoot) {
        throw "O diretório atual não pertence a um repositório Git."
    }

    $GitRoot = (Resolve-Path $GitRoot.Trim()).Path
    $ProjectName = Split-Path $GitRoot -Leaf

    return [PSCustomObject]@{
        Name = $ProjectName
        Path = $GitRoot
    }
}

# --------------------------------------------------------------
# Função utiltária para extrair o nome do agente a partir do modelo
# --------------------------------------------------------------
function Get-AgentName {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Model
    )

    $AgentName = $Model -split '[-:]', 2 | Select-Object -First 1

    return $AgentName.ToLower()
}

# --------------------------------------------------------------
# Função utiltária para exibir a ajuda do DevFlow
# --------------------------------------------------------------
function Show-Help {
    Write-Host "`nDevFlow - Gerenciador de tarefas com agentes de IA"
    Write-Host ""
    Write-Host "Comandos disponíveis:"
    Write-Host ""
    Write-Host "  run       Criar e iniciar uma tarefa"
    Write-Host "  list      Listar tarefas"
    Write-Host "  show      Consultar uma tarefa"
    Write-Host "  cancel    Cancelar uma tarefa"
    Write-Host "  cleanup   Remover Worktrees, branches locais, JSONs e logs"
    Write-Host "  help      Exibir esta ajuda"
    Write-Host ""
    Write-Host "Exemplos:"
    Write-Host ""
    Write-Host '  .\DevFlow.ps1 run -Model "qwen3.5:9b" -Description "Criar tela de usuários"'
    Write-Host '  .\DevFlow.ps1 list'
    Write-Host '  .\DevFlow.ps1 show -Id "TASK-001"'
    Write-Host '  .\DevFlow.ps1 cancel -Id "TASK-001"'
    Write-Host '  .\DevFlow.ps1 cleanup'
}

#--------------------------------------------------------------
# Função utiltária para verificar se o OpenCode está instalado
#--------------------------------------------------------------
function Test-OpenCode {
    $OpenCodeCommand = Get-Command "opencode" -ErrorAction SilentlyContinue

    if (!$OpenCodeCommand) {
        throw "OpenCode não encontrado. Verifique se está instalado e disponível no PATH."
    }

    try {
        $Version = & $OpenCodeCommand.Source --version 2>&1

        if ($LASTEXITCODE -ne 0) {
            throw "Código de saída: $LASTEXITCODE"
        }

        Test-OpenCodeEnvironment

        return [PSCustomObject]@{
            Available = $true
            Path    = $OpenCodeCommand.Source
            Version = ($Version -join " ").Trim()
        }
    }
    catch {
        throw "Não foi possível executar o OpenCode: $($_.Exception.Message)"
    }
}

#--------------------------------------------------------------
# Função utiltária para verificar se o ambiente do OpenCode está configurado
#--------------------------------------------------------------
function Test-OpenCodeEnvironment {
    $ConfigPath = Join-Path $HOME ".config/opencode/opencode.json"

    if (!(Test-Path $ConfigPath)) {
        Write-Warning "Configuração global do OpenCode não encontrada: $ConfigPath"
        return $false
    }

    Write-Host "Configuração global do OpenCode encontrada: $ConfigPath"
    return $true
}


#--------------------------------------------------------------
# Função utiltária para testar se o módulo BurntToast está disponível
#--------------------------------------------------------------
function Test-Notification {
    $Module = Get-Module -ListAvailable -Name BurntToast |
        Select-Object -First 1

    if (!$Module) {
        throw "Módulo BurntToast não encontrado. Instale com: Install-Module BurntToast -Scope CurrentUser"
    }

    try {
        Import-Module BurntToast -ErrorAction Stop
    }
    catch {
        throw "Falha ao carregar o módulo BurntToast: $($_.Exception.Message)"
    }

    return [PSCustomObject]@{
        Available = $true
        Name      = $Module.Name
        Version   = $Module.Version.ToString()
    }
}

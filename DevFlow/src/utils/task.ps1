# --------------------------------------------------------------
# Função utiltária para obter os inputs da tarefa
# --------------------------------------------------------------
function Get-TaskInput {
    param(
        [string]$Model,
        [string]$Description
    )

    if ([string]::IsNullOrWhiteSpace($Model)) {
        $Model = Read-Host "Modelo"
    }

    if ([string]::IsNullOrWhiteSpace($Model)) {
        throw "O modelo deve ser informado."
    }

    if ([string]::IsNullOrWhiteSpace($Description)) {
        $Description = Read-Host "Descricao"
    }

    if ([string]::IsNullOrWhiteSpace($Description)) {
        throw "A descricao da tarefa deve ser informada."
    }

    $Agent = Get-AgentName -Model $Model

    return [PSCustomObject]@{
        Model = $Model.Trim()
        Agent = $Agent
        Description = $Description.Trim()
    }
}

#--------------------------------------------------------------
# Função utiltária para gerar um novo ID de tarefa
#--------------------------------------------------------------
function New-TaskId {
    param(
        [Parameter(Mandatory = $true)]
        [string]$TasksPath
    )

    if (!(Test-Path $TasksPath)) {
        New-Item -ItemType Directory -Path $TasksPath -Force | Out-Null
    }

    $ExistingTasks = Get-ChildItem -Path $TasksPath -Filter "TASK-*.json" -File

    $LastNumber = 0

    foreach ($File in $ExistingTasks) {
        if ($File.BaseName -match '^TASK-(\d+)$') {
            $Number = [int]$Matches[1]

            if ($Number -gt $LastNumber) {
                $LastNumber = $Number
            }
        }
    }

    return "TASK-{0:D3}" -f ($LastNumber + 1)
}

#--------------------------------------------------------------
# Função utiltária para salvar a tarefa em um arquivo JSON
#--------------------------------------------------------------
function Save-Task {
    param(
        [Parameter(Mandatory = $true)]
        [string]$TasksPath,

        [Parameter(Mandatory = $true)]
        [object]$ProjectContext,

        [Parameter(Mandatory = $true)]
        [object]$TaskInput
    )

    $TaskId = New-TaskId -TasksPath $TasksPath

    $Now = Get-Date -Format "yyyy-MM-ddTHH:mm:ss"

    $Task = [PSCustomObject]@{
        id           = $TaskId
        project      = $ProjectContext.Name
        projectPath  = $ProjectContext.Path
        agent        = $TaskInput.Agent
        model        = $TaskInput.Model
        description  = $TaskInput.Description
        status       = "Created"
        createdAt    = $Now
        updatedAt    = $Now
        worktreePath = ""
        branch       = ""
    }

    $FilePath = Join-Path $TasksPath "$TaskId.json"
    $TempPath = "$FilePath.tmp"

    $Task | ConvertTo-Json -Depth 5 |
        Set-Content -Path $TempPath -Encoding UTF8

    Move-Item -Path $TempPath -Destination $FilePath

    return $Task
}

#--------------------------------------------------------------
# Função utiltária para atualizar uma tarefa existente em um arquivo JSON
#--------------------------------------------------------------
function Update-Task {
    param(
        [Parameter(Mandatory = $true)]
        [string]$TasksPath,

        [Parameter(Mandatory = $true)]
        [string]$TaskId,

        [string]$Status,
        [string]$WorktreePath,
        [string]$Branch
    )

    $FilePath = Join-Path $TasksPath "$TaskId.json"

    if (!(Test-Path $FilePath)) {
    throw "Tarefa não encontrada: $TaskId"
    }

    $Task = Get-Content $FilePath -Raw | ConvertFrom-Json

    if ($PSBoundParameters.ContainsKey('Status')) {
        $Task.status = $Status
    }

    if ($PSBoundParameters.ContainsKey('WorktreePath')) {
        $Task.worktreePath = $WorktreePath
    }

    if ($PSBoundParameters.ContainsKey('Branch')) {
        $Task.branch = $Branch
    }

    $Task.updatedAt = Get-Date -Format "yyyy-MM-ddTHH:mm:ss"

    $TempPath = "$FilePath.tmp"

    $Task | ConvertTo-Json -Depth 5 |
    Set-Content -Path $TempPath -Encoding UTF8

    Move-Item -Path $TempPath -Destination $FilePath -Force

    return $Task
}

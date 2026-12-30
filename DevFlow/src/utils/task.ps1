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
        [string]$Branch,

        [int]$WorkerProcessId,
        [string]$StartedAt,
        [string]$FinishedAt,
        [Nullable[int]]$ExitCode,
        [string]$LogPath,
        [string]$Error,

        [PSCustomObject]$Delivery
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

    if (!$Task.execution) {
        $Task | Add-Member -MemberType NoteProperty -Name execution -Value ([PSCustomObject]@{})
    }

    $ExecutionFields = @(
        'WorkerProcessId',
        'StartedAt',
        'FinishedAt',
        'ExitCode',
        'LogPath',
        'Error'
    )

    # Atualiza os campos de execução da tarefa com base nos parâmetros fornecidos
    foreach ($Field in $ExecutionFields) {
        if ($PSBoundParameters.ContainsKey($Field)) {
            $PropertyName = switch ($Field) {
                'WorkerProcessId' { 'workerProcessId' }
                'StartedAt'       { 'startedAt' }
                'FinishedAt'      { 'finishedAt' }
                'ExitCode'        { 'exitCode' }
                'LogPath'         { 'logPath' }
                'Error'           { 'error' }
            }

            if ($Task.execution.PSObject.Properties[$PropertyName]) {
                $Task.execution.$PropertyName = $PSBoundParameters[$Field]
            }
            else {
                $Task.execution | Add-Member `
                    -MemberType NoteProperty `
                    -Name $PropertyName `
                    -Value $PSBoundParameters[$Field]
            }
        }
    }

    # Se o parâmetro Delivery for fornecido, adiciona ou atualiza a propriedade delivery na tarefa
    if ($PSBoundParameters.ContainsKey('Delivery')) {
        if ($Task.PSObject.Properties['delivery']) {
            $Task.delivery = $Delivery
        }
        else {
            $Task | Add-Member `
                -MemberType NoteProperty `
                -Name delivery `
                -Value $Delivery
        }
    }

    $Task.updatedAt = Get-Date -Format "o"

    $TempPath = "$FilePath.tmp"

    $Task | ConvertTo-Json -Depth 5 |
        Set-Content -Path $TempPath -Encoding UTF8

    Move-Item -Path $TempPath -Destination $FilePath -Force

    return $Task
}

#--------------------------------------------------------------
# Função utilitária para recuperar todas as tarefas
#--------------------------------------------------------------
function Get-Tasks {
    param(
        [Parameter(Mandatory = $true)]
        [string]$TasksPath
    )

    # Valida se o diretório de tarefas existe
    if (!(Test-Path $TasksPath)) {
        return @()
    }

    $TaskFiles = Get-ChildItem -Path $TasksPath -Filter "TASK-*.json" -File

    $Tasks = foreach ($File in $TaskFiles) {
        Get-Content -Path $File.FullName -Raw | ConvertFrom-Json
    }

    return @($Tasks | Sort-Object createdAt -Descending)
}

#--------------------------------------------------------------
# Função utilitária para recuperar uma tarefa pelo ID
#--------------------------------------------------------------
function Get-Task {
    param(
        [Parameter(Mandatory = $true)]
        [string]$TasksPath,

        [Parameter(Mandatory = $true)]
        [string]$TaskId
    )

    # Valida se o diretório de tarefas existe
    if (!(Test-Path $TasksPath)) {
        throw "Diretorio de tarefas nao encontrado: $TasksPath"
    }

    $FilePath = Join-Path $TasksPath "$TaskId.json"

    # Valida se o arquivo da tarefa existe
    if (!(Test-Path $FilePath)) {
        throw "Tarefa nao encontrada: $TaskId"
    }

    return Get-Content -Path $FilePath -Raw | ConvertFrom-Json
}


#--------------------------------------------------------------
# Função utilitária para cancelar uma tarefa
#--------------------------------------------------------------
function Stop-DevFlowTask {
    param(
        [Parameter(Mandatory = $true)]
        [string]$TasksPath,

        [Parameter(Mandatory = $true)]
        [string]$TaskId
    )

    $Task = Get-Task -TasksPath $TasksPath -TaskId $TaskId

    # Valida status da tarefa antes de tentar cancelá-la
    if ($Task.status -notin @("Queued", "Running")) {
        throw "A tarefa $TaskId nao pode ser cancelada. Status atual: $($Task.status)"
    }

    $WorkerProcessId = $Task.execution.workerProcessId

    if (!$WorkerProcessId) {
        throw "PID do Worker nao encontrado para a tarefa $TaskId."
    }

    # Localizar e validar o processo antes de encerrá-lo
    $WorkerProcess = Get-CimInstance -ClassName Win32_Process `
        -Filter "ProcessId = $WorkerProcessId"

    if (!$WorkerProcess) {
        throw "Processo Worker nao encontrado. PID: $WorkerProcessId"
    }

    $CommandLine = $WorkerProcess.CommandLine

    if (
        $CommandLine -notmatch "task-worker\.ps1" -or
        $CommandLine -notmatch [regex]::Escape($TaskId)
    ) {
        throw "O processo encontrado nao corresponde ao Worker da tarefa $TaskId."
    }

    # Encerrar Worker e processos filhos, incluindo OpenCode
    & taskkill.exe /PID $WorkerProcessId /T /F | Out-Null

    if ($LASTEXITCODE -ne 0) {
        throw "Nao foi possivel encerrar o processo Worker. PID: $WorkerProcessId"
    }

    # Registrar cancelamento
    $Task = Update-Task `
        -TasksPath $TasksPath `
        -TaskId $TaskId `
        -Status "Cancelled" `
        -FinishedAt (Get-Date -Format "o") `
        -Error "Tarefa cancelada pelo usuario."

    return $Task
}



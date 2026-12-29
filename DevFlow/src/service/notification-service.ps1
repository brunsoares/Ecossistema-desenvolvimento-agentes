
#--------------------------------------------------------------
# Função utiltária para enviar notificações de tarefas - Externo - BurntToast
#--------------------------------------------------------------
function Send-TaskNotification {
    param(
        [Parameter(Mandatory = $true)]
        [string]$TaskId,

        [Parameter(Mandatory = $true)]
        [ValidateSet("Completed", "Failed")]
        [string]$Status,

        [Parameter(Mandatory = $true)]
        [string]$Model,

        [string]$Description
    )

    try {
        if (!(Get-Module -Name BurntToast)) {
            Import-Module BurntToast -ErrorAction Stop
        }

        switch ($Status) {
            "Completed" {
                $Title = "DevFlow - $Model - Tarefa concluida"
                $Message = "$TaskId foi concluida com sucesso."
            }

            "Failed" {
                $Title = "DevFlow - $Model - Falha na tarefa"
                $Message = "$TaskId apresentou um erro durante a execucao."
            }
        }

        if ($Description) {
            $Message += "`n$Description"
        }

        New-BurntToastNotification -Text $Title, $Message
    }
    catch {
        Write-Warning "Nao foi possivel enviar a notificacao: $($_.Exception.Message)"
    }
}

#--------------------------------------------------------------
# Função utilitária para enviar notificações de tarefas - BurntToast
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

        [string]$Description,
        [string]$PullRequestUrl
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

        # Notificação com abertura do Pull Request
        if ($PullRequestUrl) {
            $Text1 = New-BTText -Content $Title
            $Text2 = New-BTText -Content $Message

            $Binding = New-BTBinding -Children $Text1, $Text2
            $Visual = New-BTVisual -BindingGeneric $Binding

            $Content = New-BTContent `
                -Visual $Visual `
                -ActivationType Protocol `
                -Launch $PullRequestUrl

            Submit-BTNotification -Content $Content
        }
        else {
            New-BurntToastNotification -Text $Title, $Message
        }
    }
    catch {
        Write-Warning "Nao foi possivel enviar a notificacao: $($_.Exception.Message)"
    }
}

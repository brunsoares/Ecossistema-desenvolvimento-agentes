#--------------------------------------------------------------
# Serviço para consultar modelos disponíveis no Ollama
#--------------------------------------------------------------
function Get-OllamaModels {

    try {
        $Response = Invoke-RestMethod `
            -Uri "http://localhost:11434/api/tags" `
            -Method Get `
            -TimeoutSec 5 `
            -ErrorAction Stop

        $Models = @(
            $Response.models |
                Where-Object { ![string]::IsNullOrWhiteSpace($_.name) } |
                ForEach-Object { $_.name }
        )

        if ($Models.Count -eq 0) {
            throw "Nenhum modelo encontrado no Ollama."
        }

        return $Models
    }
    catch {
        throw "Não foi possível consultar os modelos do Ollama. Verifique se o Ollama esta instalado e em execução. Detalhes: $($_.Exception.Message)"
    }
}
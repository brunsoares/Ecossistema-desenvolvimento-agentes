#--------------------------------------------------------------
# Menu interativo para seleção de modelo
#--------------------------------------------------------------
function Show-ModelMenu {

    $Models = @(Get-OllamaModels)

    Write-Host ""
    Write-Host "================================" -ForegroundColor Cyan
    Write-Host "            DevFlow" -ForegroundColor Cyan
    Write-Host "================================" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "Modelos disponíveis:"
    Write-Host ""

    for ($i = 0; $i -lt $Models.Count; $i++) {
        Write-Host "[$($i + 1)] $($Models[$i])"
    }

    Write-Host ""

    do {
        $Selection = Read-Host "Selecione o modelo desejado"

        $Index = 0
        $ValidNumber = [int]::TryParse($Selection, [ref]$Index)

        if (
            !$ValidNumber -or
            $Index -lt 1 -or
            $Index -gt $Models.Count
        ) {
            Write-Host "Seleção inválida. Escolha um número da lista." -ForegroundColor Yellow
            $ValidSelection = $false
        }
        else {
            $ValidSelection = $true
        }

    } while (!$ValidSelection)

    return $Models[$Index - 1]
}
# Scripts operacionais

Esta pasta contém os scripts PowerShell utilizados pelo DevFlow para administrar Git Worktrees, branches e Pull Requests. Eles também podem ser executados manualmente para operações pontuais.

Os scripts são chamados pelos serviços do DevFlow e retornam saída legível (`Human`) ou estruturada (`Json`), conforme o parâmetro `OutputFormat`.

## Estrutura de diretórios esperada

Os scripts consideram que a pasta `DevFlow` está ao lado das pastas `Projetos` e `Worktrees`:

```text
Desenvolvimento/
├── DevFlow/
│   └── scripts/
│       ├── get-worktree-agent.ps1
│       ├── new-agent-pull-request.ps1
│       ├── new-worktree-agent.ps1
│       └── remove-worktree-agent.ps1
├── Projetos/
│   └── app/                 # Repositório Git principal
└── Worktrees/
    └── app/
        └── agent/
            └── gemma/
                └── TASK-001/
```

O nome do projeto corresponde ao nome da pasta do repositório em `Projetos`.

As Worktrees são criadas em:

```text
Worktrees/<Projeto>/agent/<agente>/<tarefa>
```

As branches seguem o padrão:

```text
agent/<agente>/<tarefa>
```

O nome do agente é normalizado para letras minúsculas.

## Formatos de saída

Os scripts que oferecem suporte a `OutputFormat` aceitam:

| Formato | Descrição                              | Utilização                           |
| ------- | -------------------------------------- | ------------------------------------ |
| `Human` | Saída formatada e legível no terminal. | Execução manual.                     |
| `Json`  | Saída estruturada em JSON.             | Integração e automação pelo DevFlow. |

O formato padrão é `Human`. Para executar os exemplos abaixo, abra o PowerShell na pasta `DevFlow/scripts`.

---

## 1. [`new-worktree-agent.ps1`](new-worktree-agent.ps1)

### Objetivo

Criar uma Git Worktree isolada e uma branch exclusiva para uma tarefa.

### O que o script executa

1. Localiza o repositório principal em `Projetos/<ProjectName>`.
2. Valida o repositório Git e a branch base.
3. Verifica se já existe uma Worktree ou branch para a tarefa.
4. Garante que `extensions.worktreeConfig` esteja habilitada.
5. Cria a branch `agent/<agente>/<tarefa>`.
6. Cria a Worktree em `Worktrees/<projeto>/agent/<agente>/<tarefa>`.
7. Configura a identidade Git local daquela Worktree.

### Parâmetros

| Parâmetro      | Obrigatório | Descrição                                                                                                                                     |
| -------------- | ----------- | --------------------------------------------------------------------------------------------------------------------------------------------- |
| `ProjectName`  | Sim         | Nome da pasta do repositório em `Projetos`.                                                                                                   |
| `Agent`        | Sim         | Identificador do agente.                                                                                                                      |
| `Task`         | Sim         | Identificador da tarefa.                                                                                                                      |
| `BaseBranch`   | Não         | Branch de origem. Quando omitida, o script tenta identificar a branch padrão do repositório remoto e utiliza a branch atual como alternativa. |
| `OutputFormat` | Não         | `Human` ou `Json`.                                                                                                                            |

### Exemplos

Criar uma Worktree:

```powershell
.\new-worktree-agent.ps1 `
    -ProjectName "app" `
    -Agent "Gemma" `
    -Task "TASK-001"
```

Utilizar uma branch base específica:

```powershell
.\new-worktree-agent.ps1 `
    -ProjectName "app" `
    -Agent "Qwen" `
    -Task "TASK-002" `
    -BaseBranch "develop"
```

Retornar JSON:

```powershell
.\new-worktree-agent.ps1 `
    -ProjectName "app" `
    -Agent "Gemma" `
    -Task "TASK-001" `
    -OutputFormat Json
```

Simular a operação:

```powershell
.\new-worktree-agent.ps1 `
    -ProjectName "app" `
    -Agent "Gemma" `
    -Task "TASK-001" `
    -WhatIf
```

---

## 2. [`get-worktree-agent.ps1`](get-worktree-agent.ps1)

### Objetivo

Consultar as Worktrees de um projeto e apresentar informações sobre seus agentes, tarefas, branches e estado dos diretórios.

O script é somente de consulta e não altera arquivos, branches ou Worktrees.

### Parâmetros

| Parâmetro      | Obrigatório | Descrição                                   |
| -------------- | ----------- | ------------------------------------------- |
| `ProjectName`  | Sim         | Nome da pasta do repositório em `Projetos`. |
| `Agent`        | Não         | Filtra pelo agente.                         |
| `Task`         | Não         | Filtra pela tarefa.                         |
| `OutputFormat` | Não         | `Human` ou `Json`.                          |

### Exemplos

Consultar todas as Worktrees:

```powershell
.\get-worktree-agent.ps1 -ProjectName "app"
```

Consultar uma tarefa específica em JSON:

```powershell
.\get-worktree-agent.ps1 `
    -ProjectName "app" `
    -Agent "Gemma" `
    -Task "TASK-001" `
    -OutputFormat Json
```

O resultado inclui informações de diretório, branch e estado da Worktree, conforme os dados retornados pelo Git.

---

## 3. [`remove-worktree-agent.ps1`](remove-worktree-agent.ps1)

### Objetivo

Remover a Worktree associada a um agente e tarefa e tentar excluir a branch local correspondente.

### Parâmetros

| Parâmetro      | Obrigatório | Descrição                                   |
| -------------- | ----------- | ------------------------------------------- |
| `ProjectName`  | Sim         | Nome da pasta do repositório em `Projetos`. |
| `Agent`        | Sim         | Identificador do agente.                    |
| `Task`         | Sim         | Identificador da tarefa.                    |
| `OutputFormat` | Não         | `Human` ou `Json`.                          |

### Exemplos

Remover uma Worktree:

```powershell
.\remove-worktree-agent.ps1 `
    -ProjectName "app" `
    -Agent "Gemma" `
    -Task "TASK-001"
```

Retornar JSON:

```powershell
.\remove-worktree-agent.ps1 `
    -ProjectName "app" `
    -Agent "Gemma" `
    -Task "TASK-001" `
    -OutputFormat Json
```

Simular a operação:

```powershell
.\remove-worktree-agent.ps1 `
    -ProjectName "app" `
    -Agent "Gemma" `
    -Task "TASK-001" `
    -WhatIf
```

### Observações

- A exclusão da branch local utiliza o modo seguro do Git (`git branch -d`).
- Se a branch possuir commits não integrados, o Git pode impedir sua exclusão.
- A remoção da Worktree não exclui a branch remota nem fecha um Pull Request.
- O script não realiza merge.

---

## 4. [`new-agent-pull-request.ps1`](new-agent-pull-request.ps1)

### Objetivo

Finalizar o trabalho realizado em uma Worktree, criando um commit quando necessário, publicando a branch e criando ou identificando um Pull Request no GitHub.

O script utiliza Git e GitHub CLI (`gh`).

### Parâmetros

| Parâmetro          | Obrigatório | Descrição                                 |
| ------------------ | ----------- | ----------------------------------------- |
| `ProjectName`      | Sim         | Nome do projeto localizado em `Projetos`. |
| `Agent`            | Sim         | Identificador do agente.                  |
| `Task`             | Sim         | Identificador da tarefa.                  |
| `CommitMessage`    | Não         | Mensagem do commit.                       |
| `PullRequestTitle` | Não         | Título do Pull Request.                   |
| `PullRequestBody`  | Não         | Corpo/descrição do Pull Request.          |
| `BaseBranch`       | Não         | Branch de destino.                        |
| `Mode`             | Não         | `Interactive` ou `Automatic`.             |
| `OutputFormat`     | Não         | `Human` ou `Json`.                        |

### Modos de execução

**Interactive** é o modo padrão. O script apresenta as alterações e solicita confirmação antes de prosseguir com a entrega.

```powershell
.\new-agent-pull-request.ps1 `
    -ProjectName "app" `
    -Agent "Gemma" `
    -Task "TASK-001"
```

**Automatic** executa o fluxo sem confirmação interativa. É o modo utilizado pelo DevFlow:

```powershell
.\new-agent-pull-request.ps1 `
    -ProjectName "app" `
    -Agent "Gemma" `
    -Task "TASK-001" `
    -Mode Automatic `
    -OutputFormat Json
```

### Simular a operação

O script suporta `-WhatIf` para simular as operações sem realizar as alterações:

```powershell
.\new-agent-pull-request.ps1 `
    -ProjectName "app" `
    -Agent "Gemma" `
    -Task "TASK-001" `
    -WhatIf
```

### Saída JSON

Quando executado com `-OutputFormat Json`, o resultado fornece dados para automação, incluindo sucesso, projeto, agente, tarefa, branch, commit, URL e estado do Pull Request, informação de push e eventual erro/etapa da falha.

### Comportamento e limites

- Cria commit quando existem alterações pendentes.
- Evita criar commit duplicado quando o trabalho já foi commitado.
- Publica a branch no GitHub.
- Verifica se já existe Pull Request para a branch antes de criar outro.
- Não executa testes, builds ou revisão técnica do código.
- Não aprova nem realiza merge do Pull Request.
- Não remove a Worktree; a remoção é responsabilidade do `remove-worktree-agent.ps1` e do fluxo coordenado pelo DevFlow.

---

## Dependências e responsabilidades

- **Git:** gerenciamento de repositórios, branches e Worktrees.
- **GitHub CLI (`gh`):** autenticação, publicação e operações de Pull Request.
- **DevFlow:** coordena quando os scripts são chamados e interpreta seus resultados JSON.

Para a integração automática, o usuário precisa ter o GitHub CLI instalado e autenticado. Execute `gh auth login` antes de utilizar a entrega de Pull Requests.

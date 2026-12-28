# Scripts de Gerenciamento de Agentes

Este diretório contém os scripts PowerShell responsáveis pelo gerenciamento do ambiente Git dos agentes de desenvolvimento.

O objetivo é permitir que cada agente trabalhe em ambientes isolados, utilizando Git Worktrees e branches próprias, sem interferir no diretório principal do projeto ou no trabalho de outros agentes.

## Estrutura utilizada

A organização dos diretórios segue este padrão:

```text
Desenvolvimento/
├── Projetos/
│   └── app/                         # Repositório principal
├── Worktrees/
│   └── app/
│       └── agent/
│           ├── gemma/
│           │   ├── TASK-001/
│           │   └── TASK-002/
│           └── qwen/
│               └── TASK-001/
├── Scripts/
│   ├── new-worktree-agent.ps1
│   ├── remove-worktree-agent.ps1
│   ├── get-worktree-agent.ps1
│   └── new-agent-pull-request.ps1
└── Templates/
```

Cada tarefa possui sua própria Worktree e branch, identificada pelo agente responsável.

O padrão de branches é:

```text
agent/<agente>/<tarefa>
```

Exemplos:

```text
agent/gemma/TASK-001
agent/gemma/TASK-002
agent/qwen/TASK-001
```

O nome do agente é normalizado para letras minúsculas.

## Formatos de saída

Os scripts que oferecem suporte a `OutputFormat` possuem dois formatos de saída.

| Formato | Descrição | Utilização |
|---|---|---|
| `Human` | Saída formatada e legível no terminal. | Execução manual. |
| `Json` | Saída estruturada em JSON. | Integração e automação pelo DevFlow. |

O formato padrão é `Human`.

Exemplo:

```powershell
.\get-worktree-agent.ps1 -ProjectName "app"
```

Para obter JSON:

```powershell
.\get-worktree-agent.ps1 `
    -ProjectName "app" `
    -OutputFormat Json
```

O formato JSON permite que outros processos interpretem os resultados sem depender da leitura de mensagens do terminal.

---

## 1. [new-worktree-agent.ps1](new-worktree-agent.ps1)

### Objetivo

Criar uma nova Git Worktree para um agente, permitindo que ele trabalhe em um ambiente isolado do repositório principal.

Cada tarefa possui sua própria Worktree e branch, permitindo execuções simultâneas do mesmo agente ou de agentes diferentes.

O script também configura a identidade Git específica da Worktree.

### O que o script executa

1. Recebe o nome do projeto, agente e tarefa.
2. Localiza o repositório principal em `Projetos`.
3. Valida o repositório Git.
4. Identifica e valida a branch base.
5. Verifica se já existe uma Worktree para a tarefa.
6. Verifica se a branch que será criada já existe.
7. Garante que `extensions.worktreeConfig` esteja habilitada.
8. Cria a branch no padrão `agent/<agente>/<tarefa>`.
9. Cria a Worktree no diretório correspondente.
10. Configura `user.name` e `user.email` individualmente para aquela Worktree.

A branch base pode ser identificada automaticamente, utilizando a referência padrão do repositório remoto, com fallback para a branch atual quando necessário.

### Parâmetros

| Parâmetro | Obrigatório | Descrição |
|---|---|---|
| `ProjectName` | Sim | Nome do projeto localizado em `Projetos`. |
| `Agent` | Sim | Identificador do agente, como `gemma` ou `qwen`. |
| `Task` | Sim | Identificador da tarefa. |
| `BaseBranch` | Não | Branch utilizada como origem. |
| `OutputFormat` | Não | Formato de saída: `Human` ou `Json`. |

### Exemplos de execução

**Human — criar Worktree:**

```powershell
.\new-worktree-agent.ps1 `
    -ProjectName "app" `
    -Agent "Gemma" `
    -Task "TASK-001"
```

**Human — utilizar outra branch base:**

```powershell
.\new-worktree-agent.ps1 `
    -ProjectName "app" `
    -Agent "Qwen" `
    -Task "TASK-002" `
    -BaseBranch "develop"
```

**Json — execução automatizada:**

```powershell
.\new-worktree-agent.ps1 `
    -ProjectName "app" `
    -Agent "Gemma" `
    -Task "TASK-001" `
    -OutputFormat Json
```

**WhatIf — simular a operação:**

```powershell
.\new-worktree-agent.ps1 `
    -ProjectName "app" `
    -Agent "Gemma" `
    -Task "TASK-001" `
    -WhatIf
```

O parâmetro `WhatIf` permite simular a operação sem criar efetivamente a Worktree ou a branch.

### Resultado esperado

```text
Worktrees/
└── app/
    └── agent/
        └── gemma/
            └── TASK-001/
```

Branch criada:

```text
agent/gemma/TASK-001
```

---

## 2. [get-worktree-agent.ps1](get-worktree-agent.ps1)

### Objetivo

Consultar e apresentar o estado das Worktrees vinculadas a um projeto.

Permite acompanhar os ambientes de trabalho dos agentes, suas branches e a existência de alterações pendentes.

### O que o script executa

1. Localiza o repositório principal.
2. Consulta as Worktrees registradas pelo Git.
3. Identifica a branch associada a cada Worktree.
4. Identifica o agente e a tarefa.
5. Consulta o estado de cada diretório utilizando `git status`.
6. Identifica alterações pendentes.
7. Apresenta as informações no formato solicitado.

### Parâmetros

| Parâmetro | Obrigatório | Descrição |
|---|---|---|
| `ProjectName` | Sim | Nome do projeto localizado em `Projetos`. |
| `Agent` | Não | Filtra as Worktrees pelo agente. |
| `Task` | Não | Filtra as Worktrees pela tarefa. |
| `OutputFormat` | Não | Formato de saída: `Human` ou `Json`. |

### Exemplos de execução

**Human — consultar todas as Worktrees:**

```powershell
.\get-worktree-agent.ps1 `
    -ProjectName "app"
```

**Json — consultar todas as Worktrees:**

```powershell
.\get-worktree-agent.ps1 `
    -ProjectName "app" `
    -OutputFormat Json
```

**Consultar somente um agente:**

```powershell
.\get-worktree-agent.ps1 `
    -ProjectName "app" `
    -Agent "Gemma"
```

**Consultar uma tarefa específica:**

```powershell
.\get-worktree-agent.ps1 `
    -ProjectName "app" `
    -Task "TASK-001"
```

**Consultar agente e tarefa utilizando JSON:**

```powershell
.\get-worktree-agent.ps1 `
    -ProjectName "app" `
    -Agent "Qwen" `
    -Task "TASK-001" `
    -OutputFormat Json
```

### Estados identificados

O script apresenta informações sobre:

- Worktree principal do projeto.
- Worktrees dos agentes.
- Branch associada.
- Diretório de trabalho.
- Existência de alterações pendentes.
- Estado do diretório.

O script é somente de consulta: não modifica arquivos, branches ou Worktrees.

---

## 3. [remove-worktree-agent.ps1](remove-worktree-agent.ps1)

### Objetivo

Remover uma Worktree de agente quando ela não for mais necessária.

Além de remover o diretório de trabalho, o script pode tentar excluir a branch local associada, desde que o Git permita uma exclusão segura.

### Comportamento esperado

1. Localizar o repositório principal.
2. Identificar a Worktree correspondente.
3. Validar se a operação pode ser realizada com segurança.
4. Remover a Worktree.
5. Tentar excluir a branch local utilizando `git branch -d`.
6. Apresentar o resultado da operação.

### Observações importantes

O Git utiliza `git branch -d` para realizar uma exclusão segura.

Se a branch possuir commits ainda não integrados, o Git poderá impedir sua exclusão.

Nesse cenário, a branch deve ser preservada para evitar perda acidental de trabalho.

A remoção da Worktree não significa necessariamente excluir a branch remota ou fechar um Pull Request. Essas operações são independentes.

---

## 4. [new-agent-pull-request.ps1](new-agent-pull-request.ps1)

### Objetivo

Automatizar a finalização do trabalho de um agente, realizando o commit das alterações, publicando a branch no GitHub e criando ou verificando um Pull Request.

O script centraliza as operações necessárias para disponibilizar o trabalho do agente para revisão humana.

### O que o script executa

1. Recebe o projeto, agente e tarefa.
2. Localiza e valida o contexto da Worktree atual.
3. Verifica se a branch corresponde à tarefa informada.
4. Identifica alterações pendentes.
5. Apresenta os arquivos que serão incluídos.
6. Solicita confirmação no modo interativo.
7. Cria o commit quando existem alterações pendentes.
8. Evita criar commits duplicados quando o trabalho já foi commitado.
9. Atualiza as referências da branch base.
10. Verifica os commits que precisam ser enviados.
11. Publica a branch no GitHub.
12. Verifica se já existe um Pull Request para a branch.
13. Cria um novo Pull Request quando necessário.
14. Retorna o resultado da operação.

O script utiliza Git e GitHub CLI (`gh`) para realizar as operações.

### Parâmetros

| Parâmetro | Obrigatório | Descrição |
|---|---|---|
| `ProjectName` | Sim | Nome do projeto localizado em `Projetos`. |
| `Agent` | Sim | Identificador do agente responsável. |
| `Task` | Sim | Identificador da tarefa. |
| `CommitMessage` | Não | Mensagem utilizada no commit. |
| `PullRequestTitle` | Não | Título do Pull Request. |
| `PullRequestBody` | Não | Descrição do Pull Request. |
| `BaseBranch` | Não | Branch de destino. |
| `Mode` | Não | Modo de execução: `Interactive` ou `Automatic`. |
| `OutputFormat` | Não | Formato de saída: `Human` ou `Json`. |
| `WhatIf` | Não | Simula a operação sem realizar alterações. |

### Modos de execução

#### Interactive

É o modo padrão.

O script apresenta as alterações identificadas e solicita confirmação antes de criar o commit e continuar com o push e a criação do Pull Request.

Exemplo:

```powershell
.\new-agent-pull-request.ps1 `
    -ProjectName "app" `
    -Agent "Gemma" `
    -Task "TASK-001"
```

#### Automatic

Executa o processo sem depender de confirmação interativa.

É indicado para integração com o DevFlow, desde que as permissões e validações necessárias estejam configuradas.

Exemplo:

```powershell
.\new-agent-pull-request.ps1 `
    -ProjectName "app" `
    -Agent "Gemma" `
    -Task "TASK-001" `
    -Mode Automatic
```

### Formatos de saída

**Human:**

```powershell
.\new-agent-pull-request.ps1 `
    -ProjectName "app" `
    -Agent "Gemma" `
    -Task "TASK-001"
```

Apresenta as informações de execução de maneira legível no terminal.

**Json:**

```powershell
.\new-agent-pull-request.ps1 `
    -ProjectName "app" `
    -Agent "Gemma" `
    -Task "TASK-001" `
    -Mode Automatic `
    -OutputFormat Json
```

Retorna um objeto JSON contendo informações como:

- `success`: indica se a operação foi concluída.
- `simulated`: indica se a execução foi simulada.
- `project`: projeto relacionado.
- `agent`: agente responsável.
- `task`: tarefa executada.
- `branch`: branch utilizada.
- `baseBranch`: branch de destino.
- `commit`: identificador do commit.
- `pullRequestUrl`: endereço do Pull Request.
- `pullRequestState`: estado do Pull Request.
- `existingPullRequest`: indica se o PR já existia.
- `pushed`: indica se houve publicação da branch.
- `committedThisRun`: indica se o commit foi criado nessa execução.
- `error`: detalhes de eventual falha.
- `stage`: etapa da operação.

O JSON permite que o DevFlow interprete o resultado e decida como prosseguir.

### Simulação com WhatIf

O parâmetro `WhatIf` permite verificar o que seria executado sem realizar as operações efetivas.

Exemplo:

```powershell
.\new-agent-pull-request.ps1 `
    -ProjectName "app" `
    -Agent "Gemma" `
    -Task "TASK-001" `
    -WhatIf
```

A simulação não deve criar commits, enviar branches ou criar Pull Requests.

### Retomada após falhas

O script permite continuar o processo quando o commit já foi criado, mas ainda não foi concluída a publicação da branch ou a criação do Pull Request.

Assim, não é necessário repetir o commit ou recriar a Worktree.

### Limites de responsabilidade

O script não:

- Executa testes automatizados ou builds.
- Realiza revisão técnica do código.
- Aprova Pull Requests.
- Executa merge.
- Remove automaticamente a Worktree.

A validação técnica deve acontecer antes da criação do Pull Request.

A revisão e integração do código continuam sendo responsabilidades do desenvolvedor.

---

## Considerações gerais

### Isolamento entre agentes

Cada agente possui Worktrees independentes por tarefa.

Isso permite que diferentes modelos trabalhem simultaneamente no mesmo projeto sem compartilhar o diretório de trabalho.

### Identidade dos commits

Cada Worktree possui sua própria identidade Git.

| Agente | `user.name` | `user.email` |
|---|---|---|
| Qwen | Agent Qwen | agent-qwen@agents.local |
| Gemma | Agent Gemma | agent-gemma@agents.local |

A identidade configurada na Worktree determina o autor dos commits. Ela é independente da conta utilizada para autenticar operações no GitHub.

### Autenticação GitHub

A autenticação do GitHub CLI e a integração com o Git são configuradas no ambiente do usuário.

É necessário possuir o Git e o GitHub CLI instalados e configurados corretamente.

Para consultar configurações relacionadas às credenciais Git:

```powershell
git config --show-origin --get-regexp "credential|url\..*\.insteadof"
```

### Fluxo operacional atual

1. Criar uma Worktree para o agente.
2. Executar o agente dentro de sua Worktree.
3. Realizar as implementações.
4. Executar as validações necessárias.
5. Criar o commit e publicar o Pull Request.
6. Revisar o Pull Request manualmente.
7. Após a conclusão do trabalho, remover a Worktree.

### Integração futura com DevFlow

Os scripts foram preparados para servir como ferramentas operacionais do DevFlow.

O DevFlow será responsável por coordenar o fluxo de execução, enquanto os scripts continuarão responsáveis pelas operações específicas de Git e GitHub.

A saída JSON será utilizada para comunicação entre esses componentes.

### Princípio de segurança

Os scripts automatizam operações repetitivas, mas preservam a revisão humana como etapa obrigatória do processo de integração.

Nenhum script realiza aprovação ou merge automático de Pull Requests.
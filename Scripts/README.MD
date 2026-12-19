# Scripts de Gerenciamento de Agentes

Este diretório contém os scripts PowerShell responsáveis pelo gerenciamento do ambiente Git dos agentes de desenvolvimento.

O objetivo é permitir que cada agente trabalhe em um ambiente isolado, utilizando Git Worktrees e branches próprias, sem interferir no diretório principal do projeto ou no trabalho de outros agentes e até mesmo do desenvolvedor.

## Estrutura utilizada

A organização dos diretórios segue este padrão:

```text
Desenvolvimento\
├── Projetos\
│   └── app\                       # Repositório principal
├── Worktrees\
│   └── app\
│       └── agents\
│           ├── qwen\              # Worktree do Qwen
│           └── gemma\             # Worktree do Gemma
├── Scripts\
│   ├── new-worktree-agent.ps1
│   ├── remove-worktree-agent.ps1
│   ├── get-worktree-agent.ps1
│   └── new-agent-pull-request.ps1
└── Templates\
```

Cada agente possui uma Worktree própria, associada a uma branch independente.

O padrão utilizado para nomear as branches é:

```text
agent/<agente>/<tarefa>
```

Exemplo:

```text
agent/gemma/test-worktree
agent/qwen/update-readme
```

---

## 1. [new-worktree-agent.ps1](new-worktree-agent.ps1)

### Objetivo

Criar uma nova Git Worktree para um agente, permitindo que ele trabalhe em um ambiente isolado do repositório principal.

O script também configura a identidade Git específica da Worktree, garantindo que os commits sejam identificados com o nome e e-mail do agente responsável.

### O que o script executa

1. Recebe o nome do projeto, agente e tarefa.
2. Localiza o repositório principal em `Projetos`.
3. Verifica se o repositório existe e se é um repositório Git válido.
4. Verifica se a branch base existe.
5. Verifica se já existe uma Worktree para o agente.
6. Verifica se a branch que será criada já existe.
7. Garante que a configuração `extensions.worktreeConfig` esteja habilitada no repositório.
8. Cria a branch seguindo o padrão `agent/<agente>/<tarefa>`.
9. Cria a Worktree no diretório correspondente ao agente.
10. Configura `user.name` e `user.email` individualmente para aquela Worktree.

A configuração `extensions.worktreeConfig` permite que cada Worktree mantenha suas próprias configurações Git, como a identidade utilizada nos commits, não afetando ou sendo afetado por demais agentes.

### Parâmetros

| Parâmetro | Obrigatório | Descrição |
|---|---|---|
| `ProjectName` | Sim | Nome do projeto localizado em `Projetos`. |
| `Agent` | Sim | Identificador do agente, como `qwen` ou `gemma`. |
| `Task` | Sim | Nome da tarefa que será utilizado na criação da branch. |
| `BaseBranch` | Não | Branch utilizada como origem. Padrão: `master`. |

### Exemplo de execução

Criar uma Worktree para o Gemma:

```powershell
.\new-worktree-agent.ps1 `
    -ProjectName "app" `
    -Agent "gemma" `
    -Task "test-worktree"
```

Criar uma Worktree para o Qwen utilizando outra branch base:

```powershell
.\new-worktree-agent.ps1 `
    -ProjectName "app" `
    -Agent "qwen" `
    -Task "update-readme" `
    -BaseBranch "develop"
```

### Resultado esperado

Após a execução, será criada uma estrutura semelhante a:

```text
Worktrees\
└── app\
    └── agents\
        └── gemma\
```

A Worktree estará associada à branch:

```text
agent/gemma/test-worktree
```

Os commits realizados nessa Worktree utilizarão a identidade Git configurada para o Gemma.

---

## 2. [get-worktree-agent.ps1](get-worktree-agent.ps1)

### Objetivo

Consultar e apresentar o estado das Worktrees vinculadas a um projeto.

O script facilita o acompanhamento dos ambientes de trabalho dos agentes, permitindo verificar quais Worktrees estão registradas, quais branches estão associadas e se existem alterações pendentes.

### O que o script executa

1. Localiza o repositório principal do projeto.
2. Consulta as Worktrees registradas pelo Git.
3. Identifica a branch associada a cada Worktree.
4. Consulta o estado de cada diretório utilizando `git status`.
5. Identifica se existem alterações pendentes.
6. Apresenta um resumo organizado das informações.

### Parâmetros

| Parâmetro | Obrigatório | Descrição |
|---|---|---|
| `ProjectName` | Sim | Nome do projeto localizado em `Projetos`. |

### Exemplo de execução

```powershell
.\get-worktree-agent.ps1 -ProjectName "app"
```

### Resultado esperado

O script apresenta informações semelhantes a:

```text
Projeto: app

Worktrees encontradas:

Projeto principal
Branch: master
Estado: Limpo

Agente: gemma
Branch: agent/gemma/test-worktree
Estado: Alterações pendentes

Agente: qwen
Branch: agent/qwen/update-readme
Estado: Limpo
```

A saída exata depende das Worktrees e alterações existentes no projeto.

**Esse script é somente de consulta: não modifica arquivos, branches ou Worktrees.**

---

## 3. [remove-worktree-agent.ps1](remove-worktree-agent.ps1)

### Objetivo

Remover a Worktree de um agente quando ela não for mais necessária.

Além de remover o diretório de trabalho, o script tenta excluir a branch local associada, desde que o Git permita uma exclusão segura.

### O que o script executa

1. Recebe o projeto e o agente.
2. Localiza o repositório principal.
3. Consulta as Worktrees registradas pelo Git.
4. Identifica a Worktree correspondente ao agente.
5. Remove a Worktree utilizando `git worktree remove`.
6. Tenta excluir a branch local associada utilizando `git branch -d`.
7. Apresenta o resultado da operação.

### Parâmetros

| Parâmetro | Obrigatório | Descrição |
|---|---|---|
| `ProjectName` | Sim | Nome do projeto localizado em `Projetos`. |
| `Agent` | Sim | Identificador do agente cuja Worktree será removida. |

### Exemplo de execução

Remover a Worktree do Gemma:

```powershell
.\remove-worktree-agent.ps1 `
    -ProjectName "app" `
    -Agent "gemma"
```

### Comportamento em relação às branches

O script utiliza `git branch -d`, que realiza uma exclusão segura.

Isso significa que, se a branch ainda possuir commits não integrados à branch base, o Git poderá impedir sua exclusão.

Nesse cenário:

- A Worktree poderá ser removida normalmente.
- A branch local será preservada.
- O script apresentará um aviso informando que a branch não pôde ser excluída.

A exclusão forçada não é realizada automaticamente, evitando a perda acidental de trabalho.

**Importante:** remover uma Worktree não significa necessariamente excluir a branch remota ou fechar um Pull Request. Essas operações são independentes.

---

## 4. [new-agent-pull-request.ps1](new-agent-pull-request.ps1)

### Objetivo

Automatizar a finalização do trabalho de um agente, realizando o commit das alterações, publicando a branch no GitHub e criando um Pull Request.

Esse script centraliza as operações necessárias para disponibilizar o trabalho do agente para revisão humana.

### O que o script executa

1. Recebe o projeto, agente e informações do commit e Pull Request.
2. Localiza a Worktree correspondente ao agente.
3. Verifica o estado do repositório.
4. Apresenta as alterações identificadas.
5. Executa `git add -A` para adicionar as alterações ao staging.
6. Apresenta um resumo das alterações preparadas para commit.
7. Solicita confirmação antes de realizar o commit.
8. Cria o commit quando existem alterações preparadas.
9. Evita criar um commit duplicado quando não existem novas alterações locais e já há commits na branch.
10. Publica a branch no repositório remoto utilizando `git push`.
11. Verifica se já existe um Pull Request aberto para a branch.
12. Caso não exista, cria um novo Pull Request utilizando o GitHub CLI.

O script utiliza o GitHub CLI instalado no Windows para executar as operações relacionadas ao Pull Request.

**Importante: é necessário que o ambiente esteja com Github CLI configurado corretamente e com a autenticação válida, em alguns casos pode ser necessário rodar o comando abaixo para equalizar as configurações de autenticação**
```
git config --show-origin --get-regexp "credential|url\..*\.insteadof"
```


### Parâmetros

| Parâmetro | Obrigatório | Descrição |
|---|---|---|
| `ProjectName` | Sim | Nome do projeto localizado em `Projetos`. |
| `Agent` | Sim | Identificador do agente responsável. |
| `CommitMessage` | Sim | Mensagem utilizada no commit. |
| `Title` | Sim | Título do Pull Request. |
| `Body` | Sim | Descrição do Pull Request. |
| `BaseBranch` | Não | Branch de destino do Pull Request. Padrão: `master`. |

### Exemplo de execução

```powershell
.\new-agent-pull-request.ps1 `
    -ProjectName "app" `
    -Agent "gemma" `
    -CommitMessage "docs: add project documentation" `
    -Title "Add project documentation" `
    -Body "Adds the initial project documentation."
```

Criar um Pull Request direcionado para outra branch:

```powershell
.\new-agent-pull-request.ps1 `
    -ProjectName "app" `
    -Agent "qwen" `
    -CommitMessage "feat: implement user validation" `
    -Title "Implement user validation" `
    -Body "Implements the user validation flow." `
    -BaseBranch "develop"
```

### Confirmação antes do commit

Antes de criar o commit, o script apresenta um resumo das alterações preparadas e solicita uma confirmação.

Isso permite interromper a operação antes de registrar as alterações caso algo inesperado tenha sido identificado.

### Resultado esperado

Ao finalizar corretamente, o script:

- Registra as alterações em um commit, quando necessário.
- Publica a branch no GitHub.
- Cria o Pull Request, caso ainda não exista um aberto para aquela branch.
- Apresenta o resultado da operação.

### Limites de responsabilidade

O script não executa as seguintes operações:

- Não executa testes automatizados ou builds.
- Não realiza revisão técnica do código.
- Não aprova Pull Requests.
- Não realiza merge.
- Não remove automaticamente a Worktree.

A validação técnica deve acontecer antes da execução desse script, e a revisão e integração do código continuam sendo responsabilidades do desenvolvedor.

---

## Considerações gerais

### Isolamento entre agentes

Cada agente possui sua própria Worktree e branch. Isso permite que os modelos trabalhem simultaneamente no mesmo projeto sem compartilhar o diretório de trabalho.

### Identidade dos commits

Cada Worktree possui sua própria identidade Git, por exemplo:

| Agente | `user.name` | `user.email` |
|---|---|---|
| Qwen | Agent Qwen | agent-qwen@agents.local |
| Gemma | Agent Gemma | agent-gemma@agents.local |

A identidade configurada na Worktree determina o autor dos commits. Ela é independente da conta utilizada para autenticar operações no GitHub.

### Autenticação GitHub

A autenticação do GitHub CLI e a integração com o Git são configuradas no ambiente do usuário. Portanto, não é necessário autenticar cada agente individualmente.

### Fluxo operacional atual

O fluxo previsto para utilização dos scripts é:

1. Criar uma Worktree para o agente.
2. Executar o agente dentro de sua Worktree.
3. Realizar as implementações e validações necessárias.
4. Executar o script de criação do Pull Request.
5. Revisar o Pull Request manualmente.
6. Após a conclusão ou encerramento do Pull Request, remover a Worktree.

**Próximos passos:** deixar automatizado a exclusão da worktree pelo fluxo do agente e do pull request.

### Princípio de segurança

Os scripts automatizam operações Git repetitivas, mas preservam a revisão humana como etapa obrigatória do processo de integração.

**Nenhum script realiza aprovação ou merge automático de Pull Requests.**
# DevFlow

O DevFlow é uma ferramenta de linha de comando para delegar tarefas de desenvolvimento a agentes de IA utilizando o OpenCode. Ele organiza cada execução em uma Git Worktree isolada e acompanha o ciclo da tarefa até a criação de um Pull Request.

O objetivo é automatizar tarefas repetitivas sem retirar do desenvolvedor o controle sobre a revisão e integração do código.

## Funcionalidades

- Identifica automaticamente o repositório Git a partir do diretório atual.
- Registra tarefas com identificadores incrementais (`TASK-001`, `TASK-002`...).
- Cria uma Worktree e uma branch isoladas para cada tarefa.
- Executa o OpenCode em um processo independente, liberando o terminal.
- Registra status, PID e logs de execução.
- Após a execução, consulta a Worktree e realiza a entrega automática por commit, push e Pull Request.
- Remove a Worktree após confirmar a criação do Pull Request.
- Envia notificações do Windows; quando há um PR, a notificação permite abrir sua URL.
- Permite listar, consultar e cancelar tarefas.
- Disponibiliza uma limpeza avançada de Worktrees, branches locais, registros JSON e logs.
- Disponibiliza uma limpeza avançada de Worktrees, branches locais, registros JSON e logs.

## Requisitos

O DevFlow foi desenvolvido para Windows e PowerShell. O ambiente precisa ter:

| Dependência                  | Finalidade                                            |
| ---------------------------- | ----------------------------------------------------- |
| Windows PowerShell           | Executar o DevFlow e os workers                       |
| Git                          | Repositórios, branches e Worktrees                    |
| GitHub CLI (`gh`)            | Autenticação e criação de Pull Requests               |
| OpenCode CLI                 | Executar os agentes                                   |
| Ollama                       | Disponibilizar os modelos locais usados pelo OpenCode |
| Módulo PowerShell BurntToast | Exibir notificações do Windows                        |

O `git`, `gh` e `opencode` precisam estar disponíveis no `PATH`.

O GitHub CLI deve estar autenticado com uma conta que tenha permissão para publicar branches e criar Pull Requests nos repositórios utilizados.

O Ollama deve estar em execução e os modelos escolhidos precisam estar disponíveis localmente. O OpenCode também precisa estar configurado para utilizar o Ollama e possuir o agente `coordinator`, utilizado pelo DevFlow.

## Instalação

### 1. Preparar as ferramentas

Instale e configure as dependências listadas acima:

- Git
- GitHub CLI
- Ollama
- OpenCode

Autentique o GitHub CLI:

```powershell
gh auth login
```

Instale o módulo de notificações no escopo do usuário:

```powershell
Install-Module BurntToast -Scope CurrentUser
```

Confirme que os comandos estão disponíveis:

```powershell
git --version
gh --version
ollama --version
opencode --version
```

### 2. Organizar os diretórios

O DevFlow e as pastas de projetos devem seguir esta estrutura. Os diretórios `DevFlow`, `Projetos` e `Worktrees` precisam ficar no mesmo diretório pai:

```text
Desenvolvimento/
├── DevFlow/
│   ├── devflow.ps1
│   ├── scripts/
│   ├── src/
│   ├── tasks/
│   └── logs/
├── Projetos/
│   ├── projeto-a/
│   └── projeto-b/
└── Worktrees/
```

Extraia a pasta `DevFlow` para esse local.

Cada projeto utilizado pelo DevFlow deve estar em `Projetos/<nome-do-projeto>` e ser um repositório Git válido. O nome da pasta é utilizado como nome do projeto.

Os diretórios `tasks` e `logs` são criados/utilizados dentro da pasta DevFlow para armazenar os registros e logs das execuções.

### 3. Configurar o OpenCode e os modelos

Configure o OpenCode para utilizar o Ollama e disponibilizar o agente `coordinator`. O DevFlow chama o OpenCode com esse agente e com o modelo informado na criação da tarefa.

Verifique se o modelo desejado está disponível no Ollama. Por exemplo:

```powershell
ollama list
```

O nome informado ao DevFlow deve corresponder ao identificador do modelo instalado, incluindo sua tag quando aplicável, por exemplo `qwen3.5:9b`.

A configuração global do OpenCode é esperada em:

```text
~/.config/opencode/opencode.json
```

O DevFlow verifica a existência desse arquivo durante a validação do ambiente. A configuração do provedor Ollama e do agente `coordinator` é responsabilidade da instalação do OpenCode.

### 4. Executar o DevFlow

Abra o PowerShell dentro de um projeto Git localizado em `Desenvolvimento/Projetos`:

```powershell
cd C:\Desenvolvimento\Projetos\projeto-a
```

Execute o script principal:

```powershell
& ..\..\DevFlow\devflow.ps1 help
```

Se a política de execução do PowerShell bloquear scripts locais, pode executar o comando com uma política restrita ao processo:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ..\..\DevFlow\devflow.ps1 help
```

## Utilização

Execute os comandos a partir da pasta de um repositório Git que esteja dentro de `Projetos`.

### Criar e iniciar uma tarefa

```powershell
& ..\..\DevFlow\devflow.ps1 run `
    -Model "qwen3.5:9b" `
    -Description "Descreva aqui a tarefa que o agente deve executar"
```

O DevFlow identifica o projeto pelo repositório atual, registra a tarefa e inicia sua execução em segundo plano. O terminal é liberado enquanto o worker continua trabalhando.

O modelo deve estar disponível no Ollama e configurado para uso pelo OpenCode.

### Listar tarefas

```powershell
& ..\..\DevFlow\devflow.ps1 list
```

### Consultar uma tarefa

```powershell
& ..\..\DevFlow\devflow.ps1 show -Id "TASK-001"
```

### Cancelar uma tarefa

```powershell
& ..\..\DevFlow\devflow.ps1 cancel -Id "TASK-001"
```

### Limpeza geral (uso avançado)

```powershell
& ..\..\DevFlow\devflow.ps1 cleanup
```

O comando remove as Worktrees e branches locais identificadas como gerenciadas pelo DevFlow, além dos arquivos JSON em `tasks` e dos arquivos `.log` em `logs`. Branches remotas e Pull Requests são preservados.

A operação exige digitar `LIMPAR` para confirmar. Worktrees podem conter alterações não entregues; a remoção forçada descarta seu conteúdo local. O comando interrompe a operação se identificar um Worker ainda em execução ou se não conseguir validar um registro ativo.

### Exibir ajuda

```powershell
& ..\..\DevFlow\devflow.ps1 help
```

O comando `help` também apresenta a validação das dependências externas OpenCode e BurntToast.

## Fluxo de execução

1. O desenvolvedor executa `run` dentro de um repositório Git.
2. O DevFlow identifica o projeto e registra a tarefa em `tasks/TASK-XXX.json`.
3. Uma Worktree e uma branch exclusivas são criadas para a tarefa.
4. Um worker independente inicia o OpenCode dentro da Worktree.
5. O worker acompanha o resultado e registra o status e os logs.
6. Se a execução terminar com sucesso, o DevFlow valida a Worktree e chama o script de entrega.
7. O script de entrega realiza commit quando necessário, push e criação ou identificação do Pull Request.
8. Após confirmar a entrega, o DevFlow tenta remover a Worktree.
9. O resultado é registrado e uma notificação é enviada.

A branch segue o padrão:

```text
agent/<agente>/<tarefa>
```

O nome do agente é derivado do identificador do modelo. Cada tarefa possui sua própria Worktree, branch, arquivo de registro e log.

## Estrutura do projeto

```text
DevFlow/
├── devflow.ps1
├── scripts/
│   ├── get-worktree-agent.ps1
│   ├── new-agent-pull-request.ps1
│   ├── new-worktree-agent.ps1
│   ├── remove-worktree-agent.ps1
│   └── README.MD
├── src/
│   ├── service/
│   │   ├── cleanup-service.ps1
│   │   ├── delivery-service.ps1
│   │   ├── notification-service.ps1
│   │   ├── opencode-service.ps1
│   │   ├── task-worker.ps1
│   │   └── worktree-service.ps1
│   └── utils/
│       ├── project.ps1
│       └── task.ps1
├── tasks/
└── logs/
```

- `devflow.ps1`: ponto de entrada e interface de linha de comando.
- `src/service`: execução do OpenCode, gerenciamento e limpeza das Worktrees, entrega, notificações e worker.
- `src/utils`: identificação do projeto, validação do ambiente e persistência/consulta das tarefas.
- `scripts`: scripts operacionais de Git Worktree e GitHub utilizados pelos serviços.
- `tasks`: arquivos JSON com os dados e status das tarefas.
- `logs`: saída padrão e erros dos workers.

Para detalhes dos scripts operacionais, consulte [`scripts/README.MD`](scripts/README.MD).

## Entrega e revisão

O DevFlow automatiza a criação do Pull Request, mas não aprova nem realiza merge. O Pull Request deve ser revisado pelo desenvolvedor antes da integração.

Se a execução do agente ou a entrega falhar, consulte o status da tarefa e seus logs. Uma falha na entrega não deve ser tratada como confirmação de que o código foi publicado.

## Observações

- O DevFlow depende da estrutura de diretórios descrita na instalação: `DevFlow`, `Projetos` e `Worktrees` compartilham o mesmo diretório pai.
- Os scripts e serviços são executados com as permissões do usuário atual; não é necessário executar o PowerShell como administrador para o fluxo normal.
- A execução de mais de uma tarefa é suportada pela arquitetura de workers independentes, mas o número prático de agentes simultâneos depende dos recursos disponíveis e dos modelos carregados.
- Esta versão é voltada ao uso local no Windows. A configuração de dependências, credenciais GitHub, modelos e OpenCode é feita no ambiente de cada usuário.

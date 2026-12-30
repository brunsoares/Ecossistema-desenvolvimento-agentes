# Ecossistema de Agentes de IA

Ambiente de desenvolvimento voltado à utilização e automação de agentes de inteligência artificial para auxiliar no desenvolvimento de software.

O ecossistema organiza projetos, ferramentas e templates, permitindo delegar tarefas a agentes de IA em ambientes isolados.

## Estrutura

- **DevFlow:** ferramenta responsável pelo gerenciamento e execução das tarefas dos agentes de IA.
- **Projetos:** diretório destinado aos projetos de desenvolvimento.
- **Templates:** modelos de referência para criação de Rules, Skills e Agents.
- **Worktree:** diretório utilizado para armazenar os ambientes isolados de trabalho criados pelo DevFlow.

## Funcionamento

O DevFlow utiliza os projetos cadastrados como base para executar tarefas com agentes de IA. Cada tarefa é executada em uma Worktree independente, permitindo alterações isoladas e posterior entrega por meio de Pull Requests.

## Objetivo

Centralizar ferramentas e recursos necessários para construir um ambiente de desenvolvimento assistido por agentes de IA, priorizando organização, isolamento e automação.

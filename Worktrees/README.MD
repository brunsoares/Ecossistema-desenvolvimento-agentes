# Worktrees - Ambientes Isolados dos Agentes

## Objetivo

A pasta `Worktrees` armazena os ambientes de trabalho isolados dos agentes de desenvolvimento.

Utilizamos Git Worktrees para permitir que diferentes agentes trabalhem simultaneamente no mesmo projeto, cada um com seu próprio diretório de trabalho e branch, sem interferir nos arquivos ou nas alterações dos demais.

Diferentemente de criar uma cópia independente do repositório para cada agente, o Git Worktree permite compartilhar a estrutura e o histórico do mesmo repositório, mantendo diretórios de trabalho separados.

## Estrutura

A organização segue o seguinte padrão:

```text
Worktrees\
└── <projeto>\
    └── agents\
        ├── <modelo 01>\
        └── <modelo 02>\
```

Exemplo:

```text
Worktrees\
└── app\
    └── agents\
        ├── qwen\
        └── gemma\
```

Cada diretório representa uma Worktree independente, associada a um agente e a uma branch específica.

O repositório principal permanece separado em `Projetos`, sendo utilizado como origem para a criação das Worktrees.

## Funcionamento e isolamento

Cada agente trabalha exclusivamente dentro do diretório de sua própria Worktree.

Quando uma Worktree é criada:

- O Git associa o diretório a uma branch específica.
- O agente passa a trabalhar sobre os arquivos daquela Worktree.
- As alterações realizadas ficam restritas ao seu diretório de trabalho.
- Os commits são registrados na branch associada.
- A identidade Git é configurada individualmente para cada agente.

Por exemplo:

| Agente | Diretório | Branch |
|---|---|---|
| Qwen | `Worktrees/app/agents/qwen` | `agent/qwen/<tarefa>` |
| Gemma | `Worktrees/app/agents/gemma` | `agent/gemma/<tarefa>` |

Isso permite que os agentes modifiquem arquivos com o mesmo nome, trabalhem em funcionalidades diferentes e mantenham alterações independentes.

**Importante:** o isolamento é feito no nível do diretório de trabalho e das branches Git. As Worktrees continuam compartilhando o mesmo repositório Git, incluindo seu histórico e objetos internos. Portanto, não são repositórios completamente independentes.

## Comportamento durante alterações

Quando um agente modifica arquivos dentro de sua Worktree, essas alterações não aparecem automaticamente nos diretórios dos outros agentes ou no diretório principal do projeto.

O fluxo funciona da seguinte maneira:

1. O agente recebe uma tarefa e trabalha em sua própria Worktree.
2. As alterações ficam registradas como modificações locais naquela Worktree.
3. Após a implementação e validação, o agente realiza o commit na própria branch.
4. A branch pode ser publicada no GitHub e disponibilizada por meio de um Pull Request.
5. O desenvolvedor revisa as alterações e decide se serão integradas ao projeto principal.

As alterações somente passam a fazer parte da branch principal após a integração do Pull Request.

Caso dois agentes precisem modificar o mesmo arquivo, suas alterações continuam independentes enquanto estiverem em branches distintas. Entretanto, durante a integração, poderão ocorrer conflitos que precisarão ser resolvidos pelo desenvolvedor.

## Remoção de uma Worktree

Quando o trabalho de um agente é concluído e não existe mais necessidade de manter seu ambiente de desenvolvimento, a Worktree pode ser removida.

A remoção é realizada pelo script `remove-worktree-agent.ps1`.

O processo remove o diretório de trabalho e tenta excluir a branch local associada, desde que ela possa ser excluída com segurança pelo Git.

Alguns pontos importantes:

- Remover uma Worktree não significa necessariamente excluir sua branch.
- Branches com commits ainda não integrados podem ser preservadas pelo Git.
- A remoção da Worktree não exclui automaticamente a branch remota.
- Pull Requests existentes não são fechados automaticamente.
- Commits publicados no GitHub continuam disponíveis enquanto a branch remota existir.

Por isso, a remoção deve acontecer após a revisão e o encerramento do Pull Request, evitando descartar um ambiente que ainda possa ser necessário para correções.

## Limites do isolamento

Embora as Worktrees permitam que os agentes trabalhem de maneira independente, existem algumas limitações:

- **Compartilhamento do repositório:** todas as Worktrees pertencem ao mesmo repositório Git e compartilham seu histórico e objetos.
- **Branches exclusivas:** uma mesma branch não pode ser utilizada simultaneamente por duas Worktrees.
- **Conflitos de integração:** alterações independentes podem gerar conflitos quando integradas à mesma branch.
- **Arquivos externos ao Git:** arquivos ignorados ou não versionados não são necessariamente compartilhados entre as Worktrees.
- **Recursos externos:** serviços, bancos de dados, portas e outros recursos compartilhados não são isolados automaticamente pelo Git Worktree.

## Considerações finais

A utilização de Git Worktrees permite que agentes trabalhem simultaneamente no mesmo projeto, mantendo seus ambientes e alterações separados.

Essa estrutura constitui a base do isolamento dos agentes no ecossistema, permitindo distribuir tarefas sem exigir que cada agente trabalhe em uma cópia independente do repositório.

A integração das alterações permanece sob responsabilidade do desenvolvedor, que revisa os Pull Requests e decide quais mudanças serão incorporadas ao projeto principal.
# Templates

Este diretório reúne os templates reutilizáveis do ecossistema de desenvolvimento com agentes de IA. O objetivo é disponibilizar uma base comum de instruções, responsabilidades e procedimentos que possa ser adaptada a diferentes ferramentas executoras (*harnesses*) e modelos.

Os arquivos representam o **Core conceitual do ecossistema**: definem como os agentes devem atuar, quais responsabilidades possuem, quais limites devem respeitar e como executar atividades recorrentes. A ferramenta utilizada para executar os agentes não deve determinar essas decisões conceituais.

## 1. Critérios seguidos e portabilidade

As configurações foram elaboradas para serem **agnósticas ao harness e ao modelo**, dentro dos limites descritos nesta seção.

- **Agnosticismo de harness:** as regras, responsabilidades e procedimentos não devem depender de uma ferramenta específica. Cada harness pode exigir caminhos, formatos, metadados e mecanismos próprios para carregar essas instruções.
- **Agnosticismo de modelo:** os templates não fixam um provedor ou modelo. Podem ser utilizados com modelos locais ou remotos, desde que o harness ofereça suporte às capacidades necessárias.
- **Separação entre conteúdo e integração:** o conteúdo conceitual deve ser preservado durante a adaptação. Metadados, permissões, referências e configurações específicas devem ser ajustados ao formato e aos recursos do harness.
- **Validação por ferramenta:** compatibilidade de formato não garante comportamento equivalente. Delegação, carregamento de Skills, permissões, isolamento e uso de ferramentas precisam ser testados em cada ambiente.

A portabilidade é, portanto, **conceitual, não necessariamente plug-and-play**. Um harness pode exigir a conversão de arquivos ou a configuração de um adaptador antes de utilizar os templates.

## 2. Estrutura do diretório

```text
Templates/
├── agents/
│   ├── coordinator.md
│   ├── developer.md
│   ├── reviewer.md
│   └── tester.md
│
├── rules/
│   ├── 00-core-principles.md
│   ├── 01-autonomy-and-planning.md
│   ├── 02-security-and-permissions.md
│   ├── 03-software-engineering.md
│   ├── 04-testing-and-validation.md
│   ├── 05-communication.md
│   └── AGENTS.md
│
└── skills/
    ├── code-review/
    │   └── SKILL.md
    ├── documentation/
    │   └── SKILL.md
    └── unit-testing/
        └── SKILL.md
```

### Agents

Define os papéis especializados do ecossistema:

| Agent | Responsabilidade |
|---|---|
| `coordinator` | Receber solicitações, planejar, delegar atividades especializadas e consolidar resultados. |
| `developer` | Implementar funcionalidades, corrigir defeitos e realizar melhorias no código. |
| `tester` | Criar e executar testes, analisar falhas e validar o comportamento do software. |
| `reviewer` | Revisar alterações de forma independente, considerando correção, segurança, arquitetura e manutenibilidade. |

O Coordinator atua como coordenador do fluxo. As atividades especializadas devem ser encaminhadas ao agente responsável, respeitando as regras de delegação.

Os arquivos atuais de Agents utilizam Markdown com *YAML frontmatter* no formato validado no **OpenCode**. O corpo Markdown contém as instruções e responsabilidades conceituais; campos como `mode` e `permissions` representam metadados específicos do **OpenCode** e devem ser convertidos para os mecanismos equivalentes de outro harness.

### Rules

Contém as instruções globais que orientam o comportamento dos agentes:

| Arquivo | Objetivo |
|---|---|
| `00-core-principles.md` | Princípios fundamentais e prioridades de atuação. |
| `01-autonomy-and-planning.md` | Planejamento, autonomia e regras de delegação. |
| `02-security-and-permissions.md` | Proteção de dados, segurança e aprovações. |
| `03-software-engineering.md` | Arquitetura, padrões e qualidade de engenharia. |
| `04-testing-and-validation.md` | Estratégia de testes, validação e evidências. |
| `05-communication.md` | Comunicação, relatórios e apresentação dos resultados. |

Os seis arquivos individuais mantêm as regras separadas por responsabilidade, facilitando manutenção, revisão e adaptação.

O arquivo `AGENTS.md` reúne o conteúdo dessas Rules em um único documento. Ele é uma versão consolidada conveniente para harnesses que reconhecem esse padrão, como **OpenCode** e **Codex**. Em ferramentas com outro mecanismo de instruções, o conteúdo deve ser distribuído ou convertido conforme a documentação correspondente.

Ao alterar uma Rule, mantenha a versão consolidada sincronizada com os arquivos individuais.

### Skills

Contém procedimentos reutilizáveis que os agentes podem carregar quando uma atividade exigir orientação especializada:

| Skill | Objetivo |
|---|---|
| `code-review` | Orientar revisões de código e a apresentação de achados técnicos. |
| `documentation` | Padronizar criação, atualização e validação de documentação. |
| `unit-testing` | Orientar criação, execução, análise e manutenção de testes automatizados. |

Cada Skill possui um `SKILL.md` com metadados e instruções em Markdown. O conteúdo dos procedimentos deve ser preservado durante a adaptação. O harness pode exigir ajustes no frontmatter, no diretório de instalação, no mecanismo de descoberta ou na forma de invocação.

## 3. Adaptação para diferentes harnesses

Antes de utilizar os templates em uma ferramenta, verifique como ela representa e carrega cada componente.

| Componente conceitual | O que verificar no harness |
|---|---|
| Rules | Arquivo de instruções persistentes, escopo global ou por projeto, carregamento e precedência. |
| Agents | Formato dos agentes, definição de papel, agente principal, subagents e delegação. |
| Skills | Estrutura de diretórios, metadados, descoberta, carregamento sob demanda e invocação. |
| Permissions | Controle de ferramentas, leitura, edição, terminal, delegação e aprovações. |

Durante a adaptação:

1. Preserve o objetivo, as responsabilidades e as restrições descritas no conteúdo.
2. Converta apenas o que for necessário para atender ao formato do harness.
3. Mapeie permissões para os mecanismos efetivamente oferecidos pela ferramenta.
4. Verifique se o harness suporta as capacidades exigidas pelo fluxo.
5. Teste o carregamento das instruções, a delegação e os limites de cada agente.
6. Registre diferenças ou limitações que impeçam uma equivalência completa.

Não considere uma configuração segura apenas porque uma regra textual solicita que o agente não execute determinada ação. Restrições importantes devem ser aplicadas também pelos mecanismos de permissão, isolamento ou aprovação oferecidos pelo ambiente.

## 4. Compatibilidade e validação

A estrutura conceitual e os conteúdos deste conjunto foram utilizados e validados durante os testes do ecossistema nos seguintes harnesses:

| Harness | Resultado |
|---|---|
| **Copilot** | Não funcionou bem a integração das ferramentas com modelos do Ollama. |
| **Cline** | Utilizado nos testes iniciais do ecossistema, ferramentas de podem ter inconsistências e a funcionalidade de subagents deve ser descrita no prompt. |
| **OpenCode** | Adaptado e validado com Rules, Agents, Skills, delegação, permissões e isolamento. Foi o harness que apresentou a maior aderência à arquitetura e ao fluxo definidos até o momento. |

A validação acima se refere aos testes realizados neste ecossistema, não a uma garantia de compatibilidade universal ou de funcionamento idêntico em todas as versões.

As referências de Codex, Claude Code, Antigravity e Goose, ao final deste documento, servem como pontos de partida para futuras adaptações. **Esses harnesses não foram validados com este conjunto de templates.**

O comportamento também pode variar entre modelos. Um modelo pode interpretar instruções, escolher ferramentas ou decidir delegar tarefas de maneira diferente de outro. A seleção do modelo não exige alterar o conteúdo conceitual, mas cada combinação de harness, modelo e configuração deve passar por testes próprios.

## 5. Diretrizes de manutenção

- Trate este diretório como a fonte dos templates reutilizáveis do ecossistema.
- Mantenha as responsabilidades dos agentes e as regras globais consistentes entre si.
- Evite inserir referências a um harness específico no conteúdo conceitual, exceto quando a referência for necessária e estiver claramente identificada como específica de uma adaptação.
- Não misture configurações operacionais, scripts de inicialização ou automações de execução com os templates do Core.
- Ao adicionar uma nova Skill ou Agent, atualize a estrutura e a documentação correspondente.
- Ao modificar Rules individuais, atualize também `rules/AGENTS.md`.
- Após mudanças relevantes, repita os testes nos harnesses suportados e registre os resultados.

## 6. Documentação oficial dos harnesses

As documentações abaixo devem ser consultadas antes de adaptar ou atualizar os templates. Formatos, caminhos e recursos podem mudar entre versões.

### [Cline](https://docs.cline.bot/getting-started/config)

### [OpenCode](https://opencode.ai/docs/config/)

### [OpenAI Codex](https://learn.chatgpt.com/docs/customization/overview)

### [Claude Code](https://code.claude.com/docs/en/overview)

### [Google Antigravity](https://antigravity.google/docs/features/)

### [Goose](https://goose-docs.ai/docs/quickstart)

> **Observação:** Para melhor utilização do ecossistema, prefira utilizar as versões CLI e que aceitem execuções headless via parâmetros.
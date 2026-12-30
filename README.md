# Sistema Vitalis e Basalto

Gestão das duas empresas num sistema só: **Vitalis** (arquitetura e engenharia em saúde) e **Basalto Labs** (desenvolvimento de software). O botão da logo troca de ambiente. O banco, os componentes e o financeiro são os mesmos. A pessoa jurídica é uma só, a Vitalis: ela emite as notas, paga a equipe e tem a conta no banco.

| O quê | Onde fica | Quem entra |
|---|---|---|
| Sistema | `app/` | Equipe e parceiros, com convite por e-mail. O acesso é a uma empresa, à outra ou às duas |
| Porta do cliente | `cliente/` | Clientes, com um link individual e sem conta. Só responde briefing e aceita proposta |
| Assistente | `supabase/functions/basalto-mcp` | O assistente de cada pessoa da equipe, com a permissão dela. Lê, prepara e traz o que já existe; não aprova, não envia e não paga |
| Banco | `db/` | Postgres (Supabase), esquema `basalto`. O navegador só alcança duas funções |

## Rodar

Não há compilação: é HTML, CSS e JavaScript servidos como estão.

```bash
cd testes && npm ci && cd ..
node scripts/montar-demo.mjs
node scripts/servir.mjs dist/demo 4180
```

A demonstração traz um Postgres dentro do navegador, com as mesmas migrações e dados inventados. Recarregar volta ao começo.

Para montar o que vai ao ar (`dist/sistema` e `dist/cliente`):

```bash
node scripts/montar.mjs
```

## Testar

Dentro de `testes/`:

| Comando | O que confere |
|---|---|
| `npm run regras` | Nada proibido no repositório, RLS em toda tabela, nenhuma função interna aberta |
| `npm run banco` | Permissões por papel, propostas, projetos, processos e dinheiro |
| `npm run telas` | Todas as telas e botões, em 1440 e 390 px, com o banco cheio e vazio, e os caminhos principais do começo ao fim |

## Ler antes de mudar

- [`CLAUDE.md`](CLAUDE.md): regras para quem constrói, pessoa ou agente.
- [`docs/decisoes.md`](docs/decisoes.md): o que foi decidido, por quê, e o que falta confirmar.
- [`docs/operacao.md`](docs/operacao.md): banco, primeiro acesso, publicação e cópia de segurança.

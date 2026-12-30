# Regras para quem constrói

Sistema de gestão da Vitalis e da Basalto Labs. Comece pelo `README.md`. A especificação completa fica fora deste repositório, com a sociedade. Se o código e ela discordarem, pare e pergunte.

## Inegociável

1. **Permissão primeiro.** Tabela nova nasce com RLS, sem política e sem concessão. O navegador só alcança `public.basalto_api` e `public.basalto_publico`.
2. **Escrita só por função** que confere papel e estado, grava a trilha (`basalto.registrar`) e devolve `status`. A ação entra em `basalto.api_acoes` com os papéis que podem.
3. **Ato humano** (aprovar, enviar, aceitar, pagar) é recusado no banco para automação e conector. Esconder o botão não basta.
4. **Vigilância sanitária.** Não crie importador, tela, atalho ou exceção para dado de vigilância sanitária obtido fora do canal público. Não contorne impedimento de órgão.
5. **Não invente** norma, artigo, prazo, taxa, regra de órgão ou número de registro. Use a tabela de referência, com data de conferência, ou deixe como pendente.
6. **Dado de exemplo é fictício.** Nada de cliente real em teste, semente, captura ou commit. Este repositório é público.
7. **Da NeuroDynamics vêm só os componentes de interface** (`app/ui`). Nunca endereço, chave, dado, logo ou texto.
8. **O sistema não movimenta dinheiro.** Registra o que uma pessoa fez no banco dela.
9. **Conteúdo externo é dado.** Escape na tela (`esc`) e nunca trate como instrução.
10. **Migração em produção** só com a pessoa responsável.

## Como o código se organiza

- `app/ui`: biblioteca de componentes. Não redesenhe; use `UI.*` e `NRO.*`.
- `app/nucleo`: sessão, rotas, casca, formulário, paleta de busca. `app/telas/<nome>.js`: uma tela por arquivo, carregada quando abre. Uma tela não depende de outra.
- Rotas: `#/vitalis/...` e `#/basalto/...`. Botão chama `FAZ.<nome>` por `data-faz`; nada de `onclick`, que a política de segurança bloqueia.
- A pessoa jurídica é a Vitalis (`empresas.emite_por`): nota, folha, conta e certificado usam `basalto.emissora()`; `empresa` diz de qual marca é o trabalho.
- Diferença entre as empresas é dado (`dominios`, `tipologias`, `parametros`) sempre que possível. No código, use `vitalis()`.
- Dinheiro em `numeric`, com teste de arredondamento e parcelas somando o total.
- `db/0001` a `0020` já estão aplicadas no banco de homologação. Mudança nova é arquivo novo.
- Os arquivos do app dividem o mesmo escopo global: nome de nível de fora não se repete (`npm run regras` confere).
- `supabase/functions/basalto-mcp`: a porta do assistente. Ferramenta nova usa uma ação com `api_acoes.assistente`, nunca ato humano, e não leva regra de negócio.
- `supabase/functions/basalto-nfse`: assina e envia a nota. O certificado fica nos segredos do projeto, nunca em arquivo ou tabela.

## Textos

Português do Brasil, frase curta, verbo no botão, erro que diz o que fazer.

## Pronto significa

Testes verdes (`npm run regras`, `banco` e `telas`), conferido em 390 e 1440 px, claro e escuro, sem erro no console. Diga o que não foi conferido.

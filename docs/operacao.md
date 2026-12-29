# Operação

## Banco

Homologação: projeto Supabase de pilotos, esquema `basalto`. É dividido com outros pilotos, então **não** serve para dado real de cliente. A produção pede um projeto próprio.

Mudança de banco: arquivo novo em `db/`, com o próximo número. Antes de aplicar, ensaie numa transação que se desfaz e rode `npm run regras` e `npm run banco`.

A rotina diária (`basalto-rotina`, `pg_cron`) roda às 6h37 de Brasília: vencimentos, retornos, prazos e recorrências.

Desfazer tudo na homologação, sem tocar nos outros pilotos:

```sql
select cron.unschedule('basalto-rotina');
drop schema basalto cascade;
drop function public.basalto_api(text, text, jsonb);
drop function public.basalto_publico(text, text, jsonb);
```

## Primeiro acesso

Num banco novo ninguém convida ninguém. Quem administra o banco gera o primeiro código, que vale uma vez e por sete dias:

```sql
select basalto.convite_criar('Nome da pessoa',
  '[{"empresa":"vitalis","papel":"socia"},{"empresa":"basalto","papel":"socia"}]', 'Primeiro acesso');
```

Daí em diante, os convites saem de **Administração › Convidar**. Criar conta é aberto, mas conta sem convite não vê nada.

## Publicar

```bash
node scripts/montar.mjs
```

| Pasta | Endereço |
|---|---|
| `dist/sistema` | `sistema.basaltolabs.com` |
| `dist/cliente` | `cliente.basaltolabs.com` |

São dois sites estáticos. Os cabeçalhos de segurança estão no arquivo `_headers` de cada um.

Ao mudar de endereço ou de banco, confira três lugares: `app/nucleo/config.js` (`url`, `chave`, `cliente`), `connect-src` nos dois `_headers` e, no Supabase, **Authentication › URL Configuration** (sem isso o link de "Esqueci a senha" não volta para o sistema).

## Antes de usar com dado real

- [ ] Projeto Supabase próprio, com cópia de segurança diária e um teste de restauração
- [ ] Verificação de e-mail e proteção contra senha vazada ligadas no Auth
- [ ] Envio de e-mail próprio no Auth (o padrão do Supabase tem limite baixo)
- [ ] Repositório privado
- [ ] Itens de "A confirmar" em [`decisoes.md`](decisoes.md) respondidos

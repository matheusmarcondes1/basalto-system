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

Daí em diante, os convites saem de **Administração › Convidar**, por e-mail. Criar conta é aberto, mas conta sem convite não vê nada.

## Cadastro por e-mail

1. A sociedade convida com nome, e-mail, papel e empresas. A pessoa recebe um link que vale 7 dias e uma vez.
2. O link abre a página de criar a conta, com o e-mail do convite já preenchido. Só esse e-mail aceita o convite.
3. A pessoa preenche os dados dela. CPF, endereço, Pix e contato de emergência aparecem para ela, para a sociedade e para o financeiro, e não saem para assistente.
4. Ela confirma o e-mail pessoal na mensagem do Cloudflare e escolhe o endereço da casa. O Panorama cria o redirecionamento, e o endereço passa a ser o e-mail de entrar. A senha é a mesma.
5. Quem cuida da equipe completa a ficha (vínculo, cargo e valor) em **Equipe**, sem digitar de novo os dados pessoais.

Em **Administração › Acessos** ficam os convites em aberto (mandar de novo, cancelar) e os endereços da casa. Ao encerrar o acesso de alguém, desligue também o endereço: a tela avisa quando ele ainda recebe.

Cada domínio diz quem cria o endereço. `basaltolabs.com` passa pelo Cloudflare, então o Panorama cria sozinho. `vitalisarquitetura.com` está no Google: o pedido vira uma atividade, uma pessoa cria a caixa no Google e marca **Já criei**. Não ligue o redirecionamento do Cloudflare num domínio que tem caixa em outro provedor: ele troca os registros MX e as caixas param de receber.

### Ligar o envio e o redirecionamento

A função `basalto-acesso` (`supabase/functions/basalto-acesso`) é publicada com `verify_jwt` desligado, porque quem cria a conta ainda não tem sessão. Ela confere a sessão ou o código do convite em cada pedido.

1. No Cloudflare, crie um token em **Manage Account › Account API Tokens** com: Conta › Email Routing Addresses › Edit; Conta › Email Sending › Edit; Zona › Email Routing Rules › Edit; Zona › Zone › Read. Os recursos de zona são `basaltolabs.com` e `vitalisarquitetura.com`; os de conta, a conta que tem os dois domínios.
2. No Supabase, em **Edge Functions › Secrets**, guarde como `PANORAMA_CLOUDFLARE_TOKEN`. O token não passa por conversa, arquivo nem commit.
3. Cadastre os dois domínios em **Email Service › Email Sending**. Só o envio: na Vitalis, não ligue o Email Routing, que troca os registros MX e derruba as caixas do Google. Se o domínio ainda não tem registro DMARC, o Cloudflare cria um que manda recusar o que não estiver assinado; antes de aceitar, confira se o site e os outros serviços que mandam e-mail por esse domínio assinam as mensagens.

Sem o token, o convite continua funcionando: a tela mostra o link para copiar. O endereço `@basaltolabs.com` espera, e a mensagem ao cliente abre no e-mail de quem aprovou.

Para "Esqueci a senha" chegar bem, use o mesmo envio no Supabase, em **Authentication › SMTP**: servidor `smtp.mx.cloudflare.net`, porta 465, usuário `api_token`, senha com um token que só tenha Email Sending › Edit.

O remetente do Supabase também é `panorama@basaltolabs.com`, com o nome Panorama.

### De quem sai cada mensagem

| Mensagem | Sai de | Onde muda |
|---|---|---|
| Convite, aviso de e-mail trocado, "Esqueci a senha" | `panorama@basaltolabs.com` | `PANORAMA_REMETENTE` na função; SMTP no Supabase |
| E-mail ao cliente da Vitalis | `clientes@vitalisarquitetura.com` | Administração › Empresa |
| E-mail ao cliente da Basalto Labs | `cliente@basaltolabs.com` | Administração › Empresa |
| E-mail a órgão ou a quem não é cliente | O e-mail de quem aprovou | Abre no programa da pessoa |
| WhatsApp | O número de quem aprovou | Abre no aplicativo |

O e-mail ao cliente sai quando alguém da sociedade lê e clica em **Aprovar e enviar**. Se não sair, a mensagem volta para **Esperando você** com o motivo. O mesmo endereço aparece na página do cliente e no rodapé dos documentos.

Enviar não cria caixa. Para as respostas chegarem, `clientes@vitalisarquitetura.com` precisa existir no Google (caixa, apelido ou grupo), e `cliente@` e `panorama@basaltolabs.com` precisam de um redirecionamento em **Email Routing**, no Cloudflare.

## Publicar

```bash
node scripts/montar.mjs
```

| Pasta | Endereço |
|---|---|
| `dist/sistema` | `panorama.basaltolabs.com`. Em `panorama.vitalisarquitetura.com`, só a tela de entrar |
| `dist/cliente` | `cliente.basaltolabs.com` e `cliente.vitalisarquitetura.com` |

Quem recarrega a página recebe a versão nova. Duas coisas garantem isso: cada publicação põe um carimbo no endereço dos arquivos (`?v=`), e no Cloudflare a regra de cache "Panorama", nas duas zonas, faz valer o `Cache-Control` do projeto. Sem a regra, o domínio manda o navegador guardar arquivo por quatro horas. Endereço novo do sistema entra nessa regra.

São dois sites estáticos. Os cabeçalhos de segurança estão no arquivo `_headers` de cada um.

Ao mudar de endereço ou de banco, confira três lugares: `app/nucleo/config.js` (`url`, `chave`, `cliente`), `connect-src` nos dois `_headers` e, no Supabase, **Authentication › URL Configuration** (sem isso o link de "Esqueci a senha" não volta para o sistema).

Cada envio ao ramo de trabalho publica sozinho nos dois projetos do Cloudflare Pages (`basalto-sistema` e `basalto-cliente`).

### Entrada da Vitalis

`panorama.vitalisarquitetura.com` mostra a tela de entrar com a marca da Vitalis e, depois da senha, leva a pessoa para `panorama.basaltolabs.com`, já com a sessão aberta e no ambiente da Vitalis. Quem já entrou no sistema vai direto. É o mesmo projeto `basalto-sistema`, com os dois endereços em Custom domains; os endereços estão em `sistema` e `entradas`, em `app/nucleo/config.js`.

A sessão atravessa cifrada, com uma chave que só a aba da pessoa tem e que vale uma vez (`app/nucleo/passagem.js`). Na entrada não fica sessão guardada. A troca de senha e a confirmação de conta voltam sempre para o endereço do sistema, então o Supabase não precisa conhecer o da Vitalis.

### Porta do cliente nos dois domínios

O mesmo projeto `basalto-cliente` atende os dois endereços. Cada domínio tem um CNAME `cliente` para `basalto-cliente.pages.dev`, e o projeto lista os dois em Custom domains. O link enviado usa o endereço da empresa que atende (`CONFIG.cliente`, em `app/nucleo/config.js`), e a marca da página vem do link.

## Nota fiscal de serviço

O caminho sem certificado funciona desde já: preparar, aprovar, emitir no portal nacional e trazer o XML. Antes, preencha **Financeiro › Notas › Dados fiscais** da Vitalis, que emite também o trabalho da Basalto Labs, com os códigos que a contabilidade informar.

Para o envio direto:

Só entra um certificado: o e-CNPJ A1 da Vitalis, que emite pelas duas marcas. Instale no projeto Supabase próprio do Panorama. Num projeto dividido com outros sistemas, as funções deles leem os mesmos segredos.

1. Converter o certificado (`.pfx` ou `.p12`) em dois textos, num computador de confiança. O comando pede a senha do certificado. No Mac, se ele reclamar de `-legacy`, tire essa palavra.

```bash
openssl pkcs12 -legacy -in vitalis.pfx -clcerts -nokeys | openssl x509 -out cert.pem
openssl pkcs12 -legacy -in vitalis.pfx -nocerts -nodes | openssl pkcs8 -topk8 -nocrypt -out chave.pem
```

2. No Supabase, em **Edge Functions › Secrets**, criar `NFSE_CERT_VITALIS` com o texto de `cert.pem` e `NFSE_CHAVE_VITALIS` com o de `chave.pem`, inteiros, com as linhas `BEGIN` e `END`. Depois, apagar os dois arquivos: `chave.pem` fica sem senha. Em **Dados fiscais**, "Certificado instalado" passa a mostrar a validade.
3. Em Dados fiscais, ligar o envio direto em **Teste**. O teste vai à produção restrita e não gera nota.
4. Com o teste aceito, trocar para **Produção**.

A função é `supabase/functions/basalto-nfse`, publicada com conferência de sessão ligada. Se o endereço do sistema mudar, atualize o segredo `NFSE_ORIGENS`. **O envio ainda não foi provado contra o emissor real**, porque isso exige o certificado de uma empresa: o primeiro teste confirma o nome dos campos da resposta.

Cancelar uma nota emitida continua sendo no portal. O sistema guarda o registro.

## Folha de pagamento

O sistema calcula INSS, IRRF e FGTS pela tabela vigente no mês (**Folha › Tabelas**), fecha a folha e cria as contas a pagar. Não transmite eSocial, FGTS Digital nem DCTFWeb, e não paga ninguém. Mês sem tabela oficial cadastrada não abre: em janeiro, inclua a tabela do INSS do ano assim que a portaria sair.

## Extrato do banco

1. No site do Nubank, na conta da empresa: Extrato, Exportar, OFX. O CSV também serve, mas não traz o saldo.
2. No Panorama: Financeiro › Extrato › Trazer o extrato. O arquivo não fica guardado, só as linhas.
3. Conferir: "É este" liga ao lançamento e, se estava em aberto, registra o pagamento na data do banco. "Lançar" cria o que faltava; com "Lembrar nas próximas", a linha seguinte já vem reconhecida.
4. Transferência entre contas, aplicação e fatura do cartão: "Deixar de fora", com o motivo.

Trazer o mesmo período de novo não duplica: vale o identificador do banco (FITID) e, sem ele, o dia e o valor. O sistema só lê: não paga, não transfere e não guarda senha nem agência.

Para ler sozinho, um dia: um agregador do Open Finance entrega as linhas em `extrato_receber`, com `origem: "open_finance"`. Conferir continua sendo ato de uma pessoa.

## Assistentes (MCP)

O assistente lê, prepara e organiza em nome de quem o conectou, com o papel dessa pessoa. Aprovar, enviar, protocolar, pagar, mudar acesso e apagar são recusados no banco.

1. A pessoa copia o endereço em **menu da conta › Assistentes** e o inclui como conector personalizado no assistente dela.
2. O assistente a traz de volta ao Panorama. Ela entra, confere para onde a conexão volta, escolhe o prazo (7, 30 ou 90 dias) e permite.
3. Em **Assistentes** ela vê o último uso, renova ou encerra. A sociedade vê e encerra as de todos.

O que o banco garante, seja qual for o assistente: conexão vencida ou encerrada não passa; custo, margem, alíquota, Pix, dado fiscal, salário e CPF não saem; projeto sigiloso só aparece se a sociedade liberar ao conectar; há limite por hora (240 leituras e 60 escritas por ferramenta); tudo o que ele grava fica na trilha com o nome dele.

A função é `supabase/functions/basalto-mcp`, publicada com a conferência de JWT desligada (ela mesma confere o token e só aceita sessão de assistente). Não usa chave de serviço nem segredo.

No Supabase, em **Authentication**: servidor OAuth 2.1 ligado, com registro dinâmico; **Site URL** em `https://panorama.basaltolabs.com`; caminho de autorização `/oauth/consent`. O endereço do conector está em `app/nucleo/config.js` (`mcp`).

## Trazer o que já existe

1. Conecte o assistente e mostre a ele as planilhas, pastas e documentos. Peça: "Traga isto para o Panorama, na Vitalis", ou na Basalto.
2. Ele abre uma carga, envia as linhas em lotes e pede ao banco para conferir. O banco ensaia tudo, desfaz e responde o que está pronto, o que já existe e o que não bate.
3. Em **Administração › Trazer dados**, a sociedade corrige o que falta, deixa linhas de fora e aperta **Trazer**. Só uma pessoa faz isso, com a declaração de que nada veio de dentro de um órgão de vigilância sanitária.
4. Ao encerrar a carga, o que não entrou é apagado da área de espera.

Entram: clientes, contatos, unidades, parceiros, propostas, projetos, processos, pareceres, contratos mensais, lançamentos, documentos (o índice), decisões, atividades, compromissos, horas, ambientes técnicos, versões e chamados. Cada linha guarda de onde veio, e enviar de novo a mesma chave troca a linha, sem duplicar.

Não entram: equipe (vai por convite), nota e extrato (vão pelo Financeiro), senha, assunto pessoal e o que foi visto por dentro de um órgão de vigilância sanitária.

Até 600 linhas por carga. Para mais, abra outra.

## Antes de usar com dado real

- [ ] Projeto Supabase próprio, com cópia de segurança diária e um teste de restauração
- [ ] Verificação de e-mail e proteção contra senha vazada ligadas no Auth
- [ ] As respostas de `clientes@vitalisarquitetura.com`, `cliente@basaltolabs.com` e `panorama@basaltolabs.com` chegam em alguém
- [ ] Envio de e-mail próprio no Auth (o padrão do Supabase tem limite baixo; veja Cadastro por e-mail)
- [ ] Repositório privado
- [ ] Salário, CPF e certificado da empresa só no banco de produção
- [ ] Itens de "A confirmar" em [`decisoes.md`](decisoes.md) respondidos

## Cargo e papel

Os dois mudam em **Equipe**, no nome da pessoa, botão **Mudar**.

- **Cargo** é o que a pessoa é, escrito por extenso: sócio administrador, arquiteta, estagiário. Aparece na conta dela e na lista. Não muda o que ela pode fazer.
- **Papel** é o que ela pode fazer em cada empresa: sociedade, administração técnica, operação ou financeiro. Só a sociedade da empresa muda, e ninguém tira de si o papel de sociedade.
- Quem entra no sistema aparece na lista mesmo sem a ficha da contratação. **Criar a ficha** leva o nome, o cargo e o acesso.

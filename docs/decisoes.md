# Decisões

O que foi decidido na construção da versão 0.1, por quê, e o que ainda precisa de confirmação. Os números P-01 a P-14 são os da especificação, que fica fora deste repositório.

## Decidido pela sociedade

| Tema | Decisão |
|---|---|
| Ambientes | Um sistema, um banco, dois ambientes. A troca é no botão da logo |
| Acessos | Cada pessoa entra na Vitalis, na Basalto ou nas duas. O papel é por empresa |
| Clientes | Entram por outra porta, um aplicativo separado que usa o mesmo banco |
| Financeiro | Um só, dividido por centro de custo. Hoje existe um, usado pelas duas |
| Aparência | Vitalis clara e Basalto escura por padrão. Cada pessoa pode mudar, e a escolha vale por ambiente |
| Componentes | Os da NeuroDynamics, sem redesenho. De cada marca entram logo, ícone, cores e estampa |
| Endereço | Um subdomínio de basaltolabs.com para os dois ambientes |
| Remetentes | O que é interno sai de `panorama@basaltolabs.com`. O que vai ao cliente sai de `clientes@vitalisarquitetura.com` ou de `cliente@basaltolabs.com`, conforme a empresa |

## Decidido na construção

| Tema | Decisão | Por quê |
|---|---|---|
| Financeiro único e papéis | Quem tem papel financeiro em qualquer uma das empresas vê o financeiro inteiro | O caixa é um só; mostrar metade daria um saldo errado |
| Centro de custo na tela | O campo só aparece quando existe um segundo centro | Hoje seria uma pergunta com uma resposta só |
| Porta do cliente | Link individual, sem conta nem senha, com validade | O cliente entra poucas vezes; senha viraria suporte |
| Porta única no banco | O navegador alcança duas funções; as tabelas ficam num esquema fechado | O banco é dividido com outros pilotos |
| Sem compilação | Arquivos servidos como estão | Menos peças para manter |
| Pessoa jurídica | Uma só, a Vitalis: contrata, paga, recebe e emite nota pelas duas marcas. A Basalto usa a razão social, o CNPJ, o Pix, o certificado e a numeração dela | Pedido da sociedade. Se a Basalto tiver CNPJ, basta limpar `empresas.emite_por` |
| Pessoas da equipe | Um cadastro só, com as marcas em que cada pessoa atua | A mesma pessoa pode trabalhar para as duas |
| Extrato do banco | A pessoa baixa o OFX no banco e traz para o sistema, que guarda as linhas, reconhece as repetidas e liga cada uma a um lançamento | Não achamos API pública da conta PJ do Nubank (29/12/2026); o arquivo funciona hoje, sem contrato e sem senha |
| Leitura automática do banco | Fica para depois, por agregador do Open Finance, entrando pela mesma porta (`extrato_receber`) | Tem custo mensal e pede autorização de todos os sócios no app do banco |
| Fatura do cartão | Conta à parte; o pagamento da fatura fica de fora da soma | Senão a despesa conta duas vezes |
| Salário e CPF | Só a sociedade e o financeiro veem; a contadora vê a folha fechada; o assistente não vê | Menor acesso possível |
| Folha | Calculada só para vínculo com desconto (CLT e pró-labore); estágio e PJ entram como valor a pagar | "Quando aplicável" |
| 13º, férias e rescisão | O sistema registra os valores da contabilidade, não calcula | A regra depende do caso |
| Nota fiscal | O sistema monta a declaração no leiaute nacional; emite pelo portal ou direto, com certificado | Funciona sem certificado, e melhora com ele |
| Nota enviada sem resposta | Não volta, não cancela e só repete a mesma declaração | Evita duas notas para o mesmo serviço |
| Dados que já existem | Entram por carga: o assistente envia, o banco ensaia, uma pessoa confirma | O assistente erra; ninguém deve descobrir isso com o dado já gravado |
| Assistente | Cada pessoa conecta o seu, com prazo de até 90 dias e o papel dela. Uma porta só, que recusa ato de pessoa | Dá para tirar o acesso de um assistente sem mexer na conta |
| Proposta antiga | Entra com o número e a data que já tinha, marcada como histórica | O que o cliente recebeu não muda |
| E-mail ao cliente | O Panorama entrega depois que a sociedade lê e aprova. Se não sair, volta com o motivo e dá para mandar pelo e-mail da pessoa | O remetente é o da empresa, e o histórico fica no sistema |
| E-mail a órgão | Continua saindo do e-mail de quem aprovou | Só a mensagem ao cliente tem endereço próprio |
| Demonstração | As mesmas migrações rodando num Postgres no navegador | O que se vê é a regra de verdade, sem dado real |

## Processos da Basalto

Desenvolvidos a partir do que já existia para a Vitalis: funil, proposta em três camadas, projeto por fases, atividades, horas, parceiros e financeiro são os mesmos. Novos: **entregas** (versões com conferência, homologação do cliente e publicação) e **chamados** (prazo conforme a gravidade).

## A confirmar

| Assunto | O que foi posto | Quem confirma |
|---|---|---|
| Prazo dos chamados, parcelas, prazo e validade padrão da Basalto | Proposta inicial, em Administração › Empresa | Sociedade |
| Itens de conferência que bloqueiam publicação ou protocolo | Proposta inicial, em Conhecimento › O que conferir | Sociedade |
| Normas de referência | Entraram sem data de conferência; a tela avisa | Responsável técnica |
| Código de serviço, NBS, regime e total aproximado de tributos (P-07) | Em branco, em Dados fiscais | Contadora |
| Serviço de software nas atividades (CNAE) da Vitalis | Não conferido; é ela que emite as notas da Basalto | Contadora |
| IBS e CBS na nota do Simples a partir de 2027 (CST, classificação e indicador da operação) | Em branco; a nota de 2027 não gera declaração sem eles | Contadora |
| Tabela do INSS de 2027 | Não publicada em 29/12/2026; a folha de janeiro espera | Contadora |
| INSS da empresa sobre a folha | Entra como guia, com o valor da contabilidade | Contadora |
| Honorários, valor-hora e margem mínima (P-06) | Em branco | Sociedade |
| Aceite eletrônico simples (P-09) | Guarda data, nome, documento e resumo do PDF | Assessoria jurídica |
| Licença do SOMA e da biblioteca (P-03) | Uso autorizado de palavra; falta o documento | Quem é titular do código |

## Ainda não faz

Classificar arquivo, escrever resumo do dia e da semana (aparecem como "Em breve" nas automações), cancelar nota no emissor, transmitir eSocial, ler e-mail, agenda ou Drive, e enviar mensagem sozinho. O sistema prepara o texto; a pessoa envia.

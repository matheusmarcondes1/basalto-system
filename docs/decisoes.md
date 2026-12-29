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

## Decidido na construção

| Tema | Decisão | Por quê |
|---|---|---|
| Financeiro único e papéis | Quem tem papel financeiro em qualquer uma das empresas vê o financeiro inteiro | O caixa é um só; mostrar metade daria um saldo errado |
| Centro de custo na tela | O campo só aparece quando existe um segundo centro | Hoje seria uma pergunta com uma resposta só |
| Porta do cliente | Link individual, sem conta nem senha, com validade | O cliente entra poucas vezes; senha viraria suporte |
| Porta única no banco | O navegador alcança duas funções; as tabelas ficam num esquema fechado | O banco é dividido com outros pilotos |
| Sem compilação | Arquivos servidos como estão | Menos peças para manter |
| Demonstração | As mesmas migrações rodando num Postgres no navegador | O que se vê é a regra de verdade, sem dado real |

## Processos da Basalto

Desenvolvidos a partir do que já existia para a Vitalis: funil, proposta em três camadas, projeto por fases, atividades, horas, parceiros e financeiro são os mesmos. Novos: **entregas** (versões com conferência, homologação do cliente e publicação) e **chamados** (prazo conforme a gravidade).

## A confirmar

| Assunto | O que foi posto | Quem confirma |
|---|---|---|
| Prazo dos chamados, parcelas, prazo e validade padrão da Basalto | Proposta inicial, em Administração › Empresa | Sociedade |
| Itens de conferência que bloqueiam publicação ou protocolo | Proposta inicial, em Conhecimento › O que conferir | Sociedade |
| Normas de referência | Entraram sem data de conferência; a tela avisa | Responsável técnica |
| Imposto e código de serviço (P-07) | Campo em branco, com aviso | Contadora |
| Honorários, valor-hora e margem mínima (P-06) | Em branco | Sociedade |
| Aceite eletrônico simples (P-09) | Guarda data, nome, documento e resumo do PDF | Assessoria jurídica |
| Licença do SOMA e da biblioteca (P-03) | Uso autorizado de palavra; falta o documento | Quem é titular do código |

## Ainda não faz

Classificar arquivo, escrever resumo do dia e da semana (aparecem como "Em breve" nas automações), emitir nota fiscal, ler e-mail, agenda ou Drive, e enviar mensagem sozinho. O sistema prepara o texto; a pessoa envia.

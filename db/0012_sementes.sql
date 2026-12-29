-- ============================================================================
-- 0012 · SEMENTES PÚBLICAS
-- Só vocabulário, referência e modelo. Nenhum cliente, valor, taxa, tabela de
-- honorários, dado bancário ou CNPJ: isso entra pela tela, direto no banco.
-- ============================================================================
-- um centro de custo, usado pelas duas empresas
insert into basalto.centros_custo (codigo, nome, ordem) values ('GERAL', 'Geral', 1);

insert into basalto.empresas (chave, ordem, nome, descricao, prefixo_proposta, prefixo_projeto, prefixo_atividade, parametros) values
  ('vitalis', 1, 'Vitalis', 'Arquitetura e Engenharia em Saúde', 'VTA', '', 'V', '{"validade_dias":30,"prazo_padrao":30,"dias_para_pagar":5,"termos_versao":"1","janela":{"dias":[1,2,3,4,5],"inicio":"18:30","fim":"21:30","confirmada":false},
    "parcelas_padrao":[{"nome":"No aceite","percentual":50,"gatilho":"aceite"},{"nome":"Na conclusão para protocolo","percentual":50,"gatilho":"entrega"}]}'),
  ('basalto', 2, 'Basalto', 'Desenvolvimento de software', 'BSL', 'B', 'B', '{"validade_dias":20,"prazo_padrao":40,"dias_para_pagar":7,"termos_versao":"1","homologacao_dias":5,"ciclo_dias":14,"garantia_dias":90,"janela":{"dias":[1,2,3,4,5],"inicio":"09:00","fim":"18:00","confirmada":false},
    "sla":{"critica":{"responder_h":2,"resolver_h":8},"alta":{"responder_h":8,"resolver_h":48},"media":{"responder_h":24,"resolver_h":120},"baixa":{"responder_h":48,"resolver_h":360}},
    "parcelas_padrao":[{"nome":"No aceite","percentual":30,"gatilho":"aceite"},{"nome":"Na homologação","percentual":40,"gatilho":"homologacao"},{"nome":"Na publicação","percentual":30,"gatilho":"publicacao"}]}');

-- ---------- vocabulário de cada ambiente ----------
insert into basalto.dominios (empresa, tipo, chave, nome, ordem, dados)
select e, t, split_part(v, ':', 1), split_part(v, ':', 2), n, '{}'::jsonb
from (values
  ('vitalis','fase', array['briefing:Briefing','levantamento:Levantamento','estudo:Estudo preliminar','anteprojeto:Anteprojeto','aprovacao_legal:Aprovação legal','executivo:Executivo','entregue:Entregue']),
  ('basalto','fase', array['descoberta:Descoberta','desenho:Desenho','construcao:Construção','homologacao:Homologação','implantacao:Implantação','garantia:Garantia','sustentacao:Sustentação','encerrado:Encerrado']),
  ('vitalis','modalidade', array['direto:Direto','consultoria:Consultoria','subcontrato:Subcontrato','interno:Interno']),
  ('basalto','modalidade', array['escopo_fechado:Escopo fechado','ciclos:Por ciclos','sustentacao:Sustentação mensal','consultoria:Consultoria','interno:Interno']),
  ('vitalis','servico', array['projeto_sanitario:Projeto arquitetônico sanitário','projeto_legal:Projeto legal e regularização','protocolo:Protocolo e acompanhamento','resposta_exigencia:Resposta a exigência','consultoria:Consultoria técnica','visita:Visita técnica','especialista:Especialista para outro escritório','rrt:Responsabilidade técnica (RRT)']),
  ('basalto','servico', array['descoberta:Descoberta e requisitos','desenho:Desenho de telas e fluxos','desenvolvimento:Desenvolvimento do sistema','integracao:Integrações','migracao:Migração de dados','implantacao:Implantação e treinamento','assistente:Assistente de IA e conectores','sustentacao:Sustentação','consultoria:Consultoria técnica']),
  ('vitalis','hora', array['projeto:Projeto','conferencia:Conferência','reuniao:Reunião','visita:Visita','orgao:Órgão e protocolo','exigencia:Exigência','comercial:Comercial','gestao:Gestão']),
  ('basalto','hora', array['desenvolvimento:Desenvolvimento','desenho:Desenho','analise:Análise','teste:Teste e conferência','reuniao:Reunião','suporte:Suporte','publicacao:Publicação','comercial:Comercial','gestao:Gestão']),
  ('vitalis','estagio', array['nova:Nova','briefing:Briefing','visita:Visita','precificacao:Precificação','proposta_enviada:Proposta enviada','negociacao:Negociação','ganha:Ganha','perdida:Perdida','suspensa:Suspensa']),
  ('basalto','estagio', array['nova:Nova','briefing:Diagnóstico','visita:Demonstração','precificacao:Precificação','proposta_enviada:Proposta enviada','negociacao:Negociação','ganha:Ganha','perdida:Perdida','suspensa:Suspensa']),
  ('vitalis','papel', array['socia:Sócia','admin_tecnico:Administração técnica','operacao:Operação','financeiro:Financeiro','contador:Contabilidade','parceiro:Parceiro']),
  ('basalto','papel', array['socia:Direção','admin_tecnico:Administração técnica','operacao:Desenvolvimento','financeiro:Financeiro','contador:Contabilidade','parceiro:Parceiro']),
  ('vitalis','pasta', array['00_Proposta:00 Proposta','01_Arquivos_Base:01 Arquivos base','02_Recebidos:02 Recebidos','03_Desenvolvimento:03 Desenvolvimento','04_Entregas:04 Entregas','05_PDF:05 PDF']),
  ('basalto','pasta', array['00_Proposta:00 Proposta','01_Arquivos_Base:01 Referências','02_Recebidos:02 Recebidos','03_Desenvolvimento:03 Desenvolvimento','04_Entregas:04 Entregas','05_Operacao:05 Operação']),
  ('vitalis','categoria', array['projeto:Projeto','visita:Visita técnica','aditivo:Aditivo','reembolso:Reembolso','parceiro:Parceiro','taxa:Taxa de órgão','rrt:RRT','deslocamento:Deslocamento','imposto:Imposto','ferramenta:Ferramenta','contabilidade:Contabilidade','outros:Outros']),
  ('basalto','categoria', array['projeto:Projeto','sustentacao:Sustentação','aditivo:Aditivo','reembolso:Reembolso','parceiro:Parceiro','hospedagem:Hospedagem e nuvem','ferramenta:Ferramenta e licença','dominio:Domínio','imposto:Imposto','contabilidade:Contabilidade','outros:Outros']),
  ('vitalis','momento', array['briefing:Antes de desenhar','desenho:Desenho','pre_protocolo:Antes do protocolo','resposta:Resposta a parecer','entrega:Entrega']),
  ('basalto','momento', array['briefing:Antes de construir','desenho:Revisão técnica','pre_publicacao:Antes de publicar','entrega:Entrega'])
) x(e, t, vs), unnest(vs) with ordinality u(v, n);
-- serviço que passa por órgão: a tela pede o município e o órgão
update basalto.dominios set dados = '{"exige_orgao":true}' where empresa = 'vitalis' and tipo = 'servico' and chave in ('projeto_sanitario','projeto_legal','protocolo','resposta_exigencia');

-- ---------- feriados nacionais por lei federal; municipais entram pela tela ----------
insert into basalto.feriados (data, nome)
select make_date(a, m, d), n from generate_series(2025, 2031) a, (values (1,1,'Confraternização Universal'),(4,21,'Tiradentes'),(5,1,'Dia do Trabalho'),(9,7,'Independência'),(10,12,'Nossa Senhora Aparecida'),(11,2,'Finados'),(11,15,'Proclamação da República'),(11,20,'Consciência Negra'),(12,25,'Natal')) f(m, d, n)
union all select basalto.pascoa(a) - 2, 'Sexta-feira Santa' from generate_series(2025, 2031) a;

-- ---------- órgãos: Divinópolis nasce impedida em todas as modalidades (RN-05) ----------
insert into basalto.orgaos (nome, tipo, municipio, uf, impedimento) values
  ('Vigilância Sanitária de Divinópolis', 'visa_municipal', 'Divinópolis', 'MG', true),
  ('Vigilância Sanitária estadual (SES-MG)', 'visa_estadual', null, 'MG', false),
  ('Prefeitura de Divinópolis', 'prefeitura', 'Divinópolis', 'MG', false);

-- ============================================================================
-- Briefing por tipo (Anexo A). "Não sei" é resposta sempre aceita na tela.
-- ============================================================================
create temporary table _b (chave text, secoes jsonb);
insert into _b values
('vitalis_inicio', '[{"titulo":"O estabelecimento","campos":[
   {"chave":"razao","rotulo":"Razão social ou nome, com CNPJ ou CPF","minimo":true},{"chave":"contato","rotulo":"Quem é o contato principal? Nome e telefone","minimo":true},{"chave":"endereco","rotulo":"Endereço completo","minimo":true,"tipo":"area"},
   {"chave":"servicos","rotulo":"O que o estabelecimento faz ou vai fazer?","minimo":true,"tipo":"area"},{"chave":"orgao","rotulo":"Em que cidade fica e quem analisa o projeto?","minimo":true}]},
  {"titulo":"O que você precisa","campos":[
   {"chave":"objeto","rotulo":"Qual é o caso?","minimo":true,"tipo":"escolha","opcoes":["Abertura","Mudança de endereço","Reforma","Ampliação","Regularização"]},{"chave":"area","rotulo":"Área aproximada, em m². Se houver, separe o que vai construir e o que vai reformar","minimo":true},
   {"chave":"planta","rotulo":"Existe planta do imóvel?","minimo":true,"tipo":"escolha","opcoes":["Sim, em DWG","Sim, em PDF","Só um croqui","Não existe"]},{"chave":"planta_atual","rotulo":"A planta está igual ao imóvel de hoje?","tipo":"escolha","opcoes":["Sim","Não"]},
   {"chave":"prazo","rotulo":"Para quando você precisa, e por quê?","minimo":true},{"chave":"parecer","rotulo":"Já houve parecer, notificação ou exigência? Conte o que pediram","minimo":true,"tipo":"area"}]}]'),
('vitalis_fim', '[{"titulo":"O imóvel e as pessoas","campos":[
   {"chave":"imovel","rotulo":"Situação do imóvel","tipo":"escolha","opcoes":["Próprio","Alugado","Ainda vou alugar ou comprar"]},{"chave":"decide","rotulo":"Quem decide e quem assina?"},{"chave":"pessoas","rotulo":"Quantas pessoas trabalham e quantas são atendidas por dia?"},
   {"chave":"equipamentos","rotulo":"Equipamentos, com marca, modelo e tamanho, se souber","tipo":"area"},{"chave":"restricoes","rotulo":"Alguma restrição do terreno, do condomínio ou do proprietário?","tipo":"area"},{"chave":"expansao","rotulo":"Pensa em crescer depois?"},{"chave":"visita","rotulo":"Melhor dia para a visita e quem recebe"}]},
  {"titulo":"Para o protocolo","campos":[
   {"chave":"fantasia","rotulo":"Nome fantasia"},{"chave":"cnaes","rotulo":"CNAEs do cartão CNPJ"},{"chave":"licenca","rotulo":"Licença anterior e número do processo, se houver"},{"chave":"legal","rotulo":"Nome do responsável legal"},{"chave":"tecnico","rotulo":"Responsável técnico: nome, conselho e número"}]}]');
insert into basalto.tipologias (chave, empresa, nome, briefing, documentos)
select t.chave, 'vitalis', t.nome, (select secoes from _b where chave = 'vitalis_inicio') || jsonb_build_array(jsonb_build_object('titulo', t.secao, 'campos', t.campos::jsonb)) || (select secoes from _b where chave = 'vitalis_fim'),
  '[{"nome":"Cartão CNPJ","obrigatorio":true},{"nome":"Contrato social ou documento do titular","obrigatorio":true},{"nome":"Matrícula do imóvel ou contrato de locação","obrigatorio":true},{"nome":"Planta existente ou levantamento","obrigatorio":true},{"nome":"Documento do responsável técnico","obrigatorio":true},{"nome":"Licença sanitária anterior","obrigatorio":false},{"nome":"Fotos do imóvel","obrigatorio":false}]'::jsonb || t.docs::jsonb
from (values
  ('farmacia_manipulacao','Farmácia de manipulação','A manipulação','[{"chave":"formas","rotulo":"O que vai manipular?","tipo":"varias","opcoes":["Sólidos","Semissólidos","Líquidos","Hormônios","Antibióticos","Citostáticos","Homeopatia","Estéreis","Controlados"]},{"chave":"injetaveis","rotulo":"Aplica injetáveis?","tipo":"escolha","opcoes":["Sim","Não"]},{"chave":"industrializados","rotulo":"Vende industrializados?","tipo":"escolha","opcoes":["Sim","Não"]},{"chave":"volume","rotulo":"Quantas fórmulas por dia, em média?"}]','[{"nome":"Lista de equipamentos com dimensões","obrigatorio":true}]'),
  ('drogaria','Drogaria','Os serviços da drogaria','[{"chave":"oferece","rotulo":"O que vai oferecer?","tipo":"varias","opcoes":["Vacinação","Exames","Aplicação de injetáveis","Controlados","Atendimento farmacêutico"]}]','[]'),
  ('distribuidora','Transportadora ou distribuidora','A operação','[{"chave":"operacao","rotulo":"É só transporte ou também armazenagem?","tipo":"escolha","opcoes":["Só transporte","Transporte e armazenagem"]},{"chave":"produtos","rotulo":"Trabalha com","tipo":"varias","opcoes":["Controlados","Termolábeis","Produto perigoso"]},{"chave":"sala","rotulo":"Já existe sala dedicada?"},{"chave":"blocos","rotulo":"Quantas docas e quantos blocos? Há planta de todos?"}]','[{"nome":"Planta de todos os blocos","obrigatorio":true}]'),
  ('odontologia','Clínica ou consultório odontológico','A odontologia','[{"chave":"cadeiras","rotulo":"Quantas cadeiras?"},{"chave":"recursos","rotulo":"Vai ter","tipo":"varias","opcoes":["Sedação","Raio X ou tomografia","Centro cirúrgico","Prótese no local"]},{"chave":"esterilizacao","rotulo":"A esterilização é própria ou externa?","tipo":"escolha","opcoes":["Própria","Externa"]}]','[]'),
  ('clinica','Clínica médica ou posto de coleta','Os atendimentos','[{"chave":"procedimentos","rotulo":"O que vai acontecer no local?","tipo":"varias","opcoes":["Consultas","Procedimentos invasivos","Coleta","Imagem","Repouso"]},{"chave":"residuos","rotulo":"Como os resíduos saem hoje?"}]','[]'),
  ('pronto_atendimento','Pronto atendimento, UPA ou hospital','O serviço de saúde','[{"chave":"complexidade","rotulo":"Complexidade e número de leitos"},{"chave":"servicos_cnes","rotulo":"Serviços que existem hoje e que estão no CNES","tipo":"area"},{"chave":"apoio","rotulo":"Lavanderia, nutrição e esterilização são próprias ou contratadas?"},{"chave":"nao_para","rotulo":"O que não pode parar durante a obra?","tipo":"area"}]','[{"nome":"Relatório do CNES","obrigatorio":true}]'),
  ('alimentos','Indústria de alimentos','A produção','[{"chave":"produtos_ali","rotulo":"O que produz e como é o fluxo?","tipo":"area"},{"chave":"camaras","rotulo":"Câmaras frias: quantas e de que tamanho?"},{"chave":"volume_ali","rotulo":"Volume por dia"},{"chave":"etapas","rotulo":"Vai crescer por etapas? Há geração de efluentes?","tipo":"area"}]','[]'),
  ('outro','Outro estabelecimento','O que é diferente aqui','[{"chave":"particular","rotulo":"Conte o que este estabelecimento tem de particular","tipo":"area"}]','[]')
) t(chave, nome, secao, campos, docs);

insert into _b values
('basalto_inicio', '[{"titulo":"O problema","campos":[{"chave":"empresa","rotulo":"Conte em duas frases o que a sua empresa faz","minimo":true,"tipo":"area"},{"chave":"dor","rotulo":"O que hoje dá trabalho, demora ou se perde?","minimo":true,"tipo":"area"},{"chave":"hoje","rotulo":"Como isso é feito hoje? Planilha, papel, outro sistema?","minimo":true,"tipo":"area"},{"chave":"sucesso","rotulo":"Daqui a seis meses, como você vai saber que deu certo?","minimo":true}]},
  {"titulo":"Quem usa","campos":[{"chave":"usuarios","rotulo":"Quem vai usar e quantas pessoas são?","minimo":true},{"chave":"aparelho","rotulo":"Usam mais em qual aparelho?","tipo":"varias","opcoes":["Computador","Celular","Tablet"]},{"chave":"decide","rotulo":"Quem decide e quem aprova as entregas?","minimo":true}]}]'),
('basalto_fim', '[{"titulo":"Dados e segurança","campos":[{"chave":"pessoais","rotulo":"O sistema vai guardar dado de pessoas?","tipo":"varias","opcoes":["Clientes","Funcionários","Pacientes","Crianças","Não vai"]},{"chave":"dominio","rotulo":"Já tem domínio, hospedagem e contas? Em nome de quem estão?"},{"chave":"migrar","rotulo":"Há dados para trazer de outro lugar?"}]},
  {"titulo":"Prazo e investimento","campos":[{"chave":"prazo","rotulo":"Existe uma data que manda no projeto? Qual e por quê?","minimo":true},{"chave":"faixa","rotulo":"Qual faixa de investimento você já imaginou?"},{"chave":"depois","rotulo":"Quem cuida do sistema depois de pronto?"}]}]');
insert into basalto.tipologias (chave, empresa, nome, briefing, documentos)
select t.chave, 'basalto', t.nome, (select secoes from _b where chave = 'basalto_inicio') || jsonb_build_array(jsonb_build_object('titulo', t.secao, 'campos', t.campos::jsonb)) || (select secoes from _b where chave = 'basalto_fim'),
  '[{"nome":"Marca, cores e textos","obrigatorio":true},{"nome":"Acesso ao domínio, em nome do cliente","obrigatorio":true},{"nome":"Contas de hospedagem e banco, em nome do cliente","obrigatorio":true},{"nome":"Nome de quem homologa","obrigatorio":true}]'::jsonb || t.docs::jsonb
from (values
  ('sistema_gestao','Sistema de gestão','O sistema','[{"chave":"modulos","rotulo":"O que o sistema precisa controlar?","tipo":"varias","opcoes":["Clientes","Propostas e vendas","Projetos ou ordens de serviço","Financeiro","Estoque","Agenda","Documentos","Relatórios"]},{"chave":"papeis","rotulo":"Todo mundo vê tudo, ou cada um vê uma parte?","tipo":"area"},{"chave":"integra","rotulo":"Precisa conversar com algum outro sistema?"}]','[{"nome":"Planilhas e exemplos reais, sem dado pessoal","obrigatorio":true}]'),
  ('site','Site ou página','O site','[{"chave":"paginas","rotulo":"Quais páginas você imagina?"},{"chave":"referencias","rotulo":"Três sites de que você gosta","tipo":"area"},{"chave":"formulario","rotulo":"Para onde vão os contatos que chegarem?"}]','[]'),
  ('portal','Portal do cliente ou área externa','O portal','[{"chave":"externo_faz","rotulo":"O que a pessoa de fora vai fazer no portal?","tipo":"area"},{"chave":"entrada","rotulo":"Como ela entra?","tipo":"escolha","opcoes":["E-mail e senha","Link individual","Conta do Google"]}]','[]'),
  ('integracao','Integração ou automação','A integração','[{"chave":"sistemas","rotulo":"Quais sistemas precisam conversar?"},{"chave":"api","rotulo":"Eles têm API? Há contrato de uso?"},{"chave":"frequencia","rotulo":"De quanto em quanto tempo a informação precisa passar?"}]','[{"nome":"Documentação das APIs","obrigatorio":true}]'),
  ('assistente_ia','Assistente de IA','O assistente','[{"chave":"tarefa_ia","rotulo":"O que o assistente deve fazer, e o que ele nunca pode fazer sozinho?","tipo":"area"},{"chave":"fontes","rotulo":"De onde ele tira a informação?"},{"chave":"revisa","rotulo":"Quem revisa o que ele prepara?"}]','[]')
) t(chave, nome, secao, campos, docs);

drop table _b;

-- ============================================================================
-- Normas (Anexo E): todas sem data de conferência. Ninguém confia antes de conferir.
-- ============================================================================
insert into basalto.normas (empresa, tema, sigla, ambito) values
  ('vitalis','Estabelecimentos de saúde','RDC ANVISA 50/2002','federal'), ('vitalis','Estabelecimentos de saúde','RDC ANVISA 51/2011','federal'), ('vitalis','Resíduos','RDC ANVISA 222/2018','federal'), ('vitalis','Processamento de produtos','RDC ANVISA 15/2012','federal'),
  ('vitalis','Radiologia','RDC ANVISA 611/2022','federal'), ('vitalis','Ressonância','IN ANVISA 97','federal'), ('vitalis','Ressonância','Resolução SES/MG 7533','estadual'), ('vitalis','Farmácia de manipulação','RDC ANVISA 67/2007','federal'), ('vitalis','Farmácia de manipulação','Resolução SES/MG 1332/2007','estadual'), ('vitalis','Farmácia de manipulação','Resolução SES/MG 1479/2008','estadual'),
  ('vitalis','Drogaria e serviços','RDC ANVISA 44/2009','federal'), ('vitalis','Drogaria e serviços','RDC ANVISA 197/2017','federal'), ('vitalis','Drogaria e serviços','RDC ANVISA 978/2025','federal'), ('vitalis','Distribuição e transporte','RDC ANVISA 430/2020','federal'), ('vitalis','Distribuição e transporte','Resolução SES/MG 5815/2017','estadual'),
  ('vitalis','Odontologia','RDC ANVISA 1002/2025','federal'), ('vitalis','Odontologia','Resolução SES/MG 1559/2008','estadual'), ('vitalis','Endoscopia','RDC ANVISA 6/2013','federal'), ('vitalis','Longa permanência','RDC ANVISA 502/2021','federal'), ('vitalis','Alimentos','RDC ANVISA 216/2004','federal'), ('vitalis','Alimentos','RDC ANVISA 275/2002','federal'),
  ('vitalis','Acessibilidade','ABNT NBR 9050','abnt'), ('vitalis','Condições de trabalho','NR-24','federal'),
  ('basalto','Dados pessoais','Lei 13.709/2018 (LGPD)','federal'), ('basalto','Internet','Lei 12.965/2014 (Marco Civil da Internet)','federal'), ('basalto','Software','Lei 9.609/1998 (Lei do Software)','federal'), ('basalto','Acessibilidade digital','WCAG 2.2','outro'), ('basalto','Segurança','OWASP ASVS','outro');

-- ============================================================================
-- Checklists (Anexo D) e os equivalentes da Basalto
-- Os bloqueantes são ponto de partida: a direção valida em Conhecimento.
-- ============================================================================
insert into basalto.checklist_itens (empresa, momento, ordem, texto, bloqueia, origem)
select e, m, n, btrim(v, '!'), v like '!%', o from (values
  ('vitalis','briefing','Anexo D.1', array['Planta conferida com a realidade ou levantamento contratado','CNAEs compatíveis com os serviços pretendidos','Órgão competente e regras de protocolo conferidos na data','Normas da tipologia com vigência conferida','Programa aprovado pelo cliente por escrito','Pareceres anteriores lidos']),
  ('vitalis','desenho','Anexo D.2', array['Nome, área e dimensões em cada ambiente','Fluxos separados, sem cruzamento de limpo e sujo','Acessos de público, funcionário, insumo e resíduo','Sanitários e vestiários, inclusive PcD','Rota acessível, portas e áreas de manobra','Depósito de material de limpeza e resíduos','Lavatórios e pias onde exigidos','Ventilação, iluminação e acabamentos','Quadro de áreas igual à soma dos ambientes','Cortes, cobertura, situação e esquadrias, quando exigidos']),
  ('vitalis','pre_protocolo','Anexo D.3', array['!Todas as pranchas da lista estão no pacote','!Revisão igual em nome, selo e lista','!Razão social, CNPJ, endereço e área iguais em selo, memorial, requerimento e RRT','!RRT emitida, paga e com atividade compatível','!Memorial coerente com a planta','!Nenhum campo entre colchetes','!Assinaturas no formato que o órgão aceita','!Nome, formato e tamanho de arquivo no padrão do órgão','!Taxas e comprovantes','!Conferência registrada']),
  ('vitalis','resposta','Anexo D.4', array['Todo item tem caminho e resposta','Item reincidente revisado pela sócia','Correção de um item não criou outro','Alterações além das pedidas estão listadas','Carta na ordem do parecer, com indicação de prancha']),
  ('vitalis','entrega','Proposta', array['Pranchas carimbadas na pasta de entregas','Documento do órgão anexado','Saldo e nota conferidos','Lições do projeto escritas']),
  ('basalto','briefing','Proposta', array['Problema e resultado esperado escritos em uma página','Quem decide e quem homologa, com nome','Fora do escopo escrito e aceito','Dados pessoais mapeados: quais, por quê e por quanto tempo','Contas e domínio em nome do cliente','O que será reaproveitado tem licença ou autorização']),
  ('basalto','desenho','Proposta', array['Regra de negócio e permissão no banco, não só na tela','Conta sem papel não lê nenhuma linha','Nenhum segredo no repositório','Texto do usuário sempre tratado antes de ir para a tela','Teste cobre a regra principal e o caso de recusa','Funciona em 390 px e 1440 px, com teclado','Outra pessoa leu a mudança']),
  ('basalto','pre_publicacao','Proposta', array['!Testes passaram na versão exata que vai ao ar','!Migração do banco testada numa cópia','!Cópia de segurança feita hoje','!Plano de volta escrito e possível','!Variáveis e segredos conferidos no ambiente de produção','!Permissões testadas com uma conta de cada papel','Notas da versão em linguagem do cliente','Janela combinada com o cliente','Quem acompanha a primeira hora está definido']),
  ('basalto','entrega','Proposta', array['Repositório, banco e domínio em nome do cliente','Manual de uso e de operação entregues','Acessos da Basalto revisados: fica só o que o contrato pede','Treinamento feito, com lista de quem participou','Início e fim da garantia combinados por escrito'])
) x(e, m, o, vs), unnest(vs) with ordinality u(v, n);

-- ============================================================================
-- Atividades que nascem com o projeto
-- ============================================================================
insert into basalto.modelos_atividade (empresa, servico, ordem, titulo, itens, estimativa_min, dias) values
  ('vitalis', null, 1, 'Reunião de abertura com o cliente', array['Confirmar objeto e limites','Conferir documentos que faltam','Combinar canal e ritmo de retorno'], 60, 3),
  ('vitalis', null, 2, 'Criar a pasta do projeto no Drive', array['Árvore 00 a 05','Compartilhar 02 com o cliente','Colar o link no projeto'], 15, 1),
  ('vitalis', 'projeto_sanitario', 1, 'Levantamento e planta base', '{}', 180, null), ('vitalis', 'projeto_sanitario', 2, 'Estudo de layout e fluxos', array['Programa de ambientes','Fluxo limpo e sujo','Acessos'], 360, null), ('vitalis', 'projeto_sanitario', 3, 'Pranchas do projeto', '{}', 600, null), ('vitalis', 'projeto_sanitario', 4, 'Memorial descritivo e relatório de atividades', '{}', 240, null),
  ('vitalis', 'projeto_legal', 1, 'Pranchas no padrão da prefeitura', array['Quadro de áreas','Situação e cobertura','Cortes'], 480, null), ('vitalis', 'projeto_legal', 2, 'Requerimentos e formulários', '{}', 90, null),
  ('vitalis', 'protocolo', 1, 'Montar o pacote do protocolo', array['Nome dos arquivos no padrão do órgão','Taxas','Assinaturas'], 90, null), ('vitalis', 'rrt', 1, 'Emitir a RRT', array['Atividade compatível','Pagamento','Comprovante na pasta'], 40, null),
  ('vitalis', 'resposta_exigencia', 1, 'Ler o parecer e separar os itens', '{}', 60, null), ('vitalis', 'consultoria', 1, 'Parecer técnico para o cliente', '{}', 180, null), ('vitalis', 'visita', 1, 'Relatório da visita', array['Fotos','Medidas','Pontos de atenção'], 90, null),
  ('basalto', null, 1, 'Reunião de início', array['Quem decide e quem homologa','Ritmo das entregas','Canal de suporte'], 60, 3),
  ('basalto', null, 2, 'Preparar repositório e ambientes', array['Repositório privado','Homologação e produção separadas','CI rodando','Cofre com as credenciais'], 120, 5),
  ('basalto', null, 3, 'Registrar o que será reaproveitado', array['Origem','Licença ou autorização','Onde será usado'], 30, 5),
  ('basalto', 'descoberta', 1, 'Entrevistas e mapa do processo atual', '{}', 240, null), ('basalto', 'descoberta', 2, 'Documento de escopo e fora do escopo', '{}', 180, null), ('basalto', 'desenho', 1, 'Fluxos e telas principais', '{}', 480, null),
  ('basalto', 'desenvolvimento', 1, 'Modelo de dados e permissões', array['Tabelas','Papéis','Teste de isolamento'], 360, null), ('basalto', 'desenvolvimento', 2, 'Primeira fatia de ponta a ponta', '{}', 600, null), ('basalto', 'desenvolvimento', 3, 'Módulos do escopo', '{}', 1800, null),
  ('basalto', 'integracao', 1, 'Prova de conexão com o sistema externo', '{}', 240, null), ('basalto', 'migracao', 1, 'Roteiro e ensaio da migração', array['Contagem antes e depois','Amostra conferida com o cliente'], 300, null),
  ('basalto', 'implantacao', 1, 'Treinamento e manual', '{}', 240, null), ('basalto', 'assistente', 1, 'Limites do assistente: o que ele prepara e o que só pessoa faz', '{}', 120, null), ('basalto', 'sustentacao', 1, 'Painel de saúde e rotina mensal', '{}', 120, null);

-- ============================================================================
-- Blocos da proposta (Anexo B)
-- ============================================================================
insert into basalto.blocos_proposta (empresa, secao, servico, ordem, titulo, texto) values
  ('vitalis','escopo','projeto_sanitario',1,'Projeto arquitetônico sanitário','Estudo de layout e fluxos, pranchas técnicas, memorial descritivo e relatório de atividades, conforme as normas sanitárias aplicáveis à atividade.'),
  ('vitalis','escopo','projeto_legal',1,'Projeto legal','Pranchas no padrão da prefeitura, quadro de áreas e preenchimento dos requerimentos exigidos.'),
  ('vitalis','escopo','protocolo',1,'Protocolo e acompanhamento','Montagem do pacote no padrão do órgão, protocolo e acompanhamento da análise, com retorno ao cliente a cada movimentação.'),
  ('vitalis','escopo','resposta_exigencia',1,'Resposta a exigência','Leitura do parecer, correção do que for do projeto, carta de resposta item a item e novo protocolo.'),
  ('vitalis','escopo','consultoria',1,'Consultoria técnica','Orientação técnica sobre o projeto e a regularização, sem responsabilidade técnica pela execução nem assinatura de peças.'),
  ('vitalis','escopo','visita',1,'Visita técnica','Visita ao imóvel com levantamento, fotos e conferência das condições existentes.'),
  ('vitalis','escopo','especialista',1,'Arquitetura hospitalar especializada','Atuação como especialista na equipe do contratante, no escopo e nos padrões definidos por ele.'),
  ('vitalis','escopo','rrt',1,'Responsabilidade técnica','Emissão da RRT referente aos serviços contratados.'),
  ('vitalis','responsabilidades',null,1,null,'Fornecer os documentos e as informações pedidas, completos e atualizados.'), ('vitalis','responsabilidades',null,2,null,'Aprovar por escrito o estudo antes do desenvolvimento das pranchas.'), ('vitalis','responsabilidades',null,3,null,'Pagar taxas de órgãos e serviços de terceiros.'), ('vitalis','responsabilidades',null,4,null,'Indicar uma pessoa para decidir e responder dúvidas.'),
  ('vitalis','nao_incluidos',null,1,null,'Levantamento topográfico.'), ('vitalis','nao_incluidos',null,2,null,'Projetos estrutural, elétrico, hidrossanitário, de drenagem, refrigeração e exaustão.'), ('vitalis','nao_incluidos',null,3,null,'Projeto de incêndio e processo junto aos Bombeiros.'), ('vitalis','nao_incluidos',null,4,null,'Licenciamento ambiental, efluentes e estudos de impacto ou tráfego.'), ('vitalis','nao_incluidos',null,5,null,'Regularização jurídica do imóvel.'), ('vitalis','nao_incluidos',null,6,null,'Acompanhamento de obra.'), ('vitalis','nao_incluidos',null,7,null,'Correção decorrente de informação errada fornecida.'), ('vitalis','nao_incluidos',null,8,null,'Visitas extras, deslocamento, hospedagem e impressões.'),
  ('vitalis','condicoes',null,1,null,'O prazo começa a contar depois do aceite, do pagamento da primeira parcela e do recebimento da documentação completa.'), ('vitalis','condicoes',null,2,null,'O prazo de análise do órgão não depende da Vitalis e não faz parte do prazo desta proposta.'), ('vitalis','condicoes',null,3,null,'As revisões até a aprovação do estudo preliminar estão incluídas. Depois disso, mudança de programa é serviço adicional.'), ('vitalis','condicoes',null,4,null,'O atendimento às exigências ligadas ao escopo contratado está incluído.'),
  ('basalto','escopo','descoberta',1,'Descoberta e requisitos','Entrevistas, mapa do processo atual e documento de escopo com o que entra, o que não entra e como será medido o resultado.'),
  ('basalto','escopo','desenho',1,'Desenho de telas e fluxos','Fluxos principais e telas navegáveis para validação antes da construção.'),
  ('basalto','escopo','desenvolvimento',1,'Desenvolvimento do sistema','Construção em ciclos curtos, com ambiente de homologação separado, testes automáticos e demonstração ao fim de cada ciclo.'),
  ('basalto','escopo','integracao',1,'Integrações','Conexão com os sistemas listados nesta proposta, com registro de falhas e nova tentativa automática.'),
  ('basalto','escopo','migracao',1,'Migração de dados','Ensaio, conferência por amostra com o cliente e carga final com contagem antes e depois.'),
  ('basalto','escopo','implantacao',1,'Implantação e treinamento','Publicação em produção, treinamento das pessoas que vão usar e entrega dos manuais.'),
  ('basalto','escopo','assistente',1,'Assistente de IA e conectores','Assistente com acesso só ao necessário. Ele prepara; aprovar, enviar e apagar continuam sendo atos de uma pessoa.'),
  ('basalto','escopo','sustentacao',1,'Sustentação','Correções, pequenas melhorias dentro do banco de horas, monitoramento e conferência mensal da cópia de segurança.'),
  ('basalto','escopo','consultoria',1,'Consultoria técnica','Análise e recomendação escrita, sem desenvolvimento.'),
  ('basalto','responsabilidades',null,1,null,'Indicar uma pessoa para decidir e homologar as entregas.'), ('basalto','responsabilidades',null,2,null,'Homologar cada versão no prazo combinado. Sem resposta, o prazo do projeto fica suspenso.'), ('basalto','responsabilidades',null,3,null,'Manter em seu nome o domínio, a hospedagem e as contas de terceiros, e arcar com esses custos.'), ('basalto','responsabilidades',null,4,null,'Fornecer textos, marca e exemplos de dados sem informação pessoal.'),
  ('basalto','nao_incluidos',null,1,null,'Custos de domínio, hospedagem, mensagens e licenças de terceiros.'), ('basalto','nao_incluidos',null,2,null,'Funções que não estejam descritas no escopo.'), ('basalto','nao_incluidos',null,3,null,'Suporte a computadores, rede e outros sistemas.'), ('basalto','nao_incluidos',null,4,null,'Produção de textos, fotos e identidade visual.'), ('basalto','nao_incluidos',null,5,null,'Sustentação depois da garantia, salvo contratação própria.'),
  ('basalto','condicoes',null,1,null,'O prazo começa a contar depois do aceite, da primeira parcela e do recebimento de acessos e conteúdos.'), ('basalto','condicoes',null,2,null,'Pedido fora do escopo vira aditivo, com preço e prazo, antes de começar.'), ('basalto','condicoes',null,3,null,'A garantia cobre defeito do que foi entregue, por 90 dias a partir da publicação.'), ('basalto','condicoes',null,4,null,'Componentes reaproveitados e de código aberto são listados, com a licença de cada um.'), ('basalto','condicoes',null,5,null,'Os dados são do cliente e podem ser exportados a qualquer momento.');

-- ============================================================================
-- Modelos de mensagem (Anexo H). Rascunhos: o tom se ajusta em Conhecimento.
-- ============================================================================
insert into basalto.modelos_mensagem (empresa, chave, nome, canal, assunto, corpo) values
  ('vitalis','documentos_pendentes','Documentos pendentes','whatsapp',null,'Oi, {nome}, tudo bem? Para o projeto de {estabelecimento} andar, ainda preciso de: {lista}. Pode mandar foto ou PDF por aqui mesmo. O prazo de entrega começa a contar assim que eu receber tudo. Obrigada!'),
  ('vitalis','proposta_envio','Envio da proposta','whatsapp',null,'Oi, {nome}! A proposta de {titulo} está pronta: {link}. Dá para ler e aceitar por aí mesmo. Ela vale até {validade}. Qualquer dúvida, me chama.'),
  ('vitalis','proposta_acompanhar','Proposta enviada, sem retorno','whatsapp',null,'Oi, {nome}! Conseguiu ver a proposta de {servico}? Se ficou alguma dúvida de escopo ou valor, me fala que eu explico. Ela vale até {validade}.'),
  ('vitalis','proposta_vencendo','Proposta perto de vencer','whatsapp',null,'Oi, {nome}! A proposta {numero} vale até {validade}. Se quiser seguir, o aceite pode ser pelo mesmo link. Se precisar ajustar algo, me conta antes disso.'),
  ('vitalis','visita_tecnica','Visita técnica','whatsapp',null,'Oi, {nome}! Para conhecer o imóvel, a visita técnica fica em {valor}, incluindo o deslocamento e o meu tempo no local. Se fecharmos o projeto em até {dias} dias, {abatimento} é abatido do valor. Posso reservar {data}?'),
  ('vitalis','inicio_prazo','Início do prazo','email','{codigo}: início do prazo','Prezada(o) {nome}, confirmamos o recebimento da documentação e da primeira parcela em {data}. O prazo de {prazo} passa a contar desta data, com entrega prevista para {entrega}.'),
  ('vitalis','orgao_andamento','Processo sem resposta','email','Protocolo {numero}: solicitação de andamento','Prezados, solicito informação sobre o andamento do protocolo {numero}, de {data}, referente a {estabelecimento}. Contatos anteriores: {historico}. Permaneço à disposição para complementações.'),
  ('vitalis','exigencia_recebida','Exigência recebida','whatsapp',null,'Oi, {nome}! Saiu a análise do projeto. Pediram {quantidade} ajustes, o que faz parte do processo. Já estou cuidando. De você, preciso só de: {lista_ou_nada}. Previsão de novo protocolo: {data}.'),
  ('vitalis','parcela_liberada','Parcela liberada','whatsapp',null,'Oi, {nome}! Fica disponível a parcela {marco}, no valor de {valor}, com vencimento em {vencimento}. Segue o Pix: {pix}. A nota vai em seguida.'),
  ('vitalis','pagamento_recebido','Pagamento recebido','whatsapp',null,'Oi, {nome}! Recebemos {valor}. Obrigada! Seguimos com o projeto.'),
  ('vitalis','andamento','Andamento do projeto','whatsapp',null,'Oi, {nome}! Passando para contar como está {projeto}: estamos em {fase}. Próximo passo: {proximo}. Entrega prevista: {entrega}.'),
  ('vitalis','encerramento','Encerramento','whatsapp',null,'Oi, {nome}! Projeto aprovado. Os arquivos finais estão aqui: {link}. Obrigada pela confiança! Se puder, me conta em uma frase como foi a experiência.'),
  ('vitalis','pesquisa','Pesquisa e indicação','whatsapp',null,'Oi, {nome}! Faz uns dias que entregamos {projeto}. De 0 a 10, quanto você indicaria a Vitalis? E se conhecer alguém que esteja abrindo ou reformando, pode passar o meu contato.'),
  ('vitalis','renovacao','Renovação da licença','whatsapp',null,'Oi, {nome}! A licença de {estabelecimento} vence em {data}. Quer que eu confira o que mudou e já organize a renovação?'),
  ('basalto','documentos_pendentes','Acessos e conteúdos pendentes','whatsapp',null,'Oi, {nome}, tudo bem? Para {projeto} andar, ainda faltam: {lista}. Assim que chegar tudo, o prazo começa a contar. Se algum acesso for difícil, a gente faz junto numa chamada rápida.'),
  ('basalto','proposta_envio','Envio da proposta','email','Proposta {numero}: {titulo}','Olá, {nome}. A proposta de {titulo} está em {link}. Ela vale até {validade} e o aceite pode ser feito na própria página. Fico à disposição para conversar.'),
  ('basalto','proposta_acompanhar','Proposta enviada, sem retorno','whatsapp',null,'Oi, {nome}! Conseguiu ver a proposta de {servico}? Posso explicar o escopo em quinze minutos, se ajudar. Ela vale até {validade}.'),
  ('basalto','proposta_vencendo','Proposta perto de vencer','whatsapp',null,'Oi, {nome}! A proposta {numero} vale até {validade}. Se fizer sentido seguir, o aceite é pelo mesmo link. Se precisar mudar o escopo, dá para revisar antes disso.'),
  ('basalto','inicio_prazo','Início do prazo','email','{codigo}: começamos','Olá, {nome}. Recebemos os acessos e a primeira parcela em {data}. O prazo de {prazo} conta a partir de hoje, com entrega prevista para {entrega}.'),
  ('basalto','homologacao','Versão para homologar','email','{codigo}: versão {versao} pronta para você conferir','Olá, {nome}. A versão {versao} está no ambiente de homologação: {link}. O que mudou: {notas}. Peço a conferência até {data}. Se estiver certo, basta responder "aprovado". Se algo estiver diferente do combinado, conte o que viu e em que tela.'),
  ('basalto','parcela_liberada','Parcela liberada','email','Parcela disponível: {marco}','Olá, {nome}. Fica disponível a parcela {marco}, no valor de {valor}, com vencimento em {vencimento}. Pix: {pix}. A nota segue em seguida.'),
  ('basalto','pagamento_recebido','Pagamento recebido','whatsapp',null,'Oi, {nome}! Recebemos {valor}. Obrigado! Seguimos com o projeto.'),
  ('basalto','andamento','Andamento do projeto','email','{codigo}: como está','Olá, {nome}. {projeto} está em {fase}. Próximo passo: {proximo}. Entrega prevista: {entrega}.'),
  ('basalto','pesquisa','Pesquisa e indicação','whatsapp',null,'Oi, {nome}! Faz uns dias que {projeto} entrou no ar. De 0 a 10, quanto você indicaria a Basalto? O que faria a nota subir?');

-- ============================================================================
-- Automações. Nascem desligadas as que falam com gente de fora (9.1).
-- ============================================================================
insert into basalto.automacoes (empresa, chave, nome, gatilho, acao, autonomia, efeito_externo, motor, ligada) values
  ('vitalis','A-01','Abrir o projeto no aceite','Proposta aceita','Projeto, código, parcelas, documentos a pedir e atividades','executa',false,'aceite_abre_projeto',true),
  ('vitalis','A-02','Acompanhar proposta sem resposta','Proposta enviada há 3, 7 e 15 dias','Mensagem de acompanhamento','prepara',true,'proposta_sem_resposta',false),
  ('vitalis','A-03','Avisar que a proposta vai vencer','Proposta a 5 dias de vencer','Mensagem com a validade','prepara',true,'proposta_vencendo',false),
  ('vitalis','A-04','Cobrar documento pendente','Documento pendente há 3, 7 e 12 dias','Cobrança com a lista do que falta','prepara',true,'documento_pendente',false),
  ('vitalis','A-05','Fixar o início do prazo','Últimas condições de início cumpridas','Data de início e de entrega','executa',false,null,false),
  ('vitalis','A-06','Avisar o início do prazo','Início do prazo fixado','Aviso ao cliente com a data prevista','prepara',true,'inicio_avisa_cliente',false),
  ('vitalis','A-07','Classificar arquivo recebido','Arquivo novo em 02_Recebidos','Classifica, marca como recebido, avisa','executa',false,null,false),
  ('vitalis','A-08','Conferir entrega de parceiro','Parceiro registra a entrega','Atividade de conferência com checklist','executa',false,'entrega_parceiro_confere',true),
  ('vitalis','A-09','Apontar projeto parado','Projeto sem movimento há 7 dias','Item na caixa','executa',false,'caixa_sem_movimento',true),
  ('vitalis','A-10','Lembrar de consultar o processo','Processo sem consulta no intervalo','Lembrete com link e protocolo','executa',false,'caixa_consulta',true),
  ('vitalis','A-11','Cobrar o órgão','Órgão sem responder no prazo','E-mail com o histórico','prepara',true,'orgao_silencio',false),
  ('vitalis','A-12','Avisar a exigência ao cliente','Parecer com exigência registrado','Mensagem com o que muda','prepara',true,'parecer_avisa_cliente',false),
  ('vitalis','A-13','Preparar a cobrança da parcela','Parcela liberada','Cobrança pronta','prepara',true,'parcela_cobranca',false),
  ('vitalis','A-14','Agradecer o pagamento','Pagamento confirmado','Agradecimento','prepara',true,'pagamento_agradece',false),
  ('vitalis','A-15','Preparar a entrega','Aprovação do órgão registrada','Atividade com o pacote de entrega','executa',false,'aprovacao_prepara_entrega',true),
  ('vitalis','A-16','Pedir opinião e indicação','Dez dias depois da entrega','Pesquisa e pedido de indicação','prepara',true,'pos_entrega',false),
  ('vitalis','A-17','Oferecer a renovação','Licença do cliente a 120 dias de vencer','Oferta de renovação','prepara',true,'renovacao',false),
  ('vitalis','A-18','Resumo do dia','Todo dia às 7h','Resumo por e-mail','executa',false,null,false),
  ('vitalis','A-19','Resumo da semana','Sexta-feira','Entregas, parados, dinheiro e horas','executa',false,null,false),
  ('vitalis','A-20','Contar o andamento','Quinze dias sem mensagem ao cliente','Andamento ao cliente','prepara',true,'andamento_cliente',false),
  ('vitalis','A-21','Pacote da contadora','Primeiro dia útil do mês','Atividade com o que conferir e enviar','executa',false,'pacote_contadora',true),
  ('vitalis','A-22','Avisar acesso vencendo','Acesso externo a 7 dias de vencer','Item na caixa','executa',false,'caixa_acesso',true),
  ('vitalis','A-23','Conferir normas','Norma sem conferência há 180 dias','Atividade de conferência','executa',false,'norma_conferir',true),
  ('basalto','B-01','Abrir o projeto no aceite','Proposta aceita','Projeto, código, parcelas e atividades','executa',false,'aceite_abre_projeto',true),
  ('basalto','B-02','Acompanhar proposta sem resposta','Proposta enviada há 3, 7 e 15 dias','Mensagem de acompanhamento','prepara',true,'proposta_sem_resposta',false),
  ('basalto','B-03','Avisar que a proposta vai vencer','Proposta a 5 dias de vencer','Mensagem com a validade','prepara',true,'proposta_vencendo',false),
  ('basalto','B-04','Pedir acesso e conteúdo pendente','Pendência há 3, 7 e 12 dias','Mensagem com a lista','prepara',true,'documento_pendente',false),
  ('basalto','B-05','Preparar a demonstração do ciclo','Dois dias antes do fim do ciclo','Atividade com o roteiro','executa',false,'ciclo_termina',true),
  ('basalto','B-06','Avisar o início do prazo','Início do prazo fixado','Aviso ao cliente','prepara',true,'inicio_avisa_cliente',false),
  ('basalto','B-07','Pedir a homologação','Versão entra em homologação','Mensagem com link, notas e data','prepara',true,'homologacao_avisa_cliente',true),
  ('basalto','B-08','Renovar domínio e hospedagem','Vencimento em 30 dias','Atividade de renovação','executa',false,'ambiente_vence',true),
  ('basalto','B-09','Conferir a cópia de segurança','Produção sem conferência há 30 dias','Atividade de restauração','executa',false,'copia_seguranca',true),
  ('basalto','B-10','Gerar a mensalidade','Todo mês, por contrato','Lançamento a receber ou a pagar','executa',false,'mensalidade',true),
  ('basalto','B-11','Avisar banco de horas','80% das horas do mês usadas','Atividade para combinar o excedente','executa',false,'banco_horas',true),
  ('basalto','B-12','Preparar a cobrança da parcela','Marco liberou a parcela','Cobrança pronta','prepara',true,'parcela_cobranca',false),
  ('basalto','B-13','Registrar direito de uso','Componente sem licença registrada','Atividade de regularização','executa',false,'componente_direito',true),
  ('basalto','B-14','Agradecer o pagamento','Pagamento confirmado','Agradecimento','prepara',true,'pagamento_agradece',false),
  ('basalto','B-15','Pedir opinião e indicação','Dez dias depois da entrega','Pesquisa curta','prepara',true,'pos_entrega',false),
  ('basalto','B-16','Contar o andamento','Quinze dias sem mensagem ao cliente','Andamento ao cliente','prepara',true,'andamento_cliente',false),
  ('basalto','B-17','Conferir entrega de parceiro','Parceiro registra a entrega','Atividade de conferência','executa',false,'entrega_parceiro_confere',true),
  ('basalto','B-18','Apontar projeto parado','Projeto sem movimento há 7 dias','Item na caixa','executa',false,'caixa_sem_movimento',true),
  ('basalto','B-19','Avisar acesso vencendo','Acesso externo a 7 dias de vencer','Item na caixa','executa',false,'caixa_acesso',true);
insert into basalto.automacoes (empresa, chave, nome, gatilho, acao, autonomia, efeito_externo, motor, ligada) values ('vitalis','A-24','Gerar despesa e receita recorrente','Todo mês, por contrato','Lançamento a pagar ou a receber','executa',false,'mensalidade',true);

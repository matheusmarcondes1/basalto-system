# Sites da Basalto Labs e da Vitalis

Primeira versão dos dois sites, para aprovação. Cada pasta é um site completo e independente: depois de aprovado, basta copiar a pasta para o repositório próprio.

| Pasta | Site |
| --- | --- |
| `vitalis/` | Arquitetura e engenharia para a saúde |
| `basalto/` | Desenvolvimento de software |

São páginas estáticas, sem etapa de build e sem dependências. Os desenhos usam WebGL2 direto do navegador.

## Ver no computador

Os sites usam módulos JavaScript, por isso precisam de um servidor local (abrir o arquivo com dois cliques não funciona):

```bash
python3 -m http.server 8000
```

Depois abra `http://localhost:8000/vitalis/` e `http://localhost:8000/basalto/`.

## Antes de publicar

- [ ] Trocar `contato@exemplo.com.br` pelo e-mail real (nos dois sites)
- [ ] Trocar `https://SEU-DOMINIO` na imagem de compartilhamento (`og:image`)
- [ ] Trocar os links entre os sites (`../basalto/index.html` e `../vitalis/index.html`) pelos endereços finais
- [ ] Basalto: substituir os textos provisórios pelos definitivos
- [ ] Vitalis: confirmar a lista de projetos e serviços

## Estrutura

Os dois sites têm o mesmo esqueleto:

- `css/marca.css`: cores, fonte e botões do kit de marca
- `css/site.css`: a página
- `js/`: um arquivo por peça visual, reunidos em `js/site.js`
- `logos/`, `favicon/`, `social/`, `elementos/`, `fontes/`: arquivos do kit de marca

**Vitalis.** `js/desenho.js` é o motor dos desenhos em perspectiva. `js/abertura.js` guarda os quadros da vista explodida do hospital e `js/linhas.js` os dos demais edifícios. Os edifícios são descritos em Python, em `vitalis/ferramentas/`, e exportados para `vitalis/modelos/`:

```bash
cd vitalis/ferramentas && python3 exportar.py
```

**Basalto.** `js/capa.js` (colunas com lava), `js/bloco.js` (a pedra que se abre em cinco camadas), `js/disco.js` (o símbolo que muda a cada área) e `js/eclipse.js` (contato).

Sem WebGL2, as páginas mostram imagens paradas e o texto corrido. Com "reduzir movimento" ativado no sistema, as animações contínuas param.

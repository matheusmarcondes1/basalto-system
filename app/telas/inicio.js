TELAS.inicio = async () => { const d = await api('inicio'); return { titulo:'Início', html:UI.cab({ titulo:'Início' }) + UI.widget({ titulo:'Teste', tam:'w12', luz:true, corpoHtml:'<p>ok</p>' }) }; };
TELAS.sobre = async () => ({ titulo:'Sobre', html:UI.cab({ titulo:'Sobre' }) });

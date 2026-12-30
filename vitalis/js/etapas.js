// A mesma planta em cinco momentos: do terreno vazio à prancha revisada.
const N = '#0E1A3A', B = '#1B3FA8', V = '#2E8B57', L = '#E4572E';
const p = (d, w = 1, c = N, e = '') => `<path d="${d}" fill="none" stroke="${c}" stroke-width="${w}" ${e}/>`;
const lote = p('M10 14H190V246H10Z', .8, '#7E93C2', 'stroke-dasharray="7 4 2 4"'), casca = p('M26 34H174V226H112V214H88V226H26Z', 1.2, '#7E93C2');
const zonas = `<path d="M30 38H170V96H30Z" fill="#A8C6F2" opacity=".75"/><path d="M30 100H98V170H30Z" fill="#CDEBDB"/><path d="M102 100H170V170H102Z" fill="#A8C6F2" opacity=".45"/><path d="M30 174H170V222H30Z" fill="#fff"/>`;
const paredes = p('M26 34H174V226H112M88 226H26V34', 4) + p('M26 98H52M64 98H86M100 98H116M130 98H174M72 34V98M122 34V98M88 98V120M88 134V172M26 172H88M108 172H174M108 172V134M108 120V98', 2.6);
const portas = p('M52 98V86A12 12 0 0 1 64 98M116 98V84A14 14 0 0 1 130 98M88 120H76A14 14 0 0 0 88 134M108 120H122A14 14 0 0 1 108 134M88 226V214A12 12 0 0 1 100 226A12 12 0 0 1 112 214V226', .8);
const moveis = p('M32 40H66V48H32ZM78 40H116V48H78ZM84 58H110V76H84ZM128 40H168V48H128ZM136 58H160V76H136ZM34 108H50V130H34ZM36 112H48V118H36ZM56 140H80V152H56ZM128 110H166V120H128ZM134 134H160V158H134ZM34 182H44V192H34ZM48 182H58V192H48ZM62 182H72V192H62ZM128 188H166V200H128Z', .9);
const fluxo = p('M100 250V190L98 128H60', 2.6, B, 'stroke-dasharray="9 5"') + p('M196 66H146V110L98 114', 2.6, V, 'stroke-dasharray="9 5"') + p('M44 66V92L96 104V60', 2.6, '#E98A3A', 'stroke-dasharray="9 5"');
const cotas = p('M26 22H174M26 18V26M72 18V26M122 18V26M174 18V26M186 34V226M182 34H190M182 98H190M182 172H190M182 226H190', .8, B);
const D = [lote + casca + p('M100 262V236M94 243L100 235L106 243', 1.6, B), lote + zonas + casca, lote + zonas + casca + p('M26 98H174M88 98V172M26 172H174M72 34V98M122 34V98M108 98V172', .9, '#5C82E0') + fluxo, lote + paredes + portas + moveis + cotas,
  lote + paredes + portas + moveis + `<path d="M118 100C140 88 184 100 178 134S124 180 112 150S104 108 126 99" fill="none" stroke="${L}" stroke-width="2.2" stroke-linecap="round"/>` + p('M150 206L160 216L180 190', 4, V, 'stroke-linecap="round" stroke-linejoin="round"')];
export const etapas = ol => [...ol.children].forEach((li, i) => li.insertAdjacentHTML('afterbegin', `<svg viewBox="0 0 200 266" aria-hidden="true">${D[i]}</svg>`));

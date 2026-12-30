import { abertura } from './abertura.js';
import { linhas } from './linhas.js';
import { cobogo } from './cobogo.js';
import { etapas } from './etapas.js';

const menu = document.getElementById('menu'), bt = document.querySelector('.topo-menu'), topo = document.querySelector('.topo');
const abre = v => { menu.hidden = !v; bt.setAttribute('aria-expanded', v); bt.textContent = v ? 'Fechar' : 'Menu'; document.documentElement.style.overflow = v ? 'hidden' : ''; };
bt.addEventListener('click', () => abre(menu.hidden)); menu.addEventListener('click', e => e.target.closest('a') && abre(false)); addEventListener('keydown', e => e.key === 'Escape' && !menu.hidden && (abre(false), bt.focus()));
// o topo some ao descer e volta ao subir
let ant = 0; addEventListener('scroll', () => { const y = scrollY; if (Math.abs(y - ant) > 6) { topo.classList.toggle('some', y > ant && y > innerHeight * .8 && menu.hidden); ant = y; } }, { passive: true });

etapas(document.getElementById('etapas')); cobogo(document.getElementById('cobogo'));
const raiz = document.documentElement;
try { await abertura(); raiz.classList.add('com-gl'); await linhas(); } catch (e) { console.warn('Desenho 3D indisponível:', e); raiz.classList.remove('com-gl'); raiz.classList.add('sem-gl'); }

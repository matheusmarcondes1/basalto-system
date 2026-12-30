import { calmo } from './comum.js';
import { capa } from './capa.js';
import { bloco } from './bloco.js';
import { disco } from './disco.js';
import { eclipse } from './eclipse.js';

const menu = document.getElementById('menu'), bt = document.querySelector('.topo-menu'), topo = document.querySelector('.topo');
const abre = v => { menu.hidden = !v; bt.setAttribute('aria-expanded', v); bt.textContent = v ? 'Fechar' : 'Menu'; document.documentElement.style.overflow = v ? 'hidden' : ''; };
bt.addEventListener('click', () => abre(menu.hidden)); menu.addEventListener('click', e => e.target.closest('a') && abre(false)); addEventListener('keydown', e => e.key === 'Escape' && !menu.hidden && (abre(false), bt.focus()));
// o topo some ao descer e volta ao subir
let ant = 0; addEventListener('scroll', () => { const y = scrollY; if (Math.abs(y - ant) > 6) { topo.classList.toggle('some', y > ant && y > innerHeight * .8 && menu.hidden); ant = y; } }, { passive: true });

// linha do tempo: cada barra se estende quando o item entra na tela
if (!calmo) { const ob = new IntersectionObserver(es => es.forEach(e => { if (e.isIntersecting) { e.target.style.setProperty('--p', 1); ob.unobserve(e.target); } }), { rootMargin: '0px 0px -18% 0px' }); document.querySelectorAll('#tempo li').forEach(li => { li.style.setProperty('--p', 0); ob.observe(li); }); }

disco();
try { capa(document.getElementById('lava')); bloco(); eclipse(document.getElementById('eclipse')); } catch (e) { console.warn('WebGL indisponível:', e); document.documentElement.classList.add('sem-gl'); }

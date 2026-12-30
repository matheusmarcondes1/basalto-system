// Todas as checagens de tela, algumas de cada vez, na cópia de demonstração.
// uso: node telas/rodar.mjs        tudo
//      node telas/rodar.mjs 1/3    só a primeira de três partes (é o que o CI faz)
import { spawn } from 'node:child_process'; import os from 'node:os'; import path from 'node:path'; import { raiz, servidor } from './apoio.mjs';
const PARTES = [['varredura', 'vitalis', '0', '3'], ['varredura', 'basalto', '0', '2'], ['caminhos', 'dinheiro'], ['varredura', 'vitalis', '1', '3'], ['varredura', 'basalto', '1', '2'], ['caminhos', 'convite'], ['caminhos', 'equipe'], ['varredura', 'vitalis', '2', '3'], ['varredura', 'vazio'], ['caminhos', 'parecer'], ['varredura', 'celular'], ['varredura', 'papeis'], ['caminhos', 'versao'], ['caminhos', 'proposta'], ['caminhos', 'briefing'], ['caminhos', 'orgao'], ['caminhos', 'cadastro'], ['caminhos', 'carga'], ['caminhos', 'assistente'], ['caminhos', 'mensagem'], ['entrada']];
const [n, de] = (process.argv[2] || '1/1').split('/').map(Number), fila = PARTES.filter((_, i) => i % de === n - 1), s = await servidor(); let falhou = 0;
const rodar = ([arq, ...args]) => new Promise(fim => { const t = Date.now(); let o = ''; const p = spawn(process.execPath, [path.join(raiz, 'testes/telas', arq + '.mjs'), ...args]); p.stdout.on('data', d => o += d); p.stderr.on('data', d => o += d); p.on('close', c => { if (c) falhou++; console.log(`${c ? 'FALHOU' : 'ok'}  ${arq} ${args.join(' ')} (${Math.round((Date.now() - t) / 1000)} s)\n${o.trim().replace(/^/gm, '    ')}`); fim(); }); });
await Promise.all(Array.from({ length:Math.max(1, Math.min(4, os.cpus().length - 1)) }, async () => { while (fila.length) await rodar(fila.shift()); }));
s.parar(); process.exit(falhou ? 1 : 0);

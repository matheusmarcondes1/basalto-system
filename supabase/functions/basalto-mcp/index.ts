// O endereço MCP do Panorama (Streamable HTTP, sem estado). Publicar com a conferência
// de JWT DESLIGADA: quem chega sem token recebe 401 com o caminho para entrar, e o token
// é conferido aqui. Não há chave de serviço: tudo passa pela porta com a sessão da pessoa.
import { atender, protocolo, semSessao } from "./mcp.js";

const env = (n: string) => Deno.env.get(n) ?? "", BASE = env("SUPABASE_URL"), CHAVE = env("SUPABASE_ANON_KEY"), SISTEMA = env("PANORAMA_ENDERECO") || "https://panorama.basaltolabs.com/";
const RECURSO = `${BASE}/functions/v1/basalto-mcp`, METADADOS = `${RECURSO}/.well-known/oauth-protected-resource`, MAIOR = 2_500_000;
const CORS = { "access-control-allow-origin": "*", "access-control-allow-headers": "authorization, content-type, accept, mcp-protocol-version, mcp-session-id, last-event-id", "access-control-allow-methods": "GET, POST, DELETE, OPTIONS", "access-control-expose-headers": "www-authenticate, mcp-protocol-version" };
const sai = (d: unknown, status = 200, mais: Record<string, string> = {}) => new Response(JSON.stringify(d), { status, headers: { ...CORS, "content-type": "application/json", "cache-control": "no-store", ...mais } });
const entre = (motivo: string) => sai({ error: "invalid_token", error_description: motivo }, 401, { "www-authenticate": `Bearer resource_metadata="${METADADOS}", error="invalid_token"` });
const erro = (code: number, message: string, status: number) => sai({ jsonrpc: "2.0", id: null, error: { code, message } }, status);

Deno.serve(async (q: Request) => {
  const caminho = new URL(q.url).pathname;
  if (q.method === "OPTIONS") return new Response(null, { status: 204, headers: CORS });
  if (/\/\.well-known\/oauth-protected-resource(\/.*)?$/.test(caminho)) return q.method === "GET" ? sai({ resource: RECURSO, authorization_servers: [`${BASE}/auth/v1`], bearer_methods_supported: ["header"], scopes_supported: ["openid", "email", "profile"], resource_name: "Panorama", resource_documentation: SISTEMA }, 200, { "cache-control": "public, max-age=3600" }) : sai({ error: "metodo" }, 405, { allow: "GET" });
  if (q.method !== "POST") return sai({ error: "Use POST com JSON-RPC." }, 405, { allow: "POST, OPTIONS" });
  const token = (q.headers.get("authorization") ?? "").match(/^Bearer\s+(\S+)$/i)?.[1]; if (!token) return entre("Entre com a sua conta do Panorama.");
  try {
    // quem confere o token é o servidor de contas. Só depois disso o conteúdo dele é lido
    const u = await fetch(`${BASE}/auth/v1/user`, { headers: { apikey: CHAVE, authorization: `Bearer ${token}` } }); if (u.status >= 500) return erro(-32603, "O servidor de contas não respondeu.", 502); if (!u.ok) return entre("A conexão venceu. Conecte de novo."); await u.body?.cancel();
    const parte = token.split(".")[1] ?? "", carga = JSON.parse(new TextDecoder().decode(Uint8Array.from(atob(parte.replace(/-/g, "+").replace(/_/g, "/")), c => c.charCodeAt(0))));
    // sessão comum não traz client_id e valeria como pessoa. Aqui só entra assistente
    if (carga.role !== "authenticated" || typeof carga.client_id !== "string" || !carga.client_id) return entre("Conecte pelo seu assistente.");
    const bruto = await q.text(); if (bruto.length > MAIOR) return erro(-32600, "Pedido grande demais. Envie menos linhas por vez.", 413);
    let corpo; try { corpo = JSON.parse(bruto); } catch { return erro(-32700, "JSON inválido.", 400); }
    const lote = Array.isArray(corpo), pedidos = lote ? corpo : [corpo]; if (!pedidos.length || pedidos.length > 20) return erro(-32600, "Envie de 1 a 20 pedidos por vez.", 400);
    const chamar = async (acao: string, empresa: string | null, dados: unknown) => { const r = await fetch(`${BASE}/rest/v1/rpc/basalto_api`, { method: "POST", headers: { apikey: CHAVE, authorization: `Bearer ${token}`, "content-type": "application/json" }, body: JSON.stringify({ p_acao: acao, p_empresa: empresa, p_dados: dados ?? {} }) }); if (r.status === 401) { await r.body?.cancel(); return { status: "sem_sessao" }; } if (!r.ok) throw new Error(`porta ${r.status}: ${(await r.text()).slice(0, 200)}`); return await r.json(); };
    const respostas = []; for (const p of pedidos) { const r = await atender(p, { chamar, sistema: SISTEMA }); if (r) respostas.push(r); }
    if (!respostas.length) return new Response(null, { status: 202, headers: CORS });
    const inicio = pedidos.find((p: { method?: string }) => p?.method === "initialize");
    return sai(lote ? respostas : respostas[0], 200, inicio ? { "mcp-protocol-version": protocolo(inicio.params?.protocolVersion) } : {});
  } catch (e) { if (semSessao(e)) return entre("A conexão venceu. Conecte de novo."); console.error("basalto-mcp", (e as Error).message); return erro(-32603, "Não foi possível concluir agora.", 502); }
});

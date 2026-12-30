// O que sai por e-mail e o cadastro: manda o convite, cria a conta de quem tem o
// link, pede ao Cloudflare o redirecionamento, troca o e-mail de entrar e entrega
// ao cliente a mensagem que uma pessoa aprovou.
// Publicar com a conferência de JWT DESLIGADA: quem cria a conta ainda não tem
// sessão. Toda outra ação começa por uma chamada ao banco com a sessão da pessoa.
// Segredo: PANORAMA_CLOUDFLARE_TOKEN. As chaves do Supabase já vêm no ambiente.
import { atender } from "./acesso.js";

const env = (n: string) => Deno.env.get(n) ?? "", BASE = env("SUPABASE_URL"), SERVICO = env("SUPABASE_SERVICE_ROLE_KEY"), TOKEN = env("PANORAMA_CLOUDFLARE_TOKEN");
const SISTEMA = env("PANORAMA_ENDERECO") || "https://panorama.basaltolabs.com/", REMETENTE = env("PANORAMA_REMETENTE") || "panorama@basaltolabs.com";
const json = async (r: Response) => { const t = await r.text(); try { return t ? JSON.parse(t) : null; } catch { return null; } };
const rpc = async (nome: string, corpo: unknown, sessao: string, chave: string) => { const r = await fetch(`${BASE}/rest/v1/rpc/${nome}`, { method: "POST", headers: { authorization: sessao, apikey: chave, "content-type": "application/json" }, body: JSON.stringify(corpo) }); if (r.status === 401) return { status: "sem_sessao", mensagem: "A sua sessão terminou. Entre de novo." }; if (!r.ok) throw new Error(`${nome} ${r.status}`); return await json(r); };

Deno.serve(async (q: Request) => {
  const o = q.headers.get("origin") ?? "", cab: Record<string, string> = { "content-type": "application/json", "cache-control": "no-store", vary: "origin" };
  if (o === new URL(SISTEMA).origin) Object.assign(cab, { "access-control-allow-origin": o, "access-control-allow-headers": "authorization, apikey, content-type, x-client-info", "access-control-allow-methods": "POST" });
  if (q.method === "OPTIONS") return new Response(null, { status: 204, headers: cab });
  const sai = (d: unknown, status = 200) => new Response(JSON.stringify(d), { status, headers: cab });
  if (q.method !== "POST") return sai({ status: "metodo" }, 405);
  try {
    const sessao = q.headers.get("authorization") ?? "", bruto = await q.text(); if (bruto.length > 4000) return sai({ status: "recusado", mensagem: "Pedido grande demais." }, 413);
    return sai(await atender(JSON.parse(bruto), {
      sistema: SISTEMA, remetente: REMETENTE,
      banco: (acao: string, empresa: string, dados: unknown) => rpc("basalto_api", { p_acao: acao, p_empresa: empresa, p_dados: dados ?? {} }, sessao, env("SUPABASE_ANON_KEY")),
      servico: (acao: string, dados: unknown) => rpc("basalto_servico", { p_acao: acao, p_dados: dados }, `Bearer ${SERVICO}`, SERVICO),
      auth: async (method: string, caminho: string, corpo: unknown) => { const r = await fetch(`${BASE}/auth/v1${caminho}`, { method, headers: { authorization: `Bearer ${SERVICO}`, apikey: SERVICO, "content-type": "application/json" }, body: JSON.stringify(corpo) }), d = await json(r); if (!r.ok) throw new Error(`auth ${r.status} ${d?.error_code ?? ""} ${d?.msg ?? d?.message ?? ""}`); return d; },
      cf: TOKEN ? async (method: string, caminho: string, corpo?: unknown) => { const r = await fetch(`https://api.cloudflare.com/client/v4${caminho}`, { method, headers: { authorization: `Bearer ${TOKEN}`, "content-type": "application/json" }, body: corpo ? JSON.stringify(corpo) : undefined }), d = await json(r); if (!r.ok || d?.success === false) throw new Error(`cloudflare ${r.status} ${(d?.errors ?? []).map((e: { code: number; message: string }) => `${e.code} ${e.message}`).join("; ")}`); return d?.result; } : null,
    }));
  } catch (e) { console.error("basalto-acesso", (e as Error).message); return sai({ status: "recusado", mensagem: "Não foi possível concluir agora. Tente de novo em alguns minutos." }); }
});

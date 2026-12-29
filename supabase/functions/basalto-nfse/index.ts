// Envio direto da nota fiscal de serviço. O navegador chama com a sessão da
// pessoa; esta função repassa a mesma sessão ao banco, que confere o papel e
// diz se a nota pode sair. O certificado A1 mora nos segredos do projeto:
//   NFSE_CERT_VITALIS, NFSE_CHAVE_VITALIS, NFSE_CERT_BASALTO, NFSE_CHAVE_BASALTO
import { X509Certificate } from "node:crypto";
import { atender } from "./nfse.js";

const PORTAS = (Deno.env.get("NFSE_ORIGENS") ?? "https://panorama.basaltolabs.com").split(",");
Deno.serve(async (q: Request) => {
  const o = q.headers.get("origin") ?? "", cab: Record<string, string> = { "content-type": "application/json", "cache-control": "no-store", vary: "origin" };
  if (PORTAS.includes(o)) Object.assign(cab, { "access-control-allow-origin": o, "access-control-allow-headers": "authorization, apikey, content-type, x-client-info", "access-control-allow-methods": "POST" });
  if (q.method === "OPTIONS") return new Response(null, { status: 204, headers: cab });
  const sai = (d: unknown, status = 200) => new Response(JSON.stringify(d), { status, headers: cab }), sessao = q.headers.get("authorization");
  if (q.method !== "POST" || !sessao) return sai({ status: "sem_sessao" }, 401);
  try {
    const banco = async (acao: string, empresa: string, dados: unknown) => {
      const r = await fetch(Deno.env.get("SUPABASE_URL") + "/rest/v1/rpc/basalto_api", { method: "POST", headers: { authorization: sessao, apikey: Deno.env.get("SUPABASE_ANON_KEY")!, "content-type": "application/json" }, body: JSON.stringify({ p_acao: acao, p_empresa: empresa, p_dados: dados }) });
      if (!r.ok) throw new Error(`banco ${r.status}`); return await r.json();
    };
    return sai(await atender(await q.json(), {
      env: (n: string) => Deno.env.get(n), banco,
      conectar: ({ cert, chave }: { cert: string; chave: string }) => { const client = Deno.createHttpClient({ cert, key: chave, http1: true, http2: false }); return (u: string, i: RequestInit) => fetch(u, { ...i, client } as RequestInit); },
      ler: (cert: string) => { const c = new X509Certificate(cert); return { vence_em: new Date(c.validTo).toISOString().slice(0, 10), titular: /CN=([^\n,]+)/.exec(c.subject)?.[1] ?? "" }; },
    }));
  } catch (e) { console.error("basalto-nfse", (e as Error).message); return sai({ status: "recusado", mensagem: "O envio falhou. Tente de novo em alguns minutos." }); }
});

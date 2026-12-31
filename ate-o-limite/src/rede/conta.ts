import { noApp } from '../core/aparelho.ts';

/** Endereço do site, posto na hora de compilar o aplicativo (android/monta.sh). Sem ele, o aplicativo só joga sozinho. */
export const SITE: string = (import.meta.env.VITE_SITE as string | undefined) ?? '';
const LUGAR = 'ateolimite.sessao';
interface Sessao { nome: string; chave: string }
let guardada: Sessao | null = null; try { const s = JSON.parse(localStorage.getItem(LUGAR) ?? 'null'); if (typeof s?.nome === 'string' && typeof s?.chave === 'string') guardada = s as Sessao; } catch { /* sem nada guardado */ }
const poe = (s: Sessao | null) => { guardada = s; try { if (s) localStorage.setItem(LUGAR, JSON.stringify(s)); else localStorage.removeItem(LUGAR); } catch { /* vale até fechar */ } };

/**
 * A conta de quem joga pelo aplicativo. No site, o login é a tela de entrada e um cookie que o jogo nem vê; aqui o próprio jogo pede
 * usuário e senha, manda ao site e guarda só a chave que volta. A senha não fica no aparelho.
 */
export const conta = {
  get nome() { return noApp ? guardada?.nome ?? '' : ''; },
  get chave() { return guardada?.chave ?? ''; },
  sai() { poe(null); },
  async entra(usuario: string, senha: string) {
    const r = await pede('entrar-app', { usuario, senha }); if (r.s === 200 && r.m.nome && r.m.chave) { poe({ nome: r.m.nome, chave: r.m.chave }); return; }
    throw new Error(r.s === 429 ? 'Muitas tentativas. Espere alguns minutos.' : r.s === 401 ? 'Usuário ou senha errados.' : 'O site não respondeu direito. Tente daqui a pouco.');
  },
  /** A chave ainda vale? Sem internet não dá para saber: fica como está. */
  async vale() { if (!guardada) return false; try { const r = await pede('sessao-app', { chave: guardada.chave }); if (r.s === 401) poe(null); } catch { /* sem internet */ } return !!guardada; },
};
async function pede(onde: string, corpo: Record<string, string>): Promise<{ s: number; m: { nome?: string; chave?: string } }> {
  let r: Response; try { r = await fetch(`${SITE}/${onde}`, { method: 'POST', body: new URLSearchParams(corpo), credentials: 'omit', cache: 'no-store', signal: AbortSignal.timeout?.(12000) }); } catch { throw new Error('Sem ligação com o site. Confira a internet.'); }
  return { s: r.status, m: (await r.json().catch(() => ({}))) as { nome?: string; chave?: string } };
}
/** Para onde a conversa da sala vai. No aplicativo, a chave segue junto do nome da conversa: no endereço, ficaria em registros. */
export const ligaSala = () => (noApp ? new WebSocket(`${SITE.replace(/^http/, 'ws')}/sala-app`, ['limite', conta.chave]) : new WebSocket(`${location.protocol === 'https:' ? 'wss' : 'ws'}://${location.host}/sala${location.search.includes('nome=') ? `?nome=${new URLSearchParams(location.search).get('nome')}` : ''}`));

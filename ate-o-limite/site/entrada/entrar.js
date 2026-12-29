// O formulário funciona sem este arquivo; aqui só entram os avisos e o fundo em movimento.
const q = new URLSearchParams(location.search), aviso = document.getElementById('aviso');
const txt = q.has('espera') ? 'Muitas tentativas. Espere alguns minutos e tente de novo.' : q.has('erro') ? 'Usuário ou senha não conferem.' : '';
if (txt) { aviso.textContent = txt; aviso.hidden = false; history.replaceState(null, '', '/entrar'); }
// Quem pediu menos movimento fica com a imagem parada.
const v = document.getElementById('fundo'), fontes = ['/entrada/fundo.mp4', '/entrada/fundo.webm'];
// Se um formato falhar, tenta o outro; se nenhum tocar, fica a imagem.
const toca = () => { const f = fontes.shift(); if (!f) { v.removeAttribute('src'); v.load(); return; } v.src = f; v.play().catch(() => {}); };
v.addEventListener('error', () => v.getAttribute('src') && toca());
if (!matchMedia('(prefers-reduced-motion: reduce)').matches) toca();
document.getElementById('ficha').addEventListener('submit', (e) => { const b = e.target.querySelector('button'); b.disabled = true; b.textContent = 'Entrando…'; });
addEventListener('pageshow', () => { const b = document.querySelector('button'); b.disabled = false; b.textContent = 'Entrar'; });

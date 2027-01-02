/* DICAS — avisos pequenos no canto. Fechou no "x", não volta (por pessoa, neste navegador). */
(async () => {
  const { el, RAIZ } = window.app;
  await window.app.pronto;
  const eu = window.app.usuario && window.app.usuario.id;
  if (!eu) return;
  let caixa = null;

  function dica(chave, texto, acao) {
    const guarda = `dica:${eu}:${chave}`;
    try { if (localStorage.getItem(guarda)) return; } catch (e) { /* sem armazenamento */ }
    if (!caixa) { caixa = el("aside", { class: "dicas", "aria-label": "Dicas" }); document.body.append(caixa); }
    if (caixa.children.length >= 2) return; // no máximo duas por vez
    const x = el("button", { type: "button", class: "dica-fechar", "aria-label": "Fechar dica", texto: "×" });
    const no = el("div", { class: "dica", role: "status" }, x, el("p", { texto }), acao || null);
    x.addEventListener("click", () => {
      try { localStorage.setItem(guarda, "1"); } catch (e) { /* só fecha */ }
      no.remove();
    });
    caixa.append(no);
  }

  const um = async (tabela, colunas, id) => (await db.from(tabela).select(colunas).eq("id", id).maybeSingle()).data;

  const perfil = await um("perfis", "nome_exibicao, pronomes, descricao, foto_url", eu);
  if (perfil) {
    const falta = [!perfil.foto_url && "foto de perfil", !perfil.pronomes && "pronomes", !perfil.descricao && "biografia"].filter(Boolean);
    if (falta.length) dica("perfil", `Você pode adicionar ${falta.join(", ")} ao seu perfil.`,
      el("button", { type: "button", class: "nome-usuario", "data-usuario-id": eu, texto: "Completar perfil" }));
  }

  const pagina = location.pathname.split("/").slice(-2).join("/");
  if (pagina === "personagens/ficha.html") {
    const p = await um("personagens", "proprietario_id, imagem_url, estatisticas", new URLSearchParams(location.search).get("id"));
    if (p && p.proprietario_id === eu) {
      if (!p.imagem_url) dica("foto-personagem", "Este personagem pode ter uma imagem: use a edição da ficha.");
      if (!Object.keys(p.estatisticas || {}).length) dica("stats-personagem", "Preencha as estatísticas para o personagem aparecer completo no Escudo do Mestre.");
      dica("confidencial", "Em “Informações confidenciais online” vai o que alguém pode descobrir pelo número ou redes do personagem.");
    }
  }
  if (!window.app.campanhaPronta || !(await window.app.campanhaPronta)) return;
  const mestre = window.app.souMestre;
  if (mestre && pagina === "campanhas/detalhes.html") {
    const c = await um("campanhas", "capa_url", window.app.campanha.id);
    if (c && !c.capa_url) dica("capa-" + window.app.campanha.id, "Esta campanha pode ter uma capa: adicione em Configurações.");
  }
  if (pagina === "modulos/auxiliares.html") dica("conversas", "Em Conversas privadas você chama uma pessoa só. Finalizar apaga as mensagens para sempre.");
  if (mestre && pagina === "modulos/registros.html") dica("revelar", "Criaturas ficam ocultas até você abrir a ficha e revelar aos jogadores.");
  if (mestre && pagina === "modulos/privado.html") dica("arco", "O Divisor de Arco fica no topo dos Avisos até ser trocado ou apagado.");
  if (pagina === "modulos/escudo.html") dica("escudo", mestre ? "Os players só veem a iniciativa depois de Iniciar combate." : "Você pode ajustar as barras do seu personagem por aqui.");
})();

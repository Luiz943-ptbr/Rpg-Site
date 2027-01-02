/* ESCUDO DO MESTRE — seções de classe fixa: Agentes (pública) e Combates (pública). */
(async () => {
  const { el, traduzirErro, estado, mensagem, urlsAssinadas, confirmar, stats, fichaMonstro } = window.app;
  if (!(await window.app.campanhaPronta)) return;
  const c = window.app.campanha, eu = window.app.usuario.id;
  const mestre = window.app.souMestre, ativa = !window.app.somenteLeitura;
  const $ = (id) => document.getElementById(id);
  const caixa = $("mensagem-escudo"), boxAgentes = $("agentes"), boxControle = $("combate-controle"),
    boxOrdem = $("ordem"), boxAliados = $("aliados"), area = $("area-mestre");
  let agentes = [], assinatura = "";

  const foto = (nome, url) => el("div", { class: "foto-redonda", "aria-hidden": "true" }, url ? el("img", { src: url, alt: "" }) : nome[0].toUpperCase());
  const botao = (texto, classe, acao) => {
    const b = el("button", { type: "button", class: `botao botao-pequeno ${classe}`, texto });
    b.addEventListener("click", acao);
    return b;
  };
  async function gravar(pedido) {
    const { error } = await pedido;
    mensagem(caixa, error ? traduzirErro(error) : "", error ? "erro" : "");
    assinatura = "";
    await carregar();
    return !error;
  }

  function cartaoAgente(a, url, depois) {
    const pode = ativa && (mestre || a.proprietario_id === eu);
    return el("article", { class: "card agente" }, foto(a.nome, url), el("h3", { texto: a.nome }), el("p", { class: "meta" }, window.app.nomeUsuario(a.proprietario_id, a.jogador)),
      stats.painel(a.estatisticas, pode && (async (funcao, args) => {
        await gravar(db.rpc(funcao, { p_personagem: a.personagem_id, ...args }));
        if (depois) depois();
      })));
  }

  function miniFicha(id, url) {
    if (!agentes.some((x) => x.personagem_id === id)) return;
    const corpo = el("div", { class: "dialogo-corpo" });
    const d = el("dialog", { class: "dialogo" }, corpo);
    const desenhar = () => {
      const a = agentes.find((x) => x.personagem_id === id);
      if (a) corpo.replaceChildren(cartaoAgente(a, url, desenhar), botao("Fechar", "botao-secundario", () => d.close()));
    };
    desenhar();
    d.addEventListener("click", (e) => { if (e.target === d) d.close(); });
    d.addEventListener("close", () => d.remove());
    document.body.append(d);
    d.showModal();
  }

  async function fichaInimigo(npc, nome) {
    const { data, error } = await db.from("npc_fichas").select("ficha, notas").eq("npc_id", npc).maybeSingle();
    if (error || !data) return mensagem(caixa, error ? traduzirErro(error) : "Esta criatura não tem ficha.", "erro");
    const d = el("dialog", { class: "dialogo" });
    d.append(el("div", { class: "dialogo-corpo" }, el("h3", { texto: nome }), fichaMonstro(data.ficha, data.notas, null, { npc, nome }), botao("Fechar", "botao-secundario", () => d.close())));
    d.addEventListener("close", () => d.remove());
    document.body.append(d);
    d.showModal();
  }

  async function carregar() {
    const [a, k] = await Promise.all([db.rpc("agentes_do_escudo", { p_campanha: c.id }), db.rpc("combate_estado", { p_campanha: c.id })]);
    if (a.error || k.error) {
      const e = a.error || k.error;
      return estado(boxAgentes, e.code === "PGRST202" ? "O Escudo do Mestre precisa da migração v13 no Supabase." : traduzirErro(e));
    }
    const nova = JSON.stringify([a.data, k.data]);
    // não redesenha sem mudança nem enquanto o mestre digita uma iniciativa
    agentes = a.data;
    const foco = document.activeElement;
    if (nova === assinatura || (foco && foco.tagName === "INPUT" && (boxOrdem.contains(foco) || boxAgentes.contains(foco)))) return;
    assinatura = nova;
    const est = k.data, ordem = est.participantes || [];
    const [pers, npcs] = await Promise.all([
      urlsAssinadas("imagens-personagens", [...agentes.map((x) => x.imagem_url), ...ordem.filter((p) => p.personagem_id).map((p) => p.imagem)]),
      urlsAssinadas("imagens-npcs", ordem.filter((p) => !p.personagem_id).map((p) => p.imagem))]);

    if (agentes.length) boxAgentes.replaceChildren(el("ul", { class: "grade-cards" }, agentes.map((x) => el("li", {}, cartaoAgente(x, pers[x.imagem_url])))));
    else estado(boxAgentes, "Nenhum personagem vinculado à campanha.");

    boxControle.replaceChildren(el("p", { class: "meta", texto: est.ativo ? "Combate em andamento." : mestre ? "Combate oculto dos jogadores. Prepare e inicie." : "Nenhum combate em andamento." }));
    if (mestre && ativa) boxControle.append(
      botao(est.ativo ? "Encerrar combate" : "Iniciar combate", "", () => gravar(db.from("combates").upsert({ campanha_id: c.id, ativo: !est.ativo }))),
      botao("Limpar combate", "botao-perigo", async () => {
        if (!(await confirmar({ titulo: "Limpar combate?", texto: "Remove a iniciativa e os aliados.", rotulo: "Limpar" }))) return;
        await db.from("combate_participantes").delete().eq("campanha_id", c.id);
        await db.from("combate_aliados").delete().eq("campanha_id", c.id);
        gravar(db.from("combates").upsert({ campanha_id: c.id, ativo: false }));
      }));

    const visivel = est.ativo || mestre;
    area.hidden = !(mestre && ativa);
    boxOrdem.parentElement.parentElement.hidden = !visivel;
    if (!visivel) return;

    if (!ordem.length) estado(boxOrdem, "Ninguém na iniciativa.");
    else boxOrdem.replaceChildren(el("ol", { class: "lista iniciativa" }, ordem.map((p) => {
      const url = p.personagem_id ? pers[p.imagem] : npcs[p.imagem];
      let valor = el("strong", { texto: p.iniciativa }), tirar = null;
      if (mestre && ativa) {
        valor = el("input", { type: "number", step: 1, value: p.iniciativa, "aria-label": "Iniciativa de " + p.nome });
        valor.addEventListener("change", () => { const v = Math.trunc(Number(valor.value)) || 0; valor.blur(); gravar(db.from("combate_participantes").update({ iniciativa: v }).eq("id", p.id)); });
        tirar = botao("Remover", "botao-perigo", () => gravar(db.from("combate_participantes").delete().eq("id", p.id)));
      }
      return el("li", {}, foto(p.nome, url), el("span", { class: "principal" }, p.personagem_id ? botao(p.nome, "botao-secundario", () => miniFicha(p.personagem_id, url)) : mestre && p.npc_id ? botao(p.nome, "botao-secundario", () => fichaInimigo(p.npc_id, p.nome)) : p.nome), valor, tirar);
    })));

    const aliados = est.aliados || [];
    if (!aliados.length) estado(boxAliados, "Nenhum aliado.");
    else boxAliados.replaceChildren(...aliados.map((x) => el("article", { class: "card" }, el("h4", { texto: x.nome }),
      x.vinculo ? el("p", { class: "meta", texto: "Ligado a " + x.vinculo }) : null,
      el("p", { class: "texto-quebra", texto: "Ativo: " + (x.efeito_ativo || "—") }),
      el("p", { class: "texto-quebra", texto: "Passivo: " + (x.efeito_passivo || "—") }),
      mestre && ativa ? el("div", { class: "acoes" },
        botao(x.publicado ? "Ocultar" : "Postar", "", () => gravar(db.from("combate_aliados").update({ publicado: !x.publicado }).eq("id", x.id))),
        botao("Excluir", "botao-perigo", () => gravar(db.from("combate_aliados").delete().eq("id", x.id)))) : null)));
  }

  // Formulários do mestre ficam fora da área redesenhada, para não perder o que está sendo digitado
  async function montarMestre() {
    const [n, p] = await Promise.all([db.from("npcs").select("id, nome, tipo").eq("campanha_id", c.id).order("nome"),
      db.rpc("agentes_do_escudo", { p_campanha: c.id })]);
    const inimigos = (n.data || []).map((x) => ["n:" + x.id, `${x.nome} (${{ npc: "NPC", monstro: "Monstro", ser: "Ser" }[x.tipo]})`]);
    const opc = (itens) => itens.map(([v, t]) => el("option", { value: v, texto: t }));
    const campo = (rotulo, no) => el("div", { class: "campo" }, el("label", { for: no.id, texto: rotulo }), no);
    const quem = el("select", { id: "add-quem" }, opc([...(p.data || []).map((x) => ["p:" + x.personagem_id, x.nome]), ...inimigos]));
    const valor = el("input", { id: "add-valor", type: "number", step: 1, value: 0 });
    const f1 = el("form", { class: "formulario" }, campo("Adicionar à iniciativa", quem), campo("Iniciativa", valor), el("button", { type: "submit", class: "botao", texto: "Adicionar" }));
    f1.addEventListener("submit", (e) => {
      e.preventDefault();
      const [t, id] = quem.value.split(":");
      if (id) gravar(db.from("combate_participantes").insert({ campanha_id: c.id, [t === "p" ? "personagem_id" : "npc_id"]: id, iniciativa: Math.trunc(Number(valor.value)) || 0 }));
    });
    const nome = el("input", { id: "al-nome", required: true, maxlength: 80 });
    const ativo = el("textarea", { id: "al-ativo", maxlength: 2000 }), passivo = el("textarea", { id: "al-passivo", maxlength: 2000 });
    const vinc = el("select", { id: "al-vinculo" }, opc([["", "Nenhum"], ...inimigos]));
    const f2 = el("form", { class: "formulario" }, campo("Nome do aliado", nome), campo("Efeito ativo", ativo), campo("Efeito passivo", passivo), campo("Ligado a (opcional)", vinc),
      el("button", { type: "submit", class: "botao", texto: "Salvar aliado (rascunho)" }));
    f2.addEventListener("submit", async (e) => {
      e.preventDefault();
      const ok = await gravar(db.from("combate_aliados").insert({ campanha_id: c.id, nome: nome.value.trim(), efeito_ativo: ativo.value.trim() || null,
        efeito_passivo: passivo.value.trim() || null, npc_id: vinc.value.slice(2) || null }));
      if (ok) f2.reset();
    });
    area.replaceChildren(f1, f2);
  }

  if (mestre && ativa) await montarMestre();
  window.app.dados.historico(c.id);
  await carregar();
  setInterval(() => { if (!document.hidden) carregar(); }, 5000);
})();

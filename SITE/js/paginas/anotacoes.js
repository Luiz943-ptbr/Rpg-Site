/* ANOTAÇÕES — minhas anotações e as que outras pessoas compartilharam ("Anotações de amigos"). */
(async () => {
  const { el, traduzirErro, estado, mensagem, mapaCampanhas, nomesDePerfis, confirmar, dataRelativa } = window.app;
  await window.app.pronto;
  const eu = window.app.usuario && window.app.usuario.id;
  if (!eu) return;
  const $ = (id) => document.getElementById(id);
  const caixa = $("mensagem-anotacoes"), areaForm = $("area-form"), minhas = $("lista-minhas"), amigos = $("lista-amigos");
  const VIS = { privado: "Privada", jogadores: "Pública para os jogadores", todos: "Pública para todos, incluindo o mestre" };
  let campanhas = {}, comentarios = [];
  const abertos = new Set();
  const cache = {};

  // Sessões, missões e NPCs que EU posso ver em cada campanha
  async function opcoes(id) {
    if (!id) return { sessao: [], missao: [], npc: [] };
    if (!cache[id]) {
      const [s, m, n] = await Promise.all([
        db.from("sessoes").select("id, titulo").eq("campanha_id", id).order("data_sessao"),
        db.rpc("listar_missoes", { p_campanha_id: id }),
        db.from("npcs").select("id, nome").eq("campanha_id", id).order("nome")]);
      cache[id] = { sessao: s.data || [], missao: (m.data || []).filter((x) => x.titulo), npc: n.data || [] };
    }
    return cache[id];
  }

  const seletor = (id, rotulo, itens, valor) => {
    const s = el("select", { id }, itens.map(([v, t]) => el("option", { value: v, texto: t })));
    s.value = valor || itens[0][0];
    return [s, el("div", { class: "campo" }, el("label", { for: id, texto: rotulo }), s)];
  };

  async function formulario(a) {
    const titulo = el("input", { id: "an-titulo", required: true, maxlength: 120 });
    const texto = el("textarea", { id: "an-texto", required: true, maxlength: 20000 });
    titulo.value = a ? a.titulo : ""; texto.value = a ? a.texto : "";
    const [camp, campoCamp] = seletor("an-campanha", "Campanha", [["", "Escolha…"], ...Object.values(campanhas).map((c) => [c.id, c.nome])], a && a.campanha_id);
    camp.required = true;
    const [vis, campoVis] = seletor("an-vis", "Quem pode ver", Object.entries(VIS), a && a.visibilidade);
    const anexos = el("div", {});
    let sel = {};
    async function montarAnexos(atual) {
      const id = camp.value, o = await opcoes(id);
      if (id !== camp.value) return;
      const partes = [["sessao", "Sessão (opcional)"], ["missao", "Missão (opcional)"], ["npc", "NPC (opcional)"]].map(([k, rotulo]) => {
        const [s, campo] = seletor("an-" + k, rotulo, [["", "Nenhum"], ...o[k].map((i) => [i.id, i.titulo || i.nome])], atual && atual[k + "_id"]);
        sel[k] = s;
        return campo;
      });
      anexos.replaceChildren(...partes);
    }
    camp.addEventListener("change", () => { sel = {}; montarAnexos(); });
    const salvar = el("button", { type: "submit", class: "botao", texto: a ? "Salvar alterações" : "Criar anotação" });
    const cancelar = a && el("button", { type: "button", class: "botao botao-secundario", texto: "Cancelar" });
    if (cancelar) cancelar.addEventListener("click", () => formulario());
    const form = el("form", { class: "formulario" }, campoCamp, anexos,
      el("div", { class: "campo" }, el("label", { for: "an-titulo", texto: "Título" }), titulo),
      el("div", { class: "campo" }, el("label", { for: "an-texto", texto: "Anotação" }), texto),
      campoVis, el("div", { class: "acoes-formulario" }, salvar, cancelar));
    form.addEventListener("submit", async (e) => {
      e.preventDefault();
      salvar.disabled = true;
      const valor = (k) => (sel[k] && sel[k].value) || null;
      const { error } = await db.rpc("salvar_anotacao", { p_id: a ? a.id : null, p_campanha: camp.value,
        p_sessao: valor("sessao"), p_missao: valor("missao"), p_npc: valor("npc"),
        p_titulo: titulo.value, p_texto: texto.value, p_visibilidade: vis.value });
      salvar.disabled = false;
      if (error) return mensagem(caixa, traduzirErro(error), "erro");
      mensagem(caixa, "Anotação salva.", "sucesso");
      formulario(); carregar();
    });
    await montarAnexos(a);
    areaForm.replaceChildren(form);
    if (a) titulo.focus();
  }

  const botao = (texto, classe, acao) => {
    const b = el("button", { type: "button", class: `botao botao-pequeno ${classe}`, texto });
    b.addEventListener("click", acao);
    return b;
  };
  // Envia e recarrega; devolve false se o banco recusar
  async function gravar(pedido, aviso) {
    const { error } = await pedido;
    if (error) { mensagem(caixa, traduzirErro(error), "erro"); return false; }
    if (aviso) mensagem(caixa, aviso, "sucesso");
    await carregar();
    return true;
  }

  function correcao(a) {
    const titulo = el("input", { id: "co-t-" + a.id, required: true, maxlength: 120 });
    const texto = el("textarea", { id: "co-x-" + a.id, required: true, maxlength: 20000 });
    titulo.value = a.titulo; texto.value = a.texto;
    const form = el("form", { class: "formulario" },
      el("div", { class: "campo" }, el("label", { for: "co-t-" + a.id, texto: "Título" }), titulo),
      el("div", { class: "campo" }, el("label", { for: "co-x-" + a.id, texto: "Anotação" }), texto),
      el("div", { class: "acoes-formulario" }, el("button", { type: "submit", class: "botao botao-pequeno", texto: "Salvar correção" }),
        botao("Cancelar", "botao-secundario", () => carregar())));
    form.addEventListener("submit", (e) => {
      e.preventDefault();
      gravar(db.rpc("corrigir_anotacao", { p_id: a.id, p_titulo: titulo.value, p_texto: texto.value }), "Anotação corrigida.");
    });
    return form;
  }

  function conversa(a, autores) {
    const lista = comentarios.filter((k) => k.anotacao_id === a.id);
    const c = campanhas[a.campanha_id];
    const podeComentar = a.visibilidade !== "privado" && c && c.status === "ativa";
    if (!lista.length && !podeComentar) return null;
    const itens = lista.map((k) => el("li", {},
      el("span", { class: "principal" }, el("span", { class: "meta" }, window.app.nomeUsuario(k.autor_id, autores[k.autor_id] || "—")), el("span", { class: "texto-quebra", texto: k.texto })),
      k.autor_id === eu || a.autor_id === eu ? el("span", { class: "acoes" }, botao("Apagar", "botao-perigo", async () => {
        if (await confirmar({ titulo: "Apagar comentário?", texto: "Não dá para desfazer.", rotulo: "Apagar" }))
          gravar(db.from("anotacao_comentarios").delete().eq("id", k.id));
      })) : null));
    let form = null;
    if (podeComentar) {
      const campo = el("textarea", { id: "cm-" + a.id, required: true, maxlength: 2000 });
      form = el("form", {}, el("div", { class: "campo" }, el("label", { for: "cm-" + a.id, texto: "Novo comentário" }), campo),
        el("button", { type: "submit", class: "botao botao-pequeno", texto: "Comentar" }));
      form.addEventListener("submit", (e) => {
        e.preventDefault();
        gravar(db.from("anotacao_comentarios").insert({ anotacao_id: a.id, texto: campo.value.trim() }));
      });
    }
    const det = el("details", { open: abertos.has(a.id) }, el("summary", { texto: `Comentários (${lista.length})` }),
      itens.length ? el("ul", { class: "lista" }, itens) : null, form);
    det.addEventListener("toggle", () => (det.open ? abertos.add(a.id) : abertos.delete(a.id)));
    return det;
  }

  async function cartao(a, autores) {
    const o = await opcoes(a.campanha_id);
    const anexo = (k, rotulo) => { const i = o[k].find((x) => x.id === a[k + "_id"]); return i ? `${rotulo}: ${i.titulo || i.nome}` : null; };
    const acoes = [];
    if (a.autor_id === eu) {
      const ed = el("button", { type: "button", class: "botao botao-secundario botao-pequeno", texto: "Editar" });
      const ex = el("button", { type: "button", class: "botao botao-perigo botao-pequeno", texto: "Excluir" });
      ed.addEventListener("click", () => formulario(a));
      ex.addEventListener("click", async () => {
        if (!await confirmar({ titulo: "Excluir anotação?", texto: `"${a.titulo}" será apagada.`, rotulo: "Excluir" })) return;
        const { data, error } = await db.from("anotacoes").delete().eq("id", a.id).select("id");
        if (error || !data.length) return mensagem(caixa, error ? traduzirErro(error) : "Não foi possível excluir.", "erro");
        formulario(); carregar();
      });
      acoes.push(ed, ex);
    }
    const c = campanhas[a.campanha_id];
    if (a.autor_id !== eu && a.visibilidade === "todos" && c && c.mestre_id === eu && c.status === "ativa") {
      acoes.push(botao("Corrigir", "botao-secundario", (e) => { const card = e.target.closest("article"); card.replaceChildren(correcao(a)); }));
    }
    const nomeCamp = campanhas[a.campanha_id] ? campanhas[a.campanha_id].nome : "Campanha";
    return el("li", {}, el("article", { class: "card" }, el("h3", { texto: a.titulo }),
      el("p", { class: "meta", texto: [nomeCamp, anexo("sessao", "Sessão"), anexo("missao", "Missão"), anexo("npc", "NPC")].filter(Boolean).join(" · ") }),
      el("p", { class: "meta" }, a.autor_id === eu ? VIS[a.visibilidade] : ["Por ", window.app.nomeUsuario(a.autor_id, autores[a.autor_id] || "—")]),
      el("p", { class: "texto-quebra", texto: a.texto }),
      a.corrigida_em ? el("p", { class: "meta", texto: "Corrigida pelo mestre em " + dataRelativa(a.corrigida_em) }) : null,
      conversa(a, autores),
      acoes.length ? el("div", { class: "acoes" }, acoes) : null));
  }

  async function carregar() {
    const { data, error } = await db.from("anotacoes").select("*").order("atualizada_em", { ascending: false });
    if (error) {
      areaForm.replaceChildren();
      const t = /does not exist|schema cache/i.test(error.message || "") ? "Anotações ainda não estão disponíveis: falta a migração v11 no Supabase." : traduzirErro(error);
      return [minhas, amigos].forEach((b) => estado(b, t));
    }
    const k = await db.from("anotacao_comentarios").select("*").order("criado_em");
    comentarios = k.data || [];
    const autores = await nomesDePerfis([...data, ...comentarios].map((x) => x.autor_id));
    for (const [box, itens, vazio] of [[minhas, data.filter((a) => a.autor_id === eu), "Você ainda não criou anotações."],
      [amigos, data.filter((a) => a.autor_id !== eu), "Ninguém compartilhou anotações ainda."]]) {
      if (!itens.length) estado(box, vazio);
      else box.replaceChildren(el("ul", { class: "grade-cards" }, await Promise.all(itens.map((a) => cartao(a, autores)))));
    }
  }

  try { campanhas = await mapaCampanhas(); }
  catch (e) { areaForm.replaceChildren(); return estado(minhas, traduzirErro(e)); }
  await formulario();
  carregar();
})();

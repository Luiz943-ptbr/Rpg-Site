/* HOMEBREWS — blocos de texto pessoais, vinculáveis a personagens e campanhas. */
(async () => {
  const { el, traduzirErro, estado, mensagem, mapaCampanhas, confirmar } = window.app;
  await window.app.pronto;
  const eu = window.app.usuario && window.app.usuario.id;
  if (!eu) return;
  const caixa = document.getElementById("mensagem-homebrews");
  const areaForm = document.getElementById("area-form");
  const lista = document.getElementById("lista-homebrews");
  let personagens = [], campanhas = [];

  const CATEGORIAS = { variado: "Variado", habilidade: "Habilidade", ritual: "Ritual", item: "Item" };
  const SUBTIPOS = { arma: "Arma", protecao: "Proteção", acessorio: "Acessório", municao: "Munição", geral: "Equipamento geral", paranormal: "Paranormal" };
  const opcoes = (id, mapa, valor) => { const s = el("select", { id }, Object.entries(mapa).map(([v, t]) => el("option", { value: v, texto: t }))); s.value = valor; return s; };
  const marca = (id, texto, ligado, nome, valor) => [
    el("input", { type: "checkbox", id, name: nome, value: valor, checked: ligado }),
    el("label", { for: id, texto })];
  const grupo = (titulo, nome, itens, marcados) => el("fieldset", { class: "opcoes" }, el("legend", { texto: titulo }),
    itens.length ? itens.flatMap((i) => marca(`${nome}-${i.id}`, i.nome, marcados.includes(i.id), nome, i.id)) : el("span", { texto: "Nada para vincular ainda." }));

  function formulario(h) {
    const titulo = el("input", { id: "hb-titulo", required: true, maxlength: 120 });
    const texto = el("textarea", { id: "hb-texto", required: true, maxlength: 20000 });
    titulo.value = h ? h.titulo : "";
    texto.value = h ? h.texto : "";
    const categoria = opcoes("hb-categoria", CATEGORIAS, (h && h.categoria) || "variado");
    const subtipo = opcoes("hb-subtipo", SUBTIPOS, (h && h.subtipo) || "geral");
    const campoSub = el("div", { class: "campo" }, el("label", { for: "hb-subtipo", texto: "Tipo de item" }), subtipo);
    campoSub.hidden = categoria.value !== "item";
    categoria.addEventListener("change", () => { campoSub.hidden = categoria.value !== "item"; });
    const salvar = el("button", { type: "submit", class: "botao", texto: h ? "Salvar alterações" : "Criar homebrew" });
    const cancelar = h && el("button", { type: "button", class: "botao botao-secundario", texto: "Cancelar" });
    const form = el("form", { class: "formulario" },
      el("div", { class: "campo" }, el("label", { for: "hb-categoria", texto: "Classificação" }), categoria), campoSub,
      el("div", { class: "campo" }, el("label", { for: "hb-titulo", texto: "Título" }), titulo),
      el("div", { class: "campo" }, el("label", { for: "hb-texto", texto: "Texto" }), texto),
      el("fieldset", { class: "opcoes" }, el("legend", { texto: "Situação" }),
        marca("hb-uso", "Em uso", h && h.em_uso, "uso", "1"),
        marca("hb-aprovada", "Aprovada pelo mestre", h && h.aprovada, "aprovada", "1")),
      grupo("Personagens", "pers", personagens, h ? h.homebrews_personagens.map((v) => v.personagem_id) : []),
      grupo("Campanhas", "camp", campanhas, h ? h.homebrews_campanhas.map((v) => v.campanha_id) : []),
      el("div", { class: "acoes-formulario" }, salvar, cancelar));
    if (cancelar) cancelar.addEventListener("click", () => formulario());
    form.addEventListener("submit", async (e) => {
      e.preventDefault();
      const marcados = (n) => [...form.querySelectorAll(`[name="${n}"]:checked`)].map((i) => i.value);
      salvar.disabled = true;
      const { data: novoId, error } = await db.rpc("salvar_homebrew", {
        p_id: h ? h.id : null, p_titulo: titulo.value, p_texto: texto.value,
        p_em_uso: !!marcados("uso").length, p_aprovada: !!marcados("aprovada").length,
        p_personagens: marcados("pers"), p_campanhas: marcados("camp") });
      const classe = error ? null : await db.from("homebrews").update({ categoria: categoria.value, subtipo: categoria.value === "item" ? subtipo.value : null }).eq("id", novoId);
      salvar.disabled = false;
      if (classe && classe.error) return mensagem(caixa, "Salva, mas sem classificação (falta a migração v20?). " + traduzirErro(classe.error), "erro");
      if (error) return mensagem(caixa, traduzirErro(error), "erro");
      mensagem(caixa, "Homebrew salva.", "sucesso");
      formulario();
      carregar();
    });
    areaForm.replaceChildren(form);
    if (h) titulo.focus();
  }

  const nomes = (itens, ids) => itens.filter((i) => ids.includes(i.id)).map((i) => i.nome).join(", ") || "—";

  function cartao(h) {
    const editar = el("button", { type: "button", class: "botao botao-secundario botao-pequeno", texto: "Editar" });
    const excluir = el("button", { type: "button", class: "botao botao-perigo botao-pequeno", texto: "Excluir" });
    editar.addEventListener("click", () => formulario(h));
    excluir.addEventListener("click", async () => {
      if (!await confirmar({ titulo: "Excluir homebrew?", texto: `"${h.titulo}" será apagada. Não dá para desfazer.`, rotulo: "Excluir" })) return;
      const { data, error } = await db.from("homebrews").delete().eq("id", h.id).select("id");
      if (error || !data.length) return mensagem(caixa, error ? traduzirErro(error) : "Não foi possível excluir.", "erro");
      mensagem(caixa, "Homebrew excluída.", "sucesso");
      formulario();
      carregar();
    });
    return el("li", {}, el("article", { class: "card" },
      el("h3", { texto: h.titulo }),
      el("p", { class: "meta", texto: CATEGORIAS[h.categoria || "variado"] + (h.subtipo ? " · " + SUBTIPOS[h.subtipo] : "") }),
      el("p", { class: "meta", texto: `${h.em_uso ? "Em uso" : "Não utilizada"} · ${h.aprovada ? "Aprovada pelo mestre" : "Sem aprovação"}` }),
      el("p", { class: "texto-quebra", texto: h.texto }),
      el("p", { class: "meta", texto: "Personagens: " + nomes(personagens, h.homebrews_personagens.map((v) => v.personagem_id)) }),
      el("p", { class: "meta", texto: "Campanhas: " + nomes(campanhas, h.homebrews_campanhas.map((v) => v.campanha_id)) }),
      el("div", { class: "acoes" }, editar, excluir)));
  }

  async function carregar() {
    const { data, error } = await db.from("homebrews")
      .select("id, titulo, texto, categoria, subtipo, em_uso, aprovada, homebrews_personagens(personagem_id), homebrews_campanhas(campanha_id)")
      .order("atualizada_em", { ascending: false });
    if (error) {
      areaForm.replaceChildren();
      return estado(lista, /does not exist|schema cache/i.test(error.message || "") ? "Homebrews ainda não estão disponíveis: o administrador precisa executar a migração v10 no Supabase." : traduzirErro(error));
    }
    if (!data.length) return estado(lista, "Você ainda não criou nenhuma homebrew.");
    lista.replaceChildren(el("ul", { class: "grade-cards" }, data.map(cartao)));
  }

  try {
    const [p, c] = await Promise.all([
      db.from("personagens").select("id, nome").eq("proprietario_id", eu).order("nome"),
      mapaCampanhas()]);
    if (p.error) throw p.error;
    personagens = p.data;
    campanhas = Object.values(c);
  } catch (e) { areaForm.replaceChildren(); return estado(lista, traduzirErro(e)); }
  formulario();
  carregar();
})();

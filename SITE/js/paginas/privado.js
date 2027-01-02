/* ÁREA PRIVADA DO MESTRE */
(async () => {
  const { el, traduzirErro, estado, confirmar, mensagem, dataRelativa } = window.app;
  if (!(await window.app.campanhaPronta)) return;
  const corpo = document.getElementById("pagina-corpo");
  if (!window.app.souMestre) {
    corpo.replaceChildren(el("p", { class: "estado-vazio", role: "alert" }, "Esta área é exclusiva do mestre da campanha."));
    return;
  }
  const c = window.app.campanha, ativa = !window.app.somenteLeitura;
  const TIPOS = { anotacao: "Anotação privada", segredo_missao: "Segredo de missão", npc_oculto: "Informação oculta sobre NPC", planejamento_futuro: "Planejamento futuro" };
  const lista = document.getElementById("lista-privadas");
  const caixa = document.getElementById("mensagem-privadas");
  let edicao = null, form;

  async function carregar() {
    const { data, error } = await db.from("informacoes_privadas").select("id, tipo, titulo, conteudo, criada_em")
      .eq("campanha_id", c.id).order("criada_em", { ascending: false });
    if (error) return estado(lista, traduzirErro(error));
    if (!data.length) return estado(lista, "Nenhuma informação privada registrada.");
    lista.replaceChildren(el("ul", { class: "grade-cards" }, ...data.map((i) => {
      const acoes = [];
      if (ativa) {
        const ed = el("button", { type: "button", class: "botao botao-secundario botao-pequeno", texto: "Editar" });
        const ex = el("button", { type: "button", class: "botao botao-perigo botao-pequeno", texto: "Excluir" });
        ed.addEventListener("click", () => iniciarEdicao(i)); ex.addEventListener("click", () => excluir(i));
        acoes.push(ed, ex);
      }
      return el("li", {}, el("article", { class: "card" },
        el("p", {}, el("span", { class: "badge", texto: TIPOS[i.tipo] })),
        el("h3", { texto: i.titulo }), el("p", { class: "texto-quebra", texto: i.conteudo }),
        el("p", { class: "meta", texto: "Registrada em " + dataRelativa(i.criada_em) }),
        acoes.length ? el("div", { class: "acoes" }, ...acoes) : null));
    })));
  }

  async function excluir(i) {
    if (!(await confirmar({ titulo: "Excluir esta informação?", texto: `“${i.titulo}” será removida definitivamente.`, rotulo: "Excluir" }))) return;
    const { data, error } = await db.from("informacoes_privadas").delete().eq("id", i.id).select("id");
    if (error) return mensagem(caixa, traduzirErro(error), "erro");
    if (!data.length) return mensagem(caixa, "Não foi possível excluir.", "erro");
    mensagem(caixa, "Informação excluída.", "sucesso"); carregar();
  }

  function montarFormulario() {
    const msg = el("p", { class: "mensagem-formulario", role: "alert", "aria-live": "polite" });
    const titulo = el("h2", { id: "form-priv-titulo", texto: "Nova informação privada" });
    const enviar = el("button", { type: "submit", class: "botao", texto: "Salvar" });
    const cancelarEd = el("button", { type: "button", class: "botao botao-secundario", texto: "Cancelar edição", hidden: true });
    form = el("form", { class: "formulario", id: "form-privada" },
      el("div", { class: "campo" }, el("label", { for: "priv-tipo", texto: "Tipo" }),
        el("select", { id: "priv-tipo", name: "priv-tipo" }, ...Object.entries(TIPOS).map(([v, t]) => el("option", { value: v, texto: t })))),
      el("div", { class: "campo" }, el("label", { for: "priv-titulo" }, "Título", el("span", { class: "obrigatorio", "aria-hidden": "true", texto: " *" })),
        el("input", { type: "text", id: "priv-titulo", name: "priv-titulo", required: true })),
      el("div", { class: "campo" }, el("label", { for: "priv-conteudo" }, "Conteúdo", el("span", { class: "obrigatorio", "aria-hidden": "true", texto: " *" })),
        el("textarea", { id: "priv-conteudo", name: "priv-conteudo", rows: "6", required: true })),
      msg, el("div", { class: "acoes-formulario" }, enviar, cancelarEd));
    function limpar() { form.reset(); edicao = null; titulo.textContent = "Nova informação privada"; enviar.textContent = "Salvar"; cancelarEd.hidden = true; }
    cancelarEd.addEventListener("click", () => { limpar(); mensagem(msg, "", ""); });
    Object.assign(form, { limpar, titulo, enviar, cancelarEd });
    form.addEventListener("submit", async (e) => {
      e.preventDefault();
      const v = { tipo: form["priv-tipo"].value, titulo: form["priv-titulo"].value.trim(), conteudo: form["priv-conteudo"].value.trim() };
      if (!v.titulo || !v.conteudo) return mensagem(msg, "Preencha o título e o conteúdo.", "erro");
      enviar.disabled = true;
      const r = edicao
        ? await db.from("informacoes_privadas").update(v).eq("id", edicao.id).select("id")
        : await db.from("informacoes_privadas").insert({ ...v, campanha_id: c.id }).select("id");
      enviar.disabled = false;
      if (r.error) return mensagem(msg, traduzirErro(r.error), "erro");
      if (!r.data || !r.data.length) return mensagem(msg, "Não foi possível salvar.", "erro");
      const editou = !!edicao; limpar(); mensagem(msg, editou ? "Informação atualizada." : "Informação salva.", "sucesso"); carregar();
    });
    document.getElementById("area-formulario").replaceChildren(el("section", { class: "secao", "aria-labelledby": "form-priv-titulo" }, titulo, form));
  }
  function iniciarEdicao(i) {
    edicao = i; form["priv-tipo"].value = i.tipo; form["priv-titulo"].value = i.titulo; form["priv-conteudo"].value = i.conteudo;
    form.titulo.textContent = "Editar informação"; form.enviar.textContent = "Salvar alterações"; form.cancelarEd.hidden = false;
    form.scrollIntoView({ behavior: "smooth", block: "center" }); form["priv-titulo"].focus();
  }
  if (ativa) montarFormulario();
  carregar();
})();

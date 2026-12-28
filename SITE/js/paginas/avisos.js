/* AVISOS — mural da campanha (só o mestre publica) */
(async () => {
  const { el, traduzirErro, estado, mensagem, cartaoAviso } = window.app;
  if (!(await window.app.campanhaPronta)) return;
  const c = window.app.campanha, mestre = window.app.souMestre, ativa = !window.app.somenteLeitura;
  const mural = document.getElementById("mural");
  let nomeMestre = "—";

  async function carregar() {
    const { data, error } = await db.from("avisos").select("id, tipo, titulo, mensagem, criado_em")
      .eq("campanha_id", c.id).order("criado_em", { ascending: false });
    if (error) return estado(mural, traduzirErro(error));
    if (!data.length) return estado(mural, "Nenhum aviso publicado.");
    mural.replaceChildren(...data.map((a) => cartaoAviso(a, c.nome, nomeMestre, c.mestre_id)));
  }

  function montarFormulario() {
    const msg = el("p", { class: "mensagem-formulario", role: "alert", "aria-live": "polite" });
    const form = el("form", { class: "formulario", id: "form-aviso" },
      el("div", { class: "campo" }, el("label", { for: "aviso-titulo", texto: "Título (opcional)" }), el("input", { type: "text", id: "aviso-titulo", name: "aviso-titulo", maxlength: "150" })),
      el("div", { class: "campo" }, el("label", { for: "aviso-texto" }, "Mensagem", el("span", { class: "obrigatorio", "aria-hidden": "true", texto: " *" })),
        el("textarea", { id: "aviso-texto", name: "aviso-texto", rows: "4", required: true })),
      msg, el("div", { class: "acoes-formulario" }, el("button", { type: "submit", class: "botao", texto: "Publicar aviso" })));
    form.addEventListener("submit", async (e) => {
      e.preventDefault();
      const texto = form["aviso-texto"].value.trim();
      if (!texto) return mensagem(msg, "Escreva a mensagem do aviso.", "erro");
      const { error } = await db.from("avisos").insert({ campanha_id: c.id, titulo: form["aviso-titulo"].value.trim() || null, mensagem: texto });
      if (error) return mensagem(msg, traduzirErro(error), "erro");
      form.reset(); mensagem(msg, "Aviso publicado.", "sucesso"); carregar();
    });
    document.getElementById("area-mestre").replaceChildren(el("section", { class: "secao somente-mestre", "aria-labelledby": "form-aviso-titulo" },
      el("header", {}, el("h2", { id: "form-aviso-titulo", texto: "Publicar aviso" }), el("span", { class: "badge", texto: "Somente mestre" })), form));
  }

  const { data: parts } = await db.rpc("participantes_da_campanha", { p_campanha_id: c.id });
  nomeMestre = ((parts || []).find((p) => p.papel === "mestre") || {}).nome_exibicao || "—";
  if (mestre && ativa) montarFormulario();
  carregar();
})();

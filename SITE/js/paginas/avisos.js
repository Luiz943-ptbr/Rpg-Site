/* AVISOS — mural da campanha. O Divisor de Arco fica sempre no topo; só o mestre publica e muda a aparência. */
(async () => {
  const { el, traduzirErro, estado, mensagem, cartaoAviso, urlsAssinadas, enviarImagem, confirmar } = window.app;
  if (!(await window.app.campanhaPronta)) return;
  const c = window.app.campanha, mestre = window.app.souMestre, ativa = !window.app.somenteLeitura;
  const mural = document.getElementById("mural");
  const boxArco = el("div", {});
  mural.before(boxArco);
  let nomeMestre = "—";

  const aparencia = (cor, id) => {
    const usar = el("input", { type: "checkbox", id: "usar-" + id, checked: !!cor });
    const tom = el("input", { type: "color", id: "cor-" + id, value: cor || "#7a1017" });
    const capa = el("input", { type: "file", id: "capa-" + id, accept: "image/jpeg,image/png,image/webp" });
    tom.addEventListener("input", () => { usar.checked = true; });
    return { capa, valor: () => (usar.checked ? tom.value : null), campos: [
      el("div", { class: "opcao-check" }, usar, el("label", { for: "usar-" + id, texto: "Usar cor" })),
      el("div", { class: "campo" }, el("label", { for: "cor-" + id, texto: "Cor do aviso" }), tom),
      el("div", { class: "campo" }, el("label", { for: "capa-" + id, texto: "Capa (até 5 MB)" }), capa)] };
  };

  // grava cor e, se escolhida, a capa de um aviso; devolve o erro ou null
  async function vestir(id, a, anterior) {
    const dados = { cor: a.valor() };
    if (a.capa.files[0]) {
      const r = await enviarImagem("imagens-avisos", `${c.id}/${id}`, a.capa.files[0], anterior);
      if (r.error) return r.error;
      dados.capa_url = r.caminho;
    }
    const { error } = await db.from("avisos").update(dados).eq("id", id);
    return error;
  }

  const apagar = (oque, tabela, coluna, valor, capa) => {
    const b = el("button", { type: "button", class: "botao botao-pequeno botao-perigo", texto: "Apagar " + oque });
    b.addEventListener("click", async () => {
      if (!(await confirmar({ titulo: `Apagar ${oque}?`, texto: "Não dá para desfazer.", rotulo: "Apagar" }))) return;
      const r = await db.from(tabela).delete().eq(coluna, valor).select(coluna);
      if (r.error || !r.data.length) return window.alert(r.error ? traduzirErro(r.error) : "Não foi possível apagar.");
      if (capa) await db.storage.from("imagens-avisos").remove([capa]).catch(() => {});
      carregar();
    });
    return b;
  };

  async function carregar() {
    const arco = await db.from("arcos").select("titulo, texto, cor, capa_url").eq("campanha_id", c.id).maybeSingle();
    if (arco.data) {
      const x = arco.data, urls = await urlsAssinadas("imagens-avisos", [x.capa_url]);
      const no = el("header", { class: "arco" }, el("small", { texto: "Arco atual" }), el("h2", { texto: x.titulo }),
        x.texto ? el("p", { class: "texto-quebra", texto: x.texto }) : null);
      no.style.color = x.cor;
      if (urls[x.capa_url]) no.style.backgroundImage = `linear-gradient(rgba(0,0,0,.45), rgba(0,0,0,.65)), url("${urls[x.capa_url]}")`;
      if (mestre && ativa) no.append(apagar("ato", "arcos", "campanha_id", c.id, x.capa_url));
      boxArco.replaceChildren(no);
    } else boxArco.replaceChildren();
    const { data, error } = await db.from("avisos").select("id, tipo, titulo, mensagem, criado_em, cor, capa_url")
      .eq("campanha_id", c.id).order("criado_em", { ascending: false });
    if (error) return estado(mural, /cor|capa_url/.test(error.message || "") ? "Falta a migração v17 no Supabase." : traduzirErro(error));
    if (!data.length) return estado(mural, "Nenhum aviso publicado.");
    const urls = await urlsAssinadas("imagens-avisos", data.map((a) => a.capa_url));
    mural.replaceChildren(...data.map((a) => {
      const no = cartaoAviso({ ...a, capa: urls[a.capa_url] }, c.nome, nomeMestre, c.mestre_id);
      if (mestre && ativa) {
        const ap = aparencia(a.cor, a.id);
        const b = el("button", { type: "button", class: "botao botao-pequeno", texto: "Salvar aparência" });
        b.addEventListener("click", async () => {
          b.disabled = true;
          const erro = await vestir(a.id, ap, a.capa_url);
          if (erro) { b.disabled = false; return window.alert(traduzirErro(erro)); }
          carregar();
        });
        no.append(apagar("aviso", "avisos", "id", a.id, a.capa_url), el("details", {}, el("summary", { texto: "Aparência" }), ap.campos, b));
      }
      return no;
    }));
  }

  function montarFormulario() {
    const msg = el("p", { class: "mensagem-formulario", role: "alert", "aria-live": "polite" });
    const ap = aparencia(null, "novo");
    const form = el("form", { class: "formulario", id: "form-aviso" },
      el("div", { class: "campo" }, el("label", { for: "aviso-titulo", texto: "Título (opcional)" }), el("input", { type: "text", id: "aviso-titulo", name: "aviso-titulo", maxlength: "150" })),
      el("div", { class: "campo" }, el("label", { for: "aviso-texto" }, "Mensagem", el("span", { class: "obrigatorio", "aria-hidden": "true", texto: " *" })),
        el("textarea", { id: "aviso-texto", name: "aviso-texto", rows: "4", required: true })),
      ap.campos, msg, el("div", { class: "acoes-formulario" }, el("button", { type: "submit", class: "botao", texto: "Publicar aviso" })));
    form.addEventListener("submit", async (e) => {
      e.preventDefault();
      const texto = form["aviso-texto"].value.trim();
      if (!texto) return mensagem(msg, "Escreva a mensagem do aviso.", "erro");
      const { data, error } = await db.from("avisos").insert({ campanha_id: c.id, titulo: form["aviso-titulo"].value.trim() || null, mensagem: texto }).select("id");
      if (error) return mensagem(msg, traduzirErro(error), "erro");
      const erro = await vestir(data[0].id, ap);
      form.reset();
      mensagem(msg, erro ? "Aviso publicado, mas a aparência falhou: " + traduzirErro(erro) : "Aviso publicado.", erro ? "erro" : "sucesso");
      carregar();
    });
    document.getElementById("area-mestre").replaceChildren(el("section", { class: "secao somente-mestre", "aria-labelledby": "form-aviso-titulo" },
      el("header", {}, el("h2", { id: "form-aviso-titulo", texto: "Publicar aviso" }), el("span", { class: "badge", texto: "Somente mestre" })), form));
  }

  const { data: parts } = await db.rpc("participantes_da_campanha", { p_campanha_id: c.id });
  nomeMestre = ((parts || []).find((p) => p.papel === "mestre") || {}).nome_exibicao || "—";
  if (mestre && ativa) montarFormulario();
  carregar();
})();

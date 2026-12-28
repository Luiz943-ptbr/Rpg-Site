/* NPCs — fichas simples (nome + histórico + imagem pequena), só dentro da campanha.
   Só o mestre vê e manipula (o banco garante). Liberdade total: criar, editar e excluir
   a qualquer momento (campanha arquivada = só consulta, como em todo o site). */
(async () => {
  const { el, traduzirErro, estado, confirmar, mensagem, urlsAssinadas } = window.app;
  if (!(await window.app.campanhaPronta)) return;
  if (!window.app.souMestre) return; // jogadores nem chegam a ver esta área
  const c = window.app.campanha, ativa = !window.app.somenteLeitura;
  const lista = document.getElementById("lista-npcs");
  const caixa = document.getElementById("mensagem-npcs");
  const area = document.getElementById("area-npc");
  const TIPOS = { "image/jpeg": "jpg", "image/png": "png", "image/webp": "webp" };
  const LIMITE = 1024 * 1024; // 1 MB — menor que o das imagens de personagens (5 MB)
  let edicao = null, form = null;

  async function carregar() {
    const { data, error } = await db.from("npcs").select("id, nome, historico, imagem_url")
      .eq("campanha_id", c.id).order("criado_em");
    if (error) return estado(lista, traduzirErro(error));
    if (!data.length) return estado(lista, "Nenhum NPC cadastrado ainda.");
    const imgs = await urlsAssinadas("imagens-npcs", data.map((n) => n.imagem_url));
    lista.replaceChildren(el("ul", { class: "grade-cards" }, ...data.map((n) => {
      const imagem = el("div", { class: "personagem-imagem", "aria-hidden": "true" }, imgs[n.imagem_url] ? el("img", { src: imgs[n.imagem_url], alt: "" }) : n.nome[0].toUpperCase());
      const img = imagem.querySelector("img");
      if (img) img.addEventListener("error", () => imagem.replaceChildren(n.nome[0].toUpperCase()));
      const acoes = [];
      if (ativa) {
        const ed = el("button", { type: "button", class: "botao botao-secundario botao-pequeno", texto: "Editar" });
        const ex = el("button", { type: "button", class: "botao botao-perigo botao-pequeno", texto: "Excluir" });
        ed.addEventListener("click", () => iniciarEdicao(n));
        ex.addEventListener("click", () => excluir(n));
        acoes.push(ed, ex);
      }
      return el("li", {}, el("article", { class: "card personagem-card npc-card" }, imagem,
        el("div", { class: "personagem-corpo" },
          el("h3", { texto: n.nome }),
          el("details", { class: "npc-historico" }, el("summary", { texto: "Histórico" }),
            el("p", { class: "texto-quebra", texto: n.historico || "Sem histórico." })),
          acoes.length ? el("div", { class: "acoes" }, ...acoes) : null)));
    })));
  }

  async function excluir(n) {
    if (!(await confirmar({ titulo: "Excluir este NPC?", texto: `“${n.nome}” será removido definitivamente da campanha.`, rotulo: "Excluir NPC" }))) return;
    const { data, error } = await db.from("npcs").delete().eq("id", n.id).select("id");
    if (error) return mensagem(caixa, traduzirErro(error), "erro");
    if (!data.length) return mensagem(caixa, "Não foi possível excluir o NPC.", "erro");
    if (n.imagem_url) await db.storage.from("imagens-npcs").remove([n.imagem_url]).catch(() => {});
    if (edicao && edicao.id === n.id) form.limpar();
    mensagem(caixa, `“${n.nome}” foi excluído.`, "sucesso");
    carregar();
  }

  function montarFormulario() {
    const msg = el("p", { class: "mensagem-formulario", role: "alert", "aria-live": "polite" });
    const titulo = el("h2", { id: "form-npc-titulo", texto: "Cadastrar NPC" });
    const enviar = el("button", { type: "submit", class: "botao", texto: "Cadastrar NPC" });
    const cancelarEd = el("button", { type: "button", class: "botao botao-secundario", texto: "Cancelar edição", hidden: true });
    const remover = el("input", { type: "checkbox", id: "npc-remover-imagem", name: "npc-remover-imagem" });
    const campoRemover = el("div", { class: "opcao-check", hidden: true }, remover, el("label", { for: "npc-remover-imagem", texto: "Remover a imagem atual" }));
    form = el("form", { class: "formulario", id: "form-npc" },
      el("div", { class: "campo" }, el("label", { for: "npc-nome" }, "Nome", el("span", { class: "obrigatorio", "aria-hidden": "true", texto: " *" })),
        el("input", { type: "text", id: "npc-nome", name: "npc-nome", required: true, maxlength: "120" })),
      el("div", { class: "campo" }, el("label", { for: "npc-imagem", texto: "Imagem (opcional)" }),
        el("input", { type: "file", id: "npc-imagem", name: "npc-imagem", accept: "image/jpeg,image/png,image/webp", "aria-describedby": "npc-imagem-ajuda" }),
        el("small", { id: "npc-imagem-ajuda", texto: "JPG, PNG ou WebP, até 1 MB (menor que as imagens de personagens)." }), campoRemover),
      el("div", { class: "campo" }, el("label", { for: "npc-historico", texto: "Histórico" }),
        el("textarea", { id: "npc-historico", name: "npc-historico", rows: "6" })),
      msg, el("div", { class: "acoes-formulario" }, enviar, cancelarEd));

    function limpar() {
      form.reset(); edicao = null; campoRemover.hidden = true;
      titulo.textContent = "Cadastrar NPC"; enviar.textContent = "Cadastrar NPC"; cancelarEd.hidden = true;
    }
    cancelarEd.addEventListener("click", () => { limpar(); mensagem(msg, "", ""); });
    Object.assign(form, { limpar, titulo, enviar, cancelarEd, campoRemover });

    form.addEventListener("submit", async (e) => {
      e.preventDefault();
      const arq = form["npc-imagem"].files[0];
      if (arq && (!TIPOS[arq.type] || arq.size > LIMITE)) return mensagem(msg, "A imagem do NPC deve ser JPG, PNG ou WebP de até 1 MB.", "erro");
      const v = { nome: form["npc-nome"].value.trim(), historico: form["npc-historico"].value.trim() || null };
      if (!v.nome) return mensagem(msg, "Informe o nome do NPC.", "erro");
      enviar.disabled = true;
      const r = edicao
        ? await db.from("npcs").update(v).eq("id", edicao.id).select("id")
        : await db.from("npcs").insert({ ...v, campanha_id: c.id }).select("id");
      if (r.error) { enviar.disabled = false; return mensagem(msg, traduzirErro(r.error), "erro"); }
      if (!r.data || !r.data.length) { enviar.disabled = false; return mensagem(msg, "Não foi possível salvar o NPC.", "erro"); }
      const id = r.data[0].id, anterior = edicao && edicao.imagem_url, editou = !!edicao;

      let falhaImagem = null;
      if (arq) {
        const caminho = `${c.id}/${id}/foto.${TIPOS[arq.type]}`;
        const up = await db.storage.from("imagens-npcs").upload(caminho, arq, { upsert: true, contentType: arq.type });
        const gr = up.error ? up : await db.from("npcs").update({ imagem_url: caminho }).eq("id", id);
        if (gr.error) falhaImagem = gr.error;
        else if (anterior && anterior !== caminho) await db.storage.from("imagens-npcs").remove([anterior]).catch(() => {});
      } else if (editou && anterior && remover.checked) {
        const gr = await db.from("npcs").update({ imagem_url: null }).eq("id", id);
        if (gr.error) falhaImagem = gr.error;
        else await db.storage.from("imagens-npcs").remove([anterior]).catch(() => {});
      }
      enviar.disabled = false;
      limpar();
      if (falhaImagem) mensagem(msg, "NPC salvo, mas a imagem não pôde ser enviada: " + traduzirErro(falhaImagem), "erro");
      else mensagem(msg, editou ? "NPC atualizado." : "NPC cadastrado.", "sucesso");
      carregar();
    });

    area.replaceChildren(el("section", { class: "secao", "aria-labelledby": "form-npc-titulo" }, titulo, form));
  }

  function iniciarEdicao(n) {
    edicao = n;
    form["npc-nome"].value = n.nome; form["npc-historico"].value = n.historico || ""; form["npc-imagem"].value = "";
    form["npc-remover-imagem"].checked = false; form.campoRemover.hidden = !n.imagem_url;
    form.titulo.textContent = "Editar NPC"; form.enviar.textContent = "Salvar alterações"; form.cancelarEd.hidden = false;
    form.scrollIntoView({ behavior: "smooth", block: "center" }); form["npc-nome"].focus();
  }

  if (ativa) montarFormulario();
  carregar();
})();

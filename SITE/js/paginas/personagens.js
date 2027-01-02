/* MEUS PERSONAGENS — biblioteca pessoal */
(async () => {
  const { el, traduzirErro, estado, confirmar, mensagem, urlsAssinadas, mapaCampanhas, RAIZ } = window.app;
  await window.app.pronto;
  const eu = window.app.usuario && window.app.usuario.id;
  if (!eu) return;
  const lista = document.getElementById("lista-personagens");
  const caixa = document.getElementById("mensagem-personagens");
  const url = (p, id) => `${RAIZ}paginas/personagens/${p}.html?id=${encodeURIComponent(id)}`;

  async function carregar() {
    const [{ data: pers, error }, { data: vinc }] = await Promise.all([
      db.from("personagens").select("id, nome, imagem_url").eq("proprietario_id", eu).order("criado_em", { ascending: false }),
      db.from("personagens_campanhas").select("personagem_id, campanha_id").eq("proprietario_id", eu),
    ]);
    if (error) return estado(lista, traduzirErro(error));
    if (!pers.length) return estado(lista, "Você ainda não criou nenhum personagem. ", el("a", { href: RAIZ + "paginas/personagens/criar.html", texto: "Criar o primeiro" }), ".");
    let campanhas = {};
    try { campanhas = await mapaCampanhas(); } catch (_) { /* segue sem nomes */ }
    const emCampanha = Object.fromEntries((vinc || []).map((v) => [v.personagem_id, v.campanha_id]));
    const imgs = await urlsAssinadas("imagens-personagens", pers.map((p) => p.imagem_url));

    lista.replaceChildren(el("ul", { class: "grade-cards" }, ...pers.map((p) => {
      const camp = campanhas[emCampanha[p.id]];
      const ex = el("button", { type: "button", class: "botao botao-perigo botao-pequeno", texto: "Excluir" });
      ex.addEventListener("click", () => excluir(p));
      const imagem = el("div", { class: "personagem-imagem", "aria-hidden": "true" }, imgs[p.imagem_url] ? el("img", { src: imgs[p.imagem_url], alt: "" }) : p.nome[0].toUpperCase());
      const img = imagem.querySelector("img");
      if (img) img.addEventListener("error", () => imagem.replaceChildren(p.nome[0].toUpperCase()));
      return el("li", {}, el("article", { class: "card personagem-card" }, imagem,
        el("div", { class: "personagem-corpo" },
          el("h3", { texto: p.nome }),
          el("p", {}, emCampanha[p.id]
            ? el("span", { class: "badge badge-primario", texto: "Em " + (camp ? camp.nome : "uma campanha") })
            : el("span", { class: "badge badge-sucesso", texto: "Disponível" })),
          el("div", { class: "acoes" },
            el("a", { class: "botao botao-secundario botao-pequeno", href: url("ficha", p.id), texto: "Ver ficha" }),
            el("a", { class: "botao botao-secundario botao-pequeno", href: url("criar", p.id), texto: "Editar" }), ex))));
    })));
  }

  async function excluir(p) {
    const ok = await confirmar({ titulo: "Excluir personagem?", texto: `“${p.nome}” será removido da sua biblioteca e de qualquer campanha. Esta ação não pode ser desfeita.`, rotulo: "Excluir personagem" });
    if (!ok) return;
    const { data, error } = await db.from("personagens").delete().eq("id", p.id).select("id");
    if (error) return mensagem(caixa, traduzirErro(error), "erro");
    if (!data.length) return mensagem(caixa, "Não foi possível excluir o personagem.", "erro");
    if (p.imagem_url) await db.storage.from("imagens-personagens").remove([p.imagem_url]).catch(() => {});
    mensagem(caixa, `“${p.nome}” foi excluído.`, "sucesso");
    carregar();
  }
  carregar();
})();

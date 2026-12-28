/* FICHA DO PERSONAGEM (?id=...) */
(async () => {
  const { el, traduzirErro, estado, confirmar, mensagem, urlsAssinadas, RAIZ } = window.app;
  await window.app.pronto;
  const eu = window.app.usuario && window.app.usuario.id;
  if (!eu) return;
  const corpo = document.getElementById("pagina-corpo");
  const id = new URLSearchParams(location.search).get("id");
  const voltar = el("a", { href: RAIZ + "paginas/personagens/index.html", texto: "Voltar para Meus Personagens" });
  if (!id || !/^[0-9a-f-]{36}$/i.test(id)) return corpo.replaceChildren(el("p", { class: "estado-vazio", role: "alert" }, "Personagem não informado. ", voltar));

  const { data: p, error } = await db.from("personagens")
    .select("id, proprietario_id, nome, imagem_url, historia, atributos, habilidades, inventario").eq("id", id).maybeSingle();
  if (error || !p) return corpo.replaceChildren(el("p", { class: "estado-vazio", role: "alert" }, error ? traduzirErro(error) + " " : "Personagem não encontrado, ou você não tem acesso a ele. ", voltar));

  const meu = p.proprietario_id === eu;
  const [{ data: dono }, { data: vinculo }, imgs] = await Promise.all([
    db.from("perfis").select("nome_exibicao").eq("id", p.proprietario_id).maybeSingle(),
    db.from("personagens_campanhas").select("campanha_id").eq("personagem_id", id).maybeSingle(),
    urlsAssinadas("imagens-personagens", [p.imagem_url]),
  ]);
  let campanha = null;
  if (vinculo) { const { data } = await db.from("campanhas").select("id, nome, status").eq("id", vinculo.campanha_id).maybeSingle(); campanha = data; }

  document.title = `${p.nome} | Site RPG`;
  document.querySelectorAll("[data-ficha='nome']").forEach((n) => (n.textContent = p.nome));

  const imagem = el("div", { class: "personagem-imagem", "aria-hidden": "true" }, imgs[p.imagem_url] ? el("img", { src: imgs[p.imagem_url], alt: "" }) : p.nome[0].toUpperCase());
  const img = imagem.querySelector("img");
  if (img) img.addEventListener("error", () => imagem.replaceChildren(p.nome[0].toUpperCase()));
  const par = (r, v) => [el("dt", { texto: r }), el("dd", {}, v)];

  const caixa = el("p", { class: "mensagem-formulario", role: "alert", "aria-live": "polite" });
  const acoes = [el("a", { class: "botao botao-secundario", href: RAIZ + "paginas/personagens/criar.html?id=" + encodeURIComponent(id), texto: "Editar" })];
  if (meu) {
    const ex = el("button", { type: "button", class: "botao botao-perigo", texto: "Excluir" });
    ex.addEventListener("click", async () => {
      if (!(await confirmar({ titulo: "Excluir personagem?", texto: `“${p.nome}” será removido da sua biblioteca e de qualquer campanha. Esta ação não pode ser desfeita.`, rotulo: "Excluir personagem" }))) return;
      const { data, error: e } = await db.from("personagens").delete().eq("id", id).select("id");
      if (e) return mensagem(caixa, traduzirErro(e), "erro");
      if (!data.length) return mensagem(caixa, "Não foi possível excluir o personagem.", "erro");
      if (p.imagem_url) await db.storage.from("imagens-personagens").remove([p.imagem_url]).catch(() => {});
      location.href = RAIZ + "paginas/personagens/index.html";
    });
    acoes.push(ex);
  }

  const texto = (id2, titulo, conteudo) => el("section", { class: "secao", id: id2, "aria-labelledby": id2 + "-titulo" },
    el("h2", { id: id2 + "-titulo", texto: titulo }),
    conteudo ? el("p", { class: "ficha-texto", texto: conteudo }) : el("p", { class: "estado-vazio", texto: "Nada registrado ainda." }));

  corpo.replaceChildren(
    el("div", { class: "ficha-topo card" }, imagem,
      el("dl", { class: "dados" },
        ...par("Jogador", [window.app.nomeUsuario(p.proprietario_id, (dono && dono.nome_exibicao) || "—"), meu ? " (você)" : ""]),
        ...par("Campanha", campanha
          ? el("a", { href: `${RAIZ}paginas/campanhas/detalhes.html?id=${encodeURIComponent(campanha.id)}`, texto: campanha.nome })
          : "Nenhuma (disponível na biblioteca)"))),
    el("div", { class: "acoes" }, ...acoes), caixa,
    texto("historia", "História", p.historia), texto("atributos", "Atributos", p.atributos),
    texto("habilidades", "Habilidades", p.habilidades), texto("inventario", "Inventário", p.inventario));
})();

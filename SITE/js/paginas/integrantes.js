/* INTEGRANTES — personagens (por ordem de adição) e, abaixo, usuários (por ordem de entrada) */
(async () => {
  const { el, traduzirErro, estado, confirmar, mensagem, urlsAssinadas, RAIZ } = window.app;
  if (!(await window.app.campanhaPronta)) return;
  const c = window.app.campanha, eu = window.app.usuario.id, mestre = window.app.souMestre;
  const ativa = !window.app.somenteLeitura;
  if (!ativa) document.getElementById("secao-adicionar")?.remove(); // arquivada: só consulta
  const listaPers = document.getElementById("lista-perfis");
  const listaUsers = document.getElementById("lista-participantes");
  const caixa = document.getElementById("mensagem-integrantes");
  const fichaUrl = (pid) => RAIZ + "paginas/personagens/ficha.html?id=" + encodeURIComponent(pid);
  const editarUrl = (pid) => RAIZ + "paginas/personagens/criar.html?id=" + encodeURIComponent(pid);

  // ------------------------------------------------------------ PERSONAGENS
  async function carregarPersonagens() {
    const { data, error } = await db.rpc("personagens_da_campanha", { p_campanha_id: c.id }); // já vem por ordem de adição
    if (error) return estado(listaPers, traduzirErro(error));
    if (!data.length) estado(listaPers, "Nenhum personagem vinculado a esta campanha ainda.");
    else {
      const imgs = await urlsAssinadas("imagens-personagens", data.map((p) => p.imagem_url));
      listaPers.replaceChildren(el("ul", { class: "grade-cards" }, ...data.map((p) => {
        const meu = p.proprietario_id === eu;
        const acoes = [];
        if (meu || mestre) acoes.push(el("a", { class: "botao botao-secundario botao-pequeno", href: fichaUrl(p.personagem_id), texto: "Ver ficha" }));
        if (mestre && !meu && ativa) acoes.push(el("a", { class: "botao botao-secundario botao-pequeno", href: editarUrl(p.personagem_id), texto: "Editar" }));
        if ((meu || mestre) && ativa) {
          const b = el("button", { type: "button", class: "botao botao-perigo botao-pequeno", texto: "Desvincular" });
          b.addEventListener("click", () => desvincular(p));
          acoes.push(b);
        }
        const imagem = el("div", { class: "personagem-imagem", "aria-hidden": "true" }, imgs[p.imagem_url] ? el("img", { src: imgs[p.imagem_url], alt: "" }) : p.nome[0].toUpperCase());
        const img = imagem.querySelector("img");
        if (img) img.addEventListener("error", () => imagem.replaceChildren(p.nome[0].toUpperCase()));
        return el("li", {}, el("article", { class: "card personagem-card" }, imagem,
          el("div", { class: "personagem-corpo" },
            el("h3", { texto: p.nome }),
            el("p", { class: "meta" }, "Jogador: ", window.app.nomeUsuario(p.proprietario_id, p.nome_proprietario), meu ? " (você)" : ""),
            acoes.length ? el("div", { class: "acoes" }, ...acoes) : null)));
      })));
    }
    if (ativa) montarAdicionar();
  }

  async function desvincular(p) {
    const ok = await confirmar({
      titulo: "Desvincular personagem?",
      texto: `“${p.nome}” sai desta campanha, mas continua na biblioteca de ${p.nome_proprietario}. A ficha não é apagada.`,
      rotulo: "Desvincular",
    });
    if (!ok) return;
    const { error } = await db.rpc("desvincular_personagem", { p_personagem_id: p.personagem_id });
    if (error) return mensagem(caixa, traduzirErro(error), "erro");
    mensagem(caixa, `“${p.nome}” foi desvinculado(a).`, "sucesso");
    carregarPersonagens();
  }

  // adicionar um dos meus personagens (ainda sem campanha)
  async function montarAdicionar() {
    const area = document.getElementById("adicionar-personagem");
    const [{ data: meus }, { data: vinculos }] = await Promise.all([
      db.from("personagens").select("id, nome").eq("proprietario_id", eu).order("nome"),
      db.from("personagens_campanhas").select("personagem_id").eq("proprietario_id", eu),
    ]);
    const usados = new Set((vinculos || []).map((v) => v.personagem_id));
    const livres = (meus || []).filter((p) => !usados.has(p.id));
    if (!livres.length) {
      area.replaceChildren(el("p", { class: "estado-vazio" }, "Você não tem personagens disponíveis. ",
        el("a", { href: RAIZ + "paginas/personagens/criar.html", texto: "Criar um personagem" }), "."));
      return;
    }
    const select = el("select", { id: "personagem-escolhido", name: "personagem-escolhido", required: true, "aria-describedby": "personagem-ajuda" },
      el("option", { value: "", texto: "Selecione um personagem" }), ...livres.map((p) => el("option", { value: p.id, texto: p.nome })));
    const msg = el("p", { class: "mensagem-formulario", role: "alert", "aria-live": "polite" });
    const form = el("form", { class: "formulario" },
      el("div", { class: "campo" },
        el("label", { for: "personagem-escolhido", texto: "Personagem da minha biblioteca" }), select,
        el("small", { id: "personagem-ajuda", texto: "Aparecem só personagens que não estão em outra campanha." })),
      el("p", { class: "nota", texto: "Um personagem participa de apenas uma campanha por vez." }), msg,
      el("div", { class: "acoes-formulario" }, el("button", { type: "submit", class: "botao", texto: "Associar à campanha" })));
    form.addEventListener("submit", async (e) => {
      e.preventDefault();
      if (!select.value) return mensagem(msg, "Escolha um personagem.", "erro");
      const { error } = await db.rpc("associar_personagem", { p_personagem_id: select.value, p_campanha_id: c.id });
      if (error) return mensagem(msg, traduzirErro(error), "erro");
      mensagem(caixa, "Personagem associado à campanha.", "sucesso");
      carregarPersonagens();
    });
    area.replaceChildren(form);
  }

  // --------------------------------------------------------------- USUÁRIOS
  async function carregarUsuarios() {
    const { data, error } = await db.rpc("participantes_da_campanha", { p_campanha_id: c.id }); // mestre, depois por ordem de entrada
    if (error) return estado(listaUsers, traduzirErro(error));
    listaUsers.replaceChildren(el("ul", { class: "lista" }, ...data.map((p) => {
      const sou = p.usuario_id === eu;
      let acao = null;
      if (ativa && mestre && p.papel === "jogador") {
        acao = el("button", { type: "button", class: "botao botao-perigo botao-pequeno", texto: "Remover" });
        acao.addEventListener("click", () => remover(p));
      } else if (sou && p.papel === "jogador") {
        acao = el("button", { type: "button", class: "botao botao-perigo botao-pequeno", texto: "Sair" });
        acao.addEventListener("click", () => window.app.sairDaCampanha(caixa));
      }
      return el("li", {},
        el("span", { class: "avatar", "data-foto-de": p.usuario_id, "aria-hidden": "true", texto: (p.nome_exibicao || "?")[0].toUpperCase() }),
        el("div", { class: "principal" }, el("strong", {}, window.app.nomeUsuario(p.usuario_id, p.nome_exibicao), sou ? " (você)" : "")),
        el("span", { class: "badge " + (p.papel === "mestre" ? "badge-alerta" : "badge-primario"), texto: p.papel === "mestre" ? "Mestre" : "Jogador" }),
        acao ? el("div", { class: "acoes" }, acao) : null);
    })));
  }

  async function remover(p) {
    const ok = await confirmar({
      titulo: "Remover jogador?",
      texto: `${p.nome_exibicao} perderá o acesso à campanha e um aviso será publicado no mural. Os personagens dele continuam na biblioteca pessoal.`,
      rotulo: "Remover jogador",
    });
    if (!ok) return;
    const { error } = await db.rpc("remover_jogador", { p_campanha_id: c.id, p_usuario_id: p.usuario_id });
    if (error) return mensagem(caixa, traduzirErro(error), "erro");
    mensagem(caixa, `${p.nome_exibicao} foi removido(a) da campanha.`, "sucesso");
    carregarUsuarios();
    carregarPersonagens(); // os personagens dele saem da lista
  }

  carregarPersonagens();
  carregarUsuarios();
})();

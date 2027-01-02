/* REGISTROS — NPCs, Monstros e Seres. Jogadores veem só os conhecidos; o mestre vê todos, com ficha. */
(async () => {
  const { el, traduzirErro, estado, mensagem, urlsAssinadas } = window.app;
  if (!(await window.app.campanhaPronta)) return;
  const mestre = window.app.souMestre;
  const caixa = document.getElementById("mensagem-registros"), busca = document.getElementById("busca");
  const listas = { npc: "lista-npc", monstro: "lista-monstro", ser: "lista-ser" };
  let dados = [], imgs = {};

  const fichaDe = (n) => (Array.isArray(n.npc_fichas) ? n.npc_fichas[0] : n.npc_fichas);
  const pagina = (n) => `monstro.html?id=${encodeURIComponent(window.app.campanha.id)}&npc=${n.id}`;
  const ELEMENTOS = ["Sangue", "Morte", "Energia", "Conhecimento", "Sem elemento"];
  let elemento = "Sangue";
  try { elemento = sessionStorage.getItem("elemento") || elemento; } catch (e) { /* sem armazenamento */ }

  function cartao(n) {
    if (n.tipo === "monstro") {
      const f = mestre && fichaDe(n);
      return el("li", {}, el("a", { class: "card card-monstro" + (n.elemento ? " el-" + n.elemento.toLowerCase() : ""), href: pagina(n) },
        el("strong", { texto: n.nome }), f ? el("span", { texto: "VD " + (f.ficha.vd || "—") }) : null));
    }
    return el("li", {}, el("article", { class: "card" },
      imgs[n.imagem_url] ? el("div", { class: "personagem-imagem" }, el("img", { src: imgs[n.imagem_url], alt: "" })) : null,
      el("h3", { texto: n.nome }),
      mestre ? el("p", { class: "meta", texto: n.conhecido ? "Conhecido pelos jogadores" : "Oculto dos jogadores" }) : null,
      n.historico ? el("p", { class: "texto-quebra", texto: n.historico }) : null,
      mestre ? el("a", { href: pagina(n), texto: "Abrir ficha" }) : null));
  }

  function desenhar() {
    const q = busca.value.trim().toLowerCase();
    for (const [tipo, id] of Object.entries(listas)) {
      const box = document.getElementById(id);
      let itens = dados.filter((n) => n.tipo === tipo && n.nome.toLowerCase().includes(q));
      let menu = null;
      if (tipo === "monstro") {
        const de = (e) => itens.filter((n) => (n.elemento || "Sem elemento") === e);
        const nomes = ELEMENTOS.filter((e) => e !== "Sem elemento" || de(e).length);
        if (!nomes.includes(elemento)) elemento = "Sangue";
        menu = el("div", { class: "subabas", role: "group", "aria-label": "Elementos" }, nomes.map((e) => {
          const b = el("button", { type: "button", class: "botao botao-pequeno" + (e === "Sem elemento" ? " botao-secundario" : " el-" + e.toLowerCase()),
            "aria-pressed": String(e === elemento), texto: `${e} (${de(e).length})` });
          b.addEventListener("click", () => {
            elemento = e;
            try { sessionStorage.setItem("elemento", e); } catch (erro) { /* sem armazenamento */ }
            desenhar();
          });
          return b;
        }));
        itens = de(elemento);
      }
      const corpo = itens.length ? el("ul", { class: "grade-cards" }, itens.map(cartao)) : el("p", { class: "estado-vazio", texto: "Nada registrado aqui." });
      box.replaceChildren(...(menu ? [menu, corpo] : [corpo]));
    }
  }

  async function carregar() {
    let consulta = db.from("npcs").select("id, nome, historico, imagem_url, tipo, conhecido, elemento" + (mestre ? ", npc_fichas(ficha, notas)" : ""))
      .eq("campanha_id", window.app.campanha.id).order("nome");
    if (!mestre) consulta = consulta.eq("conhecido", true);
    const { data, error } = await consulta;
    if (error) return mensagem(caixa, traduzirErro(error), "erro");
    dados = data;
    imgs = await urlsAssinadas("imagens-npcs", data.map((n) => n.imagem_url));
    desenhar();
  }

  if (mestre && !window.app.somenteLeitura) {
    busca.parentElement.before(el("p", {}, el("a", { class: "botao", target: "_blank", rel: "noopener",
      href: `monstro.html?id=${encodeURIComponent(window.app.campanha.id)}&novo=1`, texto: "Cadastrar criatura" })));
    document.addEventListener("visibilitychange", () => { if (!document.hidden) carregar(); });
  }
  busca.addEventListener("input", desenhar);
  carregar();
})();

/* CAMPANHA (contexto) — usado em todas as páginas de uma campanha.
   Lê ?id=..., confirma que a pessoa participa, descobre o papel (mestre/jogador)
   e monta o submenu SÓ com o que ela pode ver.
   Atenção: o que protege os dados de verdade é o RLS; isto só organiza a interface. */
(async () => {
  const { el, traduzirErro, RAIZ } = window.app;
  let resolver;
  window.app.campanhaPronta = new Promise((r) => (resolver = r));

  await window.app.pronto;
  if (!window.app.usuario) return resolver(false);

  const corpo = document.getElementById("pagina-corpo");
  const submenu = document.getElementById("submenu-campanha");

  function falha(texto) {
    submenu?.closest("nav")?.remove();
    corpo.replaceChildren(el("p", { class: "estado-vazio", role: "alert" }, texto + " ",
      el("a", { href: RAIZ + "paginas/campanhas/index.html", texto: "Voltar para campanhas" })));
    resolver(false);
  }

  const id = new URLSearchParams(location.search).get("id");
  if (!id || !/^[0-9a-f-]{36}$/i.test(id)) return falha("Campanha não informada.");

  const COLUNAS = "id, nome, sistema_rpg, descricao, capa_url, status, mestre_id, criada_em";
  // Colunas de migrações recentes: se o banco ainda não as tem, a campanha continua abrindo (recurso indisponível).
  const TENTATIVAS = [[", chat_modo, historico_publico", []], [", chat_modo", ["historico_publico"]], ["", ["chat_modo", "historico_publico"]]];
  let c = null, error = null;
  for (const [extra, faltando] of TENTATIVAS) {
    ({ data: c, error } = await db.from("campanhas").select(COLUNAS + extra).eq("id", id).maybeSingle());
    if (!error || !/chat_modo|historico_publico/.test(error.message || "")) { if (c) faltando.forEach((k) => { c[k] = undefined; }); break; }
  }
  if (error) return falha(traduzirErro(error));
  if (!c) return falha("Campanha não encontrada, ou você não participa dela.");

  const eu = window.app.usuario.id;
  Object.assign(window.app, { campanha: c, souMestre: c.mestre_id === eu, somenteLeitura: c.status !== "ativa" });

  // ---- submenu: Área privada e Configurações existem só para o mestre
  const base = RAIZ + "paginas/campanhas/";
  const itens = [
    ["Resumo", "detalhes.html"], ["Integrantes", "modulos/integrantes.html"], ["Objetivos", "modulos/objetivos.html"],
    ["Avisos", "modulos/avisos.html"], ["Auxiliares", "modulos/auxiliares.html"], ["Registros", "modulos/registros.html"], ["Escudo do Mestre", "modulos/escudo.html"],
  ];
  if (window.app.souMestre) itens.push(["Área privada", "modulos/privado.html"], ["Configurações", "modulos/configuracoes.html"]);
  const sufixo = "?id=" + encodeURIComponent(id);
  submenu.replaceChildren(...itens.map(([rotulo, caminho]) => el("li", {},
    el("a", { href: base + caminho + sufixo, "aria-current": location.pathname.endsWith(caminho) ? "page" : false, texto: rotulo }))));

  submenu.querySelector("[aria-current]")?.scrollIntoView({ inline: "center", block: "nearest" }); // aba ativa visível no celular

  // ---- textos que dependem da campanha
  document.querySelectorAll("[data-campanha]").forEach((n) => { n.textContent = c[n.dataset.campanha] || ""; });
  document.querySelectorAll("[data-campanha-link]").forEach((a) => { a.href = base + "detalhes.html" + sufixo; a.textContent = c.nome; });
  document.title = `${document.title.split(" | ")[0]} · ${c.nome} | Site RPG`;

  if (window.app.somenteLeitura) {
    corpo.before(el("p", { class: "nota nota-alerta", role: "note" },
      "Esta campanha está arquivada: só é possível consultar. ",
      window.app.souMestre ? "Você pode restaurá-la em Configurações." : "O mestre pode restaurá-la."));
  }

  // ---- peças compartilhadas
  const { dataParts, hora, confirmar, mensagem } = window.app;

  /** Cartão de sessão (usado no Resumo e em Sessões). */
  window.app.cartaoSessao = (s, { selo = null, extras = [] } = {}) => {
    const d = dataParts(s.data_sessao);
    return el("article", { class: "card sessao-card" + (s.status === "cancelada" ? " sessao-cancelada" : "") },
      el("div", { class: "sessao-topo" },
        el("div", { class: "data-bloco", "aria-hidden": "true" }, el("strong", { texto: d.dia }), el("span", { texto: d.mes })),
        el("div", {},
          el("h3", {}, s.titulo, selo ? " " : null, selo),
          el("p", { class: "meta", texto: `${d.completa} · ${hora(s.horario)}` }))),
      s.descricao ? el("p", { class: "texto-quebra", texto: s.descricao }) : null,
      ...extras);
  };

  /** Controle "Sua presença" (confirmado / ausente / pendente). */
  window.app.controlePresenca = (sessaoId, atual) => {
    const nome = "pres-" + sessaoId;
    const caixa = el("p", { class: "mensagem-formulario", role: "status", "aria-live": "polite" });
    const opcoes = [["confirmado", "Confirmado"], ["ausente", "Ausente"], ["pendente", "Pendente"]];
    const form = el("form", { class: "presenca" },
      el("fieldset", { class: "opcoes" },
        el("legend", { texto: "Sua presença" }),
        ...opcoes.flatMap(([v, t]) => [
          el("input", { type: "radio", id: `${nome}-${v}`, name: nome, value: v, checked: v === atual }),
          el("label", { for: `${nome}-${v}`, texto: t })])),
      el("button", { type: "submit", class: "botao botao-secundario botao-pequeno", texto: "Atualizar" }));
    form.addEventListener("submit", async (e) => {
      e.preventDefault();
      const estado = form.elements[nome].value;
      const { data, error } = await db.from("presencas").update({ estado })
        .eq("sessao_id", sessaoId).eq("usuario_id", eu).select("estado");
      if (error) return mensagem(caixa, traduzirErro(error), "erro");
      if (!data || !data.length) return mensagem(caixa, "Não foi possível atualizar sua presença (a campanha pode estar arquivada).", "erro");
      mensagem(caixa, "Presença atualizada.", "sucesso");
    });
    return el("div", {}, form, caixa);
  };

  /** Sair da campanha (jogador). O mestre precisa transferir a função antes. */
  window.app.sairDaCampanha = async (caixa) => {
    const ok = await confirmar({
      titulo: "Sair da campanha?",
      texto: "Seus personagens voltarão à sua biblioteca pessoal. Para retornar, você precisará de um código de convite válido e deverá adicionar seus personagens novamente.",
      rotulo: "Sair da campanha",
    });
    if (!ok) return;
    const { error } = await db.rpc("sair_da_campanha", { p_campanha_id: id });
    if (error) return mensagem(caixa, traduzirErro(error), "erro");
    location.href = base + "index.html";
  };

  resolver(true);
})();

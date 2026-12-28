/* DETALHES DA CAMPANHA (resumo) */
(async () => {
  const { el, traduzirErro, dataParts, hojeISO, estado, RAIZ } = window.app;
  if (!(await window.app.campanhaPronta)) return;
  const c = window.app.campanha, eu = window.app.usuario.id, mestre = window.app.souMestre;
  const base = RAIZ + "paginas/campanhas/";
  const sufixo = "?id=" + encodeURIComponent(c.id);

  // ---------- Informações
  const { data: parts } = await db.rpc("participantes_da_campanha", { p_campanha_id: c.id });
  const nomeMestre = ((parts || []).find((p) => p.papel === "mestre") || {}).nome_exibicao || "—";
  const jogadores = (parts || []).filter((p) => p.papel === "jogador").length;
  const info = document.getElementById("info-campanha");
  const par = (rotulo, valor) => [el("dt", { texto: rotulo }), el("dd", {}, valor)];
  info.replaceChildren(
    ...par("Sistema", c.sistema_rpg),
    ...par("Mestre", [window.app.nomeUsuario(c.mestre_id, nomeMestre), mestre ? " (você)" : ""]),
    ...par("Seu papel", el("span", { class: "badge " + (mestre ? "badge-alerta" : "badge-primario"), texto: mestre ? "Mestre" : "Jogador" })),
    ...par("Jogadores", String(jogadores)),
    ...par("Criada em", dataParts(c.criada_em).completa),
    ...par("Situação", c.status === "ativa" ? "Ativa" : "Arquivada"));

  // ---------- Próxima sessão
  const boxSessao = document.getElementById("proxima-sessao");
  const { data: sessoes, error: erroS } = await db.from("sessoes")
    .select("id, titulo, data_sessao, horario, descricao, status")
    .eq("campanha_id", c.id).eq("status", "agendada").gte("data_sessao", hojeISO())
    .order("data_sessao").order("horario").limit(1);
  if (erroS) estado(boxSessao, traduzirErro(erroS));
  else if (!sessoes.length) {
    estado(boxSessao, "Nenhuma sessão agendada. ",
      mestre && !window.app.somenteLeitura ? el("a", { href: base + "modulos/objetivos.html" + sufixo, texto: "Agendar uma sessão" }) : null);
  } else {
    const s = sessoes[0];
    const extras = [];
    if (!mestre && !window.app.somenteLeitura) {
      const { data: p } = await db.from("presencas").select("estado").eq("sessao_id", s.id).eq("usuario_id", eu).maybeSingle();
      extras.push(window.app.controlePresenca(s.id, p ? p.estado : "pendente"));
    }
    boxSessao.replaceChildren(window.app.cartaoSessao(s, { extras }));
  }

  // ---------- Missões em andamento
  const boxMissoes = document.getElementById("missoes-andamento");
  const { data: missoes, error: erroM } = await db.rpc("listar_missoes", { p_campanha_id: c.id });
  const andamento = (missoes || []).filter((m) => m.estado === "em_andamento");
  if (erroM) estado(boxMissoes, traduzirErro(erroM));
  else if (!andamento.length) estado(boxMissoes, "Nenhuma missão em andamento.");
  else boxMissoes.replaceChildren(el("ul", { class: "lista" }, ...andamento.map((m) =>
    el("li", {}, el("div", { class: "principal" }, el("strong", { texto: m.titulo }))))));

  // ---------- Participação
  const boxPart = document.getElementById("participacao");
  const caixa = el("p", { class: "mensagem-formulario", role: "alert", "aria-live": "polite" });
  if (mestre) {
    boxPart.replaceChildren(el("p", { class: "nota", texto: "Você é o mestre desta campanha. Para sair, primeiro transfira a função de mestre em Configurações." }));
  } else {
    const b = el("button", { type: "button", class: "botao botao-perigo", texto: "Sair da campanha" });
    b.addEventListener("click", () => window.app.sairDaCampanha(caixa));
    boxPart.replaceChildren(el("p", { texto: "Ao sair, seus personagens voltam à sua biblioteca pessoal e um aviso é publicado no mural." }), el("p", {}, b), caixa);
  }
})();

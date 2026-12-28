/* INÍCIO — próximas sessões, atividades recentes e avisos */
(async () => {
  const { el, traduzirErro, estado, dataParts, hora, hojeISO, dataRelativa, cartaoAviso, nomesDePerfis, mapaCampanhas, RAIZ } = window.app;
  await window.app.pronto;
  const eu = window.app.usuario && window.app.usuario.id;
  if (!eu) return;
  const modulo = (p, id) => `${RAIZ}paginas/campanhas/modulos/${p}.html?id=${encodeURIComponent(id)}`;
  const boxSessoes = document.getElementById("inicio-lista-sessoes");
  const boxAtiv = document.getElementById("inicio-lista-atividades");
  const boxAvisos = document.getElementById("inicio-lista-avisos");

  let campanhas;
  try { campanhas = await mapaCampanhas(); }
  catch (e) { [boxSessoes, boxAtiv, boxAvisos].forEach((b) => estado(b, traduzirErro(e))); return; }
  const ativas = Object.values(campanhas).filter((c) => c.status === "ativa");
  const semCampanhas = (b) => estado(b, "Você ainda não participa de nenhuma campanha. ",
    el("a", { href: RAIZ + "paginas/campanhas/index.html", texto: "Criar ou entrar em uma campanha" }), ".");
  if (!ativas.length) { [boxSessoes, boxAtiv, boxAvisos].forEach(semCampanhas); return; }
  const idsAtivos = new Set(ativas.map((c) => c.id));

  // ---------- próximas sessões
  {
    const { data, error } = await db.from("sessoes").select("id, campanha_id, titulo, data_sessao, horario")
      .eq("status", "agendada").gte("data_sessao", hojeISO()).order("data_sessao").order("horario").limit(30);
    if (error) estado(boxSessoes, traduzirErro(error));
    else {
      const proximas = data.filter((s) => idsAtivos.has(s.campanha_id)).slice(0, 5);
      if (!proximas.length) estado(boxSessoes, "Nenhuma sessão agendada.");
      else {
        const { data: pres } = await db.from("presencas").select("sessao_id, estado").eq("usuario_id", eu).in("sessao_id", proximas.map((s) => s.id));
        const porSessao = Object.fromEntries((pres || []).map((p) => [p.sessao_id, p.estado]));
        const SELOS = { confirmado: ["Confirmado", "badge-sucesso"], ausente: ["Ausente", "badge-perigo"], pendente: ["Pendente", "badge-alerta"] };
        boxSessoes.replaceChildren(el("ul", { class: "lista" }, ...proximas.map((s) => {
          const d = dataParts(s.data_sessao), selo = SELOS[porSessao[s.id]];
          return el("li", {},
            el("div", { class: "data-bloco", "aria-hidden": "true" }, el("strong", { texto: d.dia }), el("span", { texto: d.mes })),
            el("div", { class: "principal" },
              el("a", { href: modulo("objetivos", s.campanha_id) }, el("strong", { texto: s.titulo })),
              el("span", { class: "meta", texto: `${campanhas[s.campanha_id].nome} · ${hora(s.horario)}` })),
            selo ? el("span", { class: "badge " + selo[1], texto: selo[0] }) : null);
        })));
      }
    }
  }

  // ---------- atividades recentes
  {
    const { data, error } = await db.from("atividades").select("id, campanha_id, descricao, criado_em").order("criado_em", { ascending: false }).limit(20);
    if (error) estado(boxAtiv, traduzirErro(error));
    else {
      const recentes = data.filter((a) => idsAtivos.has(a.campanha_id)).slice(0, 8);
      if (!recentes.length) estado(boxAtiv, "Nenhuma atividade recente.");
      else boxAtiv.replaceChildren(el("ul", { class: "lista atividades" }, ...recentes.map((a) => el("li", {},
        el("div", { class: "principal" }, el("span", { texto: a.descricao }),
          el("span", { class: "meta" }, `${campanhas[a.campanha_id].nome} · `, el("time", { datetime: a.criado_em, texto: dataRelativa(a.criado_em) })))))));
    }
  }

  // ---------- avisos (com campanha e mestre responsável)
  {
    const { data, error } = await db.from("avisos").select("id, campanha_id, tipo, titulo, mensagem, criado_em").order("criado_em", { ascending: false }).limit(20);
    if (error) estado(boxAvisos, traduzirErro(error));
    else {
      const recentes = data.filter((a) => idsAtivos.has(a.campanha_id)).slice(0, 6);
      if (!recentes.length) estado(boxAvisos, "Nenhum aviso no momento.");
      else {
        const nomes = await nomesDePerfis(recentes.map((a) => campanhas[a.campanha_id].mestre_id));
        boxAvisos.replaceChildren(...recentes.map((a) => {
          const c = campanhas[a.campanha_id];
          return cartaoAviso(a, c.nome, nomes[c.mestre_id], c.mestre_id);
        }));
      }
    }
  }
})();

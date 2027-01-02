/* OBJETIVOS — sessões e missões juntas.
   Ordem da página:  Próximas sessões (cada uma com as suas missões abaixo)
                  →  Missões não correlacionadas
                  →  Criar missão e Criar sessão (mestre)
                  →  Histórico (sessões concluídas/canceladas, com as suas missões).
   Regras: uma missão pode ligar-se a várias sessões; sessão cancelada não aceita ligação. */
(async () => {
  const { el, traduzirErro, estado, confirmar, mensagem, hojeISO, dataParts, hora } = window.app;
  if (!(await window.app.campanhaPronta)) return;
  const c = window.app.campanha, eu = window.app.usuario.id, mestre = window.app.souMestre;
  const ativa = !window.app.somenteLeitura;
  const boxProx = document.getElementById("lista-proximas");
  const boxSoltas = document.getElementById("lista-nao-correlacionadas");
  const boxHist = document.getElementById("lista-historico");
  const caixa = document.getElementById("mensagem-objetivos");

  const ESTADOS = { nao_iniciada: ["Não iniciada", ""], em_andamento: ["Em andamento", "badge-primario"], concluida: ["Concluída", "badge-sucesso"], cancelada: ["Cancelada", "badge-perigo"] };
  const CLASSE = { em_andamento: "missao-andamento", concluida: "missao-concluida", cancelada: "missao-cancelada" };
  const VISIB = { disponivel: "Disponível", bloqueada: "Bloqueada", oculta: "Oculta" };

  let nomes = {};          // usuario_id -> nome (só o mestre usa)
  let sessoes = [], missoes = [];
  let edSessao = null, edMissao = null;
  let formSessao = null, formMissao = null, boxChecks = null;
  const obrigatorio = () => el("span", { class: "obrigatorio", "aria-hidden": "true", texto: " *" });
  const botao = (texto, cls, fn) => { const b = el("button", { type: "button", class: "botao botao-pequeno " + cls, texto }); b.addEventListener("click", fn); return b; };

  // ================================================================ CARREGAR
  async function carregar() {
    const [rs, rm] = await Promise.all([
      db.from("sessoes").select("id, titulo, data_sessao, horario, descricao, status").eq("campanha_id", c.id).order("data_sessao").order("horario"),
      db.rpc("listar_missoes", { p_campanha_id: c.id }),
    ]);
    if (rs.error || rm.error) {
      const t = traduzirErro(rs.error || rm.error);
      [boxProx, boxSoltas, boxHist].forEach((b) => estado(b, t));
      return;
    }
    sessoes = rs.data; missoes = rm.data;

    const agendadas = sessoes.filter((s) => s.status === "agendada");
    let presencas = [];
    if (agendadas.length) {
      let q = db.from("presencas").select("sessao_id, usuario_id, estado").eq("campanha_id", c.id);
      if (!mestre) q = q.eq("usuario_id", eu);
      presencas = (await q).data || [];
    }

    // ---- 1) próximas sessões, cada uma com as missões ligadas a ela
    if (!agendadas.length) estado(boxProx, "Nenhuma sessão agendada.");
    else boxProx.replaceChildren(...agendadas.map((s) => {
      const doSessao = presencas.filter((p) => p.sessao_id === s.id);
      const extras = [];
      if (!mestre && ativa) extras.push(window.app.controlePresenca(s.id, (doSessao[0] || {}).estado || "pendente"));
      if (mestre) extras.push(resumoPresencas(doSessao));
      if (mestre && ativa) extras.push(acoesSessao(s));
      const selo = s.data_sessao < hojeISO() ? el("span", { class: "badge badge-alerta", texto: "Data já passou" }) : null;
      return el("div", { class: "sessao-grupo" }, window.app.cartaoSessao(s, { selo, extras }), blocoMissoes(s.id));
    }));

    // ---- 2) missões não correlacionadas (sem nenhuma sessão)
    const soltas = missoes.filter((m) => m.sessao_ids.length === 0);
    if (!soltas.length) estado(boxSoltas, !missoes.length ? (mestre ? "Nenhuma missão criada ainda." : "Nenhuma missão por enquanto.") : (mestre ? "Todas as missões estão ligadas a alguma sessão." : "Nenhuma missão sem sessão por enquanto."));
    else boxSoltas.replaceChildren(el("ul", { class: "grade-cards" }, ...soltas.map((m) => el("li", {}, cartaoMissao(m)))));

    // ---- 4) histórico: sessões concluídas e canceladas, com as suas missões
    const historico = sessoes.filter((s) => s.status !== "agendada").reverse();
    if (!mestre && c.historico_publico === false) estado(boxHist, "O mestre mantém o histórico de sessões privado.");
    else if (!historico.length) estado(boxHist, "Nenhuma sessão no histórico ainda.");
    else boxHist.replaceChildren(el("ul", { class: "lista" }, ...historico.map((s) => {
      const d = dataParts(s.data_sessao);
      return el("li", {},
        el("div", { class: "principal" }, el("strong", { texto: s.titulo }), el("span", { class: "meta", texto: `${d.completa} · ${hora(s.horario)}` })),
        el("span", { class: "badge " + (s.status === "concluida" ? "badge-sucesso" : "badge-perigo"), texto: s.status === "concluida" ? "Concluída" : "Cancelada" }),
        mestre && ativa ? el("div", { class: "acoes" }, botao("Apagar", "botao-perigo", () => apagarSessao(s))) : null,
        blocoMissoes(s.id));
    })));

    if (mestre && ativa) atualizarChecks(edMissao ? new Set(edMissao.sessao_ids) : new Set());
  }

  // missões ligadas a uma sessão (aparecem abaixo dela)
  function blocoMissoes(sessaoId) {
    const lista = missoes.filter((m) => !m.bloqueada && m.sessao_ids.includes(sessaoId));
    if (!lista.length) return null;
    return el("div", { class: "missoes-da-sessao" },
      el("h4", { texto: lista.length === 1 ? "Missão desta sessão" : "Missões desta sessão" }),
      el("ul", { class: "grade-cards" }, ...lista.map((m) => el("li", {}, cartaoMissao(m)))));
  }

  function cartaoMissao(m) {
    if (m.bloqueada) {
      return el("article", { class: "card missao-card missao-bloqueada" },
        el("div", { class: "missao-topo" }, el("h3", { texto: "Missão bloqueada" }), el("span", { class: "badge", texto: "Bloqueada" })),
        el("p", { class: "bloqueio", texto: "Ainda não revelada pelo mestre." }));
    }
    const [rotulo, cls] = ESTADOS[m.estado];
    const extras = [];
    if (mestre) {
      extras.push(el("p", { class: "meta", texto: "Visibilidade: " + VISIB[m.visibilidade] }));
      if (ativa) extras.push(el("div", { class: "acoes" },
        botao("Editar", "botao-secundario", () => iniciarEdicaoMissao(m)),
        botao("Excluir", "botao-perigo", () => excluirMissao(m))));
    }
    return el("article", { class: "card missao-card " + (CLASSE[m.estado] || "") },
      el("div", { class: "missao-topo" }, el("h3", { texto: m.titulo }), el("span", { class: "badge " + cls, texto: rotulo })),
      m.descricao ? el("p", { class: "texto-quebra", texto: m.descricao }) : null, ...extras);
  }

  function resumoPresencas(lista) {
    const cont = (e) => lista.filter((p) => p.estado === e);
    const nomesDe = (arr) => (arr.length ? arr.flatMap((p, i) => [i ? ", " : "", window.app.nomeUsuario(p.usuario_id, nomes[p.usuario_id] || "—")]) : ["ninguém"]);
    return el("details", { class: "presencas-resumo" },
      el("summary", { texto: `Presenças: ${cont("confirmado").length} confirmada(s) · ${cont("ausente").length} ausente(s) · ${cont("pendente").length} pendente(s)` }),
      el("ul", {},
        el("li", {}, "Confirmados: ", ...nomesDe(cont("confirmado"))),
        el("li", {}, "Ausentes: ", ...nomesDe(cont("ausente"))),
        el("li", {}, "Pendentes: ", ...nomesDe(cont("pendente")))));
  }

  function acoesSessao(s) {
    return el("div", { class: "acoes" },
      botao("Editar", "botao-secundario", () => iniciarEdicaoSessao(s)),
      botao("Concluir sessão", "botao-secundario", () => concluir(s)),
      botao("Cancelar sessão", "botao-perigo", () => cancelar(s)));
  }

  // ================================================================ AÇÕES
  async function concluir(s) {
    if (!(await confirmar({ titulo: "Concluir esta sessão?", texto: "Ela irá para o histórico como concluída, junto com as missões ligadas a ela.", rotulo: "Concluir sessão", perigo: false }))) return;
    const { error } = await db.rpc("concluir_sessao", { p_sessao_id: s.id });
    if (error) return mensagem(caixa, traduzirErro(error), "erro");
    mensagem(caixa, "Sessão concluída e enviada ao histórico.", "sucesso"); carregar();
  }
  async function cancelar(s) {
    const n = missoes.filter((m) => m.sessao_ids.includes(s.id)).length;
    const aviso = n ? ` As ${n} missão(ões) ligada(s) a ela serão desligadas desta sessão; as que não tiverem outra sessão voltam para “Missões não correlacionadas”.` : "";
    if (!(await confirmar({ titulo: "Cancelar esta sessão?", texto: "Um aviso de cancelamento será publicado no mural da campanha. As confirmações de presença já registradas são mantidas." + aviso, rotulo: "Cancelar sessão" }))) return;
    const { error } = await db.rpc("cancelar_sessao", { p_sessao_id: s.id });
    if (error) return mensagem(caixa, traduzirErro(error), "erro");
    mensagem(caixa, "Sessão cancelada e aviso publicado.", "sucesso"); carregar();
  }
  async function apagarSessao(s) {
    const soltas = missoes.filter((m) => m.sessao_ids.length === 1 && m.sessao_ids[0] === s.id).length;
    const outras = missoes.filter((m) => m.sessao_ids.includes(s.id)).length - soltas;
    let aviso = "";
    if (soltas) aviso += ` ${soltas} missão(ões) ligada(s) só a ela voltam para “Missões não correlacionadas”.`;
    if (outras) aviso += ` ${outras} missão(ões) perdem apenas a ligação com esta sessão.`;
    const ok = await confirmar({ titulo: "Apagar esta sessão do histórico?", texto: `“${s.titulo}” e as presenças dela serão apagadas.${aviso} Esta ação não pode ser desfeita.`, rotulo: "Apagar sessão" });
    if (!ok) return;
    const { error } = await db.rpc("excluir_sessao", { p_sessao_id: s.id });
    if (error) return mensagem(caixa, traduzirErro(error), "erro");
    mensagem(caixa, "Sessão apagada do histórico.", "sucesso"); carregar();
  }

  async function excluirMissao(m) {
    if (!(await confirmar({ titulo: "Excluir esta missão?", texto: `“${m.titulo}” será removida da campanha, de todas as sessões em que aparece. Esta ação não pode ser desfeita.`, rotulo: "Excluir missão" }))) return;
    const { data, error } = await db.from("missoes").delete().eq("id", m.id).select("id");
    if (error) return mensagem(caixa, traduzirErro(error), "erro");
    if (!data.length) return mensagem(caixa, "Não foi possível excluir a missão.", "erro");
    mensagem(caixa, "Missão excluída.", "sucesso"); carregar();
  }

  // ================================================================ FORMULÁRIOS (mestre)
  function atualizarChecks(selecionadas) {
    if (!boxChecks) return;
    const disponiveis = sessoes.filter((s) => s.status !== "cancelada"); // cancelada não aceita ligação
    if (!disponiveis.length) {
      boxChecks.replaceChildren(el("p", { class: "meta", texto: "Nenhuma sessão disponível ainda. A missão ficará em “não correlacionadas”." }));
      return;
    }
    boxChecks.replaceChildren(...disponiveis.map((s) => el("div", { class: "opcao-check" },
      el("input", { type: "checkbox", id: "ms-" + s.id, name: "sessoes", value: s.id, checked: selecionadas.has(s.id) }),
      el("label", { for: "ms-" + s.id, texto: `${s.titulo} · ${dataParts(s.data_sessao).completa}${s.status === "concluida" ? " (concluída)" : ""}` }))));
  }

  function montarFormularioMissao() {
    const sel = (id, rotulo, ops, ajuda) => el("div", { class: "campo" },
      el("label", { for: id, texto: rotulo }),
      el("select", { id, name: id, "aria-describedby": ajuda ? id + "-ajuda" : false }, ...ops.map(([v, t]) => el("option", { value: v, texto: t }))),
      ajuda ? el("small", { id: id + "-ajuda", texto: ajuda }) : null);
    const msg = el("p", { class: "mensagem-formulario", role: "alert", "aria-live": "polite" });
    const titulo = el("h2", { id: "form-missao-titulo", texto: "Criar missão" });
    const enviar = el("button", { type: "submit", class: "botao", texto: "Criar missão" });
    const cancelarEd = el("button", { type: "button", class: "botao botao-secundario", texto: "Cancelar edição", hidden: true });
    boxChecks = el("div", { class: "opcoes-check" });
    formMissao = el("form", { class: "formulario", id: "form-missao" },
      el("div", { class: "campo" }, el("label", { for: "missao-titulo" }, "Título", obrigatorio()), el("input", { type: "text", id: "missao-titulo", name: "missao-titulo", required: true, maxlength: "150" })),
      el("div", { class: "campo" }, el("label", { for: "missao-descricao", texto: "Descrição" }), el("textarea", { id: "missao-descricao", name: "missao-descricao", rows: "3" })),
      el("div", { class: "linha-campos" },
        sel("missao-estado", "Estado", [["nao_iniciada", "Não iniciada"], ["em_andamento", "Em andamento"], ["concluida", "Concluída"], ["cancelada", "Cancelada"]]),
        sel("missao-visibilidade", "Visibilidade", [["oculta", "Oculta (invisível aos jogadores)"], ["bloqueada", "Bloqueada (aparece como conteúdo bloqueado)"], ["disponivel", "Disponível aos jogadores"]],
          "Jogadores só veem o conteúdo das missões disponíveis.")),
      el("fieldset", { class: "campo" },
        el("legend", { texto: "Sessões ligadas (opcional)" }), boxChecks,
        el("small", { texto: "Marque uma ou mais sessões. Sem nenhuma marcada, a missão fica em “não correlacionadas”. Sessões canceladas não aparecem." })),
      msg, el("div", { class: "acoes-formulario" }, enviar, cancelarEd));

    function limpar() {
      formMissao.reset(); edMissao = null; titulo.textContent = "Criar missão"; enviar.textContent = "Criar missão"; cancelarEd.hidden = true;
      atualizarChecks(new Set());
    }
    cancelarEd.addEventListener("click", () => { limpar(); mensagem(msg, "", ""); });
    Object.assign(formMissao, { limpar, titulo, enviar, cancelarEd, msg });

    formMissao.addEventListener("submit", async (e) => {
      e.preventDefault();
      const v = {
        titulo: formMissao["missao-titulo"].value.trim(), descricao: formMissao["missao-descricao"].value.trim() || null,
        estado: formMissao["missao-estado"].value, visibilidade: formMissao["missao-visibilidade"].value,
      };
      if (!v.titulo) return mensagem(msg, "Informe o título da missão.", "erro");
      const ids = [...formMissao.querySelectorAll("input[name=sessoes]:checked")].map((i) => i.value);
      enviar.disabled = true;
      const r = edMissao
        ? await db.from("missoes").update(v).eq("id", edMissao.id).select("id")
        : await db.from("missoes").insert({ ...v, campanha_id: c.id }).select("id");
      if (r.error) { enviar.disabled = false; return mensagem(msg, traduzirErro(r.error), "erro"); }
      if (!r.data || !r.data.length) { enviar.disabled = false; return mensagem(msg, "Não foi possível salvar a missão.", "erro"); }
      const lig = await db.rpc("definir_sessoes_da_missao", { p_missao_id: r.data[0].id, p_sessao_ids: ids });
      enviar.disabled = false;
      const editou = !!edMissao;
      if (lig.error) {
        limpar(); carregar();
        return mensagem(msg, "Missão salva, mas não foi possível ligá-la às sessões: " + traduzirErro(lig.error), "erro");
      }
      limpar(); mensagem(msg, editou ? "Missão atualizada." : "Missão criada.", "sucesso"); carregar();
    });
    return el("section", { class: "secao somente-mestre", id: "sec-criar-missao", "aria-labelledby": "form-missao-titulo" },
      el("header", {}, titulo, el("span", { class: "badge", texto: "Somente mestre" })), formMissao);
  }

  function montarFormularioSessao() {
    const campo = (id, rotulo, tipo, obrig) => el("div", { class: "campo" },
      el("label", { for: id }, rotulo, obrig ? obrigatorio() : null), el("input", { type: tipo, id, name: id, required: obrig }));
    const msg = el("p", { class: "mensagem-formulario", role: "alert", "aria-live": "polite" });
    const titulo = el("h2", { id: "form-sessao-titulo", texto: "Criar sessão" });
    const cancelarEd = el("button", { type: "button", class: "botao botao-secundario", texto: "Cancelar edição", hidden: true });
    const enviar = el("button", { type: "submit", class: "botao", texto: "Agendar sessão" });
    formSessao = el("form", { class: "formulario", id: "form-sessao" },
      campo("sessao-titulo", "Título", "text", true),
      el("div", { class: "linha-campos" }, campo("sessao-data", "Data", "date", true), campo("sessao-hora", "Horário", "time", true)),
      el("div", { class: "campo" }, el("label", { for: "sessao-descricao", texto: "Descrição (opcional)" }), el("textarea", { id: "sessao-descricao", name: "sessao-descricao", rows: "3" })),
      msg, el("div", { class: "acoes-formulario" }, enviar, cancelarEd));
    function limpar() { formSessao.reset(); edSessao = null; titulo.textContent = "Criar sessão"; enviar.textContent = "Agendar sessão"; cancelarEd.hidden = true; }
    cancelarEd.addEventListener("click", () => { limpar(); mensagem(msg, "", ""); });
    Object.assign(formSessao, { titulo, enviar, cancelarEd });

    formSessao.addEventListener("submit", async (e) => {
      e.preventDefault();
      const v = {
        titulo: formSessao["sessao-titulo"].value.trim(), data_sessao: formSessao["sessao-data"].value,
        horario: formSessao["sessao-hora"].value, descricao: formSessao["sessao-descricao"].value.trim() || null,
      };
      if (!v.titulo) return mensagem(msg, "Informe o título da sessão.", "erro");
      enviar.disabled = true;
      const r = edSessao
        ? await db.from("sessoes").update(v).eq("id", edSessao.id).select("id")
        : await db.from("sessoes").insert({ ...v, campanha_id: c.id }).select("id");
      enviar.disabled = false;
      if (r.error) return mensagem(msg, traduzirErro(r.error), "erro");
      if (!r.data || !r.data.length) return mensagem(msg, "Não foi possível salvar a sessão.", "erro");
      const editou = !!edSessao; limpar();
      mensagem(msg, editou ? "Sessão atualizada." : "Sessão agendada.", "sucesso"); carregar();
    });
    return el("section", { class: "secao somente-mestre", id: "sec-criar-sessao", "aria-labelledby": "form-sessao-titulo" },
      el("header", {}, titulo, el("span", { class: "badge", texto: "Somente mestre" })), formSessao);
  }

  function iniciarEdicaoSessao(s) {
    edSessao = s;
    formSessao["sessao-titulo"].value = s.titulo; formSessao["sessao-data"].value = s.data_sessao;
    formSessao["sessao-hora"].value = String(s.horario).slice(0, 5); formSessao["sessao-descricao"].value = s.descricao || "";
    formSessao.titulo.textContent = "Editar sessão"; formSessao.enviar.textContent = "Salvar alterações"; formSessao.cancelarEd.hidden = false;
    formSessao.scrollIntoView({ behavior: "smooth", block: "center" }); formSessao["sessao-titulo"].focus();
  }
  function iniciarEdicaoMissao(m) {
    edMissao = m;
    formMissao["missao-titulo"].value = m.titulo; formMissao["missao-descricao"].value = m.descricao || "";
    formMissao["missao-estado"].value = m.estado; formMissao["missao-visibilidade"].value = m.visibilidade;
    atualizarChecks(new Set(m.sessao_ids));
    formMissao.titulo.textContent = "Editar missão"; formMissao.enviar.textContent = "Salvar alterações"; formMissao.cancelarEd.hidden = false;
    formMissao.scrollIntoView({ behavior: "smooth", block: "center" }); formMissao["missao-titulo"].focus();
  }

  // ================================================================ INÍCIO
  if (mestre) {
    const { data } = await db.rpc("participantes_da_campanha", { p_campanha_id: c.id });
    (data || []).forEach((p) => (nomes[p.usuario_id] = p.nome_exibicao));
    if (ativa) document.getElementById("area-mestre").replaceChildren(montarFormularioMissao(), montarFormularioSessao());
  }
  if (mestre && c.historico_publico === false) {
    document.getElementById("sec-historico-titulo")?.append(" ", el("span", { class: "badge badge-alerta", texto: "Privado: só você vê" }));
  }
  carregar();
})();

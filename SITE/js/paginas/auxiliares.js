/* AUXILIARES — funções extras da campanha. Hoje: o CHAT (único por campanha).
   O mestre liga o chat e escolhe o modo:
     • "Chat de personagens": jogadores falam como seus personagens; o mestre como "Mestre" ou um NPC;
     • "Chat CRIS": jogadores enviam mensagens à organização; o mestre responde como um agente (NPC) ou como "CRIS".
   Todos os integrantes leem todas as mensagens. "Confidencial/Pública" é só um rótulo de RP.
   A identidade de quem fala é validada no banco (função enviar_mensagem_chat), não aqui. */
(async () => {
  const { el, traduzirErro, estado, confirmar, mensagem, urlsAssinadas, dataRelativa, RAIZ } = window.app;
  if (!(await window.app.campanhaPronta)) return;
  const c = window.app.campanha, eu = window.app.usuario.id, mestre = window.app.souMestre;
  const ativa = !window.app.somenteLeitura;
  const areaFuncoes = document.getElementById("area-funcoes");
  const areaChat = document.getElementById("area-chat");
  const caixa = document.getElementById("mensagem-auxiliares");
  const COLUNAS = "id, autor_id, tipo_remetente, remetente_nome, remetente_imagem, remetente_bucket, confidencial, texto, criada_em";
  const MODOS = {
    personagens: { titulo: "Chat de personagens", descricao: "Os jogadores falam como os seus personagens. O mestre fala como “Mestre” ou como um NPC cadastrado." },
    cris: { titulo: "Chat CRIS", descricao: "Canal com a organização CRIS: os jogadores enviam as suas mensagens e o mestre responde com a identidade de um agente (um NPC cadastrado) ou como o próprio CRIS." },
  };

  if (c.chat_modo === undefined) {
    return estado(areaChat, "Este recurso ainda não está disponível: o administrador precisa executar a migração v8 no Supabase.");
  }

  let parar = () => {};   // encerra a atualização do chat atual

  // ============================================================ PAINEL DO MESTRE
  function montarFuncoes() {
    if (!mestre || !ativa) { areaFuncoes.replaceChildren(); return; }
    const cartao = (modo) => {
      const ligado = c.chat_modo === modo;
      const b = el("button", { type: "button", class: "botao botao-pequeno " + (ligado ? "botao-perigo" : ""), texto: ligado ? "Desativar" : "Ativar" });
      b.addEventListener("click", () => (ligado ? desativar() : ativar(modo)));
      return el("li", {}, el("article", { class: "card" },
        el("div", { class: "missao-topo" }, el("h3", { texto: MODOS[modo].titulo }), ligado ? el("span", { class: "badge badge-sucesso", texto: "Ativo" }) : null),
        el("p", { texto: MODOS[modo].descricao }), el("div", { class: "acoes" }, b)));
    };
    areaFuncoes.replaceChildren(el("section", { class: "secao somente-mestre", "aria-labelledby": "funcoes-titulo" },
      el("header", {}, el("h2", { id: "funcoes-titulo", texto: "Funções auxiliares" }), el("span", { class: "badge", texto: "Somente mestre" })),
      el("p", { class: "secao-descricao", texto: "Ao ativar, o chat aparece para todos os integrantes. Há um único chat por campanha; trocar de modo mantém as mensagens guardadas." }),
      el("ul", { class: "grade-cards" }, cartao("personagens"), cartao("cris"))));
  }

  async function ativar(modo) {
    if (c.chat_modo && c.chat_modo !== modo) {
      const ok = await confirmar({ titulo: `Trocar para ${MODOS[modo].titulo}?`, texto: "O chat atual será substituído para todos. As mensagens já enviadas continuam guardadas.", rotulo: "Trocar", perigo: false });
      if (!ok) return;
    }
    const { error } = await db.rpc("definir_chat", { p_campanha_id: c.id, p_modo: modo });
    if (error) return mensagem(caixa, traduzirErro(error), "erro");
    c.chat_modo = modo;
    mensagem(caixa, `${MODOS[modo].titulo} ativado para todos os integrantes.`, "sucesso");
    desenhar();
  }
  async function desativar() {
    const ok = await confirmar({ titulo: "Desativar o chat?", texto: "O chat deixa de aparecer para os jogadores. As mensagens ficam guardadas e voltam se você ativá-lo de novo.", rotulo: "Desativar" });
    if (!ok) return;
    const { error } = await db.rpc("definir_chat", { p_campanha_id: c.id, p_modo: null });
    if (error) return mensagem(caixa, traduzirErro(error), "erro");
    c.chat_modo = null;
    mensagem(caixa, "Chat desativado.", "sucesso");
    desenhar();
  }

  // ================================================================== O CHAT
  function montarChat() {
    parar();
    const modo = c.chat_modo, M = MODOS[modo];
    const vistos = new Set(), urls = {};
    let ultima = null, canal = null, timer = null, noFim = true;

    const lista = el("ol", { class: "chat-mensagens", role: "log", "aria-live": "polite", "aria-label": M.titulo, tabindex: "0" });
    const vazio = el("p", { class: "estado-vazio", texto: "Nenhuma mensagem ainda." });
    lista.addEventListener("scroll", () => { noFim = lista.scrollHeight - lista.scrollTop - lista.clientHeight < 80; });
    const compositor = el("div", { class: "chat-compositor" });

    areaChat.replaceChildren(el("section", { class: "secao chat", "aria-labelledby": "chat-titulo" },
      el("h2", { id: "chat-titulo", texto: M.titulo }), el("p", { class: "secao-descricao", texto: M.descricao }),
      vazio, lista, compositor));

    function quando(ts) {
      const d = new Date(ts), hh = d.toLocaleTimeString("pt-BR", { hour: "2-digit", minute: "2-digit" });
      return (d.toDateString() === new Date().toDateString() ? "" : dataRelativa(ts) + " · ") + hh;
    }

    async function carregarImagens(msgs) {
      const porBucket = {};
      msgs.forEach((m) => { if (m.remetente_imagem && !urls[m.remetente_bucket + "|" + m.remetente_imagem]) (porBucket[m.remetente_bucket] ||= []).push(m.remetente_imagem); });
      for (const [bucket, caminhos] of Object.entries(porBucket)) {
        const mapa = await urlsAssinadas(bucket, caminhos);
        for (const [caminho, u] of Object.entries(mapa)) urls[bucket + "|" + caminho] = u;
      }
    }

    function balao(m) {
      const minha = m.autor_id === eu, doMestre = m.tipo_remetente !== "personagem";
      const url = urls[m.remetente_bucket + "|" + m.remetente_imagem];
      const inicial = (m.remetente_nome || "?")[0].toUpperCase();
      const avatar = el("span", { class: "chat-avatar", "aria-hidden": "true" }, url ? el("img", { src: url, alt: "" }) : inicial);
      const img = avatar.querySelector("img");
      if (img) img.addEventListener("error", () => avatar.replaceChildren(inicial));
      const selos = [];
      if (m.tipo_remetente === "personagem") selos.push(el("span", { class: "badge " + (m.confidencial ? "badge-alerta" : ""), texto: m.confidencial ? "Confidencial" : "Pública" }));
      if (m.tipo_remetente === "mestre") selos.push(el("span", { class: "badge badge-alerta", texto: "Mestre" }));
      if (m.tipo_remetente === "cris") selos.push(el("span", { class: "badge badge-primario", texto: "CRIS" }));
      if (m.tipo_remetente === "npc") selos.push(el("span", { class: "badge badge-primario", texto: modo === "cris" ? "Agente" : "NPC" }));
      // só o mestre apaga mensagens (de jogadores e dele), em qualquer modo do chat
      let apagar = null;
      if (mestre && ativa) {
        apagar = el("button", { type: "button", class: "chat-apagar", "aria-label": `Apagar a mensagem de ${m.remetente_nome}`, texto: "Apagar" });
        apagar.addEventListener("click", () => apagarMensagem(m));
      }
      return el("li", { class: "chat-msg" + (minha ? " chat-msg-minha" : "") + (doMestre ? " chat-msg-mestre" : ""), "data-id": m.id },
        avatar,
        el("div", { class: "chat-balao" },
          el("p", { class: "chat-topo" }, el("strong", { texto: m.remetente_nome }), ...selos, el("time", { datetime: m.criada_em, texto: quando(m.criada_em) }), apagar),
          el("p", { class: "chat-texto texto-quebra", texto: m.texto })));
    }

    async function adicionar(novas, forcarFim = false) {
      const fila = novas.filter((m) => !vistos.has(m.id)).sort((a, b) => (a.criada_em < b.criada_em ? -1 : 1));
      if (!fila.length) return;
      await carregarImagens(fila);
      fila.forEach((m) => { vistos.add(m.id); lista.append(balao(m)); ultima = m.criada_em > (ultima || "") ? m.criada_em : ultima; });
      vazio.hidden = true;
      if (noFim || forcarFim) lista.scrollTop = lista.scrollHeight;
    }

    function remover(id) {
      if (!id) return;
      lista.querySelector(`[data-id="${id}"]`)?.remove();
      vistos.delete(id);
      if (!lista.querySelector(".chat-msg")) vazio.hidden = false;
    }

    async function apagarMensagem(m) {
      const ok = await confirmar({ titulo: "Apagar esta mensagem?", texto: `A mensagem de ${m.remetente_nome} será apagada para todos. Esta ação não pode ser desfeita.`, rotulo: "Apagar mensagem" });
      if (!ok) return;
      const { error } = await db.rpc("excluir_mensagem_chat", { p_mensagem_id: m.id });
      if (error) return mensagem(caixa, traduzirErro(error), "erro");
      remover(m.id);
    }

    // rede de segurança (sem Realtime): se existem menos mensagens do que as exibidas, alguém apagou — poda a lista
    if (mestre && ativa) {
      const tudo = el("button", { type: "button", class: "botao botao-pequeno botao-perigo", texto: "Apagar Tudo" });
      tudo.addEventListener("click", async () => {
        if (!(await confirmar({ titulo: "Apagar todas as mensagens?", texto: "O chat inteiro será apagado para todos. Não dá para desfazer.", rotulo: "Apagar Tudo" }))) return;
        const { error } = await db.from("chat_mensagens").delete().eq("campanha_id", c.id);
        if (error) return mensagem(caixa, traduzirErro(error), "erro");
        desenhar();
      });
      lista.before(tudo);
    }

    async function podar() {
      const { count, error } = await db.from("chat_mensagens").select("id", { count: "exact", head: true }).eq("campanha_id", c.id);
      if (error || count == null || count >= vistos.size) return;
      const { data } = await db.from("chat_mensagens").select("id").eq("campanha_id", c.id).order("criada_em", { ascending: false }).limit(200);
      const existentes = new Set((data || []).map((x) => x.id));
      [...vistos].filter((id) => !existentes.has(id)).forEach(remover);
    }

    async function buscarNovas() {
      let q = db.from("chat_mensagens").select(COLUNAS).eq("campanha_id", c.id).order("criada_em", { ascending: true }).limit(200);
      if (ultima) q = q.gte("criada_em", ultima);
      const { data, error } = await q;
      if (!error && data) await adicionar(data);
    }

    async function verificarModo() {
      const { data } = await db.from("campanhas").select("chat_modo").eq("id", c.id).maybeSingle();
      if (data && data.chat_modo !== c.chat_modo) { c.chat_modo = data.chat_modo; desenhar(); }
    }

    // ---- primeira carga: últimas 200 mensagens
    (async () => {
      const { data, error } = await db.from("chat_mensagens").select(COLUNAS).eq("campanha_id", c.id).order("criada_em", { ascending: false }).limit(200);
      if (error) return estado(lista, traduzirErro(error));
      vazio.hidden = data.length > 0;
      await adicionar(data, true);
    })();

    // ---- atualização: instantânea (Realtime) + conferência periódica (rede de segurança)
    try {
      canal = db.channel("chat-" + c.id).on("postgres_changes",
        { event: "INSERT", schema: "public", table: "chat_mensagens", filter: "campanha_id=eq." + c.id },
        (p) => adicionar([p.new]))
        .on("postgres_changes", { event: "DELETE", schema: "public", table: "chat_mensagens" }, (p) => remover(p.old && p.old.id))
        .subscribe();
    } catch (_) { /* sem Realtime: a conferência periódica cobre */ }
    const passo = window.__intervaloChat || 7000;
    timer = setInterval(() => { if (!document.hidden) { buscarNovas().then(podar); verificarModo(); } }, passo);
    const aoVoltar = () => { if (!document.hidden) buscarNovas(); };
    document.addEventListener("visibilitychange", aoVoltar);
    parar = () => { clearInterval(timer); document.removeEventListener("visibilitychange", aoVoltar); if (canal) db.removeChannel(canal); parar = () => {}; };

    // ---- compositor
    if (!ativa) { compositor.replaceChildren(el("p", { class: "nota", texto: "Campanha arquivada: o chat está somente para consulta." })); return; }
    montarCompositor();

    async function montarCompositor() {
      let opcoes = [];
      if (mestre) {
        const { data: npcs } = await db.from("npcs").select("id, nome").eq("campanha_id", c.id).neq("tipo", "monstro").order("nome");
        opcoes = [["", modo === "cris" ? "CRIS (a organização)" : "Mestre (narrador)"],
          ...(npcs || []).map((n) => ["npc:" + n.id, n.nome + (modo === "cris" ? " (agente)" : " (NPC)")])];
      } else {
        const { data } = await db.rpc("personagens_da_campanha", { p_campanha_id: c.id });
        opcoes = (data || []).filter((p) => p.proprietario_id === eu).map((p) => ["pers:" + p.personagem_id, p.nome]);
        if (!opcoes.length) {
          compositor.replaceChildren(el("p", { class: "nota" }, "Para falar no chat você precisa de um personagem seu nesta campanha. ",
            el("a", { href: RAIZ + "paginas/campanhas/modulos/integrantes.html?id=" + encodeURIComponent(c.id), texto: "Vincule um personagem em Integrantes" }), "."));
          return;
        }
      }
      const chave = "chat-como-" + c.id, salvo = sessionStorage.getItem(chave);
      const como = el("select", { id: "chat-como", name: "chat-como" }, ...opcoes.map(([v, t]) => el("option", { value: v, texto: t })));
      if (salvo && opcoes.some(([v]) => v === salvo)) como.value = salvo;
      como.addEventListener("change", () => sessionStorage.setItem(chave, como.value));
      const conf = el("input", { type: "checkbox", id: "chat-confidencial", name: "chat-confidencial" });
      const texto = el("textarea", { id: "chat-texto", name: "chat-texto", rows: "3", maxlength: "2000", required: true, "aria-label": "Mensagem", placeholder: "Escreva a sua mensagem…" });
      const msg = el("p", { class: "mensagem-formulario", role: "alert", "aria-live": "polite" });
      const enviar = el("button", { type: "submit", class: "botao", texto: "Enviar" });
      const form = el("form", { class: "formulario", id: "form-chat" },
        el("div", { class: "campo" }, el("label", { for: "chat-como", texto: "Falar como" }), como),
        texto,
        !mestre ? el("div", { class: "opcao-check" }, conf, el("label", { for: "chat-confidencial", texto: "Confidencial" }),
          el("small", { texto: "Rótulo de RP: a mensagem continua visível a todos." })) : null,
        msg, el("div", { class: "acoes-formulario" }, enviar));
      texto.addEventListener("keydown", (e) => { if ((e.ctrlKey || e.metaKey) && e.key === "Enter") form.requestSubmit(); });
      form.addEventListener("submit", async (e) => {
        e.preventDefault();
        const t = texto.value.trim();
        if (!t) return mensagem(msg, "Escreva uma mensagem.", "erro");
        const [tipo, id] = como.value.split(":");
        enviar.disabled = true;
        const { error } = await db.rpc("enviar_mensagem_chat", {
          p_campanha_id: c.id, p_texto: t,
          p_personagem_id: tipo === "pers" ? id : null, p_npc_id: tipo === "npc" ? id : null,
          p_confidencial: !mestre && conf.checked,
        });
        enviar.disabled = false;
        if (error) return mensagem(msg, traduzirErro(error), "erro");
        texto.value = ""; mensagem(msg, "", ""); texto.focus();
        await buscarNovas(); lista.scrollTop = lista.scrollHeight;
      });
      compositor.replaceChildren(form);
    }
  }

  // ================================================================== PÁGINA
  function desenhar() {
    montarFuncoes();
    if (c.chat_modo) montarChat();
    else {
      parar();
      // chat desligado: vigia a ativação para o chat aparecer sozinho quando o mestre ligar
      const vigia = setInterval(async () => {
        if (document.hidden) return;
        const { data } = await db.from("campanhas").select("chat_modo").eq("id", c.id).maybeSingle();
        if (data && data.chat_modo) { c.chat_modo = data.chat_modo; desenhar(); }
      }, window.__intervaloChat || 7000);
      parar = () => { clearInterval(vigia); parar = () => {}; };
      areaChat.replaceChildren(el("p", { class: "estado-vazio", role: "status",
        texto: mestre ? "Nenhuma função auxiliar ativa. Ative uma acima para que ela apareça para todos." : "O mestre ainda não ativou nenhuma função auxiliar." }));
    }
  }
  window.addEventListener("pagehide", () => parar());
  desenhar();
})();

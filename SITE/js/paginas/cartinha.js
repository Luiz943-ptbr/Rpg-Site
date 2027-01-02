/* CARTINHA (?id=...) — leitura, respostas do mestre (4 tipos), discussão e encerramento. */
(async () => {
  const { el, traduzirErro, estado, confirmar, mensagem, dataParts, hora, dataRelativa, RAIZ } = window.app;
  const { rotuloTipo } = window.app.cartinhas;
  await window.app.pronto;
  const eu = window.app.usuario && window.app.usuario.id;
  if (!eu) return;
  const corpo = document.getElementById("pagina-corpo");
  const lista = RAIZ + "paginas/cartinhas/index.html";
  const id = new URLSearchParams(location.search).get("id");
  const voltar = el("a", { href: lista, texto: "Voltar para Cartinhas" });
  if (!id || !/^[0-9a-f-]{36}$/i.test(id)) return estado(corpo, "Cartinha não informada. ", voltar);

  const COLUNAS = "id, campanha_id, remetente_id, tipo, assunto, texto, status, decisao, resposta, respondida_em, criada_em, atualizada_em";
  let ultimaAssinatura = null, parou = false;

  async function buscar() {
    const { data: k, error } = await db.from("cartinhas").select(COLUNAS).eq("id", id).maybeSingle();
    if (error) return { erro: error };
    if (!k) return { k: null };
    const [{ data: camp }, { data: msgs }, { data: rem }] = await Promise.all([
      db.from("campanhas").select("id, nome, status, mestre_id").eq("id", k.campanha_id).maybeSingle(),
      db.from("cartinha_mensagens").select("id, papel, autor_id, texto, criada_em").eq("cartinha_id", id).order("criada_em"),
      db.from("perfis").select("id, nome_exibicao").eq("id", k.remetente_id).maybeSingle(),
    ]);
    return { k, camp, msgs: msgs || [], remetente: rem };
  }

  function encerrado() {
    parou = true;
    estado(corpo, "Esta cartinha foi encerrada e apagada (ou você não tem acesso a ela). ", voltar);
  }

  function desenhar(dados) {
    const { k, camp, msgs, remetente } = dados;
    const souMestre = camp && camp.mestre_id === eu;
    const ativa = camp && camp.status === "ativa";
    const rascunho = { resp: document.getElementById("resp-texto")?.value, disc: document.getElementById("disc-texto")?.value };
    const nomeRem = (remetente && remetente.nome_exibicao) || "—";
    const [estadoRotulo, estadoCls] = k.status === "enviada" ? ["Aguardando resposta", ""] : k.status === "em_discussao" ? ["Em discussão", "badge-primario"] : ["Respondida", "badge-sucesso"];

    document.querySelector("h1").textContent = k.assunto;
    document.title = `${k.assunto} | Site RPG`;
    document.querySelector(".sobretitulo")?.replaceChildren(camp ? camp.nome : "Cartinha");
    const partes = [];

    // ---- cabeçalho + texto original
    partes.push(el("article", { class: "card cartinha-original" },
      el("p", { class: "cartinha-meta" }, el("span", { class: "badge", texto: rotuloTipo(k.tipo) }), el("span", { class: "badge " + estadoCls, texto: estadoRotulo }),
        el("span", { class: "meta" }, "de ", window.app.nomeUsuario(k.remetente_id, nomeRem), ` · ${dataParts(k.criada_em).completa}`)),
      el("p", { class: "texto-quebra", texto: k.texto })));

    // ---- decisão final
    if (k.status === "respondida") {
      const R = { aceita: ["Aceita", "badge-sucesso", "O mestre aceitou, sem pontos a tratar."],
                  aceita_com_ressalvas: ["Aceita com ressalvas", "badge-alerta", "O mestre aceitou com ressalvas e respondeu com a versão dele:"],
                  nao_aceita: ["Não aceita", "badge-perigo", "O mestre não aceitou. Não há retorno para esta cartinha."] }[k.decisao];
      partes.push(el("section", { class: "secao", "aria-labelledby": "resp-final" },
        el("h2", { id: "resp-final", texto: "Resposta do mestre" }),
        el("article", { class: "card" }, el("p", {}, el("span", { class: "badge " + R[1], texto: R[0] })), el("p", { texto: R[2] }),
          k.resposta ? el("p", { class: "texto-quebra cartinha-resposta", texto: k.resposta }) : null)));
    }

    // ---- resposta do mestre (4 opções)
    if (k.status === "enviada" && souMestre && ativa) partes.push(formResposta(k, rascunho.resp));
    if (k.status === "enviada" && !souMestre) partes.push(el("p", { class: "nota", texto: "O mestre ainda não respondeu. Você será avisado aqui quando houver resposta." }));

    // ---- discussão
    if (k.status === "em_discussao") partes.push(discussao(k, msgs, souMestre, ativa, rascunho.disc));

    // ---- encerrar (apaga para os dois)
    if (ativa) {
      const cx = el("p", { class: "mensagem-formulario", role: "alert", "aria-live": "polite" });
      const b = el("button", { type: "button", class: "botao botao-perigo", texto: k.status === "respondida" ? (souMestre ? "Encerrar cartinha" : "Ciente — encerrar cartinha") : (souMestre ? "Encerrar cartinha" : "Retirar cartinha") });
      b.addEventListener("click", async () => {
        const ok = await confirmar({ titulo: "Encerrar esta cartinha?", texto: "Ela será apagada para você e para " + (souMestre ? "o jogador" : "o mestre") + ", junto com a discussão. Esta ação não pode ser desfeita.", rotulo: "Encerrar e apagar" });
        if (!ok) return;
        const { error } = await db.rpc("encerrar_cartinha", { p_cartinha_id: k.id });
        if (error) return mensagem(cx, traduzirErro(error), "erro");
        parou = true; location.href = lista + "?encerrada=1";
      });
      partes.push(el("div", { class: "cartinha-encerrar" }, el("p", { class: "meta", texto: "Qualquer um dos dois pode encerrar a cartinha. Cartinhas encerradas são apagadas do sistema." }), b, cx));
    } else partes.push(el("p", { class: "nota nota-alerta", texto: "Campanha arquivada: a cartinha está somente para consulta." }));

    corpo.replaceChildren(el("p", {}, voltar), ...partes);
  }

  // ------------------------------------------------ formulário de resposta do mestre
  function formResposta(k, rascunho) {
    const OPCOES = [
      ["aceita", "Aceita", "Aceitação direta, sem pontos a tratar."],
      ["aceita_com_ressalvas", "Aceita com ressalvas", "Responda com uma versão do seu agrado (balanceada)."],
      ["nao_aceita", "Não aceita", "Sem retorno: o jogador só poderá ler e encerrar."],
      ["discussao", "Abrir discussão", "Você e o jogador trocam mensagens até um dos dois encerrar a cartinha."],
    ];
    const msg = el("p", { class: "mensagem-formulario", role: "alert", "aria-live": "polite" });
    const rotuloTexto = el("label", { for: "resp-texto", texto: "Observação (opcional)" });
    const texto = el("textarea", { id: "resp-texto", name: "resp-texto", rows: "5", maxlength: "4000" });
    if (rascunho) texto.value = rascunho;
    const enviar = el("button", { type: "submit", class: "botao", texto: "Enviar resposta" });
    const radios = OPCOES.map(([v, t, d]) => el("div", { class: "opcao-resposta" },
      el("input", { type: "radio", id: "resp-" + v, name: "decisao", value: v }),
      el("label", { for: "resp-" + v }, el("strong", { texto: t }), el("small", { texto: d }))));
    const form = el("form", { class: "formulario", id: "form-resposta", novalidate: true }, // a validação (com mensagens claras) é feita no envio
      el("fieldset", { class: "campo" }, el("legend", { texto: "Como você responde?" }), ...radios),
      el("div", { class: "campo" }, rotuloTexto, texto), msg, el("div", { class: "acoes-formulario" }, enviar));
    form.addEventListener("change", () => {
      const v = form.elements.decisao.value;
      rotuloTexto.replaceChildren(v === "aceita_com_ressalvas" ? "Sua versão (balanceada) " : v === "discussao" ? "Sua primeira mensagem " : "Observação (opcional)",
        ...(v === "aceita_com_ressalvas" || v === "discussao" ? [el("span", { class: "obrigatorio", "aria-hidden": "true", texto: "*" })] : []));
    });
    form.addEventListener("submit", async (e) => {
      e.preventDefault();
      const v = form.elements.decisao.value, t = texto.value.trim();
      if (!v) return mensagem(msg, "Escolha como você responde.", "erro");
      if ((v === "aceita_com_ressalvas" || v === "discussao") && !t) return mensagem(msg, v === "discussao" ? "Escreva a primeira mensagem da discussão." : "Descreva a sua versão (as ressalvas).", "erro");
      if (v !== "discussao") {
        const ok = await confirmar({ titulo: "Enviar esta resposta?", texto: "A decisão é final: o jogador não poderá responder, apenas ler e encerrar a cartinha.", rotulo: "Enviar resposta", perigo: false });
        if (!ok) return;
      }
      enviar.disabled = true;
      const { error } = await db.rpc("responder_cartinha", { p_cartinha_id: k.id, p_decisao: v, p_texto: t || null });
      enviar.disabled = false;
      if (error) return mensagem(msg, traduzirErro(error), "erro");
      await atualizar(true);
    });
    return el("section", { class: "secao somente-mestre", "aria-labelledby": "resp-titulo" },
      el("header", {}, el("h2", { id: "resp-titulo", texto: "Responder" }), el("span", { class: "badge", texto: "Somente mestre" })), form);
  }

  // ------------------------------------------------ discussão
  function discussao(k, msgs, souMestre, ativa, rascunho) {
    const lista = el("ol", { class: "chat-mensagens cartinha-discussao", role: "log", "aria-live": "polite", "aria-label": "Discussão", tabindex: "0" },
      ...msgs.map((m) => {
        const minha = m.autor_id === eu, doMestre = m.papel === "mestre";
        return el("li", { class: "chat-msg" + (minha ? " chat-msg-minha" : "") + (doMestre ? " chat-msg-mestre" : "") },
          el("span", { class: "chat-avatar", "aria-hidden": "true", texto: doMestre ? "M" : "J" }),
          el("div", { class: "chat-balao" },
            el("p", { class: "chat-topo" }, el("strong", { texto: doMestre ? "Mestre" : "Jogador" }),
              el("time", { datetime: m.criada_em, texto: `${dataRelativa(m.criada_em)} · ${new Date(m.criada_em).toLocaleTimeString("pt-BR", { hour: "2-digit", minute: "2-digit" })}` })),
            el("p", { class: "chat-texto texto-quebra", texto: m.texto })));
      }));
    setTimeout(() => { lista.scrollTop = lista.scrollHeight; }, 0);
    let compositor = null;
    if (ativa) {
      const msg = el("p", { class: "mensagem-formulario", role: "alert", "aria-live": "polite" });
      const texto = el("textarea", { id: "disc-texto", name: "disc-texto", rows: "3", maxlength: "2000", required: true, "aria-label": "Sua mensagem", placeholder: "Escreva a sua mensagem…" });
      if (rascunho) texto.value = rascunho;
      const enviar = el("button", { type: "submit", class: "botao", texto: "Enviar" });
      compositor = el("form", { class: "formulario", id: "form-discussao" }, texto, msg, el("div", { class: "acoes-formulario" }, enviar));
      texto.addEventListener("keydown", (e) => { if ((e.ctrlKey || e.metaKey) && e.key === "Enter") compositor.requestSubmit(); });
      compositor.addEventListener("submit", async (e) => {
        e.preventDefault();
        const t = texto.value.trim();
        if (!t) return mensagem(msg, "Escreva uma mensagem.", "erro");
        enviar.disabled = true;
        const { error } = await db.rpc("comentar_cartinha", { p_cartinha_id: k.id, p_texto: t });
        enviar.disabled = false;
        if (error) return mensagem(msg, traduzirErro(error), "erro");
        texto.value = ""; await atualizar(true);
      });
    }
    return el("section", { class: "secao", "aria-labelledby": "disc-titulo" },
      el("h2", { id: "disc-titulo", texto: "Discussão" }),
      el("p", { class: "secao-descricao", texto: "O mestre e o jogador conversam aqui até um dos dois encerrar a cartinha." }),
      msgs.length ? lista : el("p", { class: "estado-vazio", texto: "Nenhuma mensagem ainda." }), compositor);
  }

  async function atualizar(forcar) {
    const dados = await buscar();
    if (dados.erro) return estado(corpo, /does not exist|cartinhas/i.test(dados.erro.message || "") ? "Cartinhas ainda não estão disponíveis: o administrador precisa executar a migração v9 no Supabase." : traduzirErro(dados.erro));
    if (!dados.k) return encerrado();
    const assinatura = JSON.stringify([dados.k.status, dados.k.atualizada_em, dados.msgs.length, dados.camp && dados.camp.status]);
    if (!forcar && assinatura === ultimaAssinatura) return;
    ultimaAssinatura = assinatura; desenhar(dados);
  }

  await atualizar(true);
  const passo = window.__intervaloChat || 7000;
  const timer = setInterval(() => { if (parou) return clearInterval(timer); if (!document.hidden) atualizar(false); }, passo);
})();

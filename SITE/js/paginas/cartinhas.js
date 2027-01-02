/* CARTINHAS — lista (recebidas como mestre, enviadas como jogador) e envio de nova cartinha. */
(async () => {
  const { el, traduzirErro, estado, mensagem, mapaCampanhas, nomesDePerfis, dataRelativa, RAIZ } = window.app;
  const { TIPOS, rotuloTipo, selo } = window.app.cartinhas;
  await window.app.pronto;
  const eu = window.app.usuario && window.app.usuario.id;
  if (!eu) return;
  const caixa = document.getElementById("mensagem-cartinhas");
  const geral = document.getElementById("estado-geral");
  const secRec = document.getElementById("sec-recebidas"), secEnv = document.getElementById("sec-enviadas"), secForm = document.getElementById("sec-enviar");
  const boxRec = document.getElementById("lista-recebidas"), boxEnv = document.getElementById("lista-enviadas"), areaForm = document.getElementById("area-enviar");
  const ver = (id) => `${RAIZ}paginas/cartinhas/ver.html?id=${encodeURIComponent(id)}`;

  if (new URLSearchParams(location.search).get("encerrada")) mensagem(caixa, "Cartinha encerrada e apagada.", "sucesso");

  let campanhas;
  try { campanhas = await mapaCampanhas(); }
  catch (e) { [secRec, secEnv, secForm].forEach((s) => s.remove()); geral.hidden = false; return estado(geral, traduzirErro(e)); }
  const todas = Object.values(campanhas);
  const comoMestre = todas.filter((c) => c.mestre_id === eu);
  const comoJogador = todas.filter((c) => c.mestre_id !== eu);
  const jogadorAtivas = comoJogador.filter((c) => c.status === "ativa");

  if (!comoMestre.length) secRec.remove();
  if (!comoJogador.length) { secEnv.remove(); secForm.remove(); }
  if (!comoMestre.length && !comoJogador.length) {
    geral.hidden = false; geral.className = "estado-vazio";
    geral.replaceChildren("Você ainda não participa de nenhuma campanha. ", el("a", { href: RAIZ + "paginas/campanhas/index.html", texto: "Criar ou entrar em uma campanha" }), ".");
    return;
  }

  // ------------------------------------------------------------------ listas
  async function carregar() {
    const { data, error } = await db.from("cartinhas")
      .select("id, campanha_id, remetente_id, tipo, assunto, status, decisao, atualizada_em").order("atualizada_em", { ascending: false });
    if (error) {
      const t = /does not exist|schema cache|cartinhas/i.test(error.message || "") ? "Cartinhas ainda não estão disponíveis: o administrador precisa executar a migração v9 no Supabase." : traduzirErro(error);
      [boxRec, boxEnv].forEach((b) => b && estado(b, t));
      return;
    }
    // quem falou por último nas discussões (para "sua vez")
    const ultimo = {};
    const emDiscussao = data.filter((k) => k.status === "em_discussao").map((k) => k.id);
    if (emDiscussao.length) {
      const { data: msgs } = await db.from("cartinha_mensagens").select("cartinha_id, papel, criada_em").in("cartinha_id", emDiscussao).order("criada_em", { ascending: false });
      (msgs || []).forEach((m) => { if (!ultimo[m.cartinha_id]) ultimo[m.cartinha_id] = m.papel; });
    }
    const idsMestre = new Set(comoMestre.map((c) => c.id));
    const recebidas = data.filter((k) => idsMestre.has(k.campanha_id));
    const enviadas = data.filter((k) => k.remetente_id === eu && !idsMestre.has(k.campanha_id));
    const nomes = await nomesDePerfis(recebidas.map((k) => k.remetente_id));

    const linha = (k, visao) => {
      const c = campanhas[k.campanha_id];
      return el("li", {},
        el("div", { class: "principal" },
          el("a", { href: ver(k.id) }, el("strong", { texto: k.assunto })),
          el("span", { class: "meta" }, (c ? c.nome : "Campanha"), " · ",
            visao === "recebida" ? ["de ", window.app.nomeUsuario(k.remetente_id, nomes[k.remetente_id] || "—")] : "para o mestre",
            " · ", dataRelativa(k.atualizada_em))),
        el("span", { class: "badge", texto: rotuloTipo(k.tipo) }),
        selo(k, visao, ultimo[k.id]));
    };
    if (boxRec) {
      // as que aguardam o mestre vêm primeiro
      recebidas.sort((a, b) => (b.status === "enviada") - (a.status === "enviada"));
      if (!recebidas.length) estado(boxRec, "Nenhuma cartinha recebida.");
      else boxRec.replaceChildren(el("ul", { class: "lista" }, ...recebidas.map((k) => linha(k, "recebida"))));
    }
    if (boxEnv) {
      if (!enviadas.length) estado(boxEnv, "Você ainda não enviou nenhuma cartinha.");
      else boxEnv.replaceChildren(el("ul", { class: "lista" }, ...enviadas.map((k) => linha(k, "enviada"))));
    }
  }

  // ------------------------------------------------------------------ envio
  function montarFormulario() {
    if (!areaForm) return;
    if (!jogadorAtivas.length) { estado(areaForm, "Suas campanhas estão arquivadas: não é possível enviar cartinhas agora."); return; }
    const msg = el("p", { class: "mensagem-formulario", role: "alert", "aria-live": "polite" });
    const camp = el("select", { id: "cartinha-campanha", name: "cartinha-campanha", required: true },
      ...(jogadorAtivas.length > 1 ? [el("option", { value: "", texto: "Selecione a campanha" })] : []),
      ...jogadorAtivas.map((c) => el("option", { value: c.id, texto: c.nome })));
    const dica = el("small", { id: "cartinha-tipo-dica", texto: TIPOS[0][2] });
    const tipo = el("select", { id: "cartinha-tipo", name: "cartinha-tipo", required: true, "aria-describedby": "cartinha-tipo-dica" },
      ...TIPOS.map(([v, r]) => el("option", { value: v, texto: r })));
    tipo.addEventListener("change", () => { dica.textContent = (TIPOS.find((t) => t[0] === tipo.value) || [])[2] || ""; });
    const assunto = el("input", { type: "text", id: "cartinha-assunto", name: "cartinha-assunto", required: true, maxlength: "120" });
    const texto = el("textarea", { id: "cartinha-texto", name: "cartinha-texto", rows: "6", required: true, maxlength: "4000" });
    const enviar = el("button", { type: "submit", class: "botao", texto: "Enviar ao mestre" });
    const campo = (id, rotulo, ctrl, extra) => el("div", { class: "campo" }, el("label", { for: id }, rotulo, el("span", { class: "obrigatorio", "aria-hidden": "true", texto: " *" })), ctrl, extra || null);
    const form = el("form", { class: "formulario", id: "form-cartinha" },
      campo("cartinha-campanha", "Para o mestre de qual campanha?", camp),
      campo("cartinha-tipo", "Tipo", tipo, dica),
      campo("cartinha-assunto", "Assunto", assunto),
      campo("cartinha-texto", "Sua cartinha", texto),
      msg, el("div", { class: "acoes-formulario" }, enviar));
    form.addEventListener("submit", async (e) => {
      e.preventDefault();
      if (!camp.value) return mensagem(msg, "Escolha a campanha.", "erro");
      enviar.disabled = true;
      const { error } = await db.rpc("enviar_cartinha", { p_campanha_id: camp.value, p_tipo: tipo.value, p_assunto: assunto.value, p_texto: texto.value });
      enviar.disabled = false;
      if (error) return mensagem(msg, traduzirErro(error), "erro");
      assunto.value = ""; texto.value = "";
      mensagem(msg, "Cartinha enviada ao mestre.", "sucesso");
      carregar();
    });
    areaForm.replaceChildren(form);
  }

  montarFormulario();
  carregar();
})();

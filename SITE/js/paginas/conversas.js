/* CONVERSAS PRIVADAS — entre duas identidades; o mestre vê todas. Finalizar apaga as mensagens. */
(async () => {
  const { el, traduzirErro, estado, mensagem, urlsAssinadas, confirmar } = window.app;
  if (!(await window.app.campanhaPronta)) return;
  const c = window.app.campanha, eu = window.app.usuario.id, mestre = window.app.souMestre, ativa = !window.app.somenteLeitura;
  const caixa = el("p", { class: "mensagem-formulario", role: "alert" }), boxNova = el("div", {}), boxLista = el("div", {}), boxAberta = el("div", {});
  document.getElementById("pagina-corpo").append(el("section", { class: "secao" }, el("h2", { texto: "Conversas privadas" }), caixa, boxNova, boxLista, boxAberta));
  let aberta = null, sinal = "", sinalMsgs = "", historico = null;

  const botao = (texto, classe, acao) => {
    const b = el("button", { type: "button", class: `botao botao-pequeno ${classe}`, texto });
    b.addEventListener("click", acao);
    return b;
  };
  const rpc = async (funcao, args) => {
    const r = await db.rpc(funcao, args);
    mensagem(caixa, r.error ? traduzirErro(r.error) : "", r.error ? "erro" : "");
    return r;
  };
  const campo = (rotulo, no) => el("div", { class: "campo" }, el("label", { for: no.id, texto: rotulo }), no);

  async function montarNova() {
    const [a, n] = await Promise.all([db.rpc("agentes_do_escudo", { p_campanha: c.id }),
      db.from("npcs").select("id, nome, conhecido").eq("campanha_id", c.id).neq("tipo", "monstro").order("nome")]);
    const pers = a.data || [], npcs = n.data || [];
    const meus = mestre ? npcs.map((x) => ["n:" + x.id, x.nome]) : pers.filter((p) => p.proprietario_id === eu).map((p) => ["p:" + p.personagem_id, p.nome]);
    const alvos = [...pers.filter((p) => p.proprietario_id !== eu).map((p) => ["p:" + p.personagem_id, p.nome]),
      ...(mestre ? [] : npcs.filter((x) => x.conhecido).map((x) => ["n:" + x.id, x.nome + " (NPC)"]))];
    if (!meus.length || !alvos.length) return estado(boxNova, "Para chamar alguém é preciso uma identidade sua e outra pessoa na campanha.");
    const sel = (id, itens) => el("select", { id }, itens.map(([v, t]) => el("option", { value: v, texto: t })));
    const meu = sel("cv-meu", meus), alvo = sel("cv-alvo", alvos), conhecido = el("input", { type: "checkbox", id: "cv-conhecido" });
    const form = el("form", { class: "formulario" }, campo("Falar como", meu), campo("Chamar", alvo),
      el("div", { class: "opcao-check" }, conhecido, el("label", { for: "cv-conhecido", texto: "Número conhecido (mostra os nomes)" })),
      el("button", { type: "submit", class: "botao", texto: "Iniciar conversa" }));
    form.addEventListener("submit", async (e) => {
      e.preventDefault();
      const r = await rpc("criar_conversa", { p_campanha: c.id, p_meu: meu.value, p_alvo: alvo.value, p_conhecido: conhecido.checked });
      if (!r.error) abrir(r.data);
    });
    boxNova.replaceChildren(form);
  }

  async function listar() {
    const r = await db.rpc("listar_conversas", { p_campanha: c.id });
    if (r.error) return estado(boxLista, "As conversas privadas precisam da migração v18 no Supabase.");
    const novo = JSON.stringify(r.data) + aberta;
    if (aberta && !r.data.some((x) => x.id === aberta)) { aberta = null; boxAberta.replaceChildren(); }
    if (novo === sinal) return;
    sinal = novo;
    if (!r.data.length) return estado(boxLista, "Nenhuma conversa em andamento.");
    boxLista.replaceChildren(el("ul", { class: "lista" }, r.data.map((x) => el("li", {}, el("span", { class: "principal", texto: x.titulo }),
      botao(x.id === aberta ? "Aberta" : "Abrir", "botao-secundario", () => abrir(x.id, x))))));
  }

  async function abrir(id, dados) {
    if (!dados) dados = ((await db.rpc("listar_conversas", { p_campanha: c.id })).data || []).find((x) => x.id === id);
    if (!dados) return;
    aberta = id; sinal = ""; sinalMsgs = "";
    historico = el("ol", { class: "chat-mensagens", role: "log", "aria-label": dados.titulo });
    const texto = el("textarea", { id: "cv-texto", maxlength: 2000, required: true, "aria-label": "Mensagem" });
    let form = null, teste = null;
    if (dados.participo && ativa) {
      form = el("form", { class: "formulario" }, texto, el("button", { type: "submit", class: "botao", texto: "Enviar" }));
      form.addEventListener("submit", async (e) => {
        e.preventDefault();
        if (!texto.value.trim()) return;
        const r = await rpc("enviar_mensagem_conversa", { p_conversa: id, p_texto: texto.value });
        if (!r.error) { texto.value = ""; mensagens(); }
      });
      if (!mestre) teste = botao("Teste de Tecnologia", "botao-secundario", async () => {
        if (!(await confirmar({ titulo: "Solicitar ao mestre?", texto: "Atenção: só envie se o mestre já pediu o Teste de Tecnologia na mesa e você passou.", rotulo: "Passei, solicitar", perigo: false }))) return;
        const r = await rpc("solicitar_teste", { p_conversa: id });
        if (!r.error) mensagem(caixa, "Solicitação enviada às Cartinhas do mestre.", "sucesso");
      });
    }
    boxAberta.replaceChildren(el("div", { class: "card chat" }, el("h3", { texto: dados.titulo }), el("div", { id: "cv-descobertas" }), historico, form,
      el("div", { class: "acoes" }, teste, botao("Finalizar conversa", "botao-perigo", async () => {
        if (!(await confirmar({ titulo: "Finalizar conversa?", texto: "Todas as mensagens serão apagadas para sempre, para todos.", rotulo: "Finalizar" }))) return;
        const r = await rpc("finalizar_conversa", { p_conversa: id });
        if (!r.error) { aberta = null; boxAberta.replaceChildren(); listar(); }
      }))));
    listar();
    mensagens();
  }

  async function mensagens() {
    const id = aberta;
    if (!id) return;
    const [r, t] = await Promise.all([db.rpc("mensagens_conversa", { p_conversa: id }), db.rpc("listar_testes")]);
    if (r.error || id !== aberta) return;
    const achados = (t.data || []).filter((x) => x.conversa === id && x.info);
    const novo = JSON.stringify([r.data, achados]);
    if (novo === sinalMsgs) return;
    sinalMsgs = novo;
    const box = boxAberta.querySelector("#cv-descobertas");
    if (box) box.replaceChildren(...achados.map((x) => el("p", { class: "nota texto-quebra", texto: `Informações descobertas sobre ${x.alvo}: ${x.info}` })));
    const urls = {};
    for (const balde of ["imagens-personagens", "imagens-npcs"]) Object.assign(urls, await urlsAssinadas(balde, r.data.filter((m) => m.balde === balde).map((m) => m.imagem)));
    historico.replaceChildren(...r.data.map((m) => el("li", { class: "chat-msg" + (m.minha ? " chat-msg-minha" : "") },
      el("span", { class: "chat-avatar", "aria-hidden": "true" }, urls[m.imagem] ? el("img", { src: urls[m.imagem], alt: "" }) : m.nome[0]),
      el("div", { class: "chat-balao" }, el("strong", { texto: m.nome }), el("p", { class: "texto-quebra", texto: m.texto })))));
    historico.scrollTop = historico.scrollHeight;
  }

  if (ativa) await montarNova();
  await listar();
  setInterval(() => { if (!document.hidden) { listar(); mensagens(); } }, 4000);
})();

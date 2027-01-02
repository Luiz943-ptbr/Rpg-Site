/* NPCs — lista da área privada e organizações. O cadastro e a edição ficam na página da ficha. */
(async () => {
  const { el, traduzirErro, estado, confirmar, mensagem } = window.app;
  if (!(await window.app.campanhaPronta)) return;
  if (!window.app.souMestre) return;
  const c = window.app.campanha, ativa = !window.app.somenteLeitura;
  const lista = document.getElementById("lista-npcs"), caixa = document.getElementById("mensagem-npcs");
  const ROTULOS = { npc: "NPC", monstro: "Monstro", ser: "Ser diverso" };
  let orgs = [], filtro = "", orgEd = null;

  const seletor = el("select", { id: "filtro-org" }), livro = el("input", { type: "checkbox", id: "ver-livro" });
  const boxOrgs = el("section", { class: "secao" });
  lista.before(el("div", { class: "campo" }, el("label", { for: "filtro-org", texto: "Filtrar por organização" }), seletor),
    el("div", { class: "opcao-check" }, livro, el("label", { for: "ver-livro", texto: "Mostrar os monstros do livro" })));
  lista.after(boxOrgs);
  seletor.addEventListener("change", () => { filtro = seletor.value; carregar(); });
  livro.addEventListener("change", () => carregar());
  document.addEventListener("visibilitychange", () => { if (!document.hidden) carregar(); });
  const orgsDe = (id) => orgs.filter((o) => o.npc_organizacoes_membros.some((m) => m.npc_id === id));
  const botao = (texto, classe, acao) => {
    const b = el("button", { type: "button", class: `botao botao-pequeno ${classe}`, texto });
    b.addEventListener("click", acao);
    return b;
  };

  function desenharOrgs(npcs) {
    seletor.replaceChildren(el("option", { value: "", texto: "Todas" }), ...orgs.map((o) => el("option", { value: o.id, texto: o.nome })));
    seletor.value = filtro;
    const itens = orgs.map((o) => el("li", {}, el("span", { class: "principal", texto: `${o.nome} (${o.npc_organizacoes_membros.length})` }),
      ativa ? el("span", { class: "acoes" }, botao("Editar", "botao-secundario", () => { orgEd = o; desenharOrgs(npcs); }),
        botao("Excluir", "botao-perigo", async () => {
          if (!(await confirmar({ titulo: "Excluir organização?", texto: `“${o.nome}” será removida. Os NPCs continuam.`, rotulo: "Excluir" }))) return;
          const { error } = await db.from("npc_organizacoes").delete().eq("id", o.id);
          if (error) return mensagem(caixa, traduzirErro(error), "erro");
          orgEd = null; filtro = ""; carregar();
        })) : null));
    let form = null;
    if (ativa) {
      const nome = el("input", { id: "org-nome", required: true, maxlength: 80 });
      nome.value = orgEd ? orgEd.nome : "";
      const ligados = orgEd ? orgEd.npc_organizacoes_membros.map((m) => m.npc_id) : [];
      form = el("form", { class: "formulario" },
        el("div", { class: "campo" }, el("label", { for: "org-nome", texto: orgEd ? "Editar organização" : "Nova organização" }), nome),
        el("fieldset", { class: "opcoes" }, el("legend", { texto: "NPCs desta organização" }),
          npcs.filter((n) => n.tipo !== "monstro").flatMap((n) => [
            el("input", { type: "checkbox", id: "om-" + n.id, value: n.id, checked: ligados.includes(n.id) }),
            el("label", { for: "om-" + n.id, texto: n.nome })])),
        el("div", { class: "acoes-formulario" }, el("button", { type: "submit", class: "botao", texto: "Salvar organização" })));
      form.addEventListener("submit", async (e) => {
        e.preventDefault();
        const r = orgEd ? await db.from("npc_organizacoes").update({ nome: nome.value.trim() }).eq("id", orgEd.id).select("id")
          : await db.from("npc_organizacoes").insert({ nome: nome.value.trim(), campanha_id: c.id }).select("id");
        if (r.error || !r.data.length) return mensagem(caixa, r.error ? traduzirErro(r.error) : "Não foi possível salvar.", "erro");
        const { error } = await db.rpc("definir_membros_organizacao", { p_org: r.data[0].id,
          p_npcs: [...form.querySelectorAll('[id^="om-"]:checked')].map((i) => i.value) });
        mensagem(caixa, error ? traduzirErro(error) : "Organização salva.", error ? "erro" : "sucesso");
        orgEd = null; carregar();
      });
    }
    boxOrgs.replaceChildren(el("h2", { texto: "Organizações" }),
      itens.length ? el("ul", { class: "lista" }, itens) : el("p", { class: "estado-vazio", texto: "Nenhuma organização." }), ...(form ? [form] : []));
  }

  async function carregar() {
    const o = await db.from("npc_organizacoes").select("id, nome, npc_organizacoes_membros(npc_id)").eq("campanha_id", c.id).order("nome");
    const r = await db.from("npcs").select("id, nome, tipo, conhecido, bestiario_slug").eq("campanha_id", c.id).order("nome");
    if (o.error || r.error) return estado(lista, traduzirErro(o.error || r.error));
    orgs = o.data;
    // não apaga o que o mestre está marcando no formulário
    if (!boxOrgs.contains(document.activeElement)) desenharOrgs(r.data);
    const vis = r.data.filter((n) => (livro.checked || !n.bestiario_slug) && (!filtro || orgsDe(n.id).some((x) => x.id === filtro)));
    if (!vis.length) return estado(lista, "Nada para mostrar. Cadastre criaturas em Registros.");
    lista.replaceChildren(el("ul", { class: "lista" }, vis.map((n) => el("li", {},
      el("a", { class: "principal", href: `monstro.html?id=${encodeURIComponent(c.id)}&npc=${n.id}`, texto: n.nome }),
      el("span", { class: "meta", texto: [ROTULOS[n.tipo], n.conhecido ? "Conhecido" : "Desconhecido", ...orgsDe(n.id).map((x) => x.nome)].join(" · ") })))));
  }

  carregar();
})();

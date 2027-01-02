/* CONFIGURAÇÕES DA CAMPANHA — exclusivo do mestre */
(async () => {
  const { el, traduzirErro, confirmar, mensagem, estado, RAIZ } = window.app;
  if (!(await window.app.campanhaPronta)) return;
  const corpo = document.getElementById("pagina-corpo");
  if (!window.app.souMestre) {
    corpo.replaceChildren(el("p", { class: "estado-vazio", role: "alert" }, "Esta área é exclusiva do mestre da campanha."));
    return;
  }
  const c = window.app.campanha, ativa = !window.app.somenteLeitura;
  const base = RAIZ + "paginas/campanhas/";
  const TIPOS = { "image/jpeg": "jpg", "image/png": "png", "image/webp": "webp" };
  const secao = (id, titulo, ...filhos) => el("section", { class: "secao", id, "aria-labelledby": id + "-titulo" }, el("h2", { id: id + "-titulo", texto: titulo }), ...filhos);
  const campo = (id, rotulo, ctrl) => el("div", { class: "campo" }, el("label", { for: id, texto: rotulo }), ctrl);
  const botao = (texto, cls, fn) => { const b = el("button", { type: "button", class: "botao " + cls, texto }); b.addEventListener("click", fn); return b; };
  const secoes = [];

  if (ativa) {
    // ---------- dados gerais
    const msg = el("p", { class: "mensagem-formulario", role: "alert", "aria-live": "polite" });
    const form = el("form", { class: "formulario", id: "form-dados" },
      campo("cfg-nome", "Nome", el("input", { type: "text", id: "cfg-nome", name: "cfg-nome", required: true, value: c.nome })),
      campo("cfg-sistema", "Sistema de RPG", el("input", { type: "text", id: "cfg-sistema", name: "cfg-sistema", required: true, value: c.sistema_rpg })),
      campo("cfg-descricao", "Descrição", el("textarea", { id: "cfg-descricao", name: "cfg-descricao", rows: "4", required: true }, c.descricao)),
      campo("cfg-capa", "Trocar imagem de capa (opcional)", el("input", { type: "file", id: "cfg-capa", name: "cfg-capa", accept: "image/*" })),
      msg, el("div", { class: "acoes-formulario" }, el("button", { type: "submit", class: "botao", texto: "Salvar alterações" })));
    form.addEventListener("submit", async (e) => {
      e.preventDefault();
      const arq = form["cfg-capa"].files[0];
      if (arq && (!TIPOS[arq.type] || arq.size > 5 * 1024 * 1024)) return mensagem(msg, "A capa deve ser JPG, PNG ou WebP de até 5 MB.", "erro");
      const v = { nome: form["cfg-nome"].value.trim(), sistema_rpg: form["cfg-sistema"].value.trim(), descricao: form["cfg-descricao"].value.trim() };
      if (!v.nome || !v.sistema_rpg || !v.descricao) return mensagem(msg, "Preencha nome, sistema e descrição.", "erro");
      if (arq) {
        const caminho = `${c.id}/capa.${TIPOS[arq.type]}`;
        const up = await db.storage.from("capas-campanhas").upload(caminho, arq, { upsert: true, contentType: arq.type });
        if (up.error) return mensagem(msg, traduzirErro(up.error), "erro");
        v.capa_url = caminho;
      }
      const { data, error } = await db.from("campanhas").update(v).eq("id", c.id).select("id");
      if (error) return mensagem(msg, traduzirErro(error), "erro");
      if (!data.length) return mensagem(msg, "Não foi possível salvar as alterações.", "erro");
      Object.assign(c, v);
      document.querySelectorAll("[data-campanha]").forEach((n) => { n.textContent = c[n.dataset.campanha] || ""; });
      mensagem(msg, "Alterações salvas.", "sucesso");
    });
    secoes.push(secao("dados", "Dados da campanha", form));

    // ---------- privacidade do histórico de sessões
    const msgH = el("p", { class: "mensagem-formulario", role: "alert", "aria-live": "polite" });
    const indisponivel = c.historico_publico === undefined; // banco sem a migração v9
    const caixaH = el("input", { type: "checkbox", id: "historico-publico", name: "historico-publico", checked: c.historico_publico !== false, disabled: indisponivel });
    const formH = el("form", { class: "formulario", id: "form-historico" },
      el("div", { class: "opcao-check" }, caixaH, el("label", { for: "historico-publico", texto: "Mostrar o histórico de sessões aos jogadores" })),
      el("p", { class: "nota", texto: indisponivel
        ? "Esta opção fica disponível depois que o administrador executar a migração v9."
        : "Desmarcado, os jogadores não veem as sessões concluídas/canceladas nem as missões ligadas só a elas. Você continua vendo tudo." }),
      msgH, el("div", { class: "acoes-formulario" }, el("button", { type: "submit", class: "botao", disabled: indisponivel, texto: "Salvar" })));
    formH.addEventListener("submit", async (e) => {
      e.preventDefault();
      const { data, error } = await db.from("campanhas").update({ historico_publico: caixaH.checked }).eq("id", c.id).select("id");
      if (error) return mensagem(msgH, traduzirErro(error), "erro");
      if (!data.length) return mensagem(msgH, "Não foi possível salvar.", "erro");
      c.historico_publico = caixaH.checked;
      mensagem(msgH, caixaH.checked ? "O histórico de sessões agora é público para os jogadores." : "O histórico de sessões agora é privado: só você o vê.", "sucesso");
    });
    secoes.push(secao("historico", "Histórico de sessões", formH));

    // ---------- código de convite (só o mestre consegue ler)
    const codigo = el("strong", { id: "codigo-convite", class: "codigo-convite", texto: "…" });
    const msgC = el("p", { class: "mensagem-formulario", role: "status", "aria-live": "polite" });
    const mostrar = async () => {
      const { data, error } = await db.rpc("obter_codigo_convite", { p_campanha_id: c.id });
      codigo.textContent = error ? "—" : data;
      if (error) mensagem(msgC, traduzirErro(error), "erro");
    };
    mostrar();
    const copiar = botao("Copiar", "botao-secundario botao-pequeno", async () => {
      try { await navigator.clipboard.writeText(codigo.textContent); mensagem(msgC, "Código copiado.", "sucesso"); }
      catch (_) { mensagem(msgC, "Não foi possível copiar. Selecione o código e copie manualmente.", "erro"); }
    });
    const novo = botao("Gerar novo código", "botao-secundario botao-pequeno", async () => {
      if (!(await confirmar({ titulo: "Gerar novo código?", texto: "O código atual deixará de funcionar imediatamente. Quem já participa não é afetado.", rotulo: "Gerar novo código", perigo: false }))) return;
      const { data, error } = await db.rpc("gerar_novo_codigo", { p_campanha_id: c.id });
      if (error) return mensagem(msgC, traduzirErro(error), "erro");
      codigo.textContent = data; mensagem(msgC, "Novo código gerado. O anterior foi invalidado.", "sucesso");
    });
    secoes.push(secao("codigo", "Código de convite",
      el("div", { class: "card" }, el("p", { texto: "Compartilhe este código com quem for jogar. Gerar um novo código invalida o anterior." }),
        el("p", {}, codigo), el("div", { class: "acoes" }, copiar, novo), msgC)));

    // ---------- transferir mestre
    const boxT = el("div", { class: "card" });
    secoes.push(secao("transferir", "Transferir função de mestre", boxT));
    db.rpc("participantes_da_campanha", { p_campanha_id: c.id }).then(({ data }) => {
      const jogadores = (data || []).filter((p) => p.papel === "jogador");
      if (!jogadores.length) return boxT.replaceChildren(el("p", { texto: "Não há jogadores nesta campanha para assumir a função de mestre." }));
      const sel = el("select", { id: "novo-mestre", name: "novo-mestre" }, el("option", { value: "", texto: "Selecione um jogador" }), ...jogadores.map((p) => el("option", { value: p.usuario_id, texto: p.nome_exibicao })));
      const msgT = el("p", { class: "mensagem-formulario", role: "alert", "aria-live": "polite" });
      boxT.replaceChildren(
        campo("novo-mestre", "Novo mestre", sel), el("p", { class: "meta", texto: "Você passará a ser jogador da campanha. As informações privadas ficam na campanha e passam a ser do novo mestre." }),
        botao("Transferir", "botao-secundario", async () => {
          if (!sel.value) return mensagem(msgT, "Escolha o novo mestre.", "erro");
          const nome = sel.options[sel.selectedIndex].text;
          if (!(await confirmar({ titulo: "Transferir a função de mestre?", texto: `${nome} passará a administrar a campanha e você se tornará jogador.`, rotulo: "Transferir função" }))) return;
          const { error } = await db.rpc("transferir_mestre", { p_campanha_id: c.id, p_novo_mestre_id: sel.value });
          if (error) return mensagem(msgT, traduzirErro(error), "erro");
          location.href = base + "detalhes.html?id=" + encodeURIComponent(c.id);
        }), msgT);
    });
  }

  // ---------- arquivar / restaurar / excluir
  const msgV = el("p", { class: "mensagem-formulario", role: "alert", "aria-live": "polite" });
  const cartaoCiclo = ativa
    ? el("div", { class: "card" }, el("p", { texto: "Arquivar tira a campanha da lista de ativas e a deixa somente para consulta. Você pode restaurá-la depois." }),
        el("div", { class: "acoes" }, botao("Arquivar campanha", "botao-secundario", async () => {
          if (!(await confirmar({ titulo: "Arquivar campanha?", texto: "Ela sairá da lista de campanhas ativas e ficará somente para consulta. Você poderá restaurá-la quando quiser.", rotulo: "Arquivar", perigo: false }))) return;
          const { error } = await db.rpc("arquivar_campanha", { p_campanha_id: c.id });
          if (error) return mensagem(msgV, traduzirErro(error), "erro");
          location.reload();
        })))
    : el("div", { class: "card" }, el("p", { texto: "Esta campanha está arquivada. Restaure-a para voltar a editar sessões, missões e avisos." }),
        el("div", { class: "acoes" }, botao("Restaurar campanha", "", async () => {
          const { error } = await db.rpc("restaurar_campanha", { p_campanha_id: c.id });
          if (error) return mensagem(msgV, traduzirErro(error), "erro");
          location.reload();
        })));
  const cartaoExcluir = el("div", { class: "card zona-risco" }, el("h3", { texto: "Excluir definitivamente" }),
    el("p", { texto: "Remove todos os dados da campanha e seus vínculos. Os personagens das bibliotecas pessoais não são apagados." }),
    el("div", { class: "acoes" }, botao("Excluir campanha", "botao-perigo", async () => {
      if (!(await confirmar({ titulo: "Excluir campanha definitivamente?", texto: "Esta ação não pode ser desfeita. Sessões, missões, avisos e informações privadas serão removidos. Os personagens dos jogadores permanecem nas bibliotecas pessoais.", rotulo: "Excluir definitivamente" }))) return;
      // As imagens precisam sair ANTES: depois que a campanha é excluída, o Storage já não reconhece o mestre.
      try {
        const { data: npcs } = await db.from("npcs").select("imagem_url").eq("campanha_id", c.id);
        const fotos = (npcs || []).map((n) => n.imagem_url).filter(Boolean);
        if (fotos.length) await db.storage.from("imagens-npcs").remove(fotos);
        if (c.capa_url) await db.storage.from("capas-campanhas").remove([c.capa_url]);
        const av = await db.from("avisos").select("capa_url").eq("campanha_id", c.id);
        const ar = await db.from("arcos").select("capa_url").eq("campanha_id", c.id);
        const capas = [...(av.data || []), ...(ar.data || [])].map((x) => x.capa_url).filter(Boolean);
        if (capas.length) await db.storage.from("imagens-avisos").remove(capas);
      } catch (_) { /* melhor esforço: não impede a exclusão */ }
      const { error } = await db.rpc("excluir_campanha", { p_campanha_id: c.id });
      if (error) return mensagem(msgV, traduzirErro(error), "erro");
      location.href = base + "index.html";
    })));
  secoes.push(secao("ciclo-vida", ativa ? "Arquivar ou excluir" : "Restaurar ou excluir", cartaoCiclo, cartaoExcluir, msgV));

  corpo.replaceChildren(...secoes);
})();

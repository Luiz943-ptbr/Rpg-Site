/* DADOS — pede a rolagem ao servidor, mostra o resultado e o histórico das últimas 24 horas. */
(() => {
  const { el, traduzirErro } = window.app;
  let bandeja = null;

  function cartao(r, quando) {
    const d = r.detalhe || r;
    const base = d.modo === "manter" ? `${d.n >= 1 ? d.n : 2 - d.n}d20${d.n >= 1 ? "" : " (menor)"}` : "";
    const formula = [base, d.expr, d.mult > 1 ? `crítico ×${d.mult}` : ""].filter(Boolean).join(" ");
    return el("div", { class: "rolagem-card" },
      el("strong", { texto: r.nome }), el("span", { class: "meta", texto: r.titulo + (quando ? " · " + quando : "") }),
      el("b", { class: "rolagem-total", texto: r.resultado }),
      el("div", { class: "rolagem-detalhe" }, el("span", { class: "meta", texto: formula }),
        el("div", { class: "rolagem-dados" }, d.dados.map((x) => el("span", { class: "dado-face" + (x.u ? "" : " descartado"), title: "d" + x.f, texto: x.v })))));
  }

  function mostrar(no) {
    if (!bandeja) { bandeja = el("div", { class: "rolagem-bandeja", "aria-live": "polite" }); document.body.append(bandeja); }
    // a bandeja precisa estar dentro do diálogo aberto para aparecer por cima dele
    const pai = [...document.querySelectorAll("dialog[open]")].pop() || document.body;
    if (bandeja.parentElement !== pai) pai.append(bandeja);
    const caixa = el("div", { class: "rolagem-aviso" }, el("button", { type: "button", class: "dica-fechar", "aria-label": "Fechar", texto: "×" }), no);
    caixa.firstChild.addEventListener("click", () => caixa.remove());
    bandeja.prepend(caixa);
    while (bandeja.children.length > 3) bandeja.lastChild.remove();
    setTimeout(() => caixa.remove(), 20000);
  }

  // ctx: { personagem } ou { npc }. spec: { modo, dados, expr, mult }
  async function rolar(ctx, titulo, spec) {
    const { data, error } = await db.rpc("rolar", { p_personagem: ctx.personagem || null, p_npc: ctx.npc || null, p_titulo: titulo,
      p_modo: spec.modo, p_dados: spec.dados ?? 1, p_expr: spec.expr || "", p_mult: spec.mult || 1 });
    if (error) {
      mostrar(el("p", { texto: error.code === "PGRST202" ? "Para rolar dados, falta a migração v22 no Supabase." : traduzirErro(error) }));
      return null;
    }
    mostrar(cartao(data));
    return data;
  }

  const DADO = /(\d{0,2})d(\d{1,3})((?:\s*[+-]\s*\d+(?![\dd]))?)/g;
  const especificacao = (q, faces, resto) => (Number(faces) === 20 ? { modo: "manter", dados: Number(q || 1), expr: resto } : { modo: "soma", expr: `${q || 1}d${faces}${resto}` });

  // transforma toda fórmula escrita em um trecho da tela num botão de rolagem
  function ligar(no, ctx, titulo) {
    const andar = document.createTreeWalker(no, NodeFilter.SHOW_TEXT);
    const textos = [];
    while (andar.nextNode()) if (!andar.currentNode.parentElement.closest("button, textarea, select, input")) textos.push(andar.currentNode);
    textos.forEach((t) => {
      const achados = [...t.data.matchAll(DADO)];
      if (!achados.length) return;
      const dono = t.parentElement.closest("[data-rolagem]");
      const nome = titulo || (dono ? dono.dataset.rolagem : "Rolagem");
      const partes = [];
      let fim = 0;
      achados.forEach((m) => {
        const antes = t.data.slice(0, m.index).trim().split(" ").pop();
        const b = el("button", { type: "button", class: "dado-link", title: "Rolar " + m[0], texto: m[0] });
        b.addEventListener("click", () => rolar(ctx, antes && /^[A-ZÀ-Ú]/.test(antes) ? `${nome} — ${antes}` : nome, especificacao(m[1], m[2], m[3])));
        partes.push(t.data.slice(fim, m.index), b);
        fim = m.index + m[0].length;
      });
      partes.push(t.data.slice(fim));
      t.replaceWith(...partes);
    });
  }

  function historico(campanha) {
    const abre = el("button", { type: "button", class: "hist-botao", "aria-expanded": "false", texto: "Rolagens" });
    const lista = el("div", { class: "hist-lista" });
    const painel = el("aside", { class: "hist-painel", "aria-label": "Rolagens das últimas 24 horas", hidden: true }, el("h3", { texto: "Últimas 24 horas" }), lista);
    const abertos = new Set();
    let assinatura = "";
    async function carregar() {
      const { data, error } = await db.from("rolagens").select("id, nome, titulo, resultado, detalhe, criada_em")
        .eq("campanha_id", campanha).gte("criada_em", new Date(Date.now() - 864e5).toISOString()).order("criada_em", { ascending: false }).limit(100);
      if (error) return lista.replaceChildren(el("p", { class: "estado-vazio", texto: "Falta a migração v22 no Supabase." }));
      const nova = data.map((r) => r.id).join() + [...abertos].join();
      if (nova === assinatura) return;
      assinatura = nova;
      if (!data.length) return lista.replaceChildren(el("p", { class: "estado-vazio", texto: "Nenhuma rolagem ainda." }));
      lista.replaceChildren(...data.map((r) => {
        const hora = new Date(r.criada_em).toLocaleTimeString("pt-BR", { hour: "2-digit", minute: "2-digit" });
        const aberto = abertos.has(r.id);
        const b = el("button", { type: "button", class: "hist-item", "aria-expanded": String(aberto), "aria-label": `${r.nome}: ${r.resultado}` },
          aberto ? cartao(r, hora) : el("b", { class: "rolagem-total", texto: r.resultado }));
        b.addEventListener("click", () => { if (aberto) abertos.delete(r.id); else abertos.add(r.id); carregar(); });
        return b;
      }));
    }
    abre.addEventListener("click", () => {
      painel.hidden = !painel.hidden;
      abre.setAttribute("aria-expanded", String(!painel.hidden));
      if (!painel.hidden) carregar();
    });
    setInterval(() => { if (!painel.hidden && !document.hidden) carregar(); }, 5000);
    document.body.append(abre, painel);
  }

  window.app.dados = { rolar, ligar, historico, cartao };
})();

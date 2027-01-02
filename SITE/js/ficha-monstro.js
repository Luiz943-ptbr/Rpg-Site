/* FICHA DE MONSTRO — montada a partir de npc_fichas, que só o mestre consegue ler. */
(() => {
  const { el } = window.app;
  const chip = (t) => el("span", { class: "destaque", texto: t });
  const numeros = (pares) => el("div", { class: "ficha-numeros" }, pares.map(([r, v]) => el("div", {}, el("small", { texto: r }), el("strong", { texto: v || "—" }))));
  const linha = (r, v) => (v ? el("p", {}, el("strong", { texto: r + ": " }), v) : null);

  function acao(a) {
    return el("div", { "data-rolagem": a.nome }, el("p", {}, el("small", { texto: a.tipo + " · " }), el("strong", { texto: a.nome })),
      a.texto ? el("p", { class: "texto-quebra", texto: a.texto }) : null,
      (a.ataques || []).map((x) => el("p", { class: "ficha-ataque", "data-rolagem": x.nome }, x.nome + " (" + x.alcance + ") ", chip("Teste " + x.teste), chip("Dano " + x.dano))),
      a.destaques && a.destaques.length ? el("p", {}, a.destaques.map(chip)) : null);
  }

  // salvarNotas é opcional: sem ela as notas aparecem só para leitura
  window.app.fichaMonstro = (f, notas, salvarNotas, quem) => {
    const tracos = f.acoes.filter((a) => a.tipo === "Traço"), acoes = f.acoes.filter((a) => a.tipo !== "Traço");
    const campo = el("textarea", { maxlength: 20000, "aria-label": "Notas do mestre", disabled: !salvarNotas });
    campo.value = notas || "";
    let botao = null;
    if (salvarNotas) {
      botao = el("button", { type: "button", class: "botao botao-pequeno", texto: "Salvar notas" });
      botao.addEventListener("click", () => salvarNotas(campo.value));
    }
    const raiz = el("div", { class: "ficha-monstro" + (f.elemento ? " el-" + f.elemento.toLowerCase() : "") },
      el("p", { class: "meta", texto: `VD ${f.vd} · ${f.elemento} · ${f.tamanho} · ${f.fonte}, p. ${f.pagina}` }),
      numeros([["PV", f.pv], ["Machucado", f.machucado], ["Defesa", f.defesa], ["Desloc.", f.deslocamento],
        ...[["Fortitude", f.fortitude], ["Esquiva", f.reflexos], ["Vontade", f.vontade]].filter(([, v]) => v)]),
      numeros(["AGI", "FOR", "INT", "PRE", "VIG"].map((k) => [k, f.atributos[k]])),
      linha("Presença perturbadora", f.presenca), linha("Sentidos", f.sentidos), linha("Perícias", f.pericias),
      linha("Imunidades", f.imunidades), linha("Resistências", f.resistencias), linha("Vulnerabilidades", f.vulnerabilidades),
      tracos.length ? [el("h4", { texto: "Poderes e traços" }), ...tracos.map(acao)] : null,
      el("h4", { texto: "Ações" }), acoes.map(acao),
      (f.extra || []).map((x) => el("div", {}, el("p", {}, el("strong", { texto: x.titulo })), el("p", { texto: x.texto }))),
      el("h4", { texto: "Notas do mestre" }), campo, botao);
    // quem = { npc, nome }: as fórmulas da ficha viram botões de rolagem
    if (quem && window.app.dados) {
      raiz.querySelectorAll(".ficha-numeros > div").forEach((d) => {
        const rotulo = d.querySelector("small").textContent, valor = d.querySelector("strong");
        d.dataset.rolagem = rotulo;
        if (["AGI", "FOR", "INT", "PRE", "VIG"].includes(rotulo) && /^\d+$/.test(valor.textContent)) {
          const b = el("button", { type: "button", class: "dado-link", texto: valor.textContent, title: "Teste de " + rotulo });
          b.addEventListener("click", () => window.app.dados.rolar(quem, "Teste de " + rotulo, { modo: "manter", dados: Number(b.textContent) }));
          valor.replaceChildren(b);
        }
      });
      window.app.dados.ligar(raiz, quem);
    }
    return raiz;
  };
})();

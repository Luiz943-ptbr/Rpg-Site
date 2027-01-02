/* ESTATÍSTICAS — campos do formulário e painel usado na ficha, no Escudo do Mestre e na mini ficha. */
(() => {
  const { el } = window.app;
  const ATRIB = [["agi", "AGI"], ["for", "FOR"], ["int", "INT"], ["pre", "PRE"], ["vig", "VIG"]];
  const BARRAS = [["vida", "Vida", "Rodadas morrendo", "Revitalizar"], ["san", "Sanidade", "Rodadas enlouquecendo", "Acalmar"], ["pe", "Esforço"]];
  const CAIXAS = [["defesa", "Defesa"], ["bloqueio", "Bloqueio"], ["reflexos", "Esquiva"]];
  const NEGATIVOS = [...ATRIB, ...CAIXAS].map(([k]) => k);
  const OUTROS = [...BARRAS.flatMap(([k, r]) => [[k, r + " atual"], [k + "_max", r + " máxima"]]),
    ["pe_turno", "PE/Turno"], ["deslocamento", "Deslocamento (m)"], ...CAIXAS];
  const CAMPOS = [...ATRIB, ...OUTROS];
  const n = (s, k) => Number(s && s[k]) || 0;

  const campo = (s) => ([k, r]) => el("div", { class: "campo" }, el("label", { for: "st-" + k, texto: r }),
    el("input", { type: "number", id: "st-" + k, min: NEGATIVOS.includes(k) ? -9999 : 0, max: 9999, step: 1, value: n(s, k) }));
  const campos = (s) => el("fieldset", {}, el("legend", { texto: "Estatísticas" }),
    el("div", { class: "stats-fileira" }, ATRIB.map(campo(s))),
    el("div", { class: "stats-campos" }, OUTROS.map(campo(s))));
  const ler = (no) => Object.fromEntries(CAMPOS.map(([k]) => [k, Math.trunc(Number(no.querySelector("#st-" + k).value)) || 0]));

  const botao = (texto, rotulo, acao, attrs = {}) => {
    const b = el("button", { type: "button", "aria-label": rotulo, texto, ...attrs });
    b.addEventListener("click", acao);
    return b;
  };

  // mudar(funcao, argumentos) só é passado a quem pode alterar as barras
  function barra(s, mudar, [k, r, rodadas, socorro]) {
    const atual = n(s, k), max = n(s, k + "_max");
    const definir = (chave, valor) => mudar("definir_estatistica", { p_chave: chave, p_valor: valor });
    const caixa = el("div", { class: "barra barra-" + k }, el("small", { texto: r }));

    if (rodadas && max > 0 && atual <= 0) {
      const marcadas = n(s, k + "_rod");
      caixa.append(el("div", { class: "barra-rodadas" }, el("span", { texto: rodadas }),
        [1, 2, 3].map((i) => botao("", `${rodadas}: ${i}`, () => definir(k + "_rod", marcadas === i ? i - 1 : i),
          { class: "esfera", "aria-pressed": String(i <= marcadas), disabled: !mudar })),
        mudar ? botao(socorro, socorro, () => definir(k, 1), { class: "botao botao-pequeno" }) : null));
      return caixa;
    }

    const trilho = el("div", { class: "barra-trilho", role: "meter", "aria-label": r, "aria-valuemin": 0, "aria-valuemax": max, "aria-valuenow": atual }, el("span", {}));
    trilho.firstChild.style.width = (max > 0 ? Math.max(0, Math.min(100, (atual / max) * 100)) : 0) + "%";
    caixa.append(trilho);

    if (!mudar) {
      caixa.append(el("div", { class: "barra-controles" }, el("strong", { texto: `${atual}/${max}` })));
      return caixa;
    }
    const passo = (d) => botao((d > 0 ? "+" : "−") + Math.abs(d), `${d > 0 ? "Aumentar" : "Diminuir"} ${r} em ${Math.abs(d)}`,
      () => mudar("ajustar_estatistica", { p_chave: k, p_delta: d }));
    const numero = (chave, rotulo) => {
      const i = el("input", { type: "number", min: 0, max: 9999, step: 1, value: n(s, chave), "aria-label": rotulo });
      i.addEventListener("change", () => definir(chave, Math.trunc(Number(i.value)) || 0));
      i.addEventListener("keydown", (e) => { if (e.key === "Enter") { e.preventDefault(); i.blur(); } });
      return i;
    };
    caixa.append(el("div", { class: "barra-controles" }, passo(-10), passo(-1),
      numero(k, r + " atual"), el("span", { texto: "/" }), numero(k + "_max", r + " total"), passo(1), passo(10)));
    return caixa;
  }

  function painel(s, mudar) {
    const linha = (r, v) => el("div", { class: "stats-linha" }, el("span", { texto: r }), el("strong", { texto: v }));
    const quadrados = (itens) => itens.map(([k, r]) => el("div", {}, el("strong", { texto: n(s, k) }), el("small", { texto: r })));
    const m = n(s, "deslocamento");
    return el("div", { class: "stats" },
      el("div", { class: "stats-fileira" }, quadrados(ATRIB)),
      BARRAS.map((b) => barra(s, mudar, b)),
      linha("PE/Turno", n(s, "pe_turno")), linha("Deslocamento", `${m}m / ${Math.floor(m / 1.5)}q`),
      el("div", { class: "stats-caixas" }, quadrados(CAIXAS)));
  }
  window.app.stats = { campos, ler, painel, barra, BARRAS };
})();

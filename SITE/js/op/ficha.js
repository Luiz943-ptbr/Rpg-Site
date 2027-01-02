/* ORDEM PARANORMAL — a ficha na tela. Guarda só as escolhas; os números saem de op.calcular(). */
(() => {
  const { el, mensagem, traduzirErro, confirmar, stats } = window.app;
  const ATRIB = [["agi", "Agilidade", "AGI"], ["for", "Força", "FOR"], ["int", "Intelecto", "INT"], ["pre", "Presença", "PRE"], ["vig", "Vigor", "VIG"]];
  const OPC_ATTR = ATRIB.map(([k, , s]) => [k, s]);
  const ABAS = ["Ataques", "Habilidades", "Rituais", "Inventário", "Descrição"];
  const n = (v) => Math.trunc(Number(v)) || 0;

  window.app.fichaOP = (raiz, p, jogador, pode) => {
    const op = window.app.op;
    const antigos = p.estatisticas || {};
    const f = { classe: "combatente", nex: 5, origem: "", trilha: "", escolhas: [], poderes: [], rituais: [], inventario: [], treino: {}, outros: {}, periciaAttr: {}, ajustes: {}, descricao: {}, pp: 0, ...(p.ficha || {}) };
    f.attr = f.attr || Object.fromEntries(ATRIB.map(([k]) => [k, k in antigos ? n(antigos[k]) : 1]));
    let est = { ...antigos }, aba = ABAS[0], c, espera = null, fila = Promise.resolve(), casa = [], modAba = "ataque";
    const abertos = new Set(); // o que está aberto na tela; não é gravado
    const criticos = new Map(); // ataque -> saiu crítico na última rolagem
    const ctx = { personagem: p.id };
    const rolar = (titulo, spec) => window.app.dados.rolar(ctx, titulo, spec);
    let editando = null; // item aberto na caixa flutuante
    const dialogo = el("dialog", { class: "dialogo op-dialogo" });
    dialogo.addEventListener("close", () => { editando = null; });
    document.body.append(dialogo);
    const uid = () => Math.random().toString(36).slice(2, 9);
    for (const k of ["sub", "notas", "temp"]) f[k] = f[k] || {};
    for (const k of ["mods", "ativos", "ocultos", "ordem"]) f[k] = f[k] || [];
    f.inventario.forEach((i) => { i.uid = i.uid || uid(); delete i.aberto; });
    f.poderes.forEach((i) => { i.id = i.id || uid(); });
    if (f.descricao.historico === undefined && p.historia) f.descricao.historico = p.historia;
    const aviso = el("p", { class: "mensagem-formulario", role: "status", "aria-live": "polite" });

    /* ---------- gravação ---------- */
    async function gravar() {
      const atual = await db.from("personagens").select("estatisticas").eq("id", p.id).maybeSingle();
      if (atual.error) return mensagem(aviso, traduzirErro(atual.error), "erro");
      const s = { ...(atual.data && atual.data.estatisticas) };
      // total digitado à mão (aqui ou no Escudo) vira ajuste, para o recálculo não apagar
      let mudouTotal = false;
      for (const [k, chave] of [["vida", "pv"], ["san", "san"], ["pe", "pe"]]) {
        const antes = f.ultimo && f.ultimo[k], agora = s[k + "_max"];
        if (antes !== undefined && agora !== undefined && agora !== antes) { f.ajustes[chave] = n(f.ajustes[chave]) + agora - antes; mudouTotal = true; }
      }
      if (mudouTotal) c = op.calcular(f);
      f.ultimo = { vida: c.pv, san: c.san, pe: c.pe };
      // o Escudo do Mestre e as barras leem daqui ("reflexos" é o campo da Esquiva)
      Object.assign(s, c.attr, { vida_max: c.pv, san_max: c.san, pe_max: c.pe, pe_turno: c.peTurno, deslocamento: c.deslocamento, defesa: c.defesa, bloqueio: c.bloqueio, reflexos: c.esquiva });
      for (const [k] of stats.BARRAS) s[k] = s[k] === undefined ? s[k + "_max"] : Math.min(s[k], s[k + "_max"]);
      const r = await db.from("personagens").update({ ficha: f, estatisticas: s }).eq("id", p.id).select("estatisticas");
      if (r.error || !r.data.length) return mensagem(aviso, r.error ? "Não foi possível salvar (a migração v19 foi executada?). " + traduzirErro(r.error) : "Sem permissão para salvar.", "erro");
      est = r.data[0].estatisticas;
      mensagem(aviso, "Ficha salva.", "sucesso");
      desenhar();
    }
    const salvarJa = () => { clearTimeout(espera); espera = null; fila = fila.then(gravar).catch((e) => mensagem(aviso, traduzirErro(e), "erro")); };
    function mudou() {
      if (!pode) return;
      desenhar();
      mensagem(aviso, "Salvando…", "");
      clearTimeout(espera);
      espera = setTimeout(salvarJa, 900);
    }
    window.addEventListener("pagehide", () => { if (espera) salvarJa(); });

    /* ---------- controles ---------- */
    function campo(id, valor, aoMudar, attrs = {}) {
      const no = el(attrs.linhas ? "textarea" : "input", { id, disabled: !pode, "aria-label": attrs.rotulo, ...(attrs.linhas ? { rows: attrs.linhas } : { type: attrs.tipo || "text" }), maxlength: 4000 });
      no.value = valor ?? "";
      no.addEventListener("change", () => { aoMudar(attrs.tipo === "number" ? n(no.value) : no.value); mudou(); });
      return no;
    }
    function escolha(id, valor, opcoes, aoMudar, rotulo) {
      const no = el("select", { id, disabled: !pode, "aria-label": rotulo }, opcoes.map((o) => (Array.isArray(o) ? el("option", { value: o[0], texto: o[1] }) : o)));
      no.value = valor ?? "";
      if (aoMudar) no.addEventListener("change", () => { aoMudar(no.value); mudou(); });
      return no;
    }
    const rotulado = (r, no) => el("label", { class: "op-campo" }, el("span", { texto: r }), no);
    const numero = (id, obj, k, rotulo) => campo(id, obj[k] || 0, (v) => { obj[k] = v; }, { tipo: "number", rotulo });
    const botao = (texto, acao, classe = "") => {
      const b = el("button", { type: "button", class: "botao botao-pequeno " + classe, texto, disabled: !pode });
      b.addEventListener("click", acao);
      return b;
    };
    const caixa = (rotulo, valor, sub) => el("div", { class: "op-caixa" }, el("small", { texto: rotulo }), el("strong", { texto: valor }), sub ? el("small", { texto: sub }) : null);
    const grupo = (rotulo, itens) => el("optgroup", { label: rotulo }, itens.map((i) => el("option", { value: i.nome, texto: i.nome })));

    function dobra(chave, resumo, attrs, ...filhos) {
      const d = el("details", { ...attrs, open: abertos.has(chave) }, el("summary", {}, resumo), filhos);
      d.addEventListener("toggle", () => { if (d.open) abertos.add(chave); else abertos.delete(chave); });
      return d;
    }
    const mover = (lista, i, d) => { const j = i + d; if (j >= 0 && j < lista.length) { [lista[i], lista[j]] = [lista[j], lista[i]]; mudou(); } };
    const setas = (aoSubir, aoDescer, nome) => el("span", { class: "op-setas" },
      el("button", { type: "button", "aria-label": "Subir " + nome, texto: "↑", disabled: !pode }), el("button", { type: "button", "aria-label": "Descer " + nome, texto: "↓", disabled: !pode }));
    function comSetas(nome, subir, descer) {
      const s2 = setas(null, null, nome);
      s2.children[0].addEventListener("click", subir);
      s2.children[1].addEventListener("click", descer);
      return s2;
    }
    function marca(id, texto, ligado, aoMudar) {
      const no = el("input", { type: "checkbox", id, checked: ligado, disabled: !pode });
      no.addEventListener("change", () => { aoMudar(no.checked); mudou(); });
      return el("label", { class: "op-marca" }, no, texto);
    }
    // puxa um bloco das Homebrews do jogador para a seção
    function daCasa(chave, categorias, aoPuxar, filtro = () => true) {
      const itens = casa.filter((h) => categorias.includes(h.categoria || "variado") && filtro(h));
      if (!itens.length) return null;
      const sel = escolha("hb-" + chave, "", [["", "Puxar das Homebrews…"], ...itens.map((h) => [h.id, h.titulo])]);
      return el("div", { class: "op-linha" }, sel, botao("Puxar", () => { const h = itens.find((x) => x.id === sel.value); if (h) { aoPuxar(h); mudou(); } }));
    }

    async function mudarBarra(funcao, args) {
      const { error } = await db.rpc(funcao, { p_personagem: p.id, ...args });
      if (error) mensagem(aviso, traduzirErro(error), "erro");
      const r = await db.from("personagens").select("estatisticas").eq("id", p.id).maybeSingle();
      if (r.data) { est = r.data.estatisticas; desenhar(); }
      if (args.p_chave && args.p_chave.endsWith("_max")) salvarJa();
    }

    /* ---------- coluna 1: quem é ---------- */
    function identidade() {
      return el("section", { class: "op-coluna" },
        el("div", { class: "op-atributos" }, el("b", { texto: "ATRIBUTOS" }), ATRIB.map(([k, nome, s]) => el("label", { class: "op-atributo op-" + k },
          campo("at-" + k, f.attr[k], (v) => { f.attr[k] = Math.max(-5, Math.min(10, v)); }, { tipo: "number", rotulo: nome }), el("small", { texto: nome }), botao(s, () => rolar(`Teste de ${nome}`, { modo: "manter", dados: c.attr[k] }), "op-rolar")))),
        stats.BARRAS.map((b) => stats.barra(est, pode && est[b[0] + "_max"] !== undefined && mudarBarra, b)),
        el("div", { class: "op-linha" }, caixa("PE / rodada", c.peTurno), caixa("Desl.", `${c.deslocamento}m`, `${Math.floor(c.deslocamento / 1.5)}q`)),
        el("div", { class: "op-linha" }, caixa("Defesa", c.defesa), caixa("Esquiva", c.esquiva), caixa("Bloqueio", "RD " + c.bloqueio), c.rd ? caixa("Proteção", "RD " + c.rd) : null),
        rotulado("Proteção", campo("protecao", f.protecao || c.inv.filter((x) => x.it.uso && x.base.grupo === "prot").map((x) => x.it.nome).join(", "), (v) => { f.protecao = v; })),
        rotulado("Resistências", campo("resist", f.resistencias, (v) => { f.resistencias = v; })),
        ajustes());
    }

    function escolhas() {
      const sobrev = f.classe === "sobrevivente", cl = op.CLASSES[f.classe];
      const trilhas = op.TRILHAS.filter((t) => t.classe === f.classe);
      const niveis = [...Array(19)].map((_, i) => [(i + 1) * 5, (i + 1) * 5 + "%"]).concat([[99, "99%"]]);
      return el("div", { class: "op-escolhas" },
        rotulado("Origem", escolha("origem", f.origem, [["", "Escolha…"], ...op.ORIGENS.map((o) => [o.nome, o.nome])], (v) => { f.origem = v; })),
        rotulado("Classe", escolha("classe", f.classe, Object.entries(op.CLASSES).map(([k, v]) => [k, v.nome]), (v) => { f.classe = v; f.trilha = ""; f.escolhas = []; })),
        rotulado("Trilha", escolha("trilha", f.trilha, [["", "—"], ...trilhas.map((t) => [t.nome, t.nome])], (v) => { f.trilha = v; })),
        sobrev ? rotulado("Estágio", escolha("estagio", f.estagio || 1, [1, 2, 3, 4, 5].map((x) => [x, x]), (v) => { f.estagio = n(v); }))
          : rotulado("NEX", escolha("nex", f.nex, niveis, (v) => { f.nex = n(v); })),
        cl.escolhas.map((opc, i) => rotulado(`${opc.join(" ou ")} (da classe)`, escolha("esc-" + i, f.escolhas[i] || "", [["", "Escolha…"], ...opc.map((x) => [x, x])], (v) => { f.escolhas[i] = v; }))));
    }

    function ajustes() {
      const a = f.ajustes;
      const atrib = (k, rotulo, padrao, vazio) => rotulado(rotulo, escolha("aj-" + k, a[k] || padrao, vazio ? [["", "Nenhum"], ...OPC_ATTR] : OPC_ATTR, (v) => { a[k] = v; }));
      return dobra("ajustes", "Ajustar atributos base e bônus", { class: "op-ajustes" },
        el("div", { class: "op-grade" }, atrib("pv_attr", "PV usa", "vig"), atrib("pe_attr", "PE usa", "pre"), atrib("san_attr", "SAN soma", "", true),
          atrib("def_attr", "Defesa usa", "agi"), atrib("bloqueio_attr", "Bloqueio soma", "", true),
          [["pv", "+ PV"], ["pe", "+ PE"], ["san", "+ SAN"], ["defesa", "+ Defesa"], ["esquiva", "+ Esquiva"], ["bloqueio", "+ Bloqueio"], ["desl", "+ Desl. (m)"], ["carga", "+ Carga"]]
            .map(([k, r]) => rotulado(r, numero("aj-" + k, a, k, r)))));
    }

    /* ---------- modificadores ---------- */
    const efeito = (m) => [m.d ? `${m.d > 0 ? "+" : ""}${m.d}d20` : "", m.v ? `${m.v > 0 ? "+" : ""}${m.v}` : "", m.dado ? "+" + m.dado : "", m.m ? "Crít.: " + m.m : "", m.x ? "Mult.: +" + m.x : ""].filter(Boolean).join(" ");
    function degrau(grupoMod, chave, rotulo) {
      const t = (f.temp[grupoMod] = f.temp[grupoMod] || {});
      const passo = (d) => botao(d > 0 ? "+" : "−", () => { t[chave] = n(t[chave]) + d; mudou(); }, "botao-secundario");
      return el("div", { class: "op-campo" }, el("span", { texto: rotulo }), el("div", { class: "op-degrau" }, passo(-1), numero(`tmp-${grupoMod}-${chave}`, t, chave, rotulo), passo(1)));
    }
    function painelMods(g) {
      const lista = c.modificadores.filter((m) => m.grupo === g && !f.ocultos.includes(m.id));
      const nome = el("input", { id: "mn-" + g, maxlength: 60, placeholder: "Nome do modificador", disabled: !pode });
      const extra = (k, r, tipo = "number") => { const i = el("input", { id: `m${k}-${g}`, type: tipo, disabled: !pode }); return [i, rotulado(r, i)]; };
      const campos = { d: extra("d", "d20"), v: extra("v", "Bônus"), dado: g !== "ataque" ? extra("dado", "Dados (ex.: 1d6)", "text") : null,
        m: g === "ataque" ? extra("m", "Margem") : null, x: g === "ataque" ? extra("x", "Mult.") : null };
      if (g === "dano") delete campos.d;
      return el("div", { class: "op-mod" },
        el("div", { class: "op-grade" }, g !== "dano" ? degrau(g, "d", "Dados bônus") : degrau(g, "d", "Dados de dano"), degrau(g, "v", "Valor bônus"),
          g === "ataque" ? [degrau(g, "m", "Margem crítica bônus"), degrau(g, "x", "Multiplicador bônus")] : null),
        lista.map((m) => el("div", { class: "op-mod-linha" },
          marca("md-" + m.id, `${m.nome}  ${efeito(m)}`, f.ativos.includes(m.id), (v) => { f.ativos = f.ativos.filter((x) => x !== m.id); if (v) f.ativos.push(m.id); }),
          botao("✕", () => { if (m.auto) f.ocultos.push(m.id); else f.mods = f.mods.filter((x) => x.id !== m.id); f.ativos = f.ativos.filter((x) => x !== m.id); mudou(); }, "botao-secundario"))),
        dobra("novo-mod-" + g, "Criar modificador", {}, nome, el("div", { class: "op-grade" }, Object.values(campos).filter(Boolean).map((x) => x[1])),
          botao("Adicionar", () => {
            if (!nome.value.trim()) return;
            const m = { id: uid(), grupo: g, nome: nome.value.trim() };
            for (const [k, x] of Object.entries(campos)) if (x && x[0].value.trim()) m[k] = k === "dado" ? x[0].value.trim() : n(x[0].value);
            f.mods.push(m); f.ativos.push(m.id); mudou();
          })),
        c.modificadores.some((m) => m.grupo === g && f.ocultos.includes(m.id)) ? botao("Restaurar prontos", () => { f.ocultos = []; mudou(); }, "botao-secundario") : null);
    }

    /* ---------- coluna 2: perícias ---------- */
    function pericias() {
      const rolar = (x) => (x.dados > 0 ? `${x.dados}d20` : `${2 - x.dados}d20 pior`);
      return el("section", { class: "op-coluna" }, el("h2", { texto: "Perícias" }),
        dobra("mod-teste", "Modificador de testes", { class: "op-ajustes" }, painelMods("teste")),
        el("div", { class: "op-rolagem" }, el("table", { class: "op-pericias" },
          el("thead", {}, el("tr", {}, ["Perícia", "Dados", "Bônus", "Treino", "Outros"].map((t) => el("th", { texto: t })))),
          el("tbody", {}, c.pericias.map((x) => el("tr", { class: x.treino ? "treinada" : x.bloqueada ? "bloqueada" : "" },
            el("td", {}, botao(x.nome + (x.carga ? "+" : "") + (x.treinada ? "*" : ""), () => rolar(`Teste de ${x.nome}`, { modo: "manter", dados: x.dados, expr: `${x.total >= 0 ? "+" : ""}${x.total}${x.extra.map((d) => " +" + d).join("")}` }), "op-rolar")),
            el("td", {}, escolha("pa-" + x.nome, x.base, OPC_ATTR, (v) => { f.periciaAttr[x.nome] = v; }, "Atributo de " + x.nome), el("small", { texto: rolar(x) })),
            el("td", { class: x.mod || x.extra.length ? "op-somado" : "" }, el("strong", { texto: (x.total >= 0 ? "+" : "") + x.total }), x.extra.length ? el("small", { texto: " +" + x.extra.join(" +") }) : null),
            el("td", {}, escolha("tr-" + x.nome, x.treino, [0, 5, 10, 15].filter((v) => !x.auto || v >= 5).map((v) => [v, v]), (v) => { f.treino[x.nome] = n(v); }, "Treino em " + x.nome)),
            el("td", {}, numero("ou-" + x.nome, f.outros, x.nome, "Outros em " + x.nome)))))),
        ), el("p", { class: "meta", texto: "+ penalidade de carga · * somente treinada" }));
    }

    /* ---------- coluna 3: abas ---------- */
    function livre() {
      const formula = el("input", { id: "rolar-livre", maxlength: 100, placeholder: "Ex.: 2d20+5 ou 3d6+2", "aria-label": "Rolar dados", disabled: !pode });
      const modo = escolha("rolar-modo", "manter", [["manter", "Rolar e manter (d20)"], ["soma", "Somar dados"]]);
      const ir = () => {
        const v = formula.value.trim(), m = v.match(/^(\d{0,2})d20(.*)$/i);
        if (!v) return;
        rolar("Rolagem livre", modo.value === "manter" && m ? { modo: "manter", dados: n(m[1] || 1), expr: m[2] } : { modo: "soma", expr: v });
      };
      formula.addEventListener("keydown", (e) => { if (e.key === "Enter") ir(); });
      return el("div", { class: "op-linha" }, formula, modo, botao("Rolar", ir));
    }

    function ataques() {
      const combate = dobra("mod-combate", "Modificadores de combate", { class: "op-ajustes" },
        el("div", { class: "subabas" }, [["ataque", "Modificador de ataque"], ["dano", "Modificador de dano"]].map(([k, r]) => {
          const b = el("button", { type: "button", class: "op-aba", "aria-pressed": String(k === modAba), texto: r });
          b.addEventListener("click", () => { modAba = k; desenhar(); });
          return b;
        })), painelMods(modAba));
      const armaDaCasa = daCasa("atk", ["item"], (h) => f.inventario.push(itemProprio({ nome: h.titulo, grupo: "arma", nota: h.texto })), (h) => h.subtipo === "arma");
      if (!c.ataques.length) return [livre(), combate, armaDaCasa, el("p", { class: "estado-vazio", texto: "Adicione armas na aba Inventário e os ataques aparecem aqui." })];
      return [livre(), combate, armaDaCasa, ...c.ataques.map((a) => el("article", { class: "card op-item" },
        el("strong", { texto: a.nome }), el("small", { class: "meta", texto: `Alcance ${a.alcance}${a.tipo ? " · " + a.tipo : ""}` }),
        a.linhas.map((l) => {
          const chave = a.uid + ":" + l.nome, [margem, mult] = l.critico.split("/x").map(Number), crit = criticos.get(chave);
          return el("div", { class: "op-ataque" }, el("span", {}, el("b", { texto: l.nome }), el("small", { texto: l.pericia })),
            botao(`${l.dados > 0 ? l.dados + "d20" : 2 - l.dados + "d20 pior"} ${l.bonus >= 0 ? "+" : ""}${l.bonus}`, async () => {
              const r = await rolar(`${a.nome} — ataque (${l.nome})`, { modo: "manter", dados: l.dados, expr: `${l.bonus >= 0 ? "+" : ""}${l.bonus}` });
              if (r) { criticos.set(chave, r.natural >= margem); desenhar(); }
            }, "op-rolar"),
            botao(l.dano + (crit ? ` ×${mult}` : ""), () => { rolar(`${a.nome} — dano (${l.nome})${crit ? " crítico" : ""}`, { modo: "soma", expr: l.dano, mult: crit ? mult : 1 }); criticos.delete(chave); desenhar(); }, "op-rolar" + (crit ? " critico" : "")),
            el("span", { texto: l.critico }));
        }),
        botao("Editar arma", () => abrirItem(a.uid), "botao-secundario"),
        a.notas ? el("p", { class: "meta", texto: a.notas }) : null))];
    }

    // campo que aparece dentro de uma habilidade que pede escolha
    function campoEscolha(h, tipo, j) {
      const chave = h.chave + "#" + j, id = "sub-" + chave.replace(/[^a-zA-Z0-9]/g, "_");
      const valor = f.sub[chave] || "", grava = (v) => { f.sub[chave] = v; };
      if (tipo === "texto") return rotulado("Detalhe", campo(id, valor, grava));
      const par = (l) => l.map((x) => [x, x]);
      const primeiras = () => op.TRILHAS.filter((t) => t.classe === f.classe && t.nome !== f.trilha).map((t) => t.habs[0]);
      const nomes = (l) => l.map((x) => x.nome);
      const opcoes = {
        origem: ["Origem", () => par(nomes(op.ORIGENS.filter((o) => o.nome !== f.origem)))],
        poderOutraClasse: ["Poder de outra classe", () => par(Object.entries(op.PODERES).filter(([k]) => k !== f.classe && k !== "geral").flatMap(([, l]) => nomes(l)))],
        versatil: ["Poder ou trilha", () => par([...nomes(op.PODERES[f.classe]), ...primeiras()])],
        trilhaPrimeiro: ["Poder", () => par(["Transcender", ...primeiras()])],
        pericia: ["Perícia", () => par(nomes(op.PERICIAS))],
        periciaPerito: ["Perícia", () => par(nomes(op.PERICIAS).filter((x) => x !== "Luta" && x !== "Pontaria"))],
        periciaFoco: ["Perícia", () => par(nomes(op.PERICIAS).filter((x) => x !== "Luta" && x !== "Pontaria"))],
        elemento: ["Elemento", () => par(["Sangue", "Morte", "Conhecimento", "Energia"])],
        ritual: ["Ritual", () => par(f.rituais.map((r) => r.nome).filter(Boolean))],
        arma: ["Arma do inventário", () => c.inv.filter((x) => x.arma).map((x) => [x.it.uid, x.it.apelido || x.it.nome])],
        item: ["Item do inventário", () => c.inv.map((x) => [x.it.uid, x.it.apelido || x.it.nome])],
      }[tipo];
      return rotulado(opcoes[0], escolha(id, valor, [["", "Escolha…"], ...opcoes[1]()], grava));
    }

    function habilidades() {
      const posicao = (h) => { const i = f.ordem.indexOf(h.chave); return i < 0 ? 999 : i; };
      const lista = c.habilidades.map((h, i) => [h, i]).sort((a, b) => posicao(a[0]) - posicao(b[0]) || a[1] - b[1]).map(([h]) => h);
      const chaves = lista.map((h) => h.chave);
      const trocar = (i, d) => { const k = [...chaves]; const j = i + d; if (j < 0 || j >= k.length) return; [k[i], k[j]] = [k[j], k[i]]; f.ordem = k; mudou(); };
      const sel = escolha("novo-poder", "", [["", "Escolha um poder…"], grupo(op.CLASSES[f.classe].nome, op.PODERES[f.classe]), grupo("Gerais", op.PODERES.geral)]);
      const livre = campo("poder-livre", "", () => {}, { rotulo: "Outro poder (paranormal, homebrew…)" });
      return [
        ...lista.map((h, i) => el("article", { class: "card op-item", "data-rolagem": h.nome },
          el("div", { class: "op-topo" }, el("strong", { texto: h.nome }), comSetas(h.nome, () => trocar(i, -1), () => trocar(i, 1))),
          el("small", { class: "meta", texto: h.fonte }), h.texto ? el("p", { class: "texto-quebra", texto: h.texto }) : null,
          (op.ESCOLHAS[h.nome] || []).map((t, j) => campoEscolha(h, t, j)),
          dobra("nota:" + h.chave, f.notas[h.chave] ? "Meu texto ✎" : "Adicionar texto", {},
            campo("nt-" + h.chave.replace(/[^a-zA-Z0-9]/g, "_"), f.notas[h.chave], (v) => { f.notas[h.chave] = v; }, { linhas: 3, rotulo: "Texto sobre " + h.nome })),
          f.notas[h.chave] ? el("p", { class: "texto-quebra", texto: f.notas[h.chave] }) : null,
          h.usuario ? botao("Remover", () => { f.poderes = f.poderes.filter((x) => x.id !== h.usuario.id); mudou(); }, "botao-perigo") : null)),
        daCasa("hab", ["habilidade"], (h) => f.poderes.push({ id: uid(), nome: h.titulo, texto: h.texto, origem: "Homebrew" })),
        rotulado("Adicionar poder", sel), livre,
        botao("Adicionar", () => {
          const achado = [...op.PODERES[f.classe], ...op.PODERES.geral].find((x) => x.nome === sel.value);
          const nome = achado ? achado.nome : livre.value.trim();
          if (!nome) return;
          f.poderes.push({ id: uid(), nome, efeito: achado ? achado.efeito : "" });
          mudou();
        })];
    }

    function rituais() {
      return [...f.rituais.map((r, i) => el("article", { class: "card op-item ritual-" + (r.elemento || "Sangue").toLowerCase() },
        el("div", { class: "op-topo" }, campo("ri-n" + i, r.nome, (v) => { r.nome = v; }, { rotulo: "Nome do ritual" }), comSetas("ritual", () => mover(f.rituais, i, -1), () => mover(f.rituais, i, 1))),
        el("div", { class: "op-linha" },
          rotulado("Círculo", escolha("ri-c" + i, r.circulo || 1, [1, 2, 3, 4].map((x) => [x, x]), (v) => { r.circulo = n(v); })),
          rotulado("Elemento", escolha("ri-e" + i, r.elemento || "Sangue", ["Sangue", "Morte", "Conhecimento", "Energia", "Medo"].map((x) => [x, x]), (v) => { r.elemento = v; }))),
        campo("ri-t" + i, r.texto, (v) => { r.texto = v; }, { linhas: 3, rotulo: "Custo, alcance e efeito" }),
        botao("Remover", () => { f.rituais.splice(i, 1); mudou(); }, "botao-perigo"))),
      daCasa("rit", ["ritual"], (h) => f.rituais.push({ nome: h.titulo, texto: h.texto })),
      botao("Adicionar ritual", () => { f.rituais.push({ nome: "" }); mudou(); })];
    }

    // item criado pelo jogador: leva consigo os próprios números
    function itemProprio({ nome, grupo: g, nota, cat = 0, esp = 1, def = 5, dano = "1d6", margem = 20, mult = 2, classe = "cc", alcance = "" }) {
      const proprio = { nome, grupo: g, cat, esp };
      if (g === "arma") Object.assign(proprio, { dano, margem, mult, classe, alcance, extras: [], tipo: "" });
      if (g === "prot") proprio.def = def;
      return { uid: uid(), nome, qtd: 1, mods: [], nota, proprio };
    }

    function modsDe(x) {
      const b = x.base, m = op.MODS;
      if (x.arma) return b.classe === "fogo" ? m.fogo.filter((y) => y !== "Compensador" || b.extras.includes("auto"))
        : b.nome === "Besta" || b.nome === "Balestra" ? [...m.cc, "Carregador Rápido"] : m.cc;
      if (b.grupo === "prot") return b.nome === "Escudo" ? m.escudo : b.nome === "Proteção pesada" ? m.pesada : m.leve;
      return b.grupo === "municao" && b.nome !== "Cartuchos" ? m.municao : b.grupo === "acessorio" ? m.acessorio : [];
    }

    function item(x, i) {
      const it = x.it, id = "inv" + i;
      const usavel = ["prot", "acessorio", "municao"].includes(x.base.grupo) || it.nome === "Braçadeira reforçada";
      const pr = it.proprio, muda = (obj, k) => (v) => { obj[k] = v; };
      const critico = x.arma ? [rotulado("Margem de ameaça", campo(id + "mg", it.margem || x.base.margem, (v) => { it.margem = v ? Math.max(2, Math.min(20, v)) : ""; }, { tipo: "number" })),
        rotulado("Multiplicador crítico", campo(id + "mu", it.mult || x.base.mult, (v) => { it.mult = v ? Math.max(1, v) : ""; }, { tipo: "number" }))] : null;
      const meu = pr ? [rotulado("Categoria", campo(id + "pc", pr.cat, muda(pr, "cat"), { tipo: "number" })), rotulado("Espaços", campo(id + "pe", pr.esp, (v) => { pr.esp = Number(v) || 0; })),
        x.arma ? [rotulado("Dano base", campo(id + "pd", pr.dano, (v) => { pr.dano = /^\d+d\d+$/.test(v.trim()) ? v.trim() : pr.dano; })),
          rotulado("Uso", escolha(id + "pu", pr.classe, [["cc", "Corpo a corpo"], ["disp", "Disparo"], ["fogo", "Fogo"]], muda(pr, "classe"))),
          rotulado("Alcance", escolha(id + "pa", pr.alcance, [["", "—"], ["Curto", "Curto"], ["Médio", "Médio"], ["Longo", "Longo"]], muda(pr, "alcance")))] : null,
        pr.grupo === "prot" ? rotulado("Defesa", campo(id + "pf", pr.def, muda(pr, "def"), { tipo: "number" })) : null] : null;
      const tipos = x.arma ? [el("h4", { texto: "Tipos de ataque" }),
        el("p", { class: "meta", texto: "Prontos: " + op.tiposDeAtaque(x).filter((t) => !t.proprio).map((t) => t.nome).join(" · ") }),
        (it.tipos || []).map((t, j) => el("div", { class: "op-grade op-mod-linha" },
          rotulado("Nome", campo(`${id}t${j}n`, t.nome, muda(t, "nome"))),
          rotulado("Perícia", escolha(`${id}t${j}p`, t.pericia || (x.base.classe === "cc" ? "Luta" : "Pontaria"), op.PERICIAS.map((y) => [y.nome, y.nome]), muda(t, "pericia"))),
          rotulado("Dano (ex.: 2d6)", campo(`${id}t${j}d`, t.dano, (v) => { t.dano = /^\d+d\d+$/.test(v.trim()) ? v.trim() : ""; })),
          [["d", "d20"], ["v", "Bônus"], ["extra", "Dados extras"], ["margem", "Margem"], ["mult", "Mult."]].map(([k, r]) => rotulado(r, numero(`${id}t${j}${k}`, t, k, r))),
          botao("Apagar ataque", () => { it.tipos.splice(j, 1); mudou(); }, "botao-perigo"))),
        botao("Adicionar ataque", () => { (it.tipos = it.tipos || []).push({ nome: "Novo ataque" }); mudou(); })] : null;
      const perSel = (k) => rotulado("Perícia", escolha(id + k, it[k] || "", [["", "—"], ...op.PERICIAS.filter((y) => !["Luta", "Pontaria"].includes(y.nome)).map((y) => [y.nome, y.nome])], (v) => { it[k] = v; }));
      const resumo = x.arma ? `${x.base.dano} · ${it.margem || x.base.margem}/x${it.mult || x.base.mult}${x.base.alcance ? " · " + x.base.alcance : ""} · ` : "";
      const linha = el("div", { class: "card op-linha-item" },
        dobra("inv:" + it.uid, [el("strong", { texto: it.apelido || it.nome }), el("small", { class: "meta", texto: ` ${resumo}cat. ${["0", "I", "II", "III", "IV"][x.cat] || x.cat} · ${x.esp} esp.${x.qtd > 1 ? " · ×" + x.qtd : ""}` })], {},
          el("p", { class: "meta", texto: x.mods.length ? "Modificações: " + x.mods.join(", ") : "Sem modificações." }),
          it.nota ? el("p", { class: "texto-quebra", texto: it.nota }) : null,
          botao("Remover item", async () => { if (await confirmar({ titulo: "Remover item?", texto: it.nome, rotulo: "Remover" })) { f.inventario.splice(i, 1); mudou(); } }, "botao-perigo")),
        usavel ? marca(id + "uso", "Em uso", !!it.uso, (v) => { it.uso = v; }) : null,
        botao("Editar", () => abrirItem(it.uid), "botao-secundario"),
        comSetas(it.nome, () => mover(f.inventario, i, -1), () => mover(f.inventario, i, 1)));
      const secao = (titulo, ...itens) => (itens.flat(Infinity).some(Boolean) ? [el("h4", { texto: titulo }), el("div", { class: "op-grade" }, itens)] : null);
      const edicao = () => [
        el("div", { class: "op-topo" }, el("h3", { texto: it.apelido || it.nome }), el("button", { type: "button", class: "botao botao-pequeno", "data-fechar": "1", texto: "Fechar ✕" })),
        secao("Informações gerais",
          rotulado("Nome", campo(id + "ap", it.apelido || it.nome, (v) => { it.apelido = v; })),
          rotulado("Quantidade", campo(id + "q", it.qtd || 1, (v) => { it.qtd = Math.max(1, v); }, { tipo: "number" })),
          rotulado("Ajuste de categoria", numero(id + "cat", it, "ajusteCat")),
          it.nome === "Item personalizado" && !pr ? rotulado("Espaços", campo(id + "esp", it.esp ?? 1, (v) => { it.esp = v; })) : null,
          meu, x.base.grupo === "acessorio" ? [perSel("pericia"), x.mods.includes("Função Adicional") ? perSel("pericia2") : null] : null),
        x.arma ? secao("Ataque e crítico", rotulado("+ ataque", numero(id + "atk", it, "atk")), rotulado("+ dano", numero(id + "dano", it, "dano")), critico) : null,
        modsDe(x).length ? [el("h4", { texto: "Modificações" }), el("div", { class: "op-mods" }, modsDe(x).map((m) => marca(id + m, m, x.mods.includes(m), (v) => {
          let lista = x.mods.filter((y) => y !== m);
          if (v) lista = lista.filter((y) => !(m === "Reforçada" && y === "Discreta") && !(m === "Discreta" && y === "Reforçada")).concat(m);
          it.mods = lista;
        })))] : null,
        tipos];
      return { linha, edicao };
    }

    function inventario() {
      const por = (g) => op.ITENS.filter((x) => x.grupo === g);
      const sel = escolha("novo-item", "", [["", "Escolha um item…"],
        ...["simples", "tática", "pesada"].map((g) => grupo("Armas " + g + "s", op.ARMAS.filter((a) => a.prof === g))),
        grupo("Proteções", por("prot")), grupo("Acessórios", por("acessorio")), grupo("Munições", por("municao")), grupo("Equipamento geral", por("geral")), grupo("Itens paranormais", por("paranormal"))]);
      return [
        el("div", { class: "op-linha" }, caixa("Carga", `${c.usado}/${c.limite}`, "máx. " + c.limite * 2), rotulado("Prestígio (PP)", campo("pp", f.pp, (v) => { f.pp = Math.max(0, v); }, { tipo: "number" })),
          caixa("Patente", c.patente, "crédito " + c.credito)),
        el("table", { class: "op-pericias" }, el("tbody", {},
          el("tr", {}, ["Categoria", "0", "I", "II", "III", "IV"].map((t) => el("th", { texto: t }))),
          el("tr", {}, el("td", { texto: "Você tem" }), el("td", { texto: c.inv.filter((x) => x.cat === 0).reduce((s2, x) => s2 + x.qtd, 0) }), c.contagem.map((q, i) => el("td", { class: q > c.limites[i] ? "op-excesso" : "", texto: q }))),
          el("tr", {}, el("td", { texto: "Permitido" }), el("td", { texto: "∞" }), c.limites.map((l) => el("td", { texto: l }))))),
        ...c.inv.map((x, i) => item(x, i).linha),
        rotulado("Adicionar item", sel),
        botao("Adicionar", () => { if (sel.value) { f.inventario.push({ uid: uid(), nome: sel.value, qtd: 1, mods: [] }); mudou(); } }),
        daCasa("inv", ["item"], (h) => f.inventario.push(itemProprio({ nome: h.titulo, nota: h.texto, grupo: { arma: "arma", protecao: "prot", acessorio: "acessorio", municao: "municao", paranormal: "paranormal" }[h.subtipo] || "geral" }))),
        criarItem()];
    }

    function criarItem() {
      const nome = el("input", { id: "ni-nome", maxlength: 80, disabled: !pode });
      const tipo = escolha("ni-tipo", "geral", [["geral", "Equipamento geral"], ["arma", "Arma"], ["prot", "Proteção"], ["acessorio", "Acessório"], ["municao", "Munição"], ["paranormal", "Paranormal"]]);
      return dobra("novo-item", "Criar item próprio", { class: "op-ajustes" }, rotulado("Nome", nome), rotulado("Tipo", tipo),
        el("p", { class: "meta", texto: "Depois de criar, abra o item para definir categoria, espaços, dano e crítico." }),
        botao("Criar", () => { if (nome.value.trim()) { f.inventario.push(itemProprio({ nome: nome.value.trim(), grupo: tipo.value })); mudou(); } }));
    }

    function descricao() {
      const d = f.descricao;
      return [["idade", "Idade", 1], ["aparencia", "Aparência", 3], ["personalidade", "Personalidade", 3], ["historico", "Histórico", 4], ["objetivo", "Objetivo", 2], ["notas", "Anotações", 4]]
        .map(([k, r, linhas]) => rotulado(r, campo("d-" + k, d[k], (v) => { d[k] = v; }, { linhas })))
        .concat(daCasa("desc", ["variado"], (h) => { d.notas = [d.notas, `${h.titulo}\n${h.texto}`].filter(Boolean).join("\n\n"); }) || "");
    }

    function painel() {
      const conteudo = { Ataques: ataques, Habilidades: habilidades, Rituais: rituais, "Inventário": inventario, "Descrição": descricao }[aba]();
      return el("section", { class: "op-coluna" },
        el("div", { class: "subabas", role: "group", "aria-label": "Seções da ficha" }, ABAS.map((a) => {
          const b = el("button", { type: "button", class: "op-aba", "aria-pressed": String(a === aba), texto: a });
          b.addEventListener("click", () => { aba = a; desenhar(); });
          return b;
        })),
        el("div", { class: "op-conteudo" }, conteudo));
    }

    function abrirItem(uidItem) {
      editando = uidItem;
      desenhar();
      if (!dialogo.open) dialogo.showModal();
    }
    dialogo.addEventListener("click", (e) => { if (e.target === dialogo || e.target.closest("[data-fechar]")) dialogo.close(); });

    // redesenha tudo, devolvendo o foco e a rolagem para onde estavam
    function desenhar() {
      const foco = raiz.contains(document.activeElement) || dialogo.contains(document.activeElement) ? document.activeElement.id : "";
      const rolado = dialogo.scrollTop;
      const y = window.scrollY;
      delete f.abertoAjustes;
      c = op.calcular(f);
      raiz.replaceChildren(aviso,
        c.avisos.length ? el("ul", { class: "op-avisos" }, c.avisos.map((t) => el("li", { texto: t }))) : null || "",
        escolhas(),
        el("div", { class: "op-ficha" }, identidade(), pericias(), painel()));
      const i = c.inv.findIndex((x) => x.it.uid === editando);
      if (i >= 0) dialogo.replaceChildren(el("div", { class: "dialogo-corpo" }, item(c.inv[i], i).edicao()));
      else if (dialogo.open) dialogo.close();
      if (window.app.dados) window.app.dados.ligar(raiz.querySelector(".op-conteudo"), ctx);
      const volta = foco && (raiz.querySelector("#" + CSS.escape(foco)) || dialogo.querySelector("#" + CSS.escape(foco)));
      dialogo.scrollTop = rolado;
      if (volta) volta.focus({ preventScroll: true });
      window.scrollTo(0, y);
    }

    desenhar();
    db.from("homebrews").select("id, titulo, texto, categoria, subtipo").order("titulo").then(({ data }) => { if (data && data.length) { casa = data; desenhar(); } });
    // primeira abertura de um personagem novo: já grava os máximos calculados
    if (pode && !p.ficha?.classe && antigos.vida_max === undefined) salvarJa();
  };
})();

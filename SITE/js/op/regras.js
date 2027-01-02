/* ORDEM PARANORMAL — cálculos. Recebe a ficha salva e devolve tudo o que é derivado (sem tocar na tela). */
(() => {
  const D = window.app.op;
  const n = (v) => Number(v) || 0;
  const ALCANCES = ["Curto", "Médio", "Longo", "Extremo"];
  const maisDados = (dado, extra) => dado.replace(/(\d+)d/g, (_, q) => `${+q + extra}d`);

  function calcular(f) {
    const cl = D.CLASSES[f.classe], sobrev = f.classe === "sobrevivente";
    const nex = n(f.nex) || 5, estagio = n(f.estagio) || 1;
    const nivel = sobrev ? estagio : nex >= 99 ? 20 : Math.max(1, Math.floor(nex / 5));
    const attr = Object.fromEntries(["agi", "for", "int", "pre", "vig"].map((k) => [k, n(f.attr[k])]));
    const aj = f.ajustes || {};
    const origem = D.ORIGENS.find((o) => o.nome === f.origem);
    const trilha = D.TRILHAS.find((t) => t.classe === f.classe && t.nome === f.trilha);
    const marcos = sobrev ? [2, 4] : [10, 40, 65, 99];
    const ganhas = trilha ? trilha.habs.filter((_, i) => (sobrev ? estagio : nex) >= marcos[i]) : [];
    const tem = (efeito) => trilha && trilha.efeito === efeito && ganhas.length > 0;

    const e = { pv: 0, pvNivel: 0, pe: 0, sanNivel: 0, def: 0, desl: 0, carga: 0, danoCC: 0, danoFogo: 0, pericia: {}, treina: [], prof: new Set(cl.prof), transcender: 0, treinos: 0, limite: 0 };
    const somaPericia = (p, v) => { e.pericia[p] = (e.pericia[p] || 0) + v; };
    const treinadas = new Set(), reforco = [];
    const sub_ = f.sub || {}, achaPoder = (nome) => [...Object.values(D.PODERES).flat()].find((x) => x.nome === nome);
    const aplicar = (efeitos) => (efeitos || "").split(",").filter(Boolean).forEach((x) => {
      const [k, a, b] = x.split(":");
      if (k === "p") reforco.push(a);
      else if (k === "pericia") somaPericia(a, +b);
      else if (k === "prof") e.prof.add(a);
      else if (["pv", "pvNivel", "pe", "sanNivel", "def", "desl", "carga", "danoCC", "danoFogo"].includes(k)) e[k] += +a;
      else if (k === "transcender") e.transcender++;
      else if (k === "treino") e.treinos++;
      else e[k] = (e[k] || 0) + 1;
    });
    if (origem) { origem.pericias.forEach((p) => treinadas.add(p)); aplicar(origem.efeito); }
    cl.fixas.forEach((p) => treinadas.add(p));
    const falta = [];
    cl.escolhas.forEach((op, i) => { const v = (f.escolhas || [])[i]; if (v) treinadas.add(v); else falta.push(op.join(" ou ")); });
    (f.poderes || []).forEach((p) => aplicar(p.efeito));
    if (tem("choque")) e.pvNivel += 1;
    if (tem("tecnico")) e.cargaInt = 1;
    if (tem("muambeiro")) e.carga += 5;
    if (tem("iniciativa")) somaPericia("Iniciativa", 5);
    if (tem("infiltrador") && nex >= 40) { somaPericia("Atletismo", 5); somaPericia("Crime", 5); }
    if (tem("elite")) e.prof.add("longa");
    if (tem("durao")) e.pv += estagio >= 3 ? 6 : 4;

    // Habilidades: as automáticas, as escolhidas pelo jogador e as que vêm de dentro de outras
    const habilidades = [];
    const nova = (h) => habilidades.push({ ...h, chave: h.chave || h.fonte + ":" + h.nome });
    if (origem) nova({ nome: origem.poder, fonte: "Origem", texto: origem.resumo });
    cl.habs.filter(([m]) => (sobrev ? estagio >= m : nex >= m)).forEach(([, nome, texto]) => nova({ nome, fonte: cl.nome, texto }));
    if (!sobrev && nex >= 50) nova({ nome: "Versatilidade", fonte: cl.nome, texto: "Um poder da classe ou o primeiro de outra trilha." });
    ganhas.forEach((nome) => nova({ nome, fonte: trilha.nome, texto: "" }));
    (f.poderes || []).forEach((p) => nova({ nome: p.nome, fonte: p.origem || "Poder", texto: p.texto || "", chave: p.id, usuario: p }));

    const picks = [];
    for (let i = 0; i < habilidades.length; i++) {
      const h = habilidades[i];
      (D.ESCOLHAS[h.nome] || []).forEach((tipo, j) => {
        const chave = h.chave + "#" + j, v = sub_[chave];
        if (!v) return;
        if (tipo === "pericia") picks.push({ v, upgrade: h.nome === "Treinamento em Perícia" });
        if (tipo === "periciaFoco") e.foco = [...(e.foco || []), v];
        if (tipo === "origem") {
          const o = D.ORIGENS.find((x) => x.nome === v);
          if (o) { aplicar(o.efeito); nova({ nome: o.poder, fonte: h.nome, texto: o.resumo }); }
        }
        if (["poderOutraClasse", "versatil", "trilhaPrimeiro"].includes(tipo)) {
          const poder = achaPoder(v);
          if (poder) aplicar(poder.efeito);
          nova({ nome: v, fonte: h.nome, texto: "" });
        }
      });
    }
    const escolhidas = (nome) => habilidades.filter((h) => h.nome === nome).flatMap((h) => (D.ESCOLHAS[nome] || []).map((_, j) => sub_[h.chave + "#" + j])).filter(Boolean);
    const itemDe = (nome) => escolhidas(nome)[0] || null;

    // perícia dada por poder: treina; se já era treinada, +2
    const manual = f.treino || {};
    const soHab = new Set();
    reforco.forEach((p) => { if (treinadas.has(p) || n(manual[p])) somaPericia(p, 2); else { treinadas.add(p); soHab.add(p); } });
    // perícias escolhidas dentro de habilidades: treinam; Treinamento em Perícia também sobe o grau
    const grau = {};
    let subidas = 0;
    picks.forEach(({ v, upgrade }) => {
      const atual = grau[v] || Math.max(n(manual[v]), treinadas.has(v) ? 5 : 0);
      if (!atual) { grau[v] = 5; treinadas.add(v); }
      else if (upgrade && atual === 5 && nex >= 35) { grau[v] = 10; subidas++; }
      else if (upgrade && atual === 10 && nex >= 70) { grau[v] = 15; subidas++; }
    });

    // Recursos: inicial da classe + (por nível) × níveis além do primeiro
    const attrPV = aj.pv_attr || "vig", attrPE = aj.pe_attr || "pre", attrSAN = aj.san_attr || "";
    const sobe = nivel - 1;
    const passo = sobrev ? { pv: cl.pv[1], pe: cl.pe[1] } : { pv: cl.pv[1] + attr[attrPV], pe: cl.pe[1] + attr[attrPE] };
    let pv = cl.pv[0] + attr[attrPV] + passo.pv * sobe + e.pv + e.pvNivel * nivel + n(aj.pv);
    let pe = cl.pe[0] + attr[attrPE] + passo.pe * sobe + e.pe + n(aj.pe);
    if (e.universitario) { pe += 1 + Math.floor(sobe / 2); e.limite += 1; }
    if (e.peMeio) pe += Math.floor(nivel / 2);
    // Transcender não dá a Sanidade daquele nível; Cultista começa com metade
    let san = (e.sanMetade ? Math.floor(cl.san[0] / 2) : cl.san[0]) + cl.san[1] * Math.max(0, sobe - e.transcender) + e.sanNivel * nivel + n(aj.san) + (attrSAN ? attr[attrSAN] : 0);

    // Inventário
    const inv = (f.inventario || []).map((it) => {
      const base = it.proprio || D.ARMAS.find((a) => a.nome === it.nome) || D.ITENS.find((a) => a.nome === it.nome) || { cat: 0, esp: 1, grupo: "geral" };
      const arma = !!base.dano, mods = it.mods || [];
      let esp = it.esp === undefined || it.esp === "" ? base.esp : n(it.esp);
      if (mods.includes("Discreta") || mods.includes("Discreto")) esp -= 1;
      if (mods.includes("Blindada")) esp += 1;
      if (mods.includes("Reforçada")) esp += 1;
      const marcoFav = nex >= 99 ? 3 : nex >= 40 ? 2 : 1;
      const desconto = (itemDe("A Favorita") === it.uid ? marcoFav : 0) + (itemDe("Ferramentas Favoritas") === it.uid ? 1 : 0) + (itemDe("Mochila de Utilidades") === it.uid ? 1 : 0);
      if (itemDe("Mochila de Utilidades") === it.uid) esp -= 1;
      const cat = Math.max(0, base.cat + mods.length + n(it.ajusteCat) - desconto);
      return { it, base, arma, mods, esp: Math.max(0, esp), cat, qtd: Math.max(1, n(it.qtd) || 1) };
    });
    const usado = inv.reduce((s, x) => s + x.esp * x.qtd, 0);
    const limite = (attr.for > 0 ? 5 * attr.for : 2) + e.carga + (e.cargaInt ? attr.int : 0) + (inv.some((x) => x.it.nome === "Mochila militar") ? 2 : 0) + n(aj.carga);
    const sobrecarga = usado > limite;

    const emUso = inv.filter((x) => x.it.uso);
    const prots = emUso.filter((x) => x.base.grupo === "prot");
    const corpo = prots.filter((x) => x.it.nome !== "Escudo" && !x.it.proprio), escudo = prots.find((x) => x.it.nome === "Escudo");
    const propria = prots.filter((x) => x.it.proprio).reduce((s, x) => s + n(x.base.def), 0);
    const valorProt = (x, b) => b + (x && x.mods.includes("Reforçada") ? 2 : 0);
    const pesada = corpo.some((x) => x.it.nome === "Proteção pesada");
    let protDef = corpo.reduce((m, x) => Math.max(m, valorProt(x, x.it.nome === "Proteção pesada" ? 10 : 5)), 0) + (escudo ? valorProt(escudo, 2) : 0) + propria;
    let rd = corpo.some((x) => x.mods.includes("Blindada")) ? 5 : pesada ? 2 : 0;
    if (pesada && e.tanque) { protDef += 2; rd += 2; }
    const temProf = (x) => (x.it.nome === "Proteção leve" ? e.prof.has("leve") || e.prof.has("pesada-prot") : e.prof.has("pesada-prot"));
    const semProf = prots.filter((x) => !temProf(x)).map((x) => x.it.nome);

    // Itens com bônus em perícia não somam entre si: vale o maior. No máximo duas vestimentas.
    const item = {};
    let vestes = 0;
    emUso.filter((x) => x.base.grupo === "acessorio").forEach((x) => {
      if (x.it.nome === "Vestimenta" && ++vestes > 2) return;
      const v = x.mods.includes("Aprimorado") ? 5 : 2;
      [[x.it.pericia, v], [x.mods.includes("Função Adicional") ? x.it.pericia2 : "", 2]].forEach(([p, b]) => {
        if (p && p !== "Luta" && p !== "Pontaria") item[p] = Math.max(item[p] || 0, b);
      });
    });

    const pericias = D.PERICIAS.map((p) => {
      const base = (f.periciaAttr || {})[p.nome] || p.attr;
      const treino = Math.max(n(manual[p.nome]), treinadas.has(p.nome) ? 5 : 0, grau[p.nome] || 0);
      const carga = p.carga && (sobrecarga || pesada) ? -5 : 0;
      const outros = n((f.outros || {})[p.nome]);
      const bonus = treino + outros + (e.pericia[p.nome] || 0) + (item[p.nome] || 0) + carga;
      return { ...p, base, treino, auto: treinadas.has(p.nome), soHab: soHab.has(p.nome) && !picks.some((k) => k.v === p.nome), outros, bonus, dados: attr[base] + (e.foco || []).filter((x) => x === p.nome).length, extra: [], bloqueada: p.treinada && !treino };
    });
    const per = (nome) => pericias.find((p) => p.nome === nome);

    const defesa = 10 + attr[aj.def_attr || "agi"] + protDef + e.def + n(aj.defesa) - (sobrecarga ? 5 : 0);
    const esquiva = defesa + (per("Reflexos").treino ? per("Reflexos").bonus : 0) + n(aj.esquiva);
    const extraBloq = aj.bloqueio_attr ? attr[aj.bloqueio_attr] : tem("choque") ? attr.vig : 0;
    const bloqueio = (per("Fortitude").treino ? per("Fortitude").bonus : 0) + extraBloq + (emUso.some((x) => x.it.nome === "Braçadeira reforçada") ? 2 : 0) + n(aj.bloqueio);
    const deslocamento = Math.max(0, 9 + e.desl + n(aj.desl) - (sobrecarga ? 3 : 0));

    const ctx = { habilidades, escolhidas };
    const todos = D.modificadores(f, ctx), ligados = new Set(f.ativos || []);
    const ativos = todos.filter((m) => ligados.has(m.id));
    const temp = f.temp || {}, tt = temp.teste || {}, ta = temp.ataque || {}, td = temp.dano || {};

    // modificadores de teste marcados entram nas perícias a que se aplicam
    const vale = (m, p) => (!m.p || !m.p.length || m.p.includes(p.nome)) && (!m.attrs || m.attrs.includes(p.base)) && !(m.exceto || []).includes(p.nome) && (!m.destreinada || !p.treino);
    pericias.forEach((p) => {
      const l = ativos.filter((m) => m.grupo === "teste" && vale(m, p));
      p.mod = l.reduce((s, m) => s + n(m.v), 0) + n(tt.v);
      // bônus de "treinado/veterano/expert" não somam entre si
      const graus = l.filter((m) => m.destreinada).map((m) => n(m.v));
      if (graus.length > 1) p.mod -= graus.reduce((s, v) => s + v, 0) - Math.max(...graus);
      p.dados += l.reduce((s, m) => s + n(m.d), 0) + n(tt.d);
      p.extra = l.map((m) => m.dado).filter(Boolean);
      p.total = p.bonus + p.mod;
    });

    // Ataques: cada arma gera uma linha por tipo de ataque
    const ataques = inv.filter((x) => x.arma).map((x) => {
      const a = x.base, m = x.mods, extras = a.extras || [], trabalho = itemDe("Ferramenta de Trabalho") === x.it.uid, favorita = itemDe("A Favorita") === x.it.uid && nex >= 99;
      const muni = inv.filter((y) => y.base.grupo === "municao" && y.it.uso && extras.includes({ "Balas curtas": "curta", "Balas longas": "longa", Cartuchos: "cartucho" }[y.it.nome]));
      const notas = [];
      if (a.prof && !e.prof.has(a.prof) && !((e.balistica && a.classe === "fogo" || e.ninja && a.classe !== "fogo") && a.prof === "tática") && !(e.prof.has("longa") && extras.includes("longa"))) notas.push("Sem proficiência: −2d20");
      let alcance = a.alcance;
      if (m.includes("Mira Telescópica") && alcance) alcance = ALCANCES[Math.min(3, ALCANCES.indexOf(alcance) + 1)];
      const linhas = D.tiposDeAtaque(x).map((t) => {
        const cc = t.cc || (t.pericia === "Luta"), fogo = a.classe === "fogo" && !t.cc;
        const pericia = per(t.pericia) || per("Luta");
        const agil = extras.includes("agil") && a.classe === "cc" && attr.agi > attr[pericia.base];
        const dados = (agil ? attr.agi : attr[pericia.base]) + n(t.d) + ativos.filter((y) => y.grupo === "ataque").reduce((s, y) => s + n(y.d), 0) + n(ta.d);
        const bonus = pericia.bonus + (t.cc ? 0 : (m.includes("Certeira") ? 2 : 0) + (m.includes("Alongada") ? 2 : 0) + n(x.it.atk) + (trabalho ? 1 : 0)) + n(t.v)
          + ativos.filter((y) => y.grupo === "ataque").reduce((s, y) => s + n(y.v), 0) + n(ta.v);
        let dano = t.dano;
        const maisDado = (t.cc ? 0 : (m.includes("Calibre Grosso") ? 1 : 0) + (favorita ? 1 : 0)) + (e.golpePesado && cc ? 1 : 0) + n(t.extra) + n(td.d);
        if (maisDado) dano = maisDados(dano, maisDado);
        let soma = t.cc ? 0 : n(x.it.dano) + (m.includes("Cruel") ? 2 : 0) + (trabalho ? 1 : 0);
        if (cc || a.classe === "arr" || extras.includes("forca")) soma += agil ? attr.agi : attr.for;
        if (cc) soma += e.danoCC;
        if (fogo) soma += e.danoFogo;
        if ((e.balistica && fogo || e.ninja && !fogo) && a.prof === "tática") soma += 2;
        if (tem("elite") && fogo && extras.includes("longa")) soma += attr.int;
        const marcados = ativos.filter((y) => y.grupo === "dano");
        soma += marcados.reduce((s, y) => s + n(y.v), 0) + n(td.v);
        const mais = [...(fogo && muni.some((y) => y.mods.includes("Explosiva")) ? ["2d6"] : []), ...marcados.map((y) => y.dado).filter(Boolean)];
        const atk = ativos.filter((y) => y.grupo === "ataque");
        const margemBase = t.margem ? n(t.margem) : n(x.it.margem) || a.margem;
        const margem = margemBase - (t.cc ? 0 : (m.includes("Perigosa") ? 2 : 0) + (m.includes("Mira Laser") ? 2 : 0) + (trabalho ? 1 : 0) + (favorita ? 2 : 0)) - atk.reduce((s, y) => s + n(y.m), 0) - n(ta.m);
        const mult = (t.mult ? n(t.mult) : n(x.it.mult) || a.mult) + (fogo && muni.some((y) => y.mods.includes("Dum Dum")) ? 1 : 0) + atk.reduce((s, y) => s + n(y.x), 0) + n(ta.x);
        return { nome: t.nome, pericia: t.pericia, dados, bonus, dano: dano + (soma ? (soma > 0 ? "+" : "") + soma : "") + mais.map((d) => " +" + d).join(""), critico: `${Math.max(2, margem)}/x${mult}` };
      });
      return { uid: x.it.uid, nome: x.it.apelido || x.it.nome, alcance: alcance || "—", tipo: a.tipo || "", notas: notas.join(" · "), linhas };
    });

    // Conferência das escolhas
    const avisos = [];
    const soma = Object.values(attr).reduce((s, v) => s + v, 0);
    const aumentos = sobrev ? (estagio >= 3 ? 1 : 0) : [20, 50, 80, 95].filter((m) => nex >= m).length;
    const esperado = 5 + (sobrev ? 3 : 4) + aumentos;
    if (soma !== esperado) avisos.push(`Atributos somam ${soma}; pelas regras seriam ${esperado}.`);
    const nTrein = pericias.filter((p) => p.treino && !p.soHab).length;
    const qtd = (origem ? 2 : 0) + cl.fixas.length + cl.escolhas.length + cl.livre + attr.int + e.treinos * 2 - subidas;
    if (nTrein !== qtd) avisos.push(`Perícias treinadas: ${nTrein} de ${qtd} previstas.`);
    if (!sobrev) {
      const graus = [35, 70].filter((m) => nex >= m).length * (cl.graus + attr.int) + subidas;
      const sobem = pericias.reduce((s, p) => s + Math.max(0, p.treino / 5 - 1), 0);
      if (graus !== sobem) avisos.push(`Aumentos de grau de treinamento: ${sobem} de ${graus}.`);
    }
    if (falta.length) avisos.push("Escolha da classe pendente: " + falta.join("; ") + ".");
    if (!sobrev && nex >= 10 && !trilha) avisos.push("Escolha uma trilha.");
    if (sobrecarga) avisos.push(`Sobrecarregado: −5 na Defesa e em perícias de carga, −3m.${usado > 2 * limite ? " Acima do dobro do limite!" : ""}`);
    if (semProf.length) avisos.push(`Sem proficiência em ${semProf.join(", ")}: −2d20 em testes de Força e Agilidade.`);
    if (emUso.filter((x) => x.it.nome === "Vestimenta").length > 2) avisos.push("Só duas vestimentas dão bônus ao mesmo tempo.");

    let pat = 0;
    D.PATENTES.forEach((p, i) => { if (n(f.pp) >= p[0]) pat = i; });
    const contagem = [1, 2, 3, 4].map((c) => inv.filter((x) => x.cat === c).reduce((s, x) => s + x.qtd, 0));
    contagem.forEach((q, i) => { if (q > D.PATENTES[pat][3][i]) avisos.push(`Categoria ${"I II III IV".split(" ")[i]}: ${q} itens, a patente permite ${D.PATENTES[pat][3][i]}.`); });
    if (inv.some((x) => x.cat > 4)) avisos.push("Há item acima da categoria IV.");
    const credito = D.PATENTES[Math.min(4, pat + (e.credito ? (pat === 0 ? 1 : 2) : 0))][2];

    const peTurno = (sobrev ? 1 : nivel) + e.limite;
    return { attr, nivel, pv: Math.max(1, pv), pe: Math.max(0, pe), san: Math.max(0, san), peTurno, defesa, esquiva, bloqueio, rd, deslocamento, pericias, ataques, habilidades, inv, usado, limite, avisos, contagem, modificadores: todos, escolhidas, patente: D.PATENTES[pat][1], credito, limites: D.PATENTES[pat][3] };
  }
  window.app.op.calcular = calcular;
})();

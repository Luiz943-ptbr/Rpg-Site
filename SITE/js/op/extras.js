/* ORDEM PARANORMAL — habilidades que pedem uma escolha, modificadores e tipos de ataque prontos. */
(() => {
  const op = window.app.op;
  const n = (v) => Number(v) || 0;

  // habilidade -> o que o jogador precisa escolher (cada item vira um campo na ficha)
  op.ESCOLHAS = {
    "Flashback": ["origem"],
    "Especialista Diletante": ["poderOutraClasse"],
    "Versatilidade": ["versatil"],
    "Ele Me Ensina": ["trilhaPrimeiro"],
    "Treinamento em Perícia": ["pericia", "pericia"],
    "Vislumbres do Passado": ["pericia", "pericia"],
    "Luta ou Fuga": ["pericia"],
    "Perito": ["periciaPerito", "periciaPerito"],
    "Foco em Perícia": ["periciaFoco"],
    "Especialista em Elemento": ["elemento"],
    "Mestre em Elemento": ["elemento"],
    "Ser Amaldiçoado": ["elemento"],
    "Ritual Predileto": ["ritual"],
    "A Favorita": ["arma"],
    "Ferramenta de Trabalho": ["arma"],
    "Ferramentas Favoritas": ["item"],
    "Mochila de Utilidades": ["item"],
    "Transcender": ["texto"],
    "Parceiro": ["texto"],
    "Companheiro Animal": ["texto"],
  };

  /* Modificadores prontos. grupo: teste | ataque | dano.
     d = d20 a mais, v = bônus fixo, dado = dados extras, m = margem, x = multiplicador, p = só nessas perícias */
  op.modificadores = (f, c) => {
    const l = [], nex = n(f.nex) || 5;
    const add = (grupo, nome, extra) => l.push({ id: "auto:" + grupo + ":" + nome, grupo, nome, auto: true, ...extra });
    const tem = (h) => c.habilidades.some((x) => x.nome === h);
    const degraus = (marcos) => marcos.filter(([m]) => nex >= m);
    if (f.classe === "especialista") {
      const peritos = c.escolhidas("Perito");
      degraus([[5, 2, "1d6"], [25, 3, "1d8"], [55, 4, "1d10"], [85, 5, "1d12"]]).forEach(([, pe, dado]) => add("teste", `Perito ${pe}PE`, { dado, p: peritos }));
      add("teste", "Eclético 2PE", { v: 5, destreinada: true });
      if (nex >= 40) add("teste", "Engenhosidade (veterano) 4PE", { v: 10, destreinada: true });
      if (nex >= 75) add("teste", "Engenhosidade (expert) 6PE", { v: 15, destreinada: true });
    }
    if (f.classe === "combatente") degraus([[5, 2, 5], [25, 3, 10], [55, 4, 15], [85, 5, 20]]).forEach(([, pe, v]) => {
      add("ataque", `Ataque Especial ${pe}PE`, { v }); add("dano", `Ataque Especial ${pe}PE`, { v });
    });
    if (f.classe === "sobrevivente") add("teste", "Empenho 1PE", { v: 2 });
    const porPericia = (hab, nome, extra) => tem(hab) && add("teste", nome, extra);
    porPericia("110%", "110% 2PE (For/Agi)", { v: 5, attrs: ["for", "agi"], exceto: ["Luta", "Pontaria"] });
    porPericia("Saber é Poder", "Saber é Poder 2PE (Int)", { v: 5, attrs: ["int"] });
    porPericia("Faro para Pistas", "Faro para Pistas 1PE", { v: 5, p: ["Investigação"] });
    porPericia("Desbravador", "Desbravador 2PE", { v: 5, p: ["Adestramento", "Sobrevivência"] });
    porPericia("Processo Otimizado", "Processo Otimizado 2PE", { v: 5 });
    porPericia("Acalentar", "Acalentar", { v: 5, p: ["Religião"] });
    porPericia("Manual do Sobrevivente", "Manual do Sobrevivente 2PE", { v: 5 });
    porPericia("Mãos no Volante", "Mãos no Volante 2PE", { v: 5, p: ["Pilotagem"] });
    porPericia("Através da Lente", "Através da Lente 2PE", { v: 5, p: ["Investigação", "Percepção"] });
    porPericia("Na Trilha Certa", "Na Trilha Certa 1PE", { d: 1 });
    porPericia("Primeira Impressão", "Primeira Impressão", { d: 2, p: ["Diplomacia", "Enganação", "Intimidação", "Intuição"] });
    porPericia("Identificação Paranormal", "Identificação Paranormal", { v: 10, p: ["Ocultismo"] });
    porPericia("Hacker", "Hacker", { v: 5, p: ["Tecnologia"] });
    porPericia("Discurso Motivador", "Discurso Motivador 4PE", { d: 1 });
    porPericia("Entendido", "Entendido 1PE", { dado: "1d4" });
    porPericia("Minha Dor me Impulsiona", "Minha Dor me Impulsiona 1PE", { dado: "1d6", p: ["Acrobacia", "Atletismo", "Furtividade"] });
    if (tem("Ataque Furtivo")) add("dano", "Ataque Furtivo 1PE", { dado: (nex >= 99 ? 4 : nex >= 65 ? 3 : nex >= 40 ? 2 : 1) + "d6" });
    if (tem("Disparo Letal")) add("ataque", "Disparo Letal 1PE", { m: 2 });
    if (tem("Técnica Letal")) add("ataque", "Técnica Letal (corpo a corpo)", { m: 2 });
    if (tem("Pancada Forte")) add("ataque", "Pancada Forte 1PE", { d: 1 });
    if (tem("Combate Defensivo")) add("ataque", "Combate Defensivo", { d: -1 });
    if (tem("Combater com Duas Armas")) add("ataque", "Duas armas", { d: -1 });
    add("ataque", "Mirando 2PE", { m: 2 });
    add("ataque", "Flanqueando", { d: 1 });
    add("ataque", "Não apoiada", { v: -5 });
    add("ataque", "Além do alcance", { v: -5 });
    add("ataque", "Arma improvisada", { d: -1 });
    return [...l, ...(f.mods || [])];
  };

  /* Tipos de ataque de uma arma: os prontos e os criados pelo jogador */
  op.tiposDeAtaque = (x) => {
    const a = x.base, cc = a.classe === "cc", t = [];
    const duplo = String(a.dano).split("/");
    const auto = (a.extras || []).includes("auto") || x.mods.includes("Ferrolho Automático");
    const base = { nome: auto ? "Tiro único" : "Normal", pericia: cc ? "Luta" : "Pontaria", dano: duplo[0] };
    if (duplo.length > 1 && duplo[0] !== duplo[1]) t.push({ ...base, nome: "Uma mão" }, { ...base, nome: "Duas mãos", dano: duplo[1] });
    else t.push(base);
    if (auto) t.push({ ...base, nome: "Rajada", d: x.mods.includes("Compensador") ? 0 : -1, extra: 1 });
    if (a.nome === "Espingarda de cano duplo") t.push({ ...base, nome: "Dois canos", d: -1, dano: "6d6" });
    if (cc && a.alcance) t.push({ ...base, nome: "Arremesso", pericia: "Pontaria" });
    if (a.classe === "fogo") t.push({ nome: "Coronhada", pericia: "Luta", dano: a.uso === "duas" ? "1d6" : "1d4", margem: 20, mult: 2, cc: true });
    return [...t, ...(x.it.tipos || []).map((u) => ({ ...base, ...u, dano: u.dano || base.dano, proprio: true }))];
  };
})();

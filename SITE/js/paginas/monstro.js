/* FICHA DE CRIATURA — página própria, como a ficha de personagem. Só o mestre vê os números e edita. */
(async () => {
  const { el, traduzirErro, mensagem, urlsAssinadas, fichaMonstro, confirmar } = window.app;
  if (!(await window.app.campanhaPronta)) return;
  const c = window.app.campanha, mestre = window.app.souMestre, ativa = !window.app.somenteLeitura;
  const id = new URLSearchParams(location.search).get("npc");
  const caixa = document.getElementById("mensagem-monstro"), area = document.getElementById("area-ficha");
  const voltar = document.getElementById("voltar");
  voltar.href = "registros.html?id=" + encodeURIComponent(c.id) + "#monstros";
  const ELEMENTOS = ["Sangue", "Morte", "Energia", "Conhecimento"];
  const TIPOS = { "image/jpeg": "jpg", "image/png": "png", "image/webp": "webp" };
  const novo = !id && mestre && ativa && new URLSearchParams(location.search).has("novo");
  const ROTULOS = { npc: "NPC", monstro: "Monstro", ser: "Ser diverso" };
  let n, reg, criado = id, orgs = [];

  const botao = (texto, classe, acao) => {
    const b = el("button", { type: "button", class: `botao botao-pequeno ${classe}`, texto });
    if (acao) b.addEventListener("click", acao);
    return b;
  };
  const falhou = (r) => {
    if (!r.error && r.data && r.data.length) return false;
    mensagem(caixa, r.error ? traduzirErro(r.error) : "Não foi possível salvar.", "erro");
    return true;
  };

  async function carregar() {
    if (mestre) orgs = (await db.from("npc_organizacoes").select("id, nome, npc_organizacoes_membros(npc_id)").eq("campanha_id", c.id).order("nome")).data || [];
    const r = await db.from("npcs").select("id, nome, tipo, historico, imagem_url, conhecido, elemento" + (mestre ? ", npc_fichas(ficha, notas)" : ""))
      .eq("id", criado).eq("campanha_id", c.id).maybeSingle();
    if (r.error || !r.data) return mensagem(caixa, r.error ? "Falta a migração v15 no Supabase. " + traduzirErro(r.error) : "Criatura não encontrada.", "erro");
    n = r.data;
    reg = (Array.isArray(n.npc_fichas) ? n.npc_fichas[0] : n.npc_fichas) || null;
    await mostrar();
  }

  async function mostrar() {
    const imgs = await urlsAssinadas("imagens-npcs", [n.imagem_url]);
    const cor = n.elemento ? " el-" + n.elemento.toLowerCase() : "";
    const acoes = mestre && ativa ? el("div", { class: "acoes" },
      botao("Editar ficha", "", editar),
      botao(n.conhecido ? "Ocultar dos jogadores" : "Revelar aos jogadores", "botao-secundario", async () => {
        const r = await db.from("npcs").update({ conhecido: !n.conhecido }).eq("id", criado).select("id");
        if (!falhou(r)) carregar();
      }),
      botao("Excluir", "botao-perigo", async () => {
        if (!(await confirmar({ titulo: "Excluir criatura?", texto: `“${n.nome}” será removida da campanha.`, rotulo: "Excluir" }))) return;
        if (falhou(await db.from("npcs").delete().eq("id", criado).select("id"))) return;
        if (n.imagem_url) await db.storage.from("imagens-npcs").remove([n.imagem_url]).catch(() => {});
        location.href = voltar.href;
      })) : null;
    area.replaceChildren(el("article", { class: "card ficha-criatura" + cor },
      imgs[n.imagem_url] ? el("img", { class: "criatura-foto", src: imgs[n.imagem_url], alt: n.nome }) : null,
      el("h2", { texto: n.nome }),
      mestre ? el("p", { class: "meta", texto: n.conhecido ? "Conhecido pelos jogadores" : "Oculto dos jogadores" }) : null,
      n.historico ? el("p", { class: "texto-quebra", texto: n.historico }) : null,
      reg ? fichaMonstro(reg.ficha, reg.notas, null, { npc: criado, nome: n.nome }) : mestre ? el("p", { texto: "Esta criatura ainda não tem ficha." }) : null),
      ...(acoes ? [acoes] : []));
    if (mestre && n.tipo !== "monstro") {
      const conf = await window.app.confidencial("npc_confidencial", "npc_id", criado);
      if (conf) area.append(conf);
    }
  }

  let serie = 0;
  function campo(rotulo, valor, longo, attrs = {}) {
    const cid = "ed-" + ++serie;
    const no = el(longo ? "textarea" : "input", { id: cid, ...attrs });
    no.value = valor ?? "";
    return { no, box: el("div", { class: "campo" }, el("label", { for: cid, texto: rotulo }), no) };
  }

  function editar() {
    const f = (reg && reg.ficha) || { atributos: {}, acoes: [] };
    const nome = campo("Nome", n.nome, false, { required: true, maxlength: 120 });
    const tipo = el("select", { id: "ed-tipo" }, Object.entries(ROTULOS).map(([v, t]) => el("option", { value: v, texto: t })));
    tipo.value = n.tipo;
    const conhecido = el("input", { type: "checkbox", id: "ed-conhecido", checked: n.conhecido });
    const boxOrgs = el("fieldset", { class: "opcoes" }, el("legend", { texto: "Organizações" }), orgs.length ? orgs.flatMap((o) => [
      el("input", { type: "checkbox", id: "eo-" + o.id, value: o.id, checked: o.npc_organizacoes_membros.some((m) => m.npc_id === criado) }),
      el("label", { for: "eo-" + o.id, texto: o.nome })]) : el("span", { texto: "Nenhuma organização criada." }));
    boxOrgs.hidden = tipo.value === "monstro";
    tipo.addEventListener("change", () => { boxOrgs.hidden = tipo.value === "monstro"; });
    const historico = campo("Descrição (os jogadores veem se a criatura for revelada)", n.historico, true);
    const sel = el("select", { id: "ed-elemento" }, ["", ...ELEMENTOS].map((v) => el("option", { value: v, texto: v || "Sem elemento" })));
    sel.value = n.elemento || "";
    const foto = el("input", { type: "file", id: "ed-foto", accept: Object.keys(TIPOS).join(",") });
    const semFoto = el("input", { type: "checkbox", id: "ed-sem-foto" });
    const chaves = [["vd", "VD"], ["tamanho", "Tamanho"], ["pv", "PV"], ["machucado", "Machucado"], ["defesa", "Defesa"], ["deslocamento", "Deslocamento"],
      ["fonte", "Fonte"], ["pagina", "Página"]];
    const simples = chaves.map(([k, r]) => [k, campo(r, f[k])]);
    // escolha prévia: a criatura pode não ter um destes testes
    const testes = [["fortitude", "Fortitude"], ["reflexos", "Esquiva"], ["vontade", "Vontade"]].map(([k, r]) => {
      const x = campo(r, f[k]);
      const tem = el("input", { type: "checkbox", id: "tem-" + k, checked: !reg || !!f[k] });
      x.no.disabled = !tem.checked;
      tem.addEventListener("change", () => { x.no.disabled = !tem.checked; });
      return { k, x, tem, box: el("div", {}, el("div", { class: "opcao-check" }, tem, el("label", { for: "tem-" + k, texto: "Possui " + r })), x.box) };
    });
    const atributos = ["AGI", "FOR", "INT", "PRE", "VIG"].map((k) => [k, campo(k, f.atributos[k])]);
    const textos = [["presenca", "Presença perturbadora"], ["sentidos", "Sentidos"], ["pericias", "Perícias"], ["imunidades", "Imunidades"],
      ["resistencias", "Resistências"], ["vulnerabilidades", "Vulnerabilidades"]].map(([k, r]) => [k, campo(r, f[k], true)]);
    const notas = campo("Notas do mestre", reg && reg.notas, true, { maxlength: 20000 });

    const lista = el("div", { class: "ficha-monstro" });
    const habilidades = [];
    function habilidade(a) {
      const h = {
        tipo: campo("Tipo (Padrão, Movimento, Livre, Traço…)", a.tipo),
        nome: campo("Nome", a.nome),
        texto: campo("Texto da habilidade", a.texto, true),
        ataques: campo("Ataques: um por linha, como Nome | Alcance | Teste | Dano", (a.ataques || []).map((x) => [x.nome, x.alcance, x.teste, x.dano].join(" | ")).join("\n"), true),
        destaques: campo("Destaques: um por linha", (a.destaques || []).join("\n"), true),
      };
      const box = el("fieldset", { class: "card" }, el("legend", { texto: a.nome || "Nova habilidade" }),
        Object.values(h).map((x) => x.box), botao("Remover habilidade", "botao-perigo", () => { habilidades.splice(habilidades.indexOf(h), 1); box.remove(); }));
      habilidades.push(h);
      lista.append(box);
    }
    [...f.acoes, ...(f.extra || []).map((x) => ({ tipo: "Traço", nome: x.titulo, texto: x.texto }))].forEach(habilidade);

    const salvar = el("button", { type: "submit", class: "botao", texto: "Salvar ficha" });
    const form = el("form", { class: "formulario" }, nome.box,
      el("div", { class: "campo" }, el("label", { for: "ed-tipo", texto: "Tipo" }), tipo),
      el("div", { class: "opcao-check" }, conhecido, el("label", { for: "ed-conhecido", texto: "Revelada aos jogadores" })),
      boxOrgs,
      el("div", { class: "campo" }, el("label", { for: "ed-elemento", texto: "Elemento principal" }), sel),
      el("div", { class: "campo" }, el("label", { for: "ed-foto", texto: "Foto de perfil (JPG, PNG ou WebP, até 1 MB)" }), foto),
      n.imagem_url ? el("div", { class: "opcao-check" }, semFoto, el("label", { for: "ed-sem-foto", texto: "Remover a foto atual" })) : null,
      historico.box,
      el("div", { class: "stats-campos" }, simples.map(([, x]) => x.box), atributos.map(([, x]) => x.box)),
      el("div", { class: "stats-campos" }, testes.map((t) => t.box)),
      textos.map(([, x]) => x.box),
      el("h3", { texto: "Habilidades, ações e poderes" }), lista,
      botao("Adicionar habilidade", "botao-secundario", () => habilidade({})),
      notas.box, el("div", { class: "acoes-formulario" }, salvar, botao("Cancelar", "botao-secundario", async () => {
        if (await confirmar({ titulo: "Descartar alterações?", texto: "O que não foi salvo será perdido.", rotulo: "Descartar" })) { if (novo && !criado) location.href = voltar.href; else mostrar(); }
      })));

    const linhas = (s) => s.split("\n").map((l) => l.trim()).filter(Boolean);
    form.addEventListener("submit", async (e) => {
      e.preventDefault();
      const arq = foto.files && foto.files[0];
      if (arq && (!TIPOS[arq.type] || arq.size > 1048576)) return mensagem(caixa, "A foto deve ser JPG, PNG ou WebP de até 1 MB.", "erro");
      salvar.disabled = true;
      const v = (x) => x.no.value.trim();
      const ficha = { ...f, extra: [], elemento: sel.value,
        atributos: Object.fromEntries(atributos.map(([k, x]) => [k, v(x)])),
        ...Object.fromEntries([...simples, ...textos].map(([k, x]) => [k, v(x)])),
        ...Object.fromEntries(testes.map((t) => [t.k, t.tem.checked ? v(t.x) : ""])),
        acoes: habilidades.map((h) => ({ tipo: v(h.tipo) || "Traço", nome: v(h.nome), texto: v(h.texto), destaques: linhas(h.destaques.no.value),
          ataques: linhas(h.ataques.no.value).map((l) => { const [an, alcance = "", teste = "", dano = ""] = l.split("|").map((s) => s.trim()); return { nome: an, alcance, teste, dano }; }) })) };
      const dados = { nome: v(nome), tipo: tipo.value, conhecido: conhecido.checked, historico: v(historico) || null, elemento: sel.value || null };
      if (!criado) {
        const r = await db.from("npcs").insert({ ...dados, campanha_id: c.id }).select("id");
        if (falhou(r)) { salvar.disabled = false; return; }
        criado = r.data[0].id;
        history.replaceState(null, "", `?id=${encodeURIComponent(c.id)}&npc=${criado}`);
      }
      const antiga = n.imagem_url;
      if (arq) {
        const caminho = `${c.id}/${criado}/foto.${TIPOS[arq.type]}`;
        const up = await db.storage.from("imagens-npcs").upload(caminho, arq, { upsert: true, contentType: arq.type });
        if (up.error) { salvar.disabled = false; return mensagem(caixa, traduzirErro(up.error), "erro"); }
        dados.imagem_url = caminho;
      } else if (semFoto.checked) dados.imagem_url = null;
      if (falhou(await db.from("npcs").update(dados).eq("id", criado).select("id"))) { salvar.disabled = false; return; }
      const linha = { ficha, notas: v(notas) || null };
      const r = reg ? await db.from("npc_fichas").update(linha).eq("npc_id", criado).select("npc_id")
        : await db.from("npc_fichas").insert({ npc_id: criado, ...linha }).select("npc_id");
      if (falhou(r)) { salvar.disabled = false; return; }
      if (antiga && "imagem_url" in dados && antiga !== dados.imagem_url) await db.storage.from("imagens-npcs").remove([antiga]).catch(() => {});
      const escolhidas = tipo.value === "monstro" ? [] : [...boxOrgs.querySelectorAll("input:checked")].map((i) => i.value);
      const vinc = await db.rpc("definir_organizacoes_do_npc", { p_npc: criado, p_orgs: escolhidas });
      mensagem(caixa, vinc.error ? traduzirErro(vinc.error) : "Ficha salva.", vinc.error ? "erro" : "sucesso");
      carregar();
    });
    area.replaceChildren(form);
  }

  if (mestre) orgs = (await db.from("npc_organizacoes").select("id, nome, npc_organizacoes_membros(npc_id)").eq("campanha_id", c.id).order("nome")).data || [];
  if (novo) {
    n = { nome: "", tipo: "npc", historico: "", imagem_url: null, conhecido: false, elemento: null };
    reg = null;
    editar();
  } else await carregar();
})();

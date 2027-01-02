/* PERFIL — o nome de um usuário é clicável e abre uma janelinha com nome, pronomes e descrição.
   Visível a quem divide campanha com a pessoa (regra do banco). Clicando no PRÓPRIO nome,
   a janela abre em modo de edição. */
(() => {
  const { el, traduzirErro, mensagem } = window.app;
  const COLUNAS = "id, nome_exibicao, descricao, pronomes, foto_url";
  const SUGESTOES = ["ela/dela", "ele/dele", "elu/delu", "ela/ele", "ele/elu", "qualquer pronome"];

  /** Nome de usuário clicável. Use no lugar de texto puro: app.nomeUsuario(id, nome). */
  function nomeUsuario(id, texto) {
    return el("button", { type: "button", class: "nome-usuario", "data-usuario-id": id, title: "Ver perfil", texto });
  }

  async function buscar(id) {
    let r = await db.from("perfis").select(COLUNAS).eq("id", id).maybeSingle();
    if (r.error && /descricao|pronomes|foto_url/.test(r.error.message || "")) {
      // banco sem a migração v9: abre só com o nome
      r = await db.from("perfis").select("id, nome_exibicao").eq("id", id).maybeSingle();
      if (r.data) r.data.semExtras = true;
    }
    return r;
  }

  function janela(titulo, ...conteudo) {
    const idT = "perfil-" + Math.random().toString(36).slice(2);
    const dlg = el("dialog", { class: "dialogo perfil-janela", "aria-labelledby": idT },
      el("div", { class: "dialogo-corpo" }, el("h2", { id: idT, texto: titulo }), ...conteudo));
    dlg.addEventListener("close", () => dlg.remove());
    dlg.addEventListener("click", (e) => { if (e.target === dlg) dlg.close(); });
    document.body.append(dlg);
    dlg.showModal();
    return dlg;
  }

  // põe a foto no lugar do nó quando o endereço assinado chegar
  function mostrarFoto(p, no) {
    if (!p.foto_url) return;
    window.app.urlsAssinadas("imagens-perfis", [p.foto_url]).then((u) => {
      if (u[p.foto_url]) no.replaceWith(el("img", { class: "perfil-foto", src: u[p.foto_url], alt: "Foto de " + p.nome_exibicao }));
    });
  }

  function verPerfil(p) {
    const inicial = (p.nome_exibicao || "?")[0].toUpperCase();
    const avatar = el("span", { class: "avatar perfil-avatar", "aria-hidden": "true", texto: inicial });
    const dlg = janela(p.nome_exibicao,
      avatar,
      p.pronomes ? el("p", { class: "perfil-pronomes", texto: p.pronomes }) : null,
      p.descricao ? el("p", { class: "perfil-descricao", texto: p.descricao })
        : el("p", { class: "meta", texto: "Este usuário ainda não preencheu o perfil." }),
      el("div", { class: "acoes-formulario" }, (() => { const b = el("button", { type: "button", class: "botao botao-secundario", texto: "Fechar" }); b.addEventListener("click", () => dlg.close()); return b; })()));
    mostrarFoto(p, avatar);
  }

  function editarPerfil(p) {
    const msg = el("p", { class: "mensagem-formulario", role: "alert", "aria-live": "polite" });
    const nome = el("input", { type: "text", id: "perfil-nome", name: "perfil-nome", required: true, maxlength: "80", value: p.nome_exibicao });
    const desc = el("input", { type: "text", id: "perfil-descricao", name: "perfil-descricao", maxlength: "40", value: p.descricao || "", autocomplete: "off", "aria-describedby": "perfil-descricao-cont" });
    const cont = el("small", { id: "perfil-descricao-cont", texto: `${(p.descricao || "").length}/40` });
    desc.addEventListener("input", () => { cont.textContent = `${desc.value.length}/40`; });
    const pron = el("input", { type: "text", id: "perfil-pronomes", name: "perfil-pronomes", maxlength: "30", value: p.pronomes || "", list: "perfil-pronomes-lista", autocomplete: "off" });
    const salvar = el("button", { type: "submit", class: "botao", texto: "Salvar perfil" });
    const fechar = el("button", { type: "button", class: "botao botao-secundario", texto: "Cancelar" });
    const campos = [
      el("div", { class: "campo" }, el("label", { for: "perfil-nome" }, "Nome de usuário", el("span", { class: "obrigatorio", "aria-hidden": "true", texto: " *" })), nome),
    ];
    if (!p.semExtras) campos.push(
      el("div", { class: "campo" }, el("label", { for: "perfil-pronomes", texto: "Pronomes" }), pron,
        el("datalist", { id: "perfil-pronomes-lista" }, ...SUGESTOES.map((s) => el("option", { value: s })))),
      el("div", { class: "campo" }, el("label", { for: "perfil-descricao", texto: "Descrição (até 40 caracteres)" }), desc, cont));
    const foto = el("input", { type: "file", id: "perfil-arquivo", accept: "image/jpeg,image/png,image/webp" });
    const atual = el("span", {});
    mostrarFoto(p, atual);
    if (!p.semExtras) campos.unshift(atual, el("div", { class: "campo" }, el("label", { for: "perfil-arquivo", texto: "Foto de perfil (até 5 MB)" }), foto));
    else campos.push(el("p", { class: "nota", texto: "Descrição e pronomes ficam disponíveis depois que o administrador executar a migração v9." }));
    const form = el("form", { class: "formulario perfil-form" }, ...campos, msg, el("div", { class: "acoes-formulario" }, salvar, fechar));
    const dlg = janela("Meu perfil", el("p", { class: "meta", texto: "Os outros usuários da sua campanha veem estas informações ao clicar no seu nome." }), form);
    fechar.addEventListener("click", () => dlg.close());
    form.addEventListener("submit", async (e) => {
      e.preventDefault();
      const v = { nome_exibicao: nome.value.trim() };
      if (!v.nome_exibicao) return mensagem(msg, "Informe o seu nome de usuário.", "erro");
      if (!p.semExtras) { v.descricao = desc.value.trim() || null; v.pronomes = pron.value.trim() || null; }
      salvar.disabled = true;
      if (foto.files && foto.files[0]) {
        const r = await window.app.enviarImagem("imagens-perfis", p.id, foto.files[0]);
        if (r.error) { salvar.disabled = false; return mensagem(msg, traduzirErro(r.error), "erro"); }
        v.foto_url = r.caminho;
      }
      const { data, error } = await db.from("perfis").update(v).eq("id", p.id).select("id");
      salvar.disabled = false;
      if (error) return mensagem(msg, traduzirErro(error), "erro");
      if (!data || !data.length) return mensagem(msg, "Não foi possível salvar o perfil.", "erro");
      document.querySelectorAll(`[data-usuario-id="${p.id}"]`).forEach((n) => { n.textContent = v.nome_exibicao; });
      pessoas.delete(p.id);
      if (v.foto_url && p.foto_url) await db.storage.from("imagens-perfis").remove([p.foto_url]).catch(() => {});
      dlg.close();
    });
  }

  async function abrir(id) {
    if (!/^[0-9a-f-]{36}$/i.test(id || "")) return;
    const { data, error } = await buscar(id);
    if (error || !data) {
      return janela("Perfil", el("p", { texto: error ? traduzirErro(error) : "Não foi possível abrir este perfil." }),
        el("div", { class: "acoes-formulario" }, (() => { const b = el("button", { type: "button", class: "botao botao-secundario", texto: "Fechar" }); b.addEventListener("click", (e) => e.target.closest("dialog").close()); return b; })()));
    }
    const eu = window.app.usuario && window.app.usuario.id;
    if (data.id === eu) editarPerfil(data); else verPerfil(data);
  }

  document.addEventListener("click", (e) => {
    const b = e.target.closest("[data-usuario-id]");
    if (!b) return;
    e.preventDefault();
    abrir(b.dataset.usuarioId);
  });

  /* Esferinha com a foto (ou a inicial) onde quer que uma pessoa seja listada */
  const pessoas = new Map();
  let agendado = null, semFotos = false;
  async function decorar() {
    agendado = null;
    const nomes = [...document.querySelectorAll(".nome-usuario[data-usuario-id]")].filter((n) => !n.querySelector(".mini-foto")
      && !n.closest(".dica") && !(n.closest("li") && n.closest("li").querySelector("[data-foto-de]")));
    const esferas = [...document.querySelectorAll("[data-foto-de]:not([data-foto-pronta])")];
    const faltam = [...new Set([...nomes.map((n) => n.dataset.usuarioId), ...esferas.map((n) => n.dataset.fotoDe)])].filter((id) => !pessoas.has(id));
    if (faltam.length) {
      faltam.forEach((id) => pessoas.set(id, null));
      const { data, error } = await db.from("perfis").select("id, nome_exibicao, foto_url").in("id", faltam);
      if (error) { semFotos = true; return; }
      const urls = await window.app.urlsAssinadas("imagens-perfis", data.map((p) => p.foto_url));
      data.forEach((p) => pessoas.set(p.id, { inicial: (p.nome_exibicao || "?")[0].toUpperCase(), url: urls[p.foto_url] }));
      return agendar();
    }
    nomes.forEach((n) => {
      const p = pessoas.get(n.dataset.usuarioId);
      if (!p) return;
      // a inicial vem do CSS, para não entrar no texto do nome
      n.prepend(el("span", { class: "mini-foto", "aria-hidden": "true", "data-inicial": p.inicial }, p.url ? el("img", { src: p.url, alt: "" }) : null));
    });
    esferas.forEach((n) => {
      const p = pessoas.get(n.dataset.fotoDe);
      if (!p) return;
      n.dataset.fotoPronta = "1";
      if (p.url) n.replaceChildren(el("img", { src: p.url, alt: "" }));
    });
  }
  function agendar() { if (!agendado && !semFotos) agendado = setTimeout(decorar, 60); }
  window.app.pronto.then(() => {
    new MutationObserver(agendar).observe(document.body, { childList: true, subtree: true });
    agendar();
  });

  window.app.nomeUsuario = nomeUsuario;
})();

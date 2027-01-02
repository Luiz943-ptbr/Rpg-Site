/* CAMPANHAS — listar, criar, entrar por código e restaurar.
   Toda regra de verdade (código válido, permissões, arquivamento) é validada
   no servidor (RLS + funções RPC). Aqui só há conveniência de interface. */
(async () => {
  const { el, traduzirErro } = window.app;

  function mensagem(caixa, texto, tipo) {
    if (!caixa) return;
    caixa.textContent = texto;
    caixa.className = "mensagem-formulario" + (tipo ? " " + tipo : "");
  }

  await window.app.pronto;
  const usuario = window.app.usuario;
  if (!usuario) return; // redirecionando para o login

  // ------------------------------------------------------------------ LISTAGEM
  async function buscarCampanhas(status) {
    const { data: campanhas, error } = await db
      .from("campanhas")
      .select("id, nome, sistema_rpg, status, mestre_id, capa_url, criada_em")
      .eq("status", status)
      .order("criada_em", { ascending: false });
    if (error) throw error;

    // nome dos mestres (a política de perfis permite ver quem divide campanha com você)
    const ids = [...new Set(campanhas.map((c) => c.mestre_id))];
    const nomes = {};
    if (ids.length) {
      const { data: perfis } = await db.from("perfis").select("id, nome_exibicao").in("id", ids);
      (perfis || []).forEach((p) => (nomes[p.id] = p.nome_exibicao));
    }
    return campanhas.map((c) => ({
      ...c,
      souMestre: c.mestre_id === usuario.id,
      nomeMestre: c.mestre_id === usuario.id ? "Você" : nomes[c.mestre_id] || "—",
    }));
  }

  // capas ficam em bucket privado: precisam de URL assinada (válida por 1 h)
  async function urlsDasCapas(campanhas) {
    const caminhos = campanhas.map((c) => c.capa_url).filter(Boolean);
    if (!caminhos.length) return {};
    const { data } = await db.storage.from("capas-campanhas").createSignedUrls(caminhos, 3600);
    const mapa = {};
    (data || []).forEach((i) => { if (i.signedUrl) mapa[i.path] = i.signedUrl; });
    return mapa;
  }

  function cartao(c, capas) {
    const capa = el("div", { class: "campanha-capa", "aria-hidden": "true" });
    if (c.capa_url && capas[c.capa_url]) {
      const img = el("img", { src: capas[c.capa_url], alt: "", loading: "lazy" });
      img.addEventListener("error", () => img.remove()); // sem imagem: fica o degradê
      capa.append(img);
    }
    return el("li", {}, el("article", { class: "card campanha-card" },
      capa,
      el("div", { class: "campanha-corpo" },
        el("h3", { texto: c.nome }),
        el("p", { class: "meta" }, `${c.sistema_rpg} · Mestre: `, c.souMestre ? "Você" : window.app.nomeUsuario(c.mestre_id, c.nomeMestre)),
        el("p", {}, el("span", { class: "badge " + (c.souMestre ? "badge-alerta" : "badge-primario"), texto: c.souMestre ? "Mestre" : "Jogador" })),
        el("div", { class: "acoes" },
          el("a", { class: "botao botao-secundario botao-pequeno", href: "detalhes.html?id=" + encodeURIComponent(c.id), texto: "Abrir campanha" })))));
  }

  function linha(c, aoRestaurar) {
    return el("li", {},
      el("div", { class: "principal" },
        el("a", { href: "detalhes.html?id=" + encodeURIComponent(c.id) }, el("strong", { texto: c.nome })),
        el("span", { class: "meta" }, `${c.sistema_rpg} · Mestre: `, c.souMestre ? "Você" : window.app.nomeUsuario(c.mestre_id, c.nomeMestre))),
      el("span", { class: "badge", texto: "Arquivada" }),
      c.souMestre
        ? el("div", { class: "acoes" }, (() => {
            const b = el("button", { type: "button", class: "botao botao-secundario botao-pequeno", texto: "Restaurar" });
            b.addEventListener("click", () => aoRestaurar(c, b));
            return b;
          })())
        : null);
  }

  async function carregar(lista, estado, status, vazio, desenhar) {
    estado.hidden = false;
    estado.className = "estado-vazio";
    estado.textContent = "Carregando…";
    lista.setAttribute("aria-busy", "true");
    try {
      const campanhas = await buscarCampanhas(status);
      const capas = status === "ativa" ? await urlsDasCapas(campanhas) : {};
      lista.replaceChildren(...campanhas.map((c) => desenhar(c, capas)));
      if (campanhas.length) estado.hidden = true;
      else estado.replaceChildren(...vazio);
    } catch (e) {
      estado.replaceChildren(traduzirErro(e) + " ", el("a", { href: "", texto: "Tentar de novo" }));
    } finally {
      lista.removeAttribute("aria-busy");
    }
  }

  // ---- página "Campanhas" (ativas)
  const listaAtivas = document.getElementById("lista-campanhas");
  const estadoAtivas = document.getElementById("estado-campanhas");
  const recarregarAtivas = () => listaAtivas && carregar(
    listaAtivas, estadoAtivas, "ativa",
    ["Você ainda não participa de nenhuma campanha. Entre com um código de convite ou ",
     el("a", { href: "criar.html", texto: "crie a sua" }), "."],
    cartao);
  recarregarAtivas();

  // ---- página "Campanhas arquivadas"
  const listaArq = document.getElementById("lista-arquivadas");
  if (listaArq) {
    const estadoArq = document.getElementById("estado-arquivadas");
    const caixa = document.getElementById("mensagem-arquivadas");
    const recarregar = () => carregar(listaArq, estadoArq, "arquivada", ["Nenhuma campanha arquivada."], (c) => linha(c, restaurar));
    async function restaurar(c, botao) {
      botao.disabled = true;
      const { error } = await db.rpc("restaurar_campanha", { p_campanha_id: c.id });
      if (error) { mensagem(caixa, traduzirErro(error), "erro"); botao.disabled = false; return; }
      mensagem(caixa, `“${c.nome}” voltou para a lista de campanhas ativas.`, "sucesso");
      recarregar();
    }
    recarregar();
  }

  // ------------------------------------------------------------ ENTRAR POR CÓDIGO
  const formEntrar = document.getElementById("form-entrar-campanha");
  if (formEntrar) {
    const campo = document.getElementById("codigo-campanha");
    const caixa = document.getElementById("mensagem-codigo");
    const formato = /^[A-Za-z0-9]{1,12}$/;

    campo.addEventListener("input", () => {
      campo.value = campo.value.replace(/[^A-Za-z0-9]/g, "").toUpperCase().slice(0, 12);
      mensagem(caixa, "", "");
    });

    formEntrar.addEventListener("submit", async (e) => {
      e.preventDefault();
      if (!formato.test(campo.value)) {
        mensagem(caixa, "Informe um código com até 12 letras ou números.", "erro");
        campo.focus();
        return;
      }
      const botao = formEntrar.querySelector("button[type=submit]");
      botao.disabled = true;
      mensagem(caixa, "Verificando o código…", "");
      const { error } = await db.rpc("entrar_em_campanha", { p_codigo: campo.value });
      botao.disabled = false;
      if (error) { mensagem(caixa, traduzirErro(error), "erro"); return; }
      campo.value = "";
      mensagem(caixa, "Pronto! Você entrou na campanha.", "sucesso");
      recarregarAtivas();
    });
  }

  // ------------------------------------------------------------------- CRIAR
  const formCriar = document.getElementById("form-criar-campanha");
  if (formCriar) {
    const caixa = document.getElementById("mensagem-criar");
    const TIPOS = { "image/jpeg": "jpg", "image/png": "png", "image/webp": "webp" };
    const LIMITE = 5 * 1024 * 1024; // mesmo limite do bucket (5 MB)

    formCriar.addEventListener("submit", async (e) => {
      e.preventDefault();
      const arquivo = formCriar.capa.files[0];
      if (arquivo && (!TIPOS[arquivo.type] || arquivo.size > LIMITE)) {
        mensagem(caixa, "A capa deve ser uma imagem JPG, PNG ou WebP de até 5 MB.", "erro");
        return;
      }
      const botao = formCriar.querySelector("button[type=submit]");
      botao.disabled = true;
      mensagem(caixa, "Criando campanha…", "");

      const { data, error } = await db.rpc("criar_campanha", {
        p_nome: formCriar.nome.value,
        p_sistema_rpg: formCriar.sistema.value,
        p_descricao: formCriar.descricao.value,
      });
      if (error) { mensagem(caixa, traduzirErro(error), "erro"); botao.disabled = false; return; }

      // capa é opcional: se falhar, a campanha já existe
      if (arquivo) {
        const caminho = `${data.id}/capa.${TIPOS[arquivo.type]}`;
        const envio = await db.storage.from("capas-campanhas").upload(caminho, arquivo, { upsert: true, contentType: arquivo.type });
        const grava = envio.error ? envio : await db.from("campanhas").update({ capa_url: caminho }).eq("id", data.id);
        if (grava.error) {
          formCriar.hidden = true;
          caixa.replaceChildren("Campanha criada, mas não foi possível enviar a capa. Você poderá tentar de novo depois. ",
            el("a", { href: "index.html", texto: "Ir para minhas campanhas" }));
          caixa.className = "mensagem-formulario sucesso";
          return;
        }
      }
      location.href = "detalhes.html?id=" + encodeURIComponent(data.id);
    });
  }
})();

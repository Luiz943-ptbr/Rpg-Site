/* DIVISOR DE ARCO — publicado pela área privada; substitui o anterior e fica no topo dos avisos. */
(async () => {
  const { el, traduzirErro, mensagem, enviarImagem } = window.app;
  if (!(await window.app.campanhaPronta) || !window.app.souMestre || window.app.somenteLeitura) return;
  const c = window.app.campanha, area = document.getElementById("area-arco");
  const titulo = el("input", { id: "arco-titulo", required: true, maxlength: 120 });
  const texto = el("textarea", { id: "arco-texto", maxlength: 2000 });
  const cor = el("input", { type: "color", id: "arco-cor", value: "#ffffff" });
  const capa = el("input", { type: "file", id: "arco-capa", accept: "image/jpeg,image/png,image/webp" });
  const msg = el("p", { class: "mensagem-formulario", role: "alert", "aria-live": "polite" });
  const enviar = el("button", { type: "submit", class: "botao", texto: "Anunciar arco" });
  const campo = (r, no) => el("div", { class: "campo" }, el("label", { for: no.id, texto: r }), no);
  const form = el("form", { class: "formulario" }, campo("Nome do arco", titulo), campo("Texto (opcional)", texto),
    campo("Cor das letras", cor), campo("Imagem de fundo (até 5 MB)", capa), msg, el("div", { class: "acoes-formulario" }, enviar));
  form.addEventListener("submit", async (e) => {
    e.preventDefault();
    enviar.disabled = true;
    const antigo = await db.from("arcos").select("capa_url").eq("campanha_id", c.id).maybeSingle();
    let caminho = null, erro = antigo.error;
    if (!erro && capa.files[0]) {
      const r = await enviarImagem("imagens-avisos", `${c.id}/arco`, capa.files[0]);
      erro = r.error; caminho = r.caminho;
    }
    if (!erro) ({ error: erro } = await db.from("arcos").upsert({ campanha_id: c.id, titulo: titulo.value.trim(),
      texto: texto.value.trim() || null, cor: cor.value, capa_url: caminho, publicado_em: new Date().toISOString() }));
    enviar.disabled = false;
    if (erro) return mensagem(msg, traduzirErro(erro), "erro");
    const velha = antigo.data && antigo.data.capa_url;
    if (velha) await db.storage.from("imagens-avisos").remove([velha]).catch(() => {});
    form.reset();
    mensagem(msg, "Arco anunciado. Ele está no topo dos Avisos.", "sucesso");
  });
  area.replaceChildren(el("section", { class: "secao" }, el("h2", { texto: "Divisor de Arco" }), form));
})();

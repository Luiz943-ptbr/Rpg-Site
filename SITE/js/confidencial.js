/* INFORMAÇÕES CONFIDENCIAIS ONLINE — o que se descobre pelo número, contato ou redes sociais. */
(() => {
  const { el, mensagem, traduzirErro } = window.app;
  window.app.confidencial = async (tabela, coluna, id) => {
    const { data, error } = await db.from(tabela).select("texto").eq(coluna, id).maybeSingle();
    if (error) return null;
    const campo = el("textarea", { id: "conf-texto", maxlength: 4000 });
    campo.value = (data && data.texto) || "";
    const msg = el("p", { class: "mensagem-formulario", role: "status" });
    const b = el("button", { type: "button", class: "botao botao-pequeno", texto: "Salvar informações" });
    b.addEventListener("click", async () => {
      const r = await db.from(tabela).upsert({ [coluna]: id, texto: campo.value });
      mensagem(msg, r.error ? traduzirErro(r.error) : "Salvo.", r.error ? "erro" : "sucesso");
    });
    return el("section", { class: "secao" }, el("h2", { texto: "Informações confidenciais online" }),
      el("p", { class: "meta", texto: "Podem ser reveladas a quem passar no Teste de Tecnologia e tiver o pedido aceito pelo mestre." }), campo, b, msg);
  };
})();

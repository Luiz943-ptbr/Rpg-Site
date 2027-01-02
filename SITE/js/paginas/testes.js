/* TESTE DE TECNOLOGIA nas Cartinhas — o mestre responde; quem pediu lê o que descobriu. */
(async () => {
  const { el, traduzirErro, mensagem } = window.app;
  await window.app.pronto;
  if (!window.app.usuario) return;
  const lista = el("div", {}), caixa = el("p", { class: "mensagem-formulario", role: "alert" });
  const secao = el("section", { class: "secao", hidden: true }, el("h2", { texto: "Testes de Tecnologia" }), caixa, lista);
  document.getElementById("pagina-corpo").prepend(secao);

  async function carregar() {
    const { data, error } = await db.rpc("listar_testes");
    if (error) return;
    secao.hidden = !data.length;
    lista.replaceChildren(...data.map((t) => {
      const responder = (aceitar) => {
        const b = el("button", { type: "button", class: "botao botao-pequeno" + (aceitar ? "" : " botao-perigo"), texto: aceitar ? "Aceitar" : "Recusar" });
        b.addEventListener("click", async () => {
          const r = await db.rpc("responder_teste", { p_id: t.id, p_aceitar: aceitar });
          if (r.error) mensagem(caixa, traduzirErro(r.error), "erro");
          carregar();
        });
        return b;
      };
      return el("article", { class: "card" },
        el("p", {}, el("strong", { texto: t.mestre ? `${t.de} quer informações sobre ${t.alvo}` : `Seu pedido sobre ${t.alvo}` })),
        el("p", { class: "meta", texto: `${t.campanha} · ${t.status}` }),
        t.info ? el("p", { class: "texto-quebra", texto: t.info }) : null,
        t.mestre && t.status === "pendente" ? el("div", { class: "acoes" }, responder(true), responder(false)) : null);
    }));
  }
  carregar();
  setInterval(() => { if (!document.hidden) carregar(); }, 8000);
})();

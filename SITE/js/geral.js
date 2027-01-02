/* GERAL — utilitários compartilhados por todas as páginas */
(() => {
  const { el } = window.app;
  const MESES = ["jan", "fev", "mar", "abr", "mai", "jun", "jul", "ago", "set", "out", "nov", "dez"];
  const dois = (n) => String(n).padStart(2, "0");

  /** Mensagem de formulário (erro / sucesso). */
  function mensagem(caixa, texto, tipo) {
    if (!caixa) return;
    caixa.textContent = texto;
    caixa.className = "mensagem-formulario" + (tipo ? " " + tipo : "");
  }

  /** "2026-12-14" -> { dia: "14", mes: "dez", completa: "14/12/2026" } (sem fuso horário). */
  function dataParts(iso) {
    const [a, m, d] = String(iso).slice(0, 10).split("-").map(Number);
    return { dia: dois(d), mes: MESES[m - 1], completa: `${dois(d)}/${dois(m)}/${a}` };
  }
  /** "19:00:00" -> "19h00" */
  const hora = (h) => (h ? String(h).slice(0, 5).replace(":", "h") : "");
  /** Data de hoje (fuso do navegador) em AAAA-MM-DD. */
  function hojeISO() {
    const d = new Date();
    return `${d.getFullYear()}-${dois(d.getMonth() + 1)}-${dois(d.getDate())}`;
  }
  /** Timestamp do banco -> "14 dez". */
  function dataRelativa(ts) {
    const d = new Date(ts);
    return `${dois(d.getDate())} ${MESES[d.getMonth()]}`;
  }

  /** Imagens ficam em buckets privados: gera URLs assinadas (1 h). Retorna { caminho: url }. */
  async function urlsAssinadas(bucket, caminhos) {
    const lista = [...new Set(caminhos.filter(Boolean))];
    if (!lista.length) return {};
    const { data } = await db.storage.from(bucket).createSignedUrls(lista, 3600);
    const mapa = {};
    (data || []).forEach((i) => { if (i.signedUrl) mapa[i.path] = i.signedUrl; });
    return mapa;
  }

  /** Todas as campanhas visíveis para a pessoa: { id: { id, nome, status, mestre_id } }. */
  async function mapaCampanhas() {
    const { data, error } = await db.from("campanhas").select("id, nome, status, mestre_id");
    if (error) throw error;
    return Object.fromEntries((data || []).map((c) => [c.id, c]));
  }

  /** { id: nome_exibicao } */
  async function nomesDePerfis(ids) {
    const lista = [...new Set(ids.filter(Boolean))];
    if (!lista.length) return {};
    const { data } = await db.from("perfis").select("id, nome_exibicao").in("id", lista);
    return Object.fromEntries((data || []).map((p) => [p.id, p.nome_exibicao]));
  }

  /** Caixa de confirmação para ações importantes. Resolve true (confirmou) ou false. */
  function confirmar({ titulo, texto, rotulo = "Confirmar", perigo = true }) {
    return new Promise((resolve) => {
      const id = "dlg-" + Math.random().toString(36).slice(2);
      const dialogo = el("dialog", { class: "dialogo", "aria-labelledby": id },
        el("form", { method: "dialog", class: "dialogo-corpo" },
          el("h2", { id, texto: titulo }),
          el("p", { texto }),
          el("div", { class: "acoes-formulario" },
            el("button", { type: "submit", value: "cancelar", class: "botao botao-secundario", texto: "Cancelar" }),
            el("button", { type: "submit", value: "ok", class: perigo ? "botao botao-perigo" : "botao", texto: rotulo }))));
      dialogo.addEventListener("close", () => { const ok = dialogo.returnValue === "ok"; dialogo.remove(); resolve(ok); });
      dialogo.addEventListener("click", (e) => { if (e.target === dialogo) dialogo.close("cancelar"); });
      document.body.append(dialogo);
      dialogo.showModal();
    });
  }

  /** Bloco de aviso do mural (manual ou automático). */
  function cartaoAviso(a, nomeCampanha, nomeMestre, mestreId) {
    const auto = a.tipo !== "manual";
    const no = el("article", { class: "aviso" + (auto ? " aviso-automatico" : "") + (a.cor || a.capa ? " aviso-epico" : "") },
      a.capa ? el("img", { class: "aviso-capa", src: a.capa, alt: "" }) : null,
      el("p", { class: "origem" }, el("strong", { texto: nomeCampanha || "Campanha" }), el("span", {}, " · Mestre: ", mestreId && window.app.nomeUsuario ? window.app.nomeUsuario(mestreId, nomeMestre || "—") : (nomeMestre || "—"))),
      a.titulo ? el("h3", { texto: a.titulo }) : null,
      el("p", { class: "texto-quebra", texto: a.mensagem }),
      el("p", { class: "origem" }, el("time", { datetime: a.criado_em, texto: dataRelativa(a.criado_em) })));
    if (a.cor) {
      const [r, g, b] = [1, 3, 5].map((i) => parseInt(a.cor.slice(i, i + 2), 16));
      no.style.background = a.cor;
      no.style.color = r * 0.299 + g * 0.587 + b * 0.114 > 150 ? "#111" : "#fff";
    }
    return no;
  }

  /** Envia uma imagem (JPG, PNG, WebP, até 5 MB) e apaga a anterior. Devolve { caminho } ou { error }. */
  async function enviarImagem(balde, pasta, arq, anterior) {
    const ext = { "image/jpeg": "jpg", "image/png": "png", "image/webp": "webp" }[arq.type];
    if (!ext || arq.size > 5 * 1024 * 1024) return { error: { message: "A imagem deve ser JPG, PNG ou WebP de até 5 MB." } };
    const caminho = `${pasta}/${Date.now()}.${ext}`;
    const { error } = await db.storage.from(balde).upload(caminho, arq, { contentType: arq.type });
    if (error) return { error };
    if (anterior) await db.storage.from(balde).remove([anterior]).catch(() => {});
    return { caminho };
  }

  /** Mostra um texto de estado (carregando / vazio / erro) dentro de um contêiner. */
  function estado(container, ...conteudo) {
    container.replaceChildren(el("p", { class: "estado-vazio", role: "status" }, ...conteudo));
  }

  // Rede de segurança: formulário sem ação ligada nunca deve recarregar/enviar a página.
  document.addEventListener("submit", (e) => {
    if (e.defaultPrevented || e.target.method === "dialog") return; // diálogos fecham sozinhos
    e.preventDefault();
    console.error("Formulário sem ação ligada:", e.target.id || e.target);
  });

  Object.assign(window.app, { mensagem, dataParts, hora, hojeISO, dataRelativa, urlsAssinadas, mapaCampanhas, nomesDePerfis, confirmar, cartaoAviso, estado, enviarImagem });
})();

/* VISUAL — tema claro/escuro, ícones do menu, seções que recolhem e sigilos decorativos.
   Carregado no <head> sem defer, para o tema valer antes da primeira pintura. */
(() => {
  const raiz = document.documentElement;
  const ler = (k) => { try { return localStorage.getItem(k); } catch (e) { return null; } };
  const gravar = (k, v) => { try { localStorage.setItem(k, v); } catch (e) { /* sem armazenamento */ } };
  const sistema = window.matchMedia("(prefers-color-scheme: dark)");
  raiz.dataset.theme = ler("tema") || (sistema.matches ? "dark" : "light");
  if (ler("menu-curto") === "1") raiz.classList.add("menu-curto");
  window.addEventListener("storage", (e) => { if (e.key === "tema" && e.newValue) raiz.dataset.theme = e.newValue; });

  const svg = (d, vb = "0 0 24 24") => `<svg viewBox="${vb}" aria-hidden="true">${d}</svg>`;
  const ICONES = {
    "Início": '<path d="M4 11 12 4l8 7v9h-5v-6H9v6H4Z"/>', "Campanhas": '<path d="M5 3v18M5 4h13l-3 4 3 4H5"/>',
    "Meus Personagens": '<circle cx="12" cy="8" r="4"/><path d="M4 21c1-5 15-5 16 0"/>', "Cartinhas": '<path d="M3 6h18v12H3ZM3 7l9 7 9-7"/>',
    "Homebrews": '<path d="M9 3h6M10 3v6l-5 10q-1 2 2 2h10q3 0 2-2L14 9V3M8 15h8"/>', "Anotações": '<path d="M6 3h12v18H6ZM9 8h6M9 12h6M9 16h4"/>',
  };
  const SOL = '<circle cx="12" cy="12" r="4"/><path d="M12 2v3M12 19v3M2 12h3M19 12h3M5 5l2 2M17 17l2 2M19 5l-2 2M7 17l-2 2"/>';
  const LUA = '<path d="M20 14A8 8 0 1 1 10 4a7 7 0 0 0 10 10Z"/>';
  // sigilos próprios deste site, um por elemento
  const SIGILOS = {
    sangue: '<path d="M50 6C32 34 22 47 22 62a28 28 0 0 0 56 0C78 47 68 34 50 6Z"/><path d="M34 62q16-22 32 0-16 22-32 0ZM50 40v44"/>',
    morte: '<path d="M26 12h48L26 88h48ZM14 50h20M66 50h20"/><circle cx="50" cy="50" r="44" stroke-dasharray="30 16"/>',
    energia: '<path d="M50 4 64 38l32-8-24 24 14 34-36-20-36 20 14-34L4 30l32 8Z"/><path d="m56 28-14 24h16l-14 24"/>',
  };
  // runas inventadas, sorteadas sempre do mesmo jeito
  function runa(semente) {
    let s = semente * 7919 + 13;
    const p = () => { s = (s * 48271) % 2147483647; return 3 + (s % 3) * 9; };
    return `<path d="M${p()} ${p()}L${p()} ${p()}L${p()} ${p()}M${p()} ${p()}q6 6 ${p() - 12} ${p() - 12}"/>`;
  }
  const circulo = () => {
    const runas = [...Array(16)].map((_, i) => `<g transform="rotate(${i * 22.5} 100 100) translate(89 8)">${runa(i + 1)}</g>`).join("");
    return svg(`<circle cx="100" cy="100" r="96"/><circle cx="100" cy="100" r="66"/><circle cx="100" cy="100" r="36"/>${runas}<path d="M100 34 157 133H43ZM100 166 43 67h114Z"/>`, "0 0 200 200");
  };

  function no(tag, attrs, html) {
    const x = document.createElement(tag);
    Object.entries(attrs).forEach(([k, v]) => x.setAttribute(k, v));
    if (html) x.innerHTML = html; // só marcação fixa deste arquivo
    return x;
  }

  function botaoTema(classe) {
    const b = no("button", { type: "button", class: "botao-icone " + classe });
    const pintar = () => {
      const escuro = raiz.dataset.theme === "dark";
      b.innerHTML = svg(escuro ? SOL : LUA);
      b.setAttribute("aria-label", escuro ? "Usar cores claras" : "Usar cores escuras");
      b.title = b.getAttribute("aria-label");
    };
    b.addEventListener("click", () => { raiz.dataset.theme = raiz.dataset.theme === "dark" ? "light" : "dark"; gravar("tema", raiz.dataset.theme); pintar(); });
    pintar();
    return b;
  }

  // cada seção com título ganha um botão para recolher; a escolha fica lembrada
  function recolhiveis() {
    document.querySelectorAll(".secao").forEach((s) => {
      const h = s.querySelector(":scope > h2, :scope > header > h2");
      if (!h || h.classList.contains("alterna")) return;
      const chave = "sec:" + location.pathname + ":" + (s.id || h.textContent.trim());
      h.classList.add("alterna");
      h.tabIndex = 0;
      const aplicar = (fechada) => { s.classList.toggle("recolhida", fechada); h.setAttribute("aria-expanded", String(!fechada)); };
      const alternar = () => { const fechar = !s.classList.contains("recolhida"); aplicar(fechar); gravar(chave, fechar ? "1" : "0"); };
      h.addEventListener("click", alternar);
      h.addEventListener("keydown", (e) => { if (e.key === "Enter" || e.key === " ") { e.preventDefault(); alternar(); } });
      aplicar(ler(chave) === "1");
    });
  }

  document.addEventListener("DOMContentLoaded", () => {
    const cabecalho = document.querySelector(".cabecalho");
    if (cabecalho) {
      cabecalho.append(botaoTema(""));
      const menu = no("button", { type: "button", class: "botao-icone recolher-menu", "aria-label": "Recolher ou abrir o menu", title: "Recolher ou abrir o menu" }, svg('<path d="M4 6h16M4 12h10M4 18h16"/>'));
      menu.addEventListener("click", () => gravar("menu-curto", raiz.classList.toggle("menu-curto") ? "1" : "0"));
      cabecalho.append(menu);
    } else document.body.append(botaoTema("tema-solto"));
    document.querySelectorAll(".navegacao a").forEach((a) => {
      const nome = a.textContent.trim();
      if (!ICONES[nome]) return;
      a.title = nome;
      a.textContent = "";
      a.insertAdjacentHTML("afterbegin", svg(ICONES[nome]));
      const t = no("span", {});
      t.textContent = nome;
      a.append(t);
    });
    Object.entries(SIGILOS).forEach(([k, d]) => document.body.append(no("div", { class: "decor decor-" + k, "aria-hidden": "true" }, svg(d, "0 0 100 100"))));
    document.body.append(no("div", { class: "decor decor-conhecimento", "aria-hidden": "true" }, circulo()));
    const conteudo = document.querySelector(".conteudo");
    if (conteudo) conteudo.append(no("div", { class: "fita-runas", "aria-hidden": "true" }, [...Array(9)].map((_, i) => svg(runa(i + 30), "0 0 24 24")).join("")));
    recolhiveis();
    let espera = null;
    new MutationObserver(() => { if (!espera) espera = setTimeout(() => { espera = null; recolhiveis(); }, 80); })
      .observe(document.body, { childList: true, subtree: true });
  });
})();

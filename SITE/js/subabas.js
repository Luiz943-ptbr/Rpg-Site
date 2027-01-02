/* SUB-ABAS — agrupa as seções [data-aba] de uma página num menu; a escolhida fica no endereço (#). */
(() => {
  const corpo = document.getElementById("pagina-corpo");
  const secoes = corpo ? [...corpo.querySelectorAll("[data-aba]")] : [];
  if (!secoes.length) return;
  const nomes = [...new Set(secoes.map((s) => s.dataset.aba))];
  const id = (n) => n.normalize("NFD").replace(/[^a-zA-Z0-9]+/g, "-").replace(/\p{M}/gu, "").toLowerCase();
  const menu = window.app.el("nav", { class: "subabas", "aria-label": "Seções" },
    nomes.map((n) => window.app.el("a", { href: "#" + id(n), texto: n })));
  secoes[0].before(menu);
  const mostrar = () => {
    const atual = nomes.find((n) => "#" + id(n) === location.hash) || nomes[0];
    secoes.forEach((s) => s.classList.toggle("fora-da-aba", s.dataset.aba !== atual));
    [...menu.children].forEach((a) => {
      if (a.textContent === atual) a.setAttribute("aria-current", "page"); else a.removeAttribute("aria-current");
    });
  };
  window.addEventListener("hashchange", mostrar);
  mostrar();
})();

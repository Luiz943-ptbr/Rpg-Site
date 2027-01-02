/* AUTENTICAÇÃO — protege as páginas, mostra a conta e trata o "Sair".
   Páginas de login/cadastro usam <html data-auth="publica">; todas as outras
   começam com data-auth="pendente" (conteúdo oculto até confirmar a sessão).
   Atenção: isto é só experiência de uso. A proteção real dos dados é o RLS. */
(() => {
  const html = document.documentElement;
  const publica = html.dataset.auth === "publica";
  const { RAIZ } = window.app;
  const PAGINA_ENTRAR = RAIZ + "paginas/conta/entrar.html";

  /** Destino após o login: só aceita endereços dentro deste site (evita redirecionamento malicioso). */
  function destinoSeguro() {
    const voltar = new URLSearchParams(location.search).get("voltar");
    try {
      const url = new URL(voltar, location.href);
      if (url.href.startsWith(RAIZ) && !url.pathname.includes("/paginas/conta/")) return url.href;
    } catch (_) { /* ignora */ }
    return RAIZ + "index.html";
  }
  window.app.irParaDestino = () => location.replace(destinoSeguro());

  /** Garante que a conta tem registro em "perfis" (sem ele, toda criação falha).
      Contas criadas antes do gatilho do banco não o têm; a função garantir_perfil() o cria. */
  function avisoPerfil() {
    const main = document.querySelector("main.conteudo");
    if (!main || document.getElementById("aviso-perfil")) return;
    main.prepend(window.app.el("p", { id: "aviso-perfil", class: "nota nota-alerta", role: "alert",
      texto: "Sua conta ainda não está pronta no banco de dados (perfil ausente) e o reparo automático não funcionou. Se você administra o site, execute a migração v7 no Supabase (SQL Editor)." }));
  }
  async function garantirPerfil(usuario) {
    const chave = "perfil-ok:" + usuario.id;
    try {
      if (sessionStorage.getItem(chave)) return;
      const { data, error } = await db.from("perfis").select("id").eq("id", usuario.id).maybeSingle();
      if (error) { avisoPerfil(); return console.error("[Site RPG] não foi possível verificar o perfil:", error); }
      if (!data) {
        const r = await db.rpc("garantir_perfil");
        if (r.error) { avisoPerfil(); return console.error("[Site RPG] garantir_perfil falhou (execute a migração v7 no banco):", r.error); }
      }
      sessionStorage.setItem(chave, "1");
    } catch (e) { console.error("[Site RPG] erro ao garantir perfil:", e); }
  }

  async function mostrarConta(usuario) {
    const alvo = document.getElementById("nome-usuario");
    if (!alvo) return;
    alvo.textContent = usuario.email || "";
    alvo.dataset.usuarioId = usuario.id;   // clicar no próprio nome abre o perfil (edição)
    const { data } = await db.from("perfis").select("nome_exibicao").eq("id", usuario.id).maybeSingle();
    if (data && data.nome_exibicao) alvo.textContent = data.nome_exibicao;
  }

  async function iniciar() {
    const { data } = await db.auth.getSession();
    const sessao = data && data.session;

    if (publica) {
      // Quem já está logado não precisa ver login/cadastro
      // (exceto na volta do link de confirmação, que traz o token na URL).
      if (sessao && !location.hash.includes("access_token")) window.app.irParaDestino();
      return;
    }
    if (!sessao) {
      location.replace(PAGINA_ENTRAR + "?voltar=" + encodeURIComponent(location.href));
      return new Promise(() => {}); // a página está saindo; não libera os módulos
    }
    window.app.usuario = sessao.user;
    await garantirPerfil(sessao.user);
    html.dataset.auth = "ok";
    mostrarConta(sessao.user);
  }

  window.app.pronto = iniciar();

  // Navega para o login uma única vez (o "Sair" e o aviso de sessão encerrada podem coincidir).
  let indoParaLogin = false;
  function irParaLogin() {
    if (indoParaLogin) return;
    indoParaLogin = true;
    location.replace(PAGINA_ENTRAR);
  }

  document.addEventListener("click", async (e) => {
    if (!e.target.closest("[data-sair]")) return;
    await db.auth.signOut();
    irParaLogin();
  });

  // Saiu em outra aba? Esta também volta para o login.
  db.auth.onAuthStateChange((evento) => {
    if (evento === "SIGNED_OUT" && !publica) irParaLogin();
  });
})();

/* CONTA — formulários de entrar e cadastrar */
(() => {
  const { el, traduzirErro, RAIZ } = window.app;

  function mensagem(caixa, texto, tipo) {
    caixa.textContent = texto;
    caixa.className = "mensagem-formulario" + (tipo ? " " + tipo : "");
  }

  // ---------- ENTRAR ----------
  const formEntrar = document.getElementById("form-entrar");
  if (formEntrar) {
    const caixa = document.getElementById("mensagem-conta");
    formEntrar.addEventListener("submit", async (e) => {
      e.preventDefault();
      const botao = formEntrar.querySelector("button[type=submit]");
      botao.disabled = true;
      mensagem(caixa, "Entrando…", "");
      const { error } = await db.auth.signInWithPassword({
        email: formEntrar.email.value.trim(),
        password: formEntrar.senha.value,
      });
      if (error) {
        mensagem(caixa, traduzirErro(error), "erro");
        botao.disabled = false;
        return;
      }
      window.app.irParaDestino();
    });
  }

  // ---------- CADASTRAR ----------
  const formCadastro = document.getElementById("form-cadastrar");
  if (formCadastro) {
    const caixa = document.getElementById("mensagem-conta");
    const senha = formCadastro.senha;
    const confirmar = formCadastro["confirmar-senha"];

    const conferirSenhas = () =>
      confirmar.setCustomValidity(confirmar.value && senha.value !== confirmar.value ? "As senhas não coincidem." : "");
    senha.addEventListener("input", conferirSenhas);
    confirmar.addEventListener("input", conferirSenhas);

    formCadastro.addEventListener("submit", async (e) => {
      e.preventDefault();
      conferirSenhas();
      if (!formCadastro.reportValidity()) return;

      const botao = formCadastro.querySelector("button[type=submit]");
      botao.disabled = true;
      mensagem(caixa, "Criando sua conta…", "");

      const email = formCadastro.email.value.trim();
      const { data, error } = await db.auth.signUp({
        email,
        password: senha.value,
        options: {
          data: { nome_exibicao: formCadastro.nome.value.trim() },
          emailRedirectTo: RAIZ + "paginas/conta/entrar.html",
        },
      });

      if (error) {
        mensagem(caixa, traduzirErro(error), "erro");
        botao.disabled = false;
        return;
      }
      // E-mail já cadastrado: o Supabase devolve um usuário sem identidades (por segurança).
      if (data.user && Array.isArray(data.user.identities) && data.user.identities.length === 0) {
        mensagem(caixa, "Este e-mail já está cadastrado. Tente entrar.", "erro");
        botao.disabled = false;
        return;
      }
      if (data.session) { window.app.irParaDestino(); return; }

      // Confirmação de e-mail ligada: orienta a pessoa.
      formCadastro.hidden = true;
      caixa.replaceChildren(
        "Conta criada! Enviamos um link de confirmação para ", el("strong", { texto: email }),
        ". Confirme o e-mail e depois ", el("a", { href: "entrar.html", texto: "entre na sua conta" }), "."
      );
      caixa.className = "mensagem-formulario sucesso";
    });
  }
})();

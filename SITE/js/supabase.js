/* SUPABASE — conexão com o banco.
   A chave "publishable" é PÚBLICA por design: pode ficar no navegador, porque
   quem protege os dados são as políticas RLS do banco.
   NUNCA coloque aqui a chave "secret" / "service_role". */
(() => {
  const SUPABASE_URL = "https://cydtololycbafiuelczg.supabase.co";
  const SUPABASE_CHAVE_PUBLICA = "sb_publishable_YBZzKf-hVuZZzAkHKIpF7A_hEBgZ-Vw";

  // Endereço da raiz do site (pasta que contém index.html), qualquer que seja a página.
  const RAIZ = new URL("../", document.currentScript.src).href;

  window.db = window.supabase.createClient(SUPABASE_URL, SUPABASE_CHAVE_PUBLICA);

  /** Cria um elemento DOM de forma segura (texto sempre via textContent, nunca HTML). */
  function el(tag, atributos = {}, ...filhos) {
    const no = document.createElement(tag);
    for (const [k, v] of Object.entries(atributos)) {
      if (v === false || v == null) continue;
      if (k === "texto") no.textContent = v;
      else no.setAttribute(k, v === true ? "" : v);
    }
    for (const f of filhos.flat(Infinity)) {
      if (f == null || f === false) continue;
      no.append(f.nodeType ? f : document.createTextNode(String(f)));
    }
    return no;
  }

  /** Converte erros do Supabase em mensagens claras, em português.
      O erro original SEMPRE vai para o console (F12) e o código aparece na mensagem
      genérica, para facilitar o diagnóstico. */
  function traduzirErro(e) {
    if (e) console.error("[Site RPG] erro do servidor:", e);
    const msg = (e && e.message) || "";
    const codigo = String((e && (e.code || e.error_code)) || "");
    const status = e && e.status;

    // 1) Permissão (mensagens em inglês do banco)
    if (/permission denied|row-level security/i.test(msg)) return "Você não tem permissão para fazer isso.";

    // 2) Mensagens das funções do banco (RPC) já vêm em português e são seguras de exibir.
    if (["P0001", "42501", "28000"].includes(codigo) && msg) return msg;

    const porCodigo = {
      invalid_credentials: "E-mail ou senha incorretos.",
      email_not_confirmed: "Confirme seu e-mail antes de entrar. Procure o link na sua caixa de entrada.",
      user_already_exists: "Este e-mail já está cadastrado. Tente entrar.",
      weak_password: "Senha fraca. Use pelo menos 8 caracteres, misturando letras e números.",
      over_request_rate_limit: "Muitas tentativas. Aguarde um pouco e tente de novo.",
      over_email_send_rate_limit: "Muitos e-mails enviados. Aguarde um pouco e tente de novo.",
      signup_disabled: "O cadastro de novas contas está desativado.",
      email_address_invalid: "Informe um e-mail válido.",
      "23503": "Seu perfil de usuário não foi encontrado no banco de dados. Saia, entre novamente e tente de novo; se persistir, o administrador deve executar a migração v7.",
      "23502": "Preencha todos os campos obrigatórios.",
      "23514": "Confira os campos: algum valor está vazio ou longo demais.",
      "23505": "Este registro já existe.",
      "22P02": "Algum dado informado é inválido.",
      PGRST301: "Sua sessão expirou. Saia e entre novamente.",
      PGRST303: "Sua sessão expirou. Saia e entre novamente.",
      PGRST202: "O banco de dados está incompleto (falta uma função). Execute o SQL do projeto no Supabase.",
      PGRST205: "O banco de dados está incompleto (falta uma tabela). Execute o SQL do projeto no Supabase.",
      "42883": "O banco de dados está incompleto (falta uma função). Execute o SQL do projeto no Supabase.",
      "42P01": "O banco de dados está incompleto (falta uma tabela). Execute o SQL do projeto no Supabase.",
    };
    if (porCodigo[codigo]) return porCodigo[codigo];
    if (/failed to fetch|network|load failed/i.test(msg) || status === 0)
      return "Sem conexão com o servidor. Verifique sua internet e tente de novo.";
    if (/invalid login credentials/i.test(msg)) return porCodigo.invalid_credentials;
    if (status === 401) return porCodigo.PGRST301;
    return "Algo deu errado. Tente novamente em instantes." + (codigo ? ` (código ${codigo})` : "");
  }

  window.app = { RAIZ, el, traduzirErro, usuario: null, pronto: Promise.resolve() };
})();

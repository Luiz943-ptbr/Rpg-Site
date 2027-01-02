/* CARTINHAS — tipos, rótulos e selos usados pela lista e pela tela da cartinha. */
(() => {
  const { el } = window.app;

  // [valor, rótulo, dica]
  const TIPOS = [
    ["homebrew", "Homebrew", "Algo criado por você: regra, classe, criatura, ritual…"],
    ["habilidade_nova", "Habilidade nova", "Uma habilidade que não existe no sistema."],
    ["uso_habilidade", "Orientação sobre uso de habilidade", "Como (ou se) uma habilidade pode ser usada em certa situação."],
    ["item_equipamento", "Item ou equipamento personalizado", "Um item, arma ou equipamento sob medida."],
    ["acao_entre_sessoes", "Ação entre sessões", "O que o seu personagem faz fora de cena."],
    ["alteracao_personagem", "Alteração no personagem", "Mudança de ficha, evolução ou ajuste de história."],
    ["duvida_regra", "Dúvida de regra", "Uma pergunta sobre como uma regra funciona na mesa."],
    ["ideia_sessao", "Ideias de sessão", "Algo que você gostaria de ver numa próxima sessão."],
    ["sugestao", "Sugestão para a campanha", "Uma ideia de enredo, cena ou ambientação."],
    ["outro", "Outro", "Qualquer outro assunto para o mestre."],
  ];
  const rotuloTipo = (v) => (TIPOS.find((t) => t[0] === v) || [v, v])[1];

  /** Selo de situação. visao: 'recebida' (sou o mestre) | 'enviada' (sou o jogador). ultimoPapel: quem falou por último na discussão. */
  function selo(k, visao, ultimoPapel) {
    const souMestre = visao === "recebida";
    let rotulo, cls = "";
    if (k.status === "enviada") { rotulo = souMestre ? "Aguardando sua resposta" : "Aguardando o mestre"; cls = souMestre ? "badge-alerta" : ""; }
    else if (k.status === "em_discussao") {
      const minhaVez = souMestre ? ultimoPapel === "jogador" : ultimoPapel === "mestre";
      rotulo = minhaVez ? "Sua vez de responder" : (souMestre ? "Aguardando o jogador" : "Aguardando o mestre");
      cls = minhaVez ? "badge-alerta" : "";
    } else if (k.decisao === "aceita") { rotulo = "Aceita"; cls = "badge-sucesso"; }
    else if (k.decisao === "aceita_com_ressalvas") { rotulo = "Aceita com ressalvas"; cls = "badge-alerta"; }
    else { rotulo = "Não aceita"; cls = "badge-perigo"; }
    return el("span", { class: "badge " + cls, texto: rotulo });
  }

  window.app.cartinhas = { TIPOS, rotuloTipo, selo };
})();

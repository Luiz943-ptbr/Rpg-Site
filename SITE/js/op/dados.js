/* ORDEM PARANORMAL — regras em forma de dados (livro básico e Sobrevivendo ao Horror).
   Textos curtos são resumos próprios; o texto completo fica nos livros. */
(() => {
  const linhas = (s) => s.trim().split("\n").map((l) => l.trim().split("|"));
  // nome|atributo|T = só treinada|C = sofre carga
  const PERICIAS = linhas(`Acrobacia|agi||C
Adestramento|pre|T
Artes|pre|T
Atletismo|for
Atualidades|int
Ciências|int|T
Crime|agi|T|C
Diplomacia|pre
Enganação|pre
Fortitude|vig
Furtividade|agi||C
Iniciativa|agi
Intimidação|pre
Intuição|int
Investigação|int
Luta|for
Medicina|int
Ocultismo|int|T
Percepção|pre
Pilotagem|agi|T
Pontaria|agi
Profissão|int|T
Reflexos|agi
Religião|pre|T
Sobrevivência|int
Tática|int|T
Tecnologia|int|T
Vontade|pre`).map(([nome, attr, t, c]) => ({ nome, attr, treinada: !!t, carga: !!c }));

  // nome|perícias|poder|resumo|efeito
  const ORIGENS = linhas(`Acadêmico|Ciências,Investigação|Saber é Poder|Teste de Intelecto: 2 PE para +5.
Agente de Saúde|Intuição,Medicina|Técnica Medicinal|Soma Intelecto nos PV que cura.
Amnésico||Vislumbres do Passado|1×/sessão, teste de Int DT 10: reconhece algo e ganha 1d4 PE temporários. Duas perícias à escolha do mestre.
Artista|Artes,Enganação|Magnum Opus|1×/missão, alguém reconhece sua obra: +5 em testes de Presença contra a pessoa.
Atleta|Acrobacia,Atletismo|110%|Teste de For ou Agi (exceto Luta e Pontaria): 2 PE para +5.
Chef|Fortitude,Profissão|Ingrediente Secreto|No interlúdio, cozinhar dá dois benefícios de prato.
Criminoso|Crime,Furtividade|O Crime Compensa|Leva um item achado para a próxima missão sem contar no limite.
Cultista Arrependido|Ocultismo,Religião|Traços do Outro Lado|Um poder paranormal; começa com metade da Sanidade.|sanMetade
Desgarrado|Fortitude,Sobrevivência|Calejado|+1 PV a cada 5% de NEX.|pvNivel:1
Engenheiro|Profissão,Tecnologia|Ferramentas Favoritas|Um item (exceto arma) conta uma categoria abaixo.
Executivo|Diplomacia,Profissão|Processo Otimizado|Teste estendido ou revisar documentos: 2 PE para +5.
Investigador|Investigação,Percepção|Faro para Pistas|1×/cena, 1 PE para +5 ao procurar pistas.
Lutador|Luta,Reflexos|Mão Pesada|+2 no dano corpo a corpo.|danoCC:2
Magnata|Diplomacia,Pilotagem|Patrocinador da Ordem|Limite de crédito um nível acima.|credito
Mercenário|Iniciativa,Intimidação|Posição de Combate|1º turno da cena: 2 PE para ação de movimento extra.
Militar|Pontaria,Tática|Para Bellum|+2 no dano com armas de fogo.|danoFogo:2
Operário|Fortitude,Profissão|Ferramenta de Trabalho|Uma arma de trabalho: +1 em ataque, dano e margem de ameaça.
Policial|Percepção,Pontaria|Patrulha|+2 na Defesa.|def:2
Religioso|Religião,Vontade|Acalentar|+5 para acalmar; o alvo recupera 1d6 + Presença de SAN.
Servidor Público|Intuição,Vontade|Espírito Cívico|1 PE: +2 no bônus ao ajudar.
Teórico da Conspiração|Investigação,Ocultismo|Eu Já Sabia|Resistência a dano mental igual ao Intelecto.
T.I.|Investigação,Tecnologia|Motor de Busca|Com internet, 2 PE: usa Tecnologia no lugar de outra perícia.
Trabalhador Rural|Adestramento,Sobrevivência|Desbravador|2 PE para +5 nas duas perícias; ignora terreno difícil.
Trambiqueiro|Crime,Enganação|Impostor|1×/cena, 2 PE: usa Enganação no lugar de outra perícia.
Universitário|Atualidades,Investigação|Dedicação|+1 PE (+1 a cada NEX ímpar) e +1 no limite de PE.|universitario
Vítima|Reflexos,Vontade|Cicatrizes Psicológicas|+1 SAN a cada 5% de NEX.|sanNivel:1
Amigo dos Animais|Adestramento,Percepção|Companheiro Animal|Entende animais; o companheiro é um aliado (+2 numa perícia).
Astronauta|Ciências,Fortitude|Acostumado ao Extremo|1 PE: reduz 5 de dano de fogo, frio ou mental.
Chef do Outro Lado|Ocultismo,Profissão|Fome do Outro Lado|Pratos com partes de criaturas; cada um custa 1 SAN permanente.
Colegial|Atualidades,Tecnologia|Poder da Amizade|+2 em perícias perto do melhor amigo.
Cosplayer|Artes,Vontade|Não é Fantasia, é Cosplay!|Disfarce com Artes; +2 com cosplay relacionado.
Diplomata|Atualidades,Diplomacia|Conexões|+2 em Diplomacia.|pericia:Diplomacia:2
Explorador|Fortitude,Sobrevivência|Manual do Sobrevivente|2 PE: +5 para resistir a armadilhas, clima, doenças e venenos.
Experimento|Atletismo,Fortitude|Mutação|RD 2 e +2 numa perícia física; penalidade em Diplomacia.
Fanático por Criaturas|Investigação,Ocultismo|Conhecimento Oculto|Identifica criaturas por pistas; +2 contra a identificada.
Fotógrafo|Artes,Percepção|Através da Lente|2 PE: +5 para achar pistas pela câmera.
Inventor Paranormal|Profissão,Vontade|Invenção Paranormal|Invento que imita um ritual de 1º círculo.
Jovem Místico|Ocultismo,Religião|A Culpa é das Estrelas|1 PE e 1d6: no número da sorte, +2 em perícias na cena.
Legista do Turno da Noite|Ciências,Medicina|Luto Habitual|Metade do dano mental em cenas de legista; 2 PE para +5 em Medicina.
Mateiro|Percepção,Sobrevivência|Mapa Celeste|Nunca se perde vendo o céu; 2 PE para rolar de novo Sobrevivência.
Mergulhador|Atletismo,Fortitude|Fôlego de Nadador|+5 PV; prende a respiração pelo dobro do Vigor.|pv:5
Motorista|Pilotagem,Reflexos|Mãos no Volante|2 PE: +5 pilotando.
Nerd Entusiasta|Ciências,Tecnologia|O Inteligentão|Bônus de leitura aumenta um dado.
Profetizado|Vontade|Luta ou Fuga|+2 em Vontade; sinais da premonição dão 2 PE temporários. Uma perícia extra à escolha.|pericia:Vontade:2
Psicólogo|Intuição,Profissão|Terapia|Profissão no lugar de Diplomacia; 2 PE para salvar teste contra dano mental.
Repórter Investigativo|Atualidades,Investigação|Encontrar a Verdade|Investigação para persuadir; 2 PE para +5.`)
    .map(([nome, p, poder, resumo, efeito]) => ({ nome, pericias: p ? p.split(",") : [], poder, resumo, efeito }));

  // pv/pe/san: [inicial, por nível]; livre = perícias além das fixas (+ Intelecto)
  const CLASSES = {
    combatente: { nome: "Combatente", pv: [20, 4], pe: [2, 2], san: [12, 3], livre: 1, fixas: [], escolhas: [["Luta", "Pontaria"], ["Fortitude", "Reflexos"]], graus: 2, prof: ["simples", "tática", "leve"],
      habs: [[5, "Ataque Especial", "PE para +5 (até +20) no ataque ou dano."]] },
    especialista: { nome: "Especialista", pv: [16, 3], pe: [3, 3], san: [16, 4], livre: 7, fixas: [], escolhas: [], graus: 5, prof: ["simples", "leve"],
      habs: [[5, "Eclético", "2 PE: conta como treinado num teste."], [5, "Perito", "Duas perícias: PE para somar de +1d6 a +1d12."], [40, "Engenhosidade (veterano)", "+2 PE no Eclético."], [75, "Engenhosidade (expert)", "+4 PE no Eclético."]] },
    ocultista: { nome: "Ocultista", pv: [12, 2], pe: [4, 4], san: [20, 5], livre: 3, fixas: ["Ocultismo", "Vontade"], escolhas: [], graus: 3, prof: ["simples"],
      habs: [[5, "Escolhido pelo Outro Lado", "Conjura rituais de 1º círculo; começa com três."], [25, "Rituais de 2º círculo", ""], [55, "Rituais de 3º círculo", ""], [85, "Rituais de 4º círculo", ""]] },
    sobrevivente: { nome: "Sobrevivente", pv: [8, 2], pe: [2, 1], san: [8, 2], livre: 1, fixas: [], escolhas: [], graus: 0, prof: ["simples"],
      habs: [[1, "Empenho", "1 PE: +2 num teste de perícia."], [5, "Cicatrizado", "1×/sessão, sacrifica PV ou PE permanente para ignorar dano ou custo."]] },
  };

  // classe|trilha|habilidades em NEX 10, 40, 65, 99 (sobrevivente: estágios 2 e 4)|efeito
  const TRILHAS = linhas(`combatente|Aniquilador|A Favorita;Técnica Secreta;Técnica Sublime;Máquina de Matar
combatente|Comandante de Campo|Inspirar Confiança;Estrategista;Brecha na Guarda;Oficial Comandante
combatente|Guerreiro|Técnica Letal;Revidar;Força Opressora;Potência Máxima
combatente|Operações Especiais|Iniciativa Aprimorada;Ataque Extra;Surto de Adrenalina;Sempre Alerta|iniciativa
combatente|Tropa de Choque|Casca Grossa;Cai Dentro;Duro de Matar;Inquebrável|choque
combatente|Agente Secreto|Carteirada;O Sorriso;Método Investigativo;Multifacetado
combatente|Caçador|Rastrear o Paranormal;Estudar Fraquezas;Atacar das Sombras;Estudar a Presa
combatente|Monstruoso|Ser Amaldiçoado;Ser Macabro;Ser Assustador;Ser Aterrorizante
especialista|Atirador de Elite|Mira de Elite;Disparo Letal;Disparo Impactante;Atirar para Matar|elite
especialista|Infiltrador|Ataque Furtivo;Gatuno;Assassinar;Sombra Fugaz|infiltrador
especialista|Médico de Campo|Paramédico;Equipe de Trauma;Resgate;Reanimação
especialista|Negociador|Eloquência;Discurso Motivador;Eu Conheço um Cara;Truque de Mestre
especialista|Técnico|Inventário Otimizado;Remendão;Improvisar;Preparado para Tudo|tecnico
especialista|Bibliotecário|Conhecimento Prático;Leitor Contumaz;Rato de Biblioteca;A Força do Saber
especialista|Perseverante|Soluções Improvisadas;Fuga Obstinada;Determinação Inquestionável;Só Mais um Passo
especialista|Muambeiro|Mascate;Fabricação Própria;Laboratório de Campo;Achado Conveniente|muambeiro
ocultista|Conduíte|Ampliar Ritual;Acelerar Ritual;Anular Ritual;Canalizar o Medo
ocultista|Flagelador|Poder do Flagelo;Abraçar a Dor;Absorver Agonia;Medo Tangível
ocultista|Graduado|Saber Ampliado;Grimório Ritualístico;Rituais Eficientes;Conhecendo o Medo
ocultista|Intuitivo|Mente Sã;Presença Poderosa;Inabalável;Presença do Medo
ocultista|Lâmina Paranormal|Lâmina Maldita;Gladiador Paranormal;Conjuração Marcial;Lâmina do Medo
ocultista|Exorcista|Revelação do Mal;Poder da Fé;Parareligiosidade;Chagas da Resistência
ocultista|Possuído|Poder Não Desejado;As Sombras Dentro de Mim;Ele Me Ensina;Tornamo-nos Um
ocultista|Parapsicólogo|Terapia;Palavras-chave;Reprogramação Mental;A Sanidade Está Lá Fora
sobrevivente|Durão|Durão;Pancada Forte|durao
sobrevivente|Esperto|Esperto;Entendido
sobrevivente|Esotérico|Esotérico;Iniciado`).map(([classe, nome, h, efeito]) => ({ classe, nome, habs: h.split(";"), efeito }));

  // poderes por classe; "geral" vale para todos. nome~efeito (p: = treina a perícia ou +2)
  const lista = (s) => s.split(";").map((x) => { const [nome, efeito] = x.split("~"); return { nome, efeito }; });
  const PODERES = {
    combatente: lista("Armamento Pesado~prof:pesada;Ataque de Oportunidade;Combater com Duas Armas;Combate Defensivo;Golpe Demolidor;Golpe Pesado~golpePesado;Incansável;Presteza Atlética;Proteção Pesada~prof:pesada-prot;Reflexos Defensivos~def:2;Saque Rápido;Segurar o Gatilho;Sentido Tático;Tanque de Guerra~tanque;Tiro Certeiro;Tiro de Cobertura;Apego Angustiado;Caminho para Forca;Ciente das Cicatrizes;Correria Desesperada~desl:3;Engolir o Choro;Instinto de Fuga;Mochileiro~carga:5;Paranoia Defensiva;Sacrificar os Joelhos;Sem Tempo, Irmão;Valentão"),
    especialista: lista("Balística Avançada~balistica;Conhecimento Aplicado;Hacker;Mãos Rápidas;Mochila de Utilidades;Movimento Tático;Na Trilha Certa;Nerd;Ninja Urbano~ninja;Pensamento Ágil;Perito em Explosivos;Primeira Impressão;Acolher o Terror;Contatos Oportunos;Disfarce Sutil;Esconderijo Desesperado;Especialista Diletante;Flashback;Leitura Fria;Mãos Firmes;Plano de Fuga;Remoer Memórias;Resistir à Pressão"),
    ocultista: lista("Camuflar Ocultismo;Criar Selo;Envolto em Mistério;Especialista em Elemento;Ferramentas Paranormais;Fluxo de Poder;Guiado pelo Paranormal;Identificação Paranormal;Improvisar Componentes;Intuição Paranormal;Mestre em Elemento;Ritual Potente;Ritual Predileto;Tatuagem Ritualística;Deixe os Sussurros Guiarem;Domínio Esotérico;Estalos Macabros;Minha Dor me Impulsiona;Nos Olhos do Monstro;Olhar Sinistro;Sentido Premonitório;Sincronia Paranormal;Traçado Conjuratório"),
    sobrevivente: [],
    geral: lista("Transcender~transcender;Treinamento em Perícia~treino;Artista Marcial~marcial;Acrobático~p:Acrobacia;Ás do Volante~p:Pilotagem;Atlético~p:Atletismo,desl:3;Atraente;Dedos Ágeis~p:Crime;Detector de Mentiras~p:Intuição;Especialista em Emergências~p:Medicina;Estigmado;Foco em Perícia;Inventário Organizado~cargaInt;Informado~p:Atualidades;Interrogador~p:Intimidação;Mentiroso Nato~p:Enganação;Observador~p:Investigação;Pai de Pet~p:Adestramento;Palavras de Devoção~p:Religião;Parceiro;Pensamento Tático~p:Tática;Personalidade Esotérica~p:Ocultismo,pe:3;Persuasivo~p:Diplomacia;Pesquisador Científico~p:Ciências;Proativo~p:Iniciativa;Provisões de Emergência;Racionalidade Inflexível;Rato de Computador~p:Tecnologia;Resposta Rápida~p:Reflexos;Talentoso~p:Artes;Teimosia Obstinada~p:Vontade;Tenacidade~p:Fortitude;Sentidos Aguçados~p:Percepção;Sobrevivencialista~p:Sobrevivência;Sorrateiro~p:Furtividade;Vitalidade Reforçada~pvNivel:1,pericia:Fortitude:2;Vontade Inabalável~peMeio,pericia:Vontade:2"),
  };

  // nome|categoria|dano|margem|multiplicador|alcance|tipo|espaços|proficiência|uso (leve, uma, duas)|classe (cc, arr, disp, fogo)|extras
  const ARMAS = linhas(`Faca|0|1d4|19|2|Curto|C|1|simples|leve|cc|agil
Martelo|0|1d6|20|2||I|1|simples|leve|cc
Punhal|0|1d4|20|3||P|1|simples|leve|cc|agil
Bastão|0|1d6/1d8|20|2||I|1|simples|uma|cc
Machete|0|1d6|19|2||C|1|simples|uma|cc
Lança|0|1d6|20|2|Curto|P|1|simples|uma|cc
Cajado|0|1d6/1d6|20|2||I|2|simples|duas|cc|agil
Arco|0|1d6|20|3|Médio|P|2|simples|duas|disp
Besta|0|1d8|19|2|Médio|P|2|simples|duas|disp
Pistola|1|1d12|18|2|Curto|B|1|simples|leve|fogo|curta
Revólver|1|2d6|19|3|Curto|B|1|simples|leve|fogo|curta
Fuzil de caça|1|2d8|19|3|Médio|B|2|simples|duas|fogo|longa
Machadinha|0|1d6|20|3|Curto|C|1|tática|leve|cc
Nunchaku|0|1d8|20|2||I|1|tática|leve|cc|agil
Corrente|0|1d8|20|2||I|1|tática|uma|cc
Espada|1|1d8/1d10|19|2||C|1|tática|uma|cc
Florete|1|1d6|18|2||C|1|tática|uma|cc|agil
Machado|1|1d8|20|3||C|1|tática|uma|cc
Maça|1|2d4|20|2||I|1|tática|uma|cc
Acha|1|1d12|20|3||C|2|tática|duas|cc
Gadanho|1|2d4|20|4||C|2|tática|duas|cc
Katana|1|1d10|19|2||C|2|tática|duas|cc|agil
Marreta|1|3d4|20|2||I|2|tática|duas|cc
Montante|1|2d6|19|2||C|2|tática|duas|cc
Motoserra|1|3d6|20|2||C|2|tática|duas|cc
Arco composto|1|1d10|20|3|Médio|P|2|tática|duas|disp|forca
Balestra|1|1d12|19|2|Médio|P|2|tática|duas|disp
Submetralhadora|1|2d6|19|3|Curto|B|1|tática|uma|fogo|curta,auto
Espingarda|1|4d6|20|3|Curto|B|2|tática|duas|fogo|cartucho
Fuzil de assalto|2|2d10|19|3|Médio|B|2|tática|duas|fogo|longa,auto
Fuzil de precisão|3|2d10|19|3|Longo|B|2|tática|duas|fogo|longa
Bazuca|3|10d8|20|2|Médio|I|2|pesada|duas|fogo|foguete
Lança-chamas|3|6d6|20|2|Curto|Fogo|2|pesada|duas|fogo|combustivel
Metralhadora|2|2d12|19|3|Médio|B|2|pesada|duas|fogo|longa,auto
Pregador pneumático|0|1d4|20|4|Curto|P|1|simples|uma|disp
Estilingue|0|1d4|20|2|Curto|I|1|simples|duas|disp|forca
Revólver compacto|1|2d4|19|3|Curto|P|1|simples|leve|fogo|curta
Baioneta|0|1d4|19|2||P|1|tática|leve|cc
Faca tática|1|1d6|19|2|Curto|C|1|tática|leve|cc|agil
Gancho de carne|0|1d4|20|4||P|1|tática|leve|cc
Bastão policial|1|1d6|20|2|Curto|I|1|tática|uma|cc|agil
Picareta|0|1d6|20|4||P|1|tática|uma|cc
Shuriken|1|1d4|20|2|Curto|P|0.5|tática|leve|arr
Pistola pesada|1|2d8|18|2|Curto|B|1|tática|uma|fogo|curta
Espingarda de cano duplo|2|4d6|20|3|Curto|B|2|tática|duas|fogo|cartucho
Pistola sinalizadora|0|2d6|20|2|Curto|Fogo|1|simples|leve|disp
Soqueira|0|1d3|20|2||I|1|simples|leve|cc`).map(([nome, cat, dano, margem, mult, alcance, tipo, esp, prof, uso, classe, extras]) =>
    ({ nome, cat: +cat, dano, margem: +margem, mult: +mult, alcance, tipo, esp: +esp, prof, uso, classe, extras: (extras || "").split(",") }));

  // nome|categoria|espaços|grupo
  const ITENS = linhas(`Proteção leve|1|2|prot
Proteção pesada|2|5|prot
Escudo|1|2|prot
Kit de perícia|0|1|acessorio
Utensílio|1|1|acessorio
Vestimenta|1|1|acessorio
Amuleto sagrado|0|1|acessorio
Celular|0|1|acessorio
Chave de fenda universal|0|1|acessorio
Chaves|0|1|acessorio
Documentos falsos|1|1|acessorio
Manual operacional|1|1|acessorio
Notebook|0|2|acessorio
Balas curtas|0|1|municao
Balas longas|1|1|municao
Cartuchos|1|1|municao
Combustível|1|1|geral
Flechas|0|1|geral
Foguete|1|1|geral
Granada de atordoamento|0|1|geral
Granada de fragmentação|1|1|geral
Granada de fumaça|0|1|geral
Granada incendiária|1|1|geral
Mina antipessoal|1|1|geral
Dinamite|1|1|geral
Explosivo plástico|1|1|geral
Galão vermelho|0|2|geral
Granada de gás sonífero|1|1|geral
Granada de PEM|1|1|geral
Algemas|0|1|geral
Arpéu|0|1|geral
Bandoleira|1|1|geral
Binóculos|0|1|geral
Bloqueador de sinal|1|1|geral
Cicatrizante|1|1|geral
Corda|0|1|geral
Equipamento de sobrevivência|0|2|geral
Lanterna tática|1|1|geral
Máscara de gás|0|1|geral
Mochila militar|1|0|geral
Óculos de visão térmica|1|1|geral
Pé de cabra|0|1|geral
Pistola de dardos|1|1|geral
Spray de pimenta|1|1|geral
Taser|1|1|geral
Traje hazmat|1|2|geral
Alarme de movimento|0|1|geral
Alimento energético|2|1|geral
Aplicador de medicamentos|1|1|geral
Braçadeira reforçada|1|1|geral
Cão adestrado|1|0|geral
Coldre saque rápido|1|1|geral
Equipamento de escuta|1|1|geral
Estrepes|0|1|geral
Faixa de pregos|1|2|geral
Isqueiro|0|0.5|geral
Medicamento|1|0.5|geral
Óculos de visão noturna|1|1|geral
Óculos escuros|0|1|geral
Pá|0|2|geral
Paraquedas|1|2|geral
Traje de mergulho|1|2|geral
Traje espacial|2|5|geral
Amarras de elemento|2|1|paranormal
Câmera de aura paranormal|2|1|paranormal
Componentes ritualísticos|0|1|paranormal
Emissor de pulsos paranormais|2|1|paranormal
Escuta de ruídos paranormais|2|1|paranormal
Medidor de estabilidade da Membrana|2|1|paranormal
Scanner de manifestação|2|1|paranormal
Catalisador ritualístico|1|0.5|paranormal
Ligação Direta Infernal|2|1|paranormal
Medidor de Condição Vertebral|2|1|paranormal
Pé de Morto|2|1|paranormal
Pendrive selado|2|0.5|paranormal
Valete da Salvação|1|0.5|paranormal
Item personalizado|0|1|geral`).map(([nome, cat, esp, grupo]) => ({ nome, cat: +cat, esp: +esp, grupo }));

  // cada grupo só enxerga as suas modificações
  const MODS = {
    cc: ["Certeira", "Cruel", "Discreta", "Perigosa", "Tática"],
    fogo: ["Alongada", "Calibre Grosso", "Compensador", "Discreta", "Ferrolho Automático", "Mira Laser", "Mira Telescópica", "Silenciador", "Tática", "Visão de Calor", "Carregador Rápido"],
    municao: ["Dum Dum", "Explosiva"],
    leve: ["Discreta", "Reforçada"],
    pesada: ["Antibombas", "Blindada", "Reforçada"],
    escudo: ["Reforçada"],
    acessorio: ["Aprimorado", "Discreto", "Função Adicional", "Instrumental", "Bateria Potente"],
  };
  const PATENTES = [[0, "Recruta", "Baixo", [2, 0, 0, 0]], [20, "Operador", "Médio", [3, 1, 0, 0]], [50, "Agente especial", "Médio", [3, 2, 1, 0]], [100, "Oficial de operações", "Alto", [3, 3, 2, 1]], [200, "Agente de elite", "Ilimitado", [3, 3, 3, 2]]];

  window.app.op = { PERICIAS, ORIGENS, CLASSES, TRILHAS, PODERES, ARMAS, ITENS, MODS, PATENTES };
})();

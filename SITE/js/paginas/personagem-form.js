/* CRIAR / EDITAR PERSONAGEM (?id=... para editar) */
(async () => {
  const { el, traduzirErro, mensagem, estado, RAIZ } = window.app;
  await window.app.pronto;
  const eu = window.app.usuario && window.app.usuario.id;
  if (!eu) return;
  const form = document.getElementById("form-personagem");
  const caixa = document.getElementById("mensagem-personagem");
  const titulo = document.getElementById("titulo-personagem");
  const cancelar = document.getElementById("cancelar-personagem");
  const campoImagem = document.getElementById("campo-imagem");
  const id = new URLSearchParams(location.search).get("id");
  const TIPOS = { "image/jpeg": "jpg", "image/png": "png", "image/webp": "webp" };
  let atual = null;

  if (id) {
    if (!/^[0-9a-f-]{36}$/i.test(id)) return estado(document.getElementById("pagina-corpo"), "Personagem não informado.");
    const { data, error } = await db.from("personagens")
      .select("id, proprietario_id, nome, imagem_url, historia, atributos, habilidades, inventario").eq("id", id).maybeSingle();
    if (error || !data) {
      return document.getElementById("pagina-corpo").replaceChildren(el("p", { class: "estado-vazio", role: "alert" },
        error ? traduzirErro(error) : "Personagem não encontrado, ou você não tem acesso a ele. ",
        el("a", { href: RAIZ + "paginas/personagens/index.html", texto: "Voltar" })));
    }
    atual = data;
    titulo.textContent = "Editar personagem";
    document.title = "Editar personagem | Site RPG";
    ["nome", "historia", "atributos", "habilidades", "inventario"].forEach((k) => { form[k].value = data[k] || ""; });
    form.salvar.textContent = "Salvar alterações";
    cancelar.href = RAIZ + "paginas/personagens/ficha.html?id=" + encodeURIComponent(id);
    // só o dono troca a imagem (regra do armazenamento)
    if (data.proprietario_id !== eu) campoImagem.remove();
  }

  form.addEventListener("submit", async (e) => {
    e.preventDefault();
    const arq = form.imagem && form.imagem.files[0];
    if (arq && (!TIPOS[arq.type] || arq.size > 5 * 1024 * 1024)) return mensagem(caixa, "A imagem deve ser JPG, PNG ou WebP de até 5 MB.", "erro");
    const v = {
      nome: form.nome.value.trim(),
      historia: form.historia.value.trim() || null, atributos: form.atributos.value.trim() || null,
      habilidades: form.habilidades.value.trim() || null, inventario: form.inventario.value.trim() || null,
    };
    if (!v.nome) return mensagem(caixa, "Informe o nome do personagem.", "erro");
    form.salvar.disabled = true;
    mensagem(caixa, "Salvando…", "");

    let pid = id;
    if (atual) {
      const { data, error } = await db.from("personagens").update(v).eq("id", id).select("id");
      if (error || !data.length) { form.salvar.disabled = false; return mensagem(caixa, error ? traduzirErro(error) : "Não foi possível salvar (campanha arquivada ou sem permissão).", "erro"); }
    } else {
      const { data, error } = await db.from("personagens").insert(v).select("id").single();
      if (error) { form.salvar.disabled = false; return mensagem(caixa, traduzirErro(error), "erro"); }
      pid = data.id;
    }

    if (arq) {
      const caminho = `${eu}/${pid}/foto.${TIPOS[arq.type]}`;
      const up = await db.storage.from("imagens-personagens").upload(caminho, arq, { upsert: true, contentType: arq.type });
      const grava = up.error ? up : await db.from("personagens").update({ imagem_url: caminho }).eq("id", pid);
      if (grava.error) {
        form.hidden = true;
        caixa.replaceChildren("Personagem salvo, mas não foi possível enviar a imagem. ",
          el("a", { href: RAIZ + "paginas/personagens/ficha.html?id=" + encodeURIComponent(pid), texto: "Abrir a ficha" }));
        caixa.className = "mensagem-formulario sucesso";
        return;
      }
    }
    location.href = RAIZ + "paginas/personagens/ficha.html?id=" + encodeURIComponent(pid);
  });
})();

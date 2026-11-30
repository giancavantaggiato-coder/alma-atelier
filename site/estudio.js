/* Alma Atelier — Estúdio de conteúdo, a Central > Conteúdo na tela do computador.
   Só entra em telas largas (≥ 1100 px). No celular continua a tela de sempre.
   Quadro por etapa, mês inteiro e a mesa de trabalho de cada publicação (texto à esquerda, design à direita).
   Carrega depois do app.js: envolve render, viewCentral e bindCentral sem mudar o que já existe. */
"use strict";
const E = { vis: "quadro", aberta: null, timer: null, salvando: false, salvoEm: null, pendente: false };
const E_LARGO = 1100;
const eDesk = () => window.innerWidth >= E_LARGO;
const eAtivo = () => eDesk() && S.session && S.tab === "central" && S.direcao && C.sec === "conteudo" && C.pronto && !C.erro;

/* colunas do quadro: cada etapa do banco, com quem faz */
const E_COLS = [
  ["pauta", "Pauta", "Você aprova"],
  ["texto", "Texto", "O Claude escreve"],
  ["revisao_texto", "Revisar texto", "Você revisa"],
  ["design", "Design", "O Claude faz"],
  ["revisao_design", "Revisar design", "Você revisa"],
  ["agendar", "Agendar", "Você agenda"],
  ["agendado", "Agendado", "Conferir se saiu"]
];
/* cor da etapa: quem tem a vez */
const eTom = p => p.estado === "publicado" ? "pub" : p.estado === "ideia" ? "ideia" : ["agendar","agendado"].includes(p.estado) ? "pronto"
  : C_QUEM[p.estado] === "claude" ? "claude" : "voce";
const eConta = k => ({ atelier: "Atelier", loja: "Loja", blog: "Blog" }[k] || k);
const eDiaCurto = k => { const d = fromKey(k); return `${WDS[d.getDay()]} ${pad(d.getDate())}/${pad(d.getMonth() + 1)}`; };

/* ---------- ligação com o app ---------- */
(function(){
  const r0 = render, v0 = viewCentral, b0 = bindCentral;
  render = function(){
    const on = eAtivo();
    document.body.classList.toggle("c-desk", on);
    return r0.apply(this, arguments);
  };
  viewCentral = function(){
    if(eDesk() && C.ler && S.direcao){ E.aberta = C.ler; C.ler = null; C.sec = "conteudo"; }
    if(!eAtivo()){ return v0(); }
    C.editar = !!E.aberta;            /* segura o recarregamento automático enquanto a mesa está aberta */
    return E.aberta && C.pecas.some(p => p.id === E.aberta) ? eMesa() : eEstudio();
  };
  bindCentral = function(){ b0(); if(eAtivo()) bindEstudio(); };
  /* com a mesa aberta, o recarregamento só redesenha se não houver texto sendo digitado */
  const l0 = loadCentral;
  loadCentral = async function(){
    await l0.apply(this, arguments);
    if(!eAtivo() || !E.aberta) return;
    const foco = document.activeElement, digitando = foco && /TEXTAREA|INPUT/.test(foco.tagName) && foco.closest("#view");
    if(!E.pendente && !digitando && !document.querySelector("#sheet.show")) render();
  };
  let largo = eDesk();
  window.addEventListener("resize", () => { const l = eDesk(); if(l !== largo){ largo = l; if(!l){ E.aberta = null; C.editar = false; } if(S.session) render(); } });
  window.addEventListener("beforeunload", ev => { if(E.pendente){ ev.preventDefault(); ev.returnValue = ""; } });
})();

/* ---------- topo do estúdio ---------- */
function eTopo(){
  const base = C.pecas.filter(p => C.conta === "todas" || p.conta === C.conta);
  const ativas = base.filter(p => !["publicado","ideia"].includes(p.estado)), h = cHoje();
  const voce = ativas.filter(p => eTom(p) === "voce" || p.estado === "agendar").length;
  const claude = ativas.filter(p => eTom(p) === "claude").length;
  const atras = ativas.filter(p => cPrazo(p) && cPrazo(p) < h).length;
  const n = k => C.pecas.filter(p => (k === "todas" || p.conta === k) && !["publicado","ideia"].includes(p.estado)).length;
  return `<header class="e-topo">
    <div class="e-topo-l">
      <button class="e-voltar" data-csec="resumo">${CHEV_L}<span>Central</span></button>
      <h1 class="e-h">Conteúdo</h1>
      <p class="e-resumo"><span class="e-dot voce"></span>${plural(voce, "espera você", "esperam você")}<span class="e-dot claude"></span>${claude} com o Claude${atras ? `<span class="e-dot warn"></span>${plural(atras, "atrasada", "atrasadas")}` : ""}</p>
    </div>
    <div class="e-topo-r">
      <div class="e-chips">${[["todas","Todas"],["atelier","Atelier"],["loja","Loja"],["blog","Blog"]].map(([k, l]) =>
        `<button data-cconta-f="${k}" aria-pressed="${C.conta === k}">${l} <span class="tnum">${n(k)}</span></button>`).join("")}</div>
      <div class="e-seg">${[["quadro","Etapas"],["mes","Mês"]].map(([k, l]) => `<button data-evis="${k}" aria-pressed="${E.vis === k}">${l}</button>`).join("")}</div>
      <button class="e-nova" data-cpeca="novo">Nova publicação</button>
    </div>
  </header>`;
}
function eLegenda(){
  return `<div class="e-leg"><span><i class="e-tom voce"></i>com você</span><span><i class="e-tom claude"></i>com o Claude</span><span><i class="e-tom pronto"></i>pronto</span><span><i class="e-tom pub"></i>publicado</span><span class="e-leg-c"><b class="e-ct atelier">A</b>Atelier <b class="e-ct loja">L</b>Loja <b class="e-ct blog">B</b>Blog</span></div>`;
}
function eEstudio(){
  return `<div class="e-wrap">${eTopo()}${eLegenda()}${E.vis === "mes" ? eMes() : eQuadro()}</div>`;
}

/* ---------- quadro por etapa ---------- */
function eCartao(p){
  const h = cHoje(), z = cPrazo(p), atras = z && z < h && p.estado !== "agendado";
  const prazo = C_TAREFA[p.estado] && z ? (atras ? `atrasada, era ${dm(fromKey(z))}` : z === h ? "prazo hoje" : `prazo ${dm(fromKey(z))}`) : "";
  return `<button class="e-card ${eTom(p)}${atras ? " atras" : ""}" data-eabrir="${p.id}">
    <span class="e-card-top"><b class="e-ct ${p.conta}">${C_LETRA[p.conta]}</b><span class="tnum">${p.dia ? eDiaCurto(p.dia) : "sem data"}</span>${p.formato !== "blog" ? `<span class="e-fmt">${esc(cFormato(p.formato))}</span>` : ""}</span>
    <span class="e-card-t">${esc(p.titulo)}</span>
    ${prazo ? `<span class="e-card-p">${prazo}</span>` : ""}
    ${p.ajuste && ["texto","design"].includes(p.estado) ? `<span class="e-card-p aj">com pedido de ajuste</span>` : ""}
  </button>`;
}
function eQuadro(){
  const base = C.pecas.filter(p => C.conta === "todas" || p.conta === C.conta);
  const h = cHoje(), dez = dkey(addDays(new Date(), -10));
  const ord = (a, b) => String(a.dia || "9").localeCompare(String(b.dia || "9"));
  const cols = E_COLS.map(([k, nome, quem]) => {
    let l = base.filter(p => p.estado === k);
    if(k === "agendado") l = l.concat(base.filter(p => p.estado === "publicado" && p.dia && p.dia >= dez));
    l.sort(ord);
    const dono = (C_QUEM[k] || "") === "claude" ? "claude" : k === "agendado" ? "pronto" : "voce";
    const acao = k === "pauta" && l.length ? `<button class="e-col-acao" id="eAprovarPautas">Aprovar todas</button>` : "";
    return `<section class="e-col ${dono}"><header class="e-col-h"><span class="e-col-n">${nome}<span class="tnum">${l.length}</span></span><span class="e-col-q">${quem}</span>${acao}</header>
      <div class="e-col-l">${l.length ? l.map(eCartao).join("") : `<p class="e-vazio">Nada aqui</p>`}</div></section>`;
  }).join("");
  const ideias = base.filter(p => p.estado === "ideia");
  return `<div class="e-quadro">${cols}</div>
    ${ideias.length ? `<section class="e-ideias"><p class="label">Ideias sem data <span class="tnum">${ideias.length}</span></p><div class="e-ideias-l">${ideias.map(eCartao).join("")}</div></section>` : ""}`;
}

/* ---------- mês ---------- */
function eMes(){
  const base = C.pecas.filter(p => C.conta === "todas" || p.conta === C.conta);
  if(!C.mesC){ const prox = base.filter(p => p.dia && p.dia >= cHoje()).map(p => p.dia).sort()[0]; const d = prox ? fromKey(prox) : new Date(); C.mesC = new Date(d.getFullYear(), d.getMonth(), 1); }
  const y = C.mesC.getFullYear(), m = C.mesC.getMonth(), off = (new Date(y, m, 1).getDay() + 6) % 7, dias = new Date(y, m + 1, 0).getDate(), h = cHoje();
  const porDia = {}; base.filter(p => p.dia && p.dia.startsWith(`${y}-${pad(m + 1)}`)).forEach(p => (porDia[p.dia] ||= []).push(p));
  let cel = ""; for(let i = 0; i < off; i++) cel += `<div class="e-dia fora"></div>`;
  for(let d = 1; d <= dias; d++){
    const k = `${y}-${pad(m + 1)}-${pad(d)}`, l = (porDia[k] || []).sort((a, b) => a.conta.localeCompare(b.conta));
    cel += `<div class="e-dia${k === h ? " hoje" : ""}${k < h ? " passou" : ""}">
      <button class="e-dia-n tnum" data-enovo="${k}" title="Nova publicação neste dia">${d}</button>
      ${l.map(p => `<button class="e-item ${eTom(p)}" data-eabrir="${p.id}" title="${esc(p.titulo)}, ${esc(cEstado(p.estado))}"><b class="e-ct ${p.conta}">${C_LETRA[p.conta]}</b><span class="e-item-t">${esc(p.titulo)}</span><span class="e-item-e">${esc(C_CURTO[p.estado] || "")}</span></button>`).join("")}
    </div>`;
  }
  const nP = Object.values(porDia).flat().filter(p => p.estado === "pauta").length;
  return `<div class="e-mesbar"><button class="iconbtn" id="cMesAnt" aria-label="Mês anterior">${CHEV_L}</button><h2 class="e-mes-t">${cap1(MES[m])} ${y}</h2><button class="iconbtn" id="cMesProx" aria-label="Próximo mês">${CHEV_R}</button>
      ${nP ? `<button class="e-col-acao" id="eAprovarMes">Aprovar ${plural(nP, "pauta", "pautas")} do mês</button>` : ""}</div>
    <div class="e-sem">${["seg","ter","qua","qui","sex","sáb","dom"].map(d => `<span>${d}</span>`).join("")}</div>
    <div class="e-mes">${cel}</div>`;
}

/* ---------- mesa de trabalho de uma publicação ---------- */
const eEmbed = u => { try{ const x = new URL(u); if(!/(^|\.)figma\.com$/.test(x.hostname)) return null;
  x.hostname = "embed.figma.com"; x.searchParams.set("embed-host", "alma-atelier"); x.searchParams.delete("t"); return x.toString(); }catch(_){ return null; } };
const ePalavras = t => (String(t || "").trim().match(/\S+/g) || []).length;

function eEtapas(p){
  const ordem = C_ESTADOS.map(e => e[0]), atual = ordem.indexOf(p.estado), h = cHoje();
  const lista = ["pauta","texto","revisao_texto","design","revisao_design","agendar","agendado","publicado"];
  return `<ol class="e-etapas">${lista.map(k => {
    const i = ordem.indexOf(k), z = k === "publicado" ? p.dia : cPrazoDe(p, k), feito = i < atual, agora = i === atual;
    const dono = k === "publicado" ? "" : C_QUEM[k] === "claude" ? "Claude" : "você";
    return `<li class="${feito ? "feito" : agora ? "agora" : ""}${agora && z && z < h && k !== "publicado" ? " atras" : ""}"><span class="e-et-m"></span><span class="e-et-n">${esc((C_ETAPAS.find(e => e.estado === k) || {}).rotulo || k)}</span><span class="e-et-d tnum">${z ? (z === h ? "hoje" : dm(fromKey(z))) : ""}${dono ? ` <i>${dono}</i>` : ""}${agora && z && z < h && k !== "publicado" ? ` <b>atrasada</b>` : ""}</span></li>`;
  }).join("")}</ol>`;
}
function eAcoes(p){
  const b = (id, t, pri) => `<button class="e-btn${pri ? " pri" : ""}" id="${id}">${t}</button>`;
  switch(p.estado){
    case "ideia": return b("eDarData", "Dar data e virar pauta", true);
    case "pauta": return b("eAprPauta", "Aprovar pauta", true);
    case "texto": return `<span class="e-espera">O Claude está escrevendo. Você pode editar, se quiser.</span>`;
    case "revisao_texto": return b("eAjuste", "Pedir ajuste") + b("eAprTexto", "Aprovar texto", true);
    case "design": return `<span class="e-espera">O Claude está fazendo o design.</span>` + b("eAvanca", "Design pronto");
    case "revisao_design": return b("eAjuste", "Pedir ajuste") + b("eAprDesign", "Aprovar design", true);
    case "agendar": return b("eAgendado", "Já agendei", true);
    case "agendado": return b("ePublicado", "Saiu, marcar publicado", true);
    default: return p.link_publicado ? `<a class="e-btn" href="${esc(p.link_publicado)}" target="_blank" rel="noopener">Ver publicado</a>` : "";
  }
}
function eEditorTexto(p){
  if(p.formato === "carrossel"){
    const sl = cSlides(p.texto); if(!sl.length) sl.push("");
    return `<div class="e-slides" id="eSlides">${sl.map((t, i) => eSlide(t, i)).join("")}</div>
      <button class="e-mais" id="eMaisSlide">Acrescentar lâmina</button>`;
  }
  return `<textarea class="e-area${p.formato === "blog" ? " blog" : ""}" id="eTexto" placeholder="${p.formato === "blog" ? "Texto do blog" : "Texto da arte"}">${esc(p.texto || "")}</textarea>`;
}
const eSlide = (t, i) => `<div class="e-slide"><div class="e-slide-h"><span class="label">Lâmina ${i + 1}</span><button class="e-slide-x" data-etira="${i}" aria-label="Tirar lâmina ${i + 1}">Tirar</button></div><textarea class="e-area slide" data-eslide>${esc(t)}</textarea></div>`;

function eMesa(){
  const p = C.pecas.find(x => x.id === E.aberta), h = cHoje(), z = cPrazo(p), blog = p.formato === "blog";
  const emb = p.link_figma ? eEmbed(p.link_figma) : null;
  const meta = [eConta(p.conta), ...(blog ? [] : [cFormato(p.formato)]), p.dia ? `publica ${cDia(p.dia).toLowerCase()}${p.hora ? ` às ${String(p.hora).slice(0, 5)}` : ""}` : "sem data"].join(", ");
  const design = emb ? `<div class="e-fig"><iframe src="${esc(emb)}" allowfullscreen loading="lazy" title="Design no Figma"></iframe></div>
      <div class="e-fig-b"><a class="e-btn" href="${esc(p.link_figma)}" target="_blank" rel="noopener">Abrir no Figma</a><button class="e-btn" id="eTrocaFig">Trocar link</button></div>`
    : `<div class="e-fig vazio"><p>${blog ? "Cole o link da capa ou da arte de divulgação no Figma." : p.estado === "design" ? "O Claude está fazendo o design. O link aparece aqui quando ficar pronto." : "Cole o link do quadro no Figma para ver o design aqui."}</p>
      <div class="e-fig-in"><input id="eFigLink" type="url" placeholder="https://www.figma.com/design/…"><button class="e-btn pri" id="eFigSalva">Mostrar</button></div></div>`;
  return `<div class="e-wrap e-mesa-wrap">
    <header class="e-mtopo">
      <button class="e-voltar" id="eFechar">${CHEV_L}<span>${E.vis === "mes" ? "Mês" : "Etapas"}</span></button>
      <div class="e-mtopo-c"><p class="label">${esc(meta)}</p><input class="e-titulo" id="eTitulo" value="${esc(p.titulo)}" maxlength="200" aria-label="Título"></div>
      <div class="e-mtopo-r"><span class="e-salvo" id="eSalvo">${E.salvoEm ? `Salvo às ${E.salvoEm}` : ""}</span><button class="e-btn" data-cdet="${p.id}">Data e detalhes</button>${eAcoes(p)}</div>
    </header>
    ${eEtapas(p)}
    <div class="e-mesa${blog ? " blog" : ""}">
      <section class="e-txt">
        ${p.pauta ? `<div class="e-nota"><span class="label">Pauta</span><p>${esc(p.pauta)}</p></div>` : ""}
        ${p.ajuste ? `<div class="e-nota aj"><span class="label">Seu pedido de ajuste</span><p>${esc(p.ajuste)}</p></div>` : ""}
        <div class="e-bloco"><div class="e-bloco-h"><span class="label">${blog ? "Texto do blog" : p.formato === "carrossel" ? "Lâminas" : "Texto da arte"}</span><span class="e-conta tnum" id="eContaTxt"></span></div>${eEditorTexto(p)}</div>
        ${!blog ? `<div class="e-bloco"><div class="e-bloco-h"><span class="label">Legenda</span><span class="e-conta tnum" id="eContaLeg"></span></div><textarea class="e-area leg" id="eLegenda" placeholder="Legenda do post">${esc(p.legenda || "")}</textarea></div>` : ""}
      </section>
      <aside class="e-des"><div class="e-des-in"><div class="e-bloco-h"><span class="label">Design</span>${z && p.estado === "revisao_design" ? `<span class="e-conta">revisar até ${z === h ? "hoje" : dm(fromKey(z))}</span>` : ""}</div>${design}</div></aside>
    </div>
  </div>`;
}

/* ---------- comportamento ---------- */
function eLerTexto(){
  const sl = $$("#view [data-eslide]");
  if(sl.length) return sl.map(t => t.value.trim()).filter(Boolean).join("\n\n---\n\n") || null;
  const t = $("#eTexto"); return t ? (t.value.trim() || null) : undefined;
}
function eContar(){
  const p = C.pecas.find(x => x.id === E.aberta); if(!p) return;
  const t = eLerTexto() || "", ct = $("#eContaTxt"), cl = $("#eContaLeg"), leg = $("#eLegenda");
  if(ct) ct.textContent = p.formato === "carrossel" ? `${$$("#view [data-eslide]").length} lâminas, ${ePalavras(t)} palavras` : `${ePalavras(t)} palavras`;
  if(cl && leg){ const n = leg.value.length; cl.textContent = `${ePalavras(leg.value)} palavras, ${n} de 2.200 caracteres`; cl.classList.toggle("warn", n > 2200); }
}
const eAltura = t => { t.style.height = "auto"; t.style.height = (t.scrollHeight + 2) + "px"; };
function eSujo(){
  E.pendente = true; const s = $("#eSalvo"); if(s) s.textContent = "Alterações não salvas";
  clearTimeout(E.timer); E.timer = setTimeout(eSalvar, 1200);
}
async function eSalvar(){
  clearTimeout(E.timer);
  const p = C.pecas.find(x => x.id === E.aberta); if(!p || !E.pendente || E.salvando) return;
  const row = { titulo: ($("#eTitulo") || {}).value?.trim() || p.titulo };
  const tx = eLerTexto(); if(tx !== undefined) row.texto = tx;
  const leg = $("#eLegenda"); if(leg) row.legenda = leg.value.trim() || null;
  E.salvando = true; E.pendente = false; const s = $("#eSalvo"); if(s) s.textContent = "Salvando…";
  const { error } = await sb.from("cont_pecas").update(row).eq("id", p.id);
  E.salvando = false;
  if(error){ E.pendente = true; if(s) s.textContent = "Não salvou, tentando de novo"; E.timer = setTimeout(eSalvar, 4000); return; }
  Object.assign(p, row); const n = new Date(); E.salvoEm = `${pad(n.getHours())}:${pad(n.getMinutes())}`;
  if(s) s.textContent = E.pendente ? "Alterações não salvas" : `Salvo às ${E.salvoEm}`;
  if(E.pendente) E.timer = setTimeout(eSalvar, 1200);
}
async function eRecarregar(){ C.editar = false; await loadCentral(); render(); }
async function eMudar(row, btn, msg){
  await eSalvar(); busy(btn, true);
  const { error } = await sb.from("cont_pecas").update(row).eq("id", E.aberta);
  if(error){ busy(btn, false); return toast(errMsg(error)); }
  toast(msg); eRecarregar();
}
function eFechar(){ eSalvar(); E.aberta = null; E.salvoEm = null; C.editar = false; render(); window.scrollTo(0, 0); }

function bindEstudio(){
  const v = $("#view");
  v.querySelectorAll("[data-evis]").forEach(b => b.onclick = () => { E.vis = b.dataset.evis; render(); });
  v.querySelectorAll("[data-eabrir]").forEach(b => b.onclick = () => { E.aberta = b.dataset.eabrir; E.salvoEm = null; render(); window.scrollTo(0, 0); });
  v.querySelectorAll("[data-enovo]").forEach(b => b.onclick = () => sheetPeca("novo", b.dataset.enovo));
  const ant = $("#cMesAnt"), prox = $("#cMesProx");
  if(ant) ant.onclick = () => { C.mesC = new Date(C.mesC.getFullYear(), C.mesC.getMonth() - 1, 1); render(); };
  if(prox) prox.onclick = () => { C.mesC = new Date(C.mesC.getFullYear(), C.mesC.getMonth() + 1, 1); render(); };
  const ids = est => C.pecas.filter(p => p.estado === est && (C.conta === "todas" || p.conta === C.conta)).map(p => p.id);
  const ap = $("#eAprovarPautas"); if(ap) ap.onclick = () => cAprovar(ids("pauta"), ap);
  const am = $("#eAprovarMes"); if(am) am.onclick = () => { const y = C.mesC.getFullYear(), m = pad(C.mesC.getMonth() + 1);
    cAprovar(C.pecas.filter(p => p.estado === "pauta" && p.dia && p.dia.startsWith(`${y}-${m}`) && (C.conta === "todas" || p.conta === C.conta)).map(p => p.id), am); };

  if(!E.aberta) return;
  const p = C.pecas.find(x => x.id === E.aberta); if(!p) return;
  const on = (id, fn) => { const el = document.getElementById(id); if(el) el.onclick = () => fn(el); };
  on("eFechar", eFechar);
  on("eAprPauta", el => eMudar({ estado: "texto" }, el, "Pauta aprovada. O Claude escreve o texto"));
  on("eAprTexto", el => eMudar({ estado: "design", ajuste: null }, el, "Texto aprovado. Segue para o design"));
  on("eAprDesign", el => eMudar({ estado: "agendar", ajuste: null }, el, "Design aprovado. Pronto para agendar"));
  on("eAvanca", el => eMudar({ estado: "revisao_design" }, el, "Design pronto para revisar"));
  on("eAgendado", el => eMudar({ estado: "agendado" }, el, "Marcado como agendado"));
  on("ePublicado", el => eMudar({ estado: "publicado" }, el, "Publicada"));
  on("eDarData", () => sheetPeca(p.id));
  on("eAjuste", () => { eSalvar(); sheetAjuste(p); });
  on("eTrocaFig", () => sheetPeca(p.id));
  on("eFigSalva", el => { const u = $("#eFigLink").value.trim(); if(!eEmbed(u)) return toast("Cole um link do Figma");
    eMudar({ link_figma: u }, el, "Design ligado à publicação"); });

  /* edição */
  $$("#view .e-area").forEach(t => { eAltura(t); t.addEventListener("input", () => { eAltura(t); eContar(); eSujo(); }); });
  const tit = $("#eTitulo"); if(tit) tit.addEventListener("input", eSujo);
  const box = $("#eSlides");
  const religar = () => { $$("#view [data-eslide]").forEach(t => { eAltura(t); t.oninput = () => { eAltura(t); eContar(); eSujo(); }; });
    $$("#view [data-etira]").forEach((b, i) => { b.dataset.etira = i; b.onclick = () => { if($$("#view [data-eslide]").length < 2) return; b.closest(".e-slide").remove(); renum(); eContar(); eSujo(); }; }); };
  const renum = () => { $$("#view .e-slide").forEach((s, i) => { s.querySelector(".label").textContent = `Lâmina ${i + 1}`; }); religar(); };
  if(box){ religar(); on("eMaisSlide", () => { box.insertAdjacentHTML("beforeend", eSlide("", $$("#view [data-eslide]").length)); renum(); const l = $$("#view [data-eslide]").pop(); l.focus(); eContar(); }); }
  eContar();
}

/* atalhos: ⌘S salva, Esc volta ao quadro */
document.addEventListener("keydown", ev => {
  if(!E.aberta || !eAtivo()) return;
  if((ev.metaKey || ev.ctrlKey) && ev.key.toLowerCase() === "s"){ ev.preventDefault(); E.pendente = true; eSalvar(); }
  else if(ev.key === "Escape" && !document.querySelector("#sheet.show")){ eFechar(); }
});

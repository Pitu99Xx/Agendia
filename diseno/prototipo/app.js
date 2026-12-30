{
/* ───────── utilidades ───────── */
const $ = (q, r = document) => r.querySelector(q), $$ = (q, r = document) => [...r.querySelectorAll(q)];
const esc = s => String(s).replace(/[&<>"']/g, c => `&#${c.charCodeAt(0)};`);
const el = h => { const t = document.createElement('template'); t.innerHTML = h.trim(); return t.content.firstElementChild; };
const clamp = (v, a, b) => Math.max(a, Math.min(b, v)), mod = (a, b) => ((a % b) + b) % b;
const root = document.documentElement, stage = $('#stage'), win = $('#win'), main = $('#main');
const I = {
  csun: '<circle cx="9" cy="8" r="3"/><path d="M9 2.5v1M3.5 8h1M5.1 4.1l.7.7M12.9 4.1l-.7.7M10 19a3.5 3.5 0 0 1-.3-7 5 5 0 0 1 9.3 1 3 3 0 0 1-.5 6Z"/>', rain: '<path d="M7 14a4 4 0 0 1-.5-8 6 6 0 0 1 11.3 1.2A3.5 3.5 0 0 1 17 14ZM9 17.5 8 20M13 17.5 12 20M17 17.5 16 20"/>', moon: '<path d="M19 14.5A7.5 7.5 0 1 1 9.5 5a6 6 0 0 0 9.5 9.5Z"/>', stack: '<rect x="4" y="9" width="16" height="11" rx="3"/><path d="M7 5.5h10"/>', video: '<rect x="3.5" y="7" width="11" height="10" rx="2.5"/><path d="m14.5 11 6-3v8l-6-3"/>', play: '<path d="M8 5.5v13l10.5-6.500Z"/>', notch: '<rect x="3" y="5" width="18" height="14" rx="3"/><path d="M8.500 5v2a2 2 0 0 0 2 2h3a2 2 0 0 0 2-2V5"/>', ret: '<path d="M19 6v6a2 2 0 0 1-2 2H6M10 10l-4 4 4 4"/>',
  sun: '<circle cx="12" cy="12" r="4"/><path d="M12 3v2M12 19v2M3 12h2M19 12h2M5.600 5.600 7 7M17 17l1.400 1.400M5.600 18.400 7 17M17 7l1.400-1.400"/>', cal: '<rect x="4" y="5" width="16" height="15" rx="3"/><path d="M4 10h16M8 3v4M16 3v4"/>',
  list: '<path d="M9 6h11M9 12h11M9 18h11"/><circle cx="4.500" cy="6" r="1"/><circle cx="4.500" cy="12" r="1"/><circle cx="4.500" cy="18" r="1"/>', note: '<path d="M5 7h14M5 12h14M5 17h8"/>', search: '<circle cx="11" cy="11" r="6"/><path d="m20 20-4.500-4.500"/>',
  gear: '<path d="M4 7h10M18 7h2M4 17h2M10 17h10"/><circle cx="16" cy="7" r="2"/><circle cx="8" cy="17" r="2"/>', plus: '<path d="M12 5v14M5 12h14"/>', left: '<path d="m14 6-6 6 6 6"/>', right: '<path d="m10 6 6 6-6 6"/>', down: '<path d="m6 10 6 6 6-6"/>',
  panel: '<rect x="3.500" y="5" width="17" height="14" rx="3"/><path d="M15 5v14"/>', check: '<path d="m6 12.500 4 4 8-9"/>', page: '<path d="M7 3h7l4 4v14H7ZM14 3v4h4"/>', board: '<rect x="4" y="5" width="4.500" height="14" rx="1.500"/><rect x="10" y="5" width="4.500" height="9" rx="1.500"/><rect x="16" y="5" width="4.500" height="11" rx="1.500"/>',
  table: '<rect x="4" y="5" width="16" height="14" rx="2.500"/><path d="M4 10h16M10 10v9"/>', head: '<path d="M6 5v14M18 5v14M6 12h12"/>', text: '<path d="M5 6h14M12 6v13"/>', sq: '<rect x="4" y="4" width="16" height="16" rx="5"/><path d="m8 12.500 3 3 5-6"/>', bulb: '<path d="M9 18h6M10 21h4M8.500 15a6 6 0 1 1 7 0Z"/>',
  bell: '<path d="M6 16V11a6 6 0 0 1 12 0v5l1.500 2h-15ZM10 21h4"/>', pin: '<path d="M12 21s-6-5.500-6-11a6 6 0 0 1 12 0c0 5.500-6 11-6 11Z"/><circle cx="12" cy="10" r="2"/>', pen: '<path d="m5 19 1-4L16 5l3 3L9 18ZM14 7l3 3"/>', bin: '<path d="M5 7h14M10 7V4.500h4V7M7 7l1 12.500h8L17 7"/>', clock: '<circle cx="12" cy="12" r="8"/><path d="M12 7.500V12l3 2"/>', flag: '<path d="M6 21V4h11l-2 4 2 4H6"/>', rep: '<path d="M5 11a7 7 0 0 1 12-4l2 2M19 5v4h-4M19 13a7 7 0 0 1-12 4l-2-2M5 19v-4h4"/>'
};
const ic = (n, s = 18, w = 1.8) => `<svg width="${s}" height="${s}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="${w}" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${I[n]}</svg>`;

/* ───────── movimiento: los mismos parámetros que .spring(response:dampingFraction:) en SwiftUI ───────── */
const SP = { vivo: [.32, .78], suave: [.44, .86], amplio: [.56, .88], sereno: [.5, 1] }, EZ = {}, MS = {};
for (const [k, [r, z]] of Object.entries(SP)) {
  const w = 2 * Math.PI / r, T = z < 1 ? 7 / (z * w) : 9.2 / w, wd = w * Math.sqrt(Math.max(0, 1 - z * z)), p = [];
  for (let i = 0; i <= 44; i++) { const t = T * i / 44; p.push(i === 44 ? 1 : +(z < 1 ? 1 - Math.exp(-z * w * t) * (Math.cos(wd * t) + z * w / wd * Math.sin(wd * t)) : 1 - Math.exp(-w * t) * (1 + w * t)).toFixed(4)); }
  EZ[k] = `linear(${p.join()})`; MS[k] = T * 1000; root.style.setProperty('--' + k, `${T.toFixed(3)}s ${EZ[k]}`);
}
const RM = matchMedia('(prefers-reduced-motion:reduce)').matches; stage.classList.toggle('rm', RM);
let slow = false; const rate = () => slow ? .2 : 1;
const tick = () => { if (!slow) return; document.getAnimations().forEach(a => { if (a.playbackRate !== .2) a.playbackRate = .2; }); requestAnimationFrame(tick); };
const wait = ms => new Promise(r => setTimeout(r, ms / rate()));
const go = (n, f, sp = 'suave', o = {}) => {
  if (RM) f = f.map(k => ({ opacity: k.opacity ?? 1 }));
  const a = n.animate(f, { duration: RM ? 140 : o.ms ?? MS[sp], easing: RM || o.ms ? o.ease ?? 'ease-out' : EZ[sp], delay: RM ? 0 : o.delay ?? 0, fill: o.fill ?? 'backwards' });
  a.playbackRate = rate(); a.end = a.finished.catch(() => {}); return a;
};
let sc = 1;
const rect = n => { const b = n.getBoundingClientRect(); return { x: b.x / sc, y: b.y / sc, w: b.width / sc, h: b.height / sc }; };
const inWin = n => { const a = rect(n), b = rect(win); return { x: a.x - b.x, y: a.y - b.y, w: a.w, h: a.h }; };
const box = (r, br) => ({ left: r.x + 'px', top: r.y + 'px', width: r.w + 'px', height: r.h + 'px', borderRadius: br + 'px' });
const morph = (n, a, b, ra, rb, sp = 'amplio', o) => go(n, [box(a, ra), box(b, rb)], sp, o);
const roll = (e, t, dir = 1) => {
  t = String(t); if (e.dataset.v === t) return;
  const first = e.dataset.v === undefined || !e.offsetParent; e.dataset.v = t;
  const old = [...e.children], n = document.createElement('span'); n.textContent = t; e.classList.add('roll'); if (!old.length) e.textContent = ''; e.append(n);
  if (first) return old.forEach(o => o.remove());
  old.forEach(o => { o.ariaHidden = 'true'; go(o, [{ opacity: 1, translate: '0 0' }, { opacity: 0, translate: `0 ${-dir * 45}%` }], 'vivo', { fill: 'forwards' }).end.then(() => o.remove()); });
  go(n, [{ opacity: 0, translate: `0 ${dir * 55}%` }, { opacity: 1, translate: '0 0' }], 'vivo');
};
/* lo que ya estaba se desliza a su nuevo sitio; lo que llega, aparece */
const flip = (r, fn, sp = 'suave') => {
  const old = new Map($$('[data-k]', r).map(n => [n.dataset.k, rect(n)])); fn(); let j = 0;
  $$('[data-k]', r).forEach(n => {
    const o = old.get(n.dataset.k);
    if (!o) return go(n, [{ opacity: 0, translate: '0 10px' }, { opacity: 1, translate: '0 0' }], sp, { delay: j++ * 22 });
    const b = rect(n), x = o.x - b.x, y = o.y - b.y; if (Math.abs(x) + Math.abs(y) > .6) go(n, [{ translate: `${x}px ${y}px` }, { translate: '0 0' }], sp);
  });
};
const sync = (host, items, make) => {
  const have = new Map([...host.children].filter(n => n.dataset.k).map(n => [n.dataset.k, n]));
  const keep = items.map(x => { const n = have.get(x.k) ?? make(x); have.delete(x.k); x.up?.(n); return n; });
  have.forEach(n => n.remove()); keep.forEach((n, i) => { const at = host.children[i + (host.firstElementChild?.dataset.fix ? 1 : 0)]; if (at !== n) host.insertBefore(n, at ?? null); });
};
const seg = (host, opts, val, cb, glass = true) => {
  host.className = 'sg' + (glass ? ' glass' : ''); host.innerHTML = '<i></i>' + opts.map(([k, t]) => `<button type="button" data-v="${k}">${t}</button>`).join('');
  const th = host.firstChild; let cur = val;
  const set = (v, still) => {
    const b = $(`[data-v=${v}]`, host); $$('button', host).forEach(x => x.ariaPressed = x === b); if (still) th.style.transition = 'none';
    th.style.width = b.offsetWidth + 'px'; th.style.translate = b.offsetLeft + 'px 0'; if (still) { th.offsetWidth; th.style.transition = ''; }
    else if (v !== cur) go(th, [{ scale: '1 1' }, { scale: '1.06 .9', offset: .22 }, { scale: '1 1' }], 'vivo'); cur = v;
  };
  host.addEventListener('click', e => { const v = e.target.closest('[data-v]')?.dataset.v; if (v && v !== cur) { set(v); cb(v, e); } });
  set(val, true); return Object.assign(set, { fit: () => set(cur, true) });
};

/* ───────── datos de ejemplo. Día 0 = lunes 28 de diciembre de 2026; hoy es el 2 ───────── */
const C = { Personal: '#3E7BFA', Universidad: '#8A5CF0', Trabajo: '#E08A1E', Viajes: '#1E9E8A', Casa: '#D6567A', Familia: '#1E9E8A' };
/* listas de recordatorios: independientes de los calendarios. «o» es su orden en la vista por lista */
const PAL = ['#3E7BFA', '#8A5CF0', '#E08A1E', '#1E9E8A', '#D6567A', '#D6452B', '#6B7684'], CAL = ['Personal', 'Universidad', 'Trabajo', 'Familia'];
let LS = [['Personal', 1], ['Universidad', 0], ['Trabajo', 2], ['Viajes', 3], ['Casa', 4]].map(([n, o]) => ({ n, o, c: C[n] }));
const PRI = ['', 'Prioridad baja', 'Prioridad media', 'Prioridad alta'];
const col = x => x.kind === 'bl' ? '#6B7684' : x.kind === 're' ? LS.find(l => l.n === x.cal)?.c ?? '#6B7684' : C[x.cal];
const HOY = 2, NOW = 635, DW = ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'], MN = ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'];
const D = n => new Date(2026, 11, 28 + n), cap = s => s[0].toUpperCase() + s.slice(1), hm = m => `${Math.floor(m / 60)}:${String(m % 60).padStart(2, '0')}`;
const FEST = { '-3': 'Navidad', 4: 'Año Nuevo', 9: 'Reyes' };
const E = (id, t, cal, d, s, e, x) => ({ id, t, cal, d, s, e, kind: 'ev', ...x }), R = (id, t, cal, d, x) => ({ id, t, cal, d, kind: 're', ...x });
let items = [
  E('claustro0', 'Claustro', 'Universidad', -27, 720, 780), E('equipo', 'Cena de equipo', 'Trabajo', -25, 1260, 1380), E('dentista', 'Dentista', 'Personal', -21, 600, 630), E('notas', 'Entrega de notas', 'Universidad', -19, 540, 600), E('padel0', 'Pádel', 'Personal', -19, 1200, 1260), E('concierto', 'Concierto', 'Personal', -17, 1260, 1380), E('tut0', 'Tutorías', 'Universidad', -14, 540, 630), E('padel1', 'Pádel', 'Personal', -12, 1200, 1260), E('navi', 'Comida de Navidad', 'Trabajo', -10, 840, 1020), E('tut1', 'Tutorías', 'Universidad', -7, 540, 630), E('coche', 'Revisión del coche', 'Personal', -7, 1020, 1080), E('nb', 'Nochebuena', 'Familia', -4, 1260, 1380), E('nav', 'Comida en familia', 'Familia', -3, 840, 1020),
  E('tut2', 'Tutorías', 'Universidad', 0, 540, 630), E('fisio', 'Fisioterapia', 'Personal', 0, 1080, 1140), E('banco', 'Llamada con el banco', 'Personal', 1, 600, 660), E('corregir', 'Corregir trabajos', 'Universidad', 1, 960, 1080),
  E('reunion', 'Reunión de departamento', 'Universidad', 2, 600, 660, { lugar: 'Sala 2', nota: 'orden' }), E('comida', 'Comida con Marta', 'Personal', 2, 840, 900, { lugar: 'Restaurante del puerto' }), E('padel', 'Pádel', 'Personal', 2, 1200, 1260, { lugar: 'Pista 4' }),
  E('primos', 'Llamada con los primos', 'Familia', 2, 1290, 1320, { join: true }),
  E('aperitivo', 'Aperitivo en casa', 'Familia', 3, 780, 870), E('nochevieja', 'Cena de Nochevieja', 'Familia', 3, 1260, 1320), E('familiar', 'Comida familiar', 'Familia', 4, 870, 1020), E('ruta', 'Ruta por la sierra', 'Personal', 5, 660, 780), E('repaso', 'Repasar la semana', 'Personal', 6, 1140, 1200),
  E('tut3', 'Tutorías', 'Universidad', 7, 540, 630, { nota: 'plan' }), E('padel2', 'Pádel', 'Personal', 9, 1200, 1260), E('claustro1', 'Claustro', 'Universidad', 10, 720, 780), E('dentista2', 'Dentista', 'Personal', 11, 600, 630), E('tut4', 'Tutorías', 'Universidad', 14, 540, 630), E('cine', 'Cine', 'Personal', 19, 1200, 1320), E('tut5', 'Tutorías', 'Universidad', 21, 540, 630), E('entrega', 'Reunión de proyecto', 'Trabajo', 24, 660, 720),
  R('seguro', 'Renovar el seguro del coche', 'Casa', 1, { du: 30 }), R('correr', 'Salir a correr', 'Personal', 2, { s: 480, done: true }), R('taller', 'Llamar al taller', 'Casa', 2, { s: 720 }), R('presenta', 'Preparar la presentación', 'Trabajo', 2, { s: 990, e: 1080, nota: 'guion' }), R('billetes', 'Comprar billetes a Lisboa', 'Viajes', 2, { lim: '4 ene', du: 30 }), R('regalo', 'Regalo de Reyes', 'Personal', 2, { lim: '5 ene', du: 45, nota: 'regalos' }), R('memoria', 'Enviar la memoria docente', 'Universidad', 2, { lim: '8 ene', du: 60, nota: 'memoria', sub: [['Reunir los datos del curso', true], ['Redactar el resumen'], ['Subirla al portal']] }), R('actas', 'Firmar las actas', 'Universidad', 7)
];
const PG = {
  orden: { t: 'Orden del día', x: 'Reparto de grupos, calendario de exámenes y presupuesto para material.', l: [['cal', 'Reunión de departamento, 10:00', 'reunion']], w: 'Hoy', b: [['h', 'Temas'], ['p', 'Reparto de grupos, calendario de exámenes y presupuesto para material.'], ['h', 'Para preguntar'], ['todo', 'El aula de prácticas del segundo cuatrimestre'], ['todo', 'Fecha del próximo claustro']] },
  memoria: { t: 'Memoria docente', x: 'Faltan los resultados de las encuestas y el anexo con la bibliografía.', l: [['sq', 'Enviar la memoria docente', 'memoria'], ['cal', 'Tutorías, lunes 4', 'tut3']], w: 'Hoy', b: [['p', 'Resumen del curso para el departamento. La estructura es la del año pasado, con un apartado nuevo sobre las prácticas.'], ['h', 'Qué falta'], ['todo', 'Pedir las encuestas a secretaría'], ['todo', 'Revisar la bibliografía'], ['todo', 'Actualizar el anexo de prácticas'], ['call', 'La secretaría cierra el día 8 a las 14:00.']] },
  guion: { t: 'Guion', x: 'Tres ideas, una por diapositiva. Terminar con las preguntas abiertas.', l: [['sq', 'Preparar la presentación', 'presenta']], w: 'Hoy', b: [['p', 'Tres ideas, una por diapositiva. Terminar con las preguntas abiertas.'], ['todo', 'Elegir la imagen de portada'], ['todo', 'Ensayar una vez con reloj']] },
  plan: { t: 'Plan del curso', x: '', l: [['cal', 'Tutorías, cada lunes', 'tut3']], w: 'Ayer', b: [['p', 'Bloques, fechas y prácticas del segundo cuatrimestre.'], ['tb']] },
  lisboa: { t: 'Lisboa en febrero', x: '', l: [['sq', 'Comprar billetes a Lisboa', 'billetes']], w: '27 dic', b: [['p', 'Del 12 al 14 de febrero.'], ['todo', 'Billetes'], ['todo', 'Hotel cerca del centro']] },
  regalos: { t: 'Ideas para regalos', x: '', l: [['sq', 'Regalo de Reyes', 'regalo']], w: '26 dic', b: [['todo', 'Un libro'], ['todo', 'Entradas para un concierto']] },
  diario: { t: 'Diario', x: '', l: [], w: '25 dic', b: [['p', 'Una línea al día, sin más pretensiones.']] }
};
let P = [['reforma', 'Reforma del despacho', 'Casa', 'Sin fecha', 0], ['web', 'Web personal', 'Personal', 'Marzo', 0], ['articulo', 'Artículo de revisión', 'Universidad', '29 ene', 1], ['pres', 'Presentación', 'Trabajo', 'Hoy, 16:30', 1], ['viaje', 'Viaje a Lisboa', 'Viajes', '12 feb', 1], ['fotos', 'Fotos del año', 'Personal', '20 dic', 2]].map(([id, t, cal, f, st]) => ({ id, t, cal, f, st }));
const S = { sec: 'hoy', hd: HOY, plan: false, nt: false, yr: false, y: 2027, mode: 'semana', d: HOY, m: 11, list: null, by: 'lista', rs: 'memoria', off: {}, sub: null, aj: 'cuentas', kb: 'tablero', th: 'auto' };
const $i = id => items.find(x => x.id === id);
const dayName = d => d === HOY ? 'Hoy' : d === HOY + 1 ? 'Mañana' : d === HOY - 1 ? 'Ayer' : `${cap(DW[mod(d, 7)])} ${D(d).getDate()}`;
const when = x => { const b = (x.bl && $i(x.bl)) || x; return b.s != null ? `${dayName(b.d)}, ${hm(b.s)}` : x.lim ? 'Límite ' + x.lim : dayName(x.d); };

/* ───────── barra lateral ───────── */
const NAV = [['hoy', 'sun', 'Hoy'], ['cal', 'cal', 'Calendario'], ['rec', 'list', 'Recordatorios'], ['notas', 'note', 'Notas'], ['buscar', 'search', 'Buscar']], ORD = ['hoy', 'cal', 'rec', 'notas', 'aj'];
$('#nav').innerHTML = NAV.map(([k, i, t]) => `<button data-s="${k}">${ic(i, 17)}<span>${t}</span><em></em></button>`).join('');
$('#side').append(el(`<button class="aj" data-s="aj">${ic('gear', 17)}<span>Ajustes</span></button>`));
let lowK;
const TREE = [['Docencia', ['memoria', 'plan']], ['Viajes', ['lisboa']]];
const low = () => {
  const k = S.sec === 'cal' ? 'cal' : S.sec === 'notas' ? 'notas' : 'list', L = $('#low');
  if (k !== lowK) {
    lowK = k;
    L.innerHTML = k === 'notas' ? '<h2>Páginas</h2>' + TREE.map(([g, c]) => `<button data-g aria-expanded="true"><i style="rotate:90deg;transition:rotate var(--vivo)">${ic('right', 13, 2.2)}</i><span>${g}</span></button><div class="fold"><div>${c.map(p => `<button class="ch" data-p="${p}"><span>${PG[p].t}</span></button>`).join('')}</div></div>`).join('') + `<button data-p="proyectos">${ic('board', 15)}<span>Proyectos</span></button><button data-p="diario">${ic('page', 15)}<span>Diario</span></button>`
      : k === 'cal' ? '<h2>Calendarios</h2>' + CAL.map(c => `<button data-cal="${c}" style="--c:${C[c]}"><i class="dot" style="transition:scale var(--vivo),opacity .2s"></i><span>${c}</span><em></em></button>`).join('')
        : `<h2>Listas<button class="ad" data-nueva aria-label="Nueva lista" title="Nueva lista">${ic('plus', 15, 2.2)}</button></h2>`;
    if (k === 'list') LS.forEach(l => L.append(mkL(l)));
    $$('button', L).forEach((b, i) => go(b, [{ opacity: 0, translate: '0 8px' }, { opacity: 1, translate: '0 0' }], 'suave', { delay: i * 16 }));
  }
  if (k === 'list') $$('button[data-list]', L).forEach(b => roll($('em', b), items.filter(x => x.kind === 're' && !x.done && x.cal === b.dataset.list).length || ''));
  if (k === 'cal') $$('[data-cal]', L).forEach(b => { const o = S.off[b.dataset.cal]; b.ariaPressed = !o; $('.dot', b).style.cssText += `;scale:${o ? .5 : 1};opacity:${o ? .4 : 1}`; });
};
const left = () => items.filter(x => x.kind === 'ev' ? x.d === HOY && x.e > NOW : x.kind === 're' && x.d <= HOY && !x.done);
const moveSel = still => {
  const t = S.sec === 'rec' && S.list ? Lb(S.list) : S.sec === 'notas' && S.sub ? $(`#low>[data-p="${S.sub}"],#low .fold:not(.no) [data-p="${S.sub}"]`) ?? $('[data-s=notas]') : $(`[data-s="${S.sec}"]`), s = $('#sel');
  $$('#side [aria-current]').forEach(n => n.removeAttribute('aria-current')); t.setAttribute('aria-current', 'page');
  const y = rect(t).y - rect($('#side')).y, pos = Math.round(y) + 'px'; if (still) s.style.transition = 'none';
  if (s.dataset.y !== pos && !still) go(s, [{ scale: '1 1' }, { scale: '.985 1.22', offset: .2 }, { scale: '1 1' }], 'vivo');
  s.dataset.y = pos; s.style.translate = `0 ${pos}`; s.style.height = rect(t).h + 'px'; if (still) { s.offsetWidth; s.style.transition = ''; }
};
const side = () => { low(); roll($('[data-s=hoy] em'), left().length); moveSel(); };
$('#side').addEventListener('click', e => {
  const b = e.target.closest('button'); if (!b) return; const { s, list, cal, p } = b.dataset; if ('nueva' in b.dataset) return edL();
  if (s === 'buscar') return openCmd('buscar', b);
  if (s) { if (s === 'rec') S.list = null; if (s === 'notas' && S.sec === 'notas' && S.sub) return closeSub(); return show(s, s === 'rec'); }
  if (list) { S.list = S.list === list && S.sec === 'rec' ? null : list; return show('rec', true); }
  if (cal) { S.off[cal] = !S.off[cal]; low(); apply(); return; }
  if (p) return openSub(p);
  if ('g' in b.dataset) { const f = b.nextElementSibling, o = f.classList.toggle('no'); b.ariaExpanded = !o; b.firstChild.style.rotate = o ? '0deg' : '90deg'; wait(330).then(() => moveSel()); }
});

/* ───────── crear, editar y borrar listas ───────── */
const mkL = l => el(`<button data-list="${esc(l.n)}" style="--c:${l.c}"><i class="dot"></i><span>${esc(l.n)}</span><em></em></button>`);
const Lb = n => $$('#low [data-list]').find(b => b.dataset.list === n && b.offsetParent);
const fold = (n, on, sp = 'suave') => { const h = n.offsetHeight + 'px', z = { height: '0px', opacity: 0, overflow: 'clip' }, a = { height: h, opacity: 1, overflow: 'clip' }; return go(n, on ? [z, a] : [a, z], sp, on ? {} : { fill: 'forwards' }).end; };
const shake = n => go(n, [{ translate: '0' }, { translate: '-6px' }, { translate: '5px' }, { translate: '-3px' }, { translate: '0' }], 0, { ms: 300 });
/* el mismo hueco sirve para una lista nueva (sin l) y para editar una que ya existe */
const edL = l => {
  if ($('.nw')) return $('.nw input').focus(); let c = l?.c ?? PAL.find(x => !LS.some(y => y.c === x)) ?? PAL[LS.length % PAL.length], done = false; const b = l && Lb(l.n);
  const f = el(`<form class="nw" style="--c:${c}"><div class="rw"${l ? ` data-list="${esc(l.n)}"` : ''}><i class="dot"></i><input aria-label="Nombre de la lista" placeholder="Nombre de la lista" maxlength="24" autocomplete="off" value="${esc(l?.n ?? '')}"></div><div class="cs"><div class="sw" role="group" aria-label="Color">${PAL.map((x, i) => `<button type="button" data-c="${x}" style="--c:${x}" aria-label="Color ${i + 1}"></button>`).join('')}</div></div></form>`), q = $('input', f), cs = $('.cs', f);
  if (b) { b.after(f); b.style.display = 'none'; fold(cs, true); } else { $('#low').append(f); fold(f, true); }
  $$('.sw button', f).forEach((x, i) => go(x, [{ opacity: 0, scale: .3 }, { opacity: 1, scale: 1 }], 'vivo', { delay: 70 + i * 22 }));
  const mark = () => $$('.sw button', f).forEach(x => { x.classList.toggle('on', x.dataset.c === c); x.ariaPressed = x.dataset.c === c; }); mark(); q.focus({ preventScroll: true }); q.select();
  const shut = async () => { done = true; if (b) { $('.rw', f).remove(); b.style.display = ''; await fold(cs, false); } else await fold(f, false, 'vivo'); f.remove(); };
  const save = nav => {
    const n = q.value.trim(); if (!n) { q.focus(); return shake(q); }
    if (LS.some(x => x !== l && x.n.toLowerCase() === n.toLowerCase())) { if (!$('.er', f)) { const e = el('<p class="er" role="alert">Ya tienes una lista con ese nombre.</p>'); cs.append(e); fold(e, true, 'vivo'); } q.focus(); return shake(q); }
    done = true; let t = b; $('.rw', f).remove();
    if (l) { const o = l.n; items.forEach(x => { if (x.kind === 're' && x.cal === o) x.cal = n; }); if (S.list === o) S.list = n; if (calI.re === o) calI.re = n; l.n = n; l.c = c; t.dataset.list = n; t.style.setProperty('--c', c); $('span', t).textContent = n; t.style.display = ''; }
    else { LS.push({ n, c, o: Math.max(...LS.map(x => x.o)) + 1 }); t = mkL(LS.at(-1)); f.before(t); if (nav) S.list = n; }
    go($('.dot', t), [{ scale: 1 }, { scale: 1.9, offset: .3 }, { scale: 1 }], 'suave'); fold(cs, false).then(() => f.remove()); asK = null; full();
    nav ? show('rec', true) : S.sec === 'rec' ? (RN.rec(true), side()) : repaint(true);
  };
  f.onsubmit = e => { e.preventDefault(); save(true); }; q.oninput = () => $('.er', f)?.remove();
  q.onkeydown = e => { if (e.key === 'Escape') { e.stopPropagation(); shut(); } };
  $('.sw', f).onpointerdown = e => e.preventDefault(); $('.sw', f).onclick = e => { const x = e.target.closest('button'); if (!x) return; c = x.dataset.c; f.style.setProperty('--c', c); mark(); go($('.dot', f), [{ scale: 1 }, { scale: 1.7, offset: .3 }, { scale: 1 }], 'vivo'); };
  /* al salir del campo: con nombre se guarda, vacío se descarta */
  f.addEventListener('focusout', () => setTimeout(() => { if (done || f.contains(document.activeElement)) return; q.value.trim() && !$('.er', f) ? save(false) : shut(); }, 90));
};
/* en el prototipo caben diez; la app real tendrá desplazamiento */
const full = () => $('#low .ad')?.toggleAttribute('hidden', LS.length > 9);
const delL = l => {
  const i = LS.indexOf(l), gone = items.filter(x => x.kind === 're' && x.cal === l.n), b = Lb(l.n), was = S.list === l.n; if (!b || LS.length < 2) return; LS.splice(i, 1); items = items.filter(x => !gone.includes(x)); if (was) S.list = null; if (calI.re === l.n) calI.re = LS[0].n; full(); b.inert = true;
  const see = () => { asK = null; S.sec === 'rec' ? RN.rec(true) : repaint(true); side(); }; fold(b, false).then(() => { b.remove(); moveSel(); }); see();
  toast(`Lista eliminada${gone.length ? ` con ${gone.length} ${gone.length === 1 ? 'recordatorio' : 'recordatorios'}` : ''}`, 'Deshacer', () => { b.remove(); LS.splice(i, 0, l); items.push(...gone); full(); if (lowK === 'list') { const n = mkL(l), nx = LS[i + 1] && $$('#low button[data-list]').find(x => x.dataset.list === LS[i + 1].n); nx ? nx.before(n) : $('#low').append(n); fold(n, true).then(() => moveSel()); } if (was && S.sec === 'rec') S.list = l.n; see(); });
};
let ctx = null; const menu = (x, y, opts) => {
  shutMenu(); const m = ctx = el(`<div class="slash glass ctx" role="menu" style="left:${x}px;top:${y}px"><i></i>${opts.map(([i, t]) => `<button role="menuitem">${ic(i, 17)}${t}</button>`).join('')}</div>`); win.append(m); const B = $$('button', m), on = j => { B.forEach((b, i) => b.classList.toggle('on', i === j)); m.firstChild.style.opacity = j < 0 ? 0 : 1; if (j >= 0) m.firstChild.style.translate = `0 ${B[j].offsetTop}px`; }; on(-1);
  B.forEach((b, i) => { b.onpointermove = b.onfocus = () => on(i); b.onclick = () => { shutMenu(); opts[i][2](); }; go(b, [{ opacity: 0, translate: '0 6px' }, { opacity: 1, translate: '0 0' }], 'vivo', { delay: 30 + i * 22 }); }); m.onpointerleave = () => on(-1); m.onkeydown = e => { if (/^Arrow/.test(e.key)) { e.preventDefault(); B[mod(B.indexOf(document.activeElement) + (e.key === 'ArrowDown' ? 1 : -1), B.length)].focus(); } }; m.tabIndex = -1; m.focus({ preventScroll: true });
  go(m, [{ opacity: 0, scale: .86 }, { opacity: 1, scale: 1 }], 'vivo');
};
const shutMenu = () => { if (!ctx) return; const m = ctx; ctx = null; go(m, [{ opacity: 1, scale: 1 }, { opacity: 0, scale: .94 }], 0, { ms: 120, fill: 'forwards' }).end.then(() => m.remove()); };
$('#side').addEventListener('contextmenu', e => {
  const b = e.target.closest('button[data-list]'); if (!b) return; e.preventDefault(); const l = LS.find(x => x.n === b.dataset.list), w = rect(win), r = rect(b); if (!l) return;
  menu(e.clientX ? e.clientX / sc - w.x + 4 : r.x - w.x + 60, e.clientY ? e.clientY / sc - w.y + 4 : r.y - w.y + 30, [['pen', 'Cambiar nombre y color', () => { S.list = l.n; show('rec', true); edL(l); }], ['bin', 'Eliminar lista', () => delL(l)]]);
});
document.addEventListener('pointerdown', e => { if (ctx && !e.target.closest('.ctx')) shutMenu(); }, true);

/* ───────── cambio de sección ───────── */
const HINT = { hoy: 'Completa una tarea, pulsa la tarjeta negra o entra en Planificar.', plan: 'Arrastra a la derecha lo que no tiene hora. Suelta una sobre otra para formar un bloque.', foco: 'La cuenta atrás es real. Actívala en la muesca y pasa el puntero por encima.', quick: 'Prueba con «@Trabajo» para la lista y «!!» para la prioridad. Intro guarda.', yr: 'Arrastra sobre los días para pintar un periodo, o pulsa el nombre de un mes.', cal: 'Arrastra un evento, estíralo por abajo o cambia entre Semana, Mes y Año.', rec: 'Crea una lista con «+», edítala con el clic derecho o cambia entre lista y fecha.', notas: 'Abre una nota y escribe «/» al final, o entra en Proyectos y mueve una ficha.', aj: 'En Aspecto cambias el tema y el color; en Concentración enciendes o apagas la muesca.', out: 'Pulsa Entrar.' };
const hint = () => roll($('#hint'), HINT[stage.classList.contains('out') ? 'out' : !$('#qk').hidden ? 'quick' : !$('#foco').hidden ? 'foco' : S.sec === 'hoy' && S.plan ? 'plan' : S.sec === 'cal' && S.yr ? 'yr' : S.sec]);
const chrome = () => {
  win.classList.toggle('con', S.sec === 'rec' || (S.sec === 'cal' && S.yr)); $('#bar').classList.toggle('fab', !['hoy', 'rec'].includes(S.sec)); $('#bar').classList.toggle('lf', S.sec === 'hoy'); side(); hint();
};
const RN = {};
const show = (sec, force) => {
  if (sec === S.sec) { if (force) RN[sec](true); chrome(); return; }
  const a = $('#v-' + S.sec), b = $('#v-' + sec), dir = Math.sign(ORD.indexOf(sec) - ORD.indexOf(S.sec)); S.sec = sec;
  go(a, [{ opacity: 1, translate: '0 0' }, { opacity: 0, translate: `0 ${-dir * 12}px` }], 0, { ms: 130, fill: 'forwards' }).end.then(() => { if (S.sec !== a.id.slice(2)) a.hidden = true; a.getAnimations().forEach(x => x.cancel()); });
  b.hidden = false; b.getAnimations().forEach(x => x.cancel()); chrome(); RN[sec]?.(); aside();
  go(b, [{ opacity: 0, translate: `0 ${dir * 22}px` }, { opacity: 1, translate: '0 0' }], 'suave', { delay: 60 });
  $$('.it,.nc,.nr,.ac,.ln', b).slice(0, 14).forEach((n, i) => go(n, [{ opacity: 0, translate: `0 ${dir * 14}px` }, { opacity: 1, translate: '0 0' }], 'suave', { delay: 70 + i * 18 }));
};

/* ───────── filas ───────── */
const CK = `<button class="ck"><i>${ic('check', 13, 2.8)}</i></button>`;
const mkRow = (x, rec) => {
  const n = el(`<div class="it" data-k="${x.id}" style="--c:${col(x)}">${rec ? '' : '<time></time>'}${x.kind === 're' ? CK : '<span class="stripe"></span>'}<span class="t"><span></span></span><span class="m"></span></div>`);
  $('.ck', n)?.addEventListener('click', e => { e.stopPropagation(); toggle(x.id); });
  n.addEventListener('click', () => rec ? pick(x.id) : openSheet(x, n)); return n;
};
const upRow = (n, x, rec) => {
  n.classList.toggle('done', !!x.done); $('.t span', n).textContent = x.t; n.style.setProperty('--c', col(x)); const c = $('.ck', n); if (c) c.ariaLabel = (x.done ? 'Desmarcar: ' : 'Completar: ') + x.t;
  if (rec) $('.m', n).textContent = when(x); else { $('time', n).textContent = x.s != null ? hm(x.s) : ''; $('.m', n).textContent = x.lim ? 'Límite ' + x.lim : x.kind === 'ev' ? ((x.e - x.s) / 60 + ' h').replace('.', ',') : x.cal; }
};
const toggle = id => {
  const x = $i(id); x.done = !x.done; if (x.done && x.d < HOY) { x.d = HOY; x.late = 1; }
  $$(`.it[data-k="${id}"],.tn[data-k="${id}"]`).forEach(n => { n.classList.toggle('done', x.done); const i = $('.ck i', n); if (x.done) go(i, [{ scale: 1 }, { scale: 1.2, offset: .3 }, { scale: 1 }], 'vivo'); });
  hS(); rS(); side(); if (S.sec === 'rec') aside();
};

/* ───────── hoy: a la izquierda lo que hay; a la derecha, la línea del día ───────── */
const WT = { 2: ['csun', 9, 'rain', 11, 'moon', 6], 3: ['sun', 8, 'csun', 12, 'moon', 4], 4: ['csun', 7, 'sun', 11, 'moon', 3], 5: ['sun', 6, 'sun', 10, 'moon', 2], 6: ['rain', 8, 'rain', 9, 'rain', 7] }, PT = ['Mañana', 'Tarde', 'Noche'];
const dur = m => [m >= 60 && Math.floor(m / 60) + ' h', m % 60 && m % 60 + ' min'].filter(Boolean).join(' ') || '0 min', pl = (n, a, b) => `${n} ${n === 1 ? a : b}`;
const ts = x => x.dr?.s ?? x.s, te = x => x.dr?.e ?? x.e ?? x.s + 30, kids = b => items.filter(x => x.bl === b.id);
const isLoose = x => x.kind === 're' && x.s == null && !x.dr && !x.bl && (x.d === S.hd || (S.hd === HOY && x.d < HOY));
const onDay = () => items.filter(x => x.d === S.hd && (x.dr || x.s != null)).map(x => ({ k: x.id, x, s: ts(x), e: te(x) })).sort((a, b) => a.s - b.s || b.e - a.e);
/* huecos libres del día, desde ahora si es hoy */
const holes = (from = S.hd === HOY ? Math.ceil(NOW / 15) * 15 : 540, to = 1320) => { const g = []; let p = from; onDay().forEach(r => { if (r.s - p >= 15) g.push([p, r.s]); p = Math.max(p, r.e); }); if (to - p >= 15) g.push([p, to]); return g; };
const TL = $('#tl'), TI = $('#tli'), tN = new Map(), PH = 38, P0 = 8, PB = $('#pb');
$('#wk').innerHTML = `<button id="hH" class="hoyb">Hoy</button><button id="hP" aria-label="Semana anterior">${ic('left')}</button><div class="ds"></div><button id="hN" aria-label="Semana siguiente">${ic('right')}</button>`;
$('#pl').innerHTML = `${ic('pen', 15, 2)}<span></span>`; $('#nb').innerHTML = ic('stack', 17) + 'Nuevo bloque';
TI.append(el('<div class="vl"></div>'), el(`<div class="hg">${Array.from({ length: 15 }, (_, i) => `<div style="top:${P0 + i * PH - 8}px">${i + 8}:00</div>`).join('')}</div>`), el(`<div class="np" style="top:${P0 + (NOW / 60 - 8) * PH}px"><b>${hm(NOW)}</b></div>`), el('<div class="sl"><span></span></div>'));
const SL0 = $('.sl', TI);
const hS = () => {
  const L = items.filter(x => x.d === S.hd || (S.hd === HOY && x.kind === 're' && x.d < HOY)), ev = L.filter(x => x.kind === 'ev' && (S.hd > HOY || x.e > NOW)).length, re = L.filter(x => x.kind === 're' && !x.done).length, d = D(S.hd);
  const fr = holes().reduce((a, [x, y]) => a + y - x, 0); roll($('#hS'), S.plan ? (fr ? `${dur(fr)} libres` : 'Sin huecos libres') : `${cap(MN[d.getMonth()])} de ${d.getFullYear()}`);
  roll($('#hR'), S.hd < HOY ? '' : ev + re ? `${S.hd > HOY ? 'Hay' : ev + re === 1 ? 'Te queda' : 'Te quedan'} ${[ev && pl(ev, 'evento', 'eventos'), re && pl(re, 'recordatorio', 'recordatorios')].filter(Boolean).join(' y ')}.` : 'Día libre.');
};
const week = (dir = 1) => {
  const w = mon(S.hd), H = $('.ds'), old = H.dataset.w;
  if (old !== String(w)) {
    H.dataset.w = w; const c = old != null && H.cloneNode(true); H.innerHTML = '<i></i>' + Array.from({ length: 7 }, (_, i) => `<button data-d="${w + i}" aria-label="${DW[i]} ${D(w + i).getDate()}"${w + i === HOY ? ' class="hy"' : ''}><small>${DW[i].slice(0, 3)}</small><b>${D(w + i).getDate()}</b></button>`).join('');
    if (c) { c.className = 'ds gone'; c.style.left = H.offsetLeft + 'px'; H.after(c); go(c, [{ opacity: 1, translate: '0 0' }, { opacity: 0, translate: `${-dir * 40}px 0` }], 0, { ms: 160, fill: 'forwards' }).end.then(() => c.remove()); go(H, [{ opacity: 0, translate: `${dir * 48}px 0` }, { opacity: 1, translate: '0 0' }], 'suave', { delay: 30 }); }
  }
  const b = $(`[data-d="${S.hd}"]`, H), t = H.firstChild; if (old !== String(w)) t.style.transition = 'none'; t.style.translate = b.offsetLeft + 'px 0'; if (old !== String(w)) { t.offsetWidth; t.style.transition = ''; }
  $$('button', H).forEach(x => x.ariaPressed = x === b); $('#hH').classList.toggle('on', S.hd !== HOY); $('#hH').inert = S.hd === HOY;
};
/* sin hora */
const DU = [15, 30, 45, 60, 90, 120];
const mkLoose = x => {
  const n = el(`<div class="it" data-k="${x.id}" tabindex="0">${CK}<span class="t"><span></span></span><button class="m"></button></div>`);
  $('.ck', n).onclick = e => { e.stopPropagation(); toggle(x.id); };
  $('.m', n).onclick = e => { if (!S.plan) return; e.stopPropagation(); x.du = DU[(DU.indexOf(x.du ?? 30) + 1) % DU.length]; roll($('.m', n), dur(x.du)); };
  n.onclick = () => { if (n._d) return n._d = false; S.plan ? x.done || place(x) : openSheet(x, n); };
  n.onkeydown = e => { if (e.key === 'Enter' && e.target === n) n.onclick(); };
  n.onpointerdown = e => { if (S.plan && !x.done && !e.button && !e.target.closest('button')) grab(e, x, n); }; return n;
};
const loose = () => {
  const H = $('#hL'), L = items.filter(isLoose).sort((a, b) => a.d - b.d); $('.none', H)?.remove();
  sync(H, L.map(x => ({ k: x.id, x, up: n => { n.style.setProperty('--c', col(x)); n.classList.toggle('done', !!x.done); $('.t span', n).textContent = x.t; $('.ck', n).ariaLabel = (x.done ? 'Desmarcar: ' : 'Completar: ') + x.t; const m = $('.m', n); m.tabIndex = S.plan ? 0 : -1; m.ariaLabel = S.plan ? 'Duración: ' + dur(x.du ?? 30) : ''; roll(m, S.plan ? dur(x.du ?? 30) : x.late || x.d < HOY ? 'De ayer' : x.lim ? 'Límite ' + x.lim : x.cal); } })), r => mkLoose(r.x));
  if (!L.length) H.append(el(`<p class="none">${S.plan ? 'Todo tiene su hueco.' : 'Nada pendiente sin hora.'}</p>`));
};
/* línea del día: los mismos elementos sirven para la agenda y para la rejilla de planificar */
const mkT = x => {
  const n = el(`<div class="tn" data-k="${x.id}"><time><b></b><small></small></time><i class="rg"></i><div class="cd" role="button" tabindex="0"><span class="t"><span></span></span><span class="mt"></span><em></em>${x.join ? `<button class="jo">${ic('video', 16)}Unirse</button>` : ''}${x.kind === 'bl' ? `<button class="ply" aria-label="Empezar">${ic('play', 15)}</button>` : ''}${x.kind === 're' ? CK : ''}</div></div>`), c = $('.cd', n);
  $('.ck', n)?.addEventListener('click', e => { e.stopPropagation(); toggle(x.id); }); $('.ply', n)?.addEventListener('click', e => { e.stopPropagation(); foco(x, c); });
  $('.jo', n)?.addEventListener('click', e => { e.stopPropagation(); toast('En la app, esto abre la videollamada', 'Vale', () => {}); });
  c.onclick = () => { if (c._d) return c._d = false; openSheet(x, c); }; c.onkeydown = e => { if (e.key === 'Enter' && e.target === c) openSheet(x, c); };
  c.onpointerdown = e => { if (x.dr && S.plan && !e.button) grab(e, x, c, true); }; return n;
};
const upT = (n, r) => {
  const { x, s, e } = r, ev = x.kind === 'ev', k = x.kind === 'bl' && kids(x), h = r.h;
  n.style.setProperty('--c', col(x)); n.style.setProperty('--l', S.plan ? r._l / r._n : 0); n.style.setProperty('--r', S.plan ? 1 - (r._l + 1) / r._n : 0); n.style.setProperty('--tt', (S.plan && h < 44 ? (h - 21) / 2 : S.plan ? 5 : 7) + 'px');
  n.classList.toggle('pn', !!x.dr); n.classList.toggle('done', !!x.done); n.classList.toggle('now', ev && x.d === HOY && s <= NOW && NOW < e); n.classList.toggle('sh', S.plan && h < 44);
  $('time b', n).textContent = hm(s); $('time small', n).textContent = x.e || x.dr ? hm(e) : ''; $('.t span', n).textContent = x.t; $('.cd', n).ariaLabel = `${x.t}, ${hm(s)}${x.dr ? ', a lápiz' : ''}`;
  $('.mt', n).textContent = k ? (k.length ? k.map(y => y.t).join(', ') : 'Arrastra aquí varias tareas') : [x.cal, x.lugar].filter(Boolean).join(' · '); $('em', n).textContent = dur(e - s); const c = $('.ck', n); if (c) c.ariaLabel = (x.done ? 'Desmarcar: ' : 'Completar: ') + x.t;
};
const tl = still => {
  const L = onDay(), rows = [], wt = WT[S.hd]; lanes(L); let y = 2, part = -1, end = S.hd === HOY ? NOW : null;
  TI.classList.toggle('plan', !!S.plan);
  if (S.plan) L.forEach(r => rows.push({ ...r, y: P0 + (r.s / 60 - 8) * PH + 1, h: Math.max(17, (r.e - r.s) / 60 * PH - 2) }));
  else L.forEach(r => {
    if (S.hd >= HOY && end != null && r.s - end >= 45) { rows.push({ k: 'g-' + r.k, g: dur(r.s - end) + ((r.s - end) % 60 || r.s - end > 60 ? ' libres' : ' libre'), y, h: 24 }); y += 24; }
    const p = r.s < 840 ? 0 : r.s < 1200 ? 1 : 2; if (p !== part) { part = p; rows.push({ k: 'p-' + p, p, y, h: 30 }); y += 30; }
    rows.push({ ...r, y, h: 52 }); y += 58; end = Math.max(end ?? 0, r.e);
  });
  const seen = new Set(), fresh = [];
  rows.forEach(r => {
    seen.add(r.k); let n = tN.get(r.k); const nu = !n;
    if (nu) { n = r.x ? mkT(r.x) : r.g ? el(`<button class="tg">${''}</button>`) : el(`<div class="tp"><h2>${PT[r.p]}</h2><i></i><span></span></div>`); if (r.g) n.onclick = () => setPlan(true); tN.set(r.k, n); TI.append(n); fresh.push(n); n.classList.add('st'); }
    n.style.setProperty('--y', r.y + 'px'); n.style.setProperty('--h', r.h + 'px'); if (r.x) upT(n, r); if (r.g) n.textContent = r.g; if (r.p != null) $('span', n).innerHTML = wt ? ic(wt[r.p * 2], 16) + wt[r.p * 2 + 1] + '°' : '';
  });
  tN.forEach((n, k) => { if (seen.has(k)) return; tN.delete(k); still ? n.remove() : go(n, [{ opacity: 1 }, { opacity: 0 }], 0, { ms: 140, fill: 'forwards' }).end.then(() => n.remove()); });
  const last = rows.findLast(r => r.x), first = rows.find(r => r.x), v = $('.vl', TI).style; TI.style.height = (S.plan ? P0 + 14 * PH + 12 : y + 20) + 'px'; if (first && !S.plan) { v.translate = `0 ${first.y + 26}px`; v.height = Math.max(0, last.y - first.y) + 'px'; } v.opacity = first && !S.plan ? 1 : 0;
  $('.np', TI).classList.toggle('on', S.plan && S.hd === HOY); if (fresh.length) { TI.offsetWidth; fresh.forEach(n => n.classList.remove('st')); if (!still) fresh.forEach((n, i) => go(n, [{ opacity: 0, scale: n.matches('.tn') ? '.97' : '1' }, { opacity: 1, scale: '1' }], n.matches('.tn') ? 'suave' : 0, { ms: n.matches('.tn') ? undefined : 260, delay: S.plan ? 0 : 60 })); }
  $('.none', TI)?.remove(); if (!L.length && !S.plan) TI.append(el('<p class="none">Nada con hora. Un día entero para ti.</p>'));
};
const hoyAll = still => { hS(); week(); $('#nowF').classList.toggle('no', S.hd !== HOY || !!S.plan); loose(); tl(still); planUI(); };
RN.hoy = still => { roll($('#hT'), D(S.hd).getDate()); roll($('#hW'), cap(DW[mod(S.hd, 7)])); $('.td').classList.toggle('on', S.hd === HOY); hoyAll(still === undefined ? !tN.size : !still); };
const setDay = d => {
  d = clamp(d, MO[0].a, MO.at(-1).b); if (d === S.hd) return; const dir = Math.sign(d - S.hd); S.hd = d;
  const ghost = (n, css) => { const c = n.cloneNode(true); c.removeAttribute('id'); c.classList.add('gst'); c.style.cssText += css; n.after(c); go(c, [{ opacity: 1, translate: '0 0' }, { opacity: 0, translate: `${-dir * 34}px 0` }], 0, { ms: 150, fill: 'forwards' }).end.then(() => c.remove()); };
  const L = $('#hL'); ghost(TI, ';position:absolute;top:0;left:0;right:0;pointer-events:none'); ghost(L, `;position:absolute;left:0;right:0;top:${L.offsetTop}px;pointer-events:none`); L.innerHTML = ''; tN.forEach(n => n.remove()); tN.clear(); TL.scrollTop = 0;
  roll($('#hT'), D(d).getDate(), dir); roll($('#hW'), cap(DW[mod(d, 7)]), dir); $('.td').classList.toggle('on', d === HOY); week(dir); hoyAll(true);
  go(TI, [{ opacity: 0, translate: `${dir * 44}px 0` }, { opacity: 1, translate: '0 0' }], 'suave', { delay: 50 }); $$('.it,.none', L).forEach((n, i) => go(n, [{ opacity: 0, translate: `${dir * 26}px 0` }, { opacity: 1, translate: '0 0' }], 'suave', { delay: 60 + i * 20 }));
};
$('#hP').onclick = () => setDay(S.hd - 7); $('#hN').onclick = () => setDay(S.hd + 7); $('#hH').onclick = () => setDay(HOY); $('.ds').onclick = e => { const b = e.target.closest('[data-d]'); if (b) setDay(+b.dataset.d); };
$('#now').onclick = () => openSheet($i('reunion'), $('#now'));
const glow = n => go(n, [{ boxShadow: '0 0 0 0 transparent', background: 'color-mix(in srgb,var(--ac) 16%,transparent)' }, { background: 'transparent' }], 0, { ms: 1100 });
const hoyNode = id => tN.has(id) ? $('.cd', tN.get(id)) : $(`#hL [data-k="${id}"]`);

/* ───────── planificar: todo va a lápiz hasta que se acepta ───────── */
let snapP = null;
const keep = () => items.map(x => [x, { d: x.d, s: x.s, e: x.e, dr: x.dr, bl: x.bl }]), back = K => { items = K.map(([x, o]) => { for (const k of ['d', 's', 'e', 'dr', 'bl']) o[k] === undefined ? delete x[k] : x[k] = o[k]; return x; }); };
const drafts = () => items.filter(x => x.dr || (x.bl && snapP && !snapP.find(([y]) => y === x)?.[1].bl && !$i(x.bl)?.dr));
const planUI = () => {
  const n = S.plan ? drafts().length : 0; roll($('#pl span'), S.plan ? 'Cerrar' : 'Planificar'); $('#pl').ariaPressed = !!S.plan; $('#v-hoy').classList.toggle('pg0', !!S.plan); $('#nb').inert = !S.plan;
  if (n) roll($('.x', PB), `${n} a lápiz`); PB.classList.toggle('on', n > 0); PB.inert = !n;
};
const setPlan = on => {
  if (!!S.plan === on) return; if (on) { snapP = keep(); S.plan = true; TL.scrollTo({ top: 0 }); } else S.plan = false;
  flip($('.hl'), hoyAll, 'amplio'); hint();
};
const endPlan = () => { if (!drafts().length) { snapP = null; return setPlan(false); } const now = keep(), was = snapP; back(was); setPlan(false); snapP = null; side(); toast('Borrador descartado', 'Recuperar', () => { if (S.sec !== 'hoy') show('hoy'); setPlan(true); snapP = was; back(now); flip($('#hL'), loose); tl(); hS(); planUI(); }); };
$('#pl').onclick = () => S.plan ? endPlan() : setPlan(true);
const draftIt = (x, s, len) => { x.d = S.hd; x.dr = { s, e: s + len }; }, redo = () => { flip($('#hL'), loose); tl(); hS(); planUI(); };
const place = x => {
  const len = x.du ?? 30, h = holes().find(([a, b]) => b - a >= len); if (!h) return toast('No queda ningún hueco tan largo', 'Vale', () => {});
  const r = inWin($(`#hL [data-k="${x.id}"]`)); draftIt(x, h[0], len); redo(); fly(r, x);
};
/* una ficha viaja desde donde estaba hasta su hueco */
const fly = (r, x) => { const c = hoyNode(x.id); if (!c) return; const n = tN.get(x.id), to = inWin(c), g = el(`<div class="gc" style="--c:${col(x)}"><i class="dot"></i><b>${esc(x.t)}</b></div>`); win.append(g); go(n, [{ opacity: 0 }, { opacity: 0 }], 0, { ms: 230 }); morph(g, r, to, 14, 10, 'suave', { fill: 'forwards' }); wait(230).then(() => go(g, [{ opacity: 1 }, { opacity: 0 }], 0, { ms: 130, fill: 'forwards' }).end.then(() => g.remove())); };
const join = (x, y) => {
  let b = y; if (y.kind !== 'bl') { b = { id: 'b' + Date.now(), t: 'Bloque', d: S.hd, kind: 'bl', dr: { ...y.dr } }; items.push(b); delete y.dr; y.bl = b.id; }
  delete x.dr; x.d = S.hd; x.bl = b.id; const sum = kids(b).reduce((a, z) => a + (z.du ?? 30), 0), s = ts(b), nx = Math.min(1320, ...onDay().filter(r => r.x !== b && r.s >= te(b)).map(r => r.s)), e = Math.max(te(b), Math.min(s + sum, nx)); if (b.dr) b.dr.e = e; else if (e !== b.e) b.dr = { s, e };
};
const grab = (e, x, n, pen) => {
  const p0 = { x: e.clientX / sc, y: e.clientY / sc }, r0 = rect(n), len = pen ? x.dr.e - x.dr.s : x.du ?? 30, sz = pen && p0.y > r0.y + r0.h - 8, e0 = x.dr?.e; let on = false, g, t = null, mg = null;
  const dy = pen ? p0.y - r0.y : 22, dx = pen ? Math.min(p0.x - r0.x, 200) : p0.x - r0.x;
  track(e, n, v => {
    const q = { x: v.clientX / sc, y: v.clientY / sc }; if (!on && Math.hypot(q.x - p0.x, q.y - p0.y) < 4) return;
    if (sz) { on = true; n.closest('.tn').classList.add('now0'); const v2 = clamp(e0 + Math.round((q.y - p0.y) / PH * 4) * 15, x.dr.s + 15, 1320); if (v2 !== x.dr.e) { x.dr.e = v2; tl(); hS(); } return; }
    const w = rect(win), T = rect(TI);
    if (!on) { on = true; g = el(`<div class="gc fl" style="--c:${col(x)};width:262px"><i class="dot"></i><b>${esc(x.t)}</b><em>${dur(len)}</em></div>`); win.append(g); (pen ? n.closest('.tn') : n).classList.add('aw'); SL0.style.setProperty('--c', col(x)); go(g, [{ scale: .94, opacity: .4 }, { scale: 1.02, opacity: 1 }], 'vivo'); }
    g.style.translate = `${q.x - w.x - dx}px ${q.y - w.y - dy}px`; const px = q.x - T.x, py = q.y - T.y; t = null; let m2 = null;
    if (px > -30 && px < T.w + 20 && py > -20 && py < 14 * PH + 30) {
      if (x.kind !== 'bl') m2 = onDay().find(r => r.x !== x && (r.x.dr && r.x.kind !== 'ev' || r.x.kind === 'bl') && py > P0 + (r.s / 60 - 8) * PH - 1 && py < P0 + (r.e / 60 - 8) * PH + 1)?.x;
      if (!m2) { const s = clamp(Math.round(((py - dy - P0) / PH + 8) * 4) * 15, 480, 1320 - len); t = { s, e: s + len }; const nu = !SL0.classList.contains('on'); if (nu) SL0.style.transition = 'opacity .15s'; SL0.style.translate = `0 ${P0 + (s / 60 - 8) * PH + 1}px`; SL0.style.height = len / 60 * PH - 2 + 'px'; $('span', SL0).textContent = `${hm(s)} – ${hm(s + len)}`; if (nu) { SL0.offsetWidth; SL0.style.transition = ''; } }
    }
    SL0.classList.toggle('on', !!t); if (mg !== m2) { if (mg) tN.get(mg.id)?.classList.remove('mg'); if (m2) tN.get(m2.id)?.classList.add('mg'); mg = m2; }
  }, () => {
    if (!on) return; n._d = true; wait(60).then(() => n._d = false); if (sz) return n.closest('.tn')?.classList.remove('now0'); SL0.classList.remove('on'); $$('.aw', stage).forEach(z => z.classList.remove('aw')); if (mg) tN.get(mg.id)?.classList.remove('mg'); const a = inWin(g); g.remove();
    if (mg) { join(x, mg); redo(); const id = x.bl; fly2(a, id); }
    else if (t) { draftIt(x, t.s, len); redo(); fly(a, x); }
    else { if (pen) { if (x.kind === 'bl') { kids(x).forEach(z => delete z.bl); items = items.filter(z => z !== x); } else delete x.dr; redo(); } const h = $(`#hL [data-k="${x.id}"]`); if (h) flyTo(a, h, x); }
    side();
  });
};
const flyTo = (a, h, x) => { const g = el(`<div class="gc" style="--c:${col(x)}"><i class="dot"></i><b>${esc(x.t)}</b></div>`); win.append(g); morph(g, a, inWin(h), 14, 14, 'suave', { fill: 'forwards' }); go(h, [{ opacity: 0 }, { opacity: 0 }], 0, { ms: 220 }); wait(220).then(() => go(g, [{ opacity: 1 }, { opacity: 0 }], 0, { ms: 120, fill: 'forwards' }).end.then(() => g.remove())); };
const fly2 = (a, id) => { const c = hoyNode(id); if (!c) return; const b = inWin(c), g = el('<div class="gc"></div>'); win.append(g); morph(g, a, { x: b.x + 12, y: b.y + b.h / 2 - 8, w: b.w - 24, h: 16 }, 14, 8, 'suave', { fill: 'forwards' }); go(g, [{ opacity: 1 }, { opacity: 0 }], 0, { ms: 260, fill: 'forwards' }).end.then(() => g.remove()); go(c, [{ scale: 1 }, { scale: 1.025, offset: .4 }, { scale: 1 }], 'suave', { delay: 120 }); };
$('#nb').onclick = () => { const h = holes().find(([a, b]) => b - a >= 60) ?? holes()[0]; if (!h) return toast('No queda ningún hueco', 'Vale', () => {}); const b = { id: 'b' + Date.now(), t: 'Nuevo bloque', d: S.hd, kind: 'bl', dr: { s: h[0], e: Math.min(h[1], h[0] + 60) } }; items.push(b); redo(); wait(260).then(() => openSheet(b, hoyNode(b.id), true)); };
PB.innerHTML = `${ic('pen', 17)}<p><b class="x"></b><span>Nada cambia hasta que aceptes</span></p><button id="pD">Descartar</button><button id="pA" class="blk">Aceptar</button>`;
$('#pD').onclick = () => { const K = snapP; back(K); snapP = keep(); redo(); side(); };
$('#pA').onclick = async () => {
  const n = drafts().length, was = snapP; items.forEach(x => { if (x.dr) { x.s = x.dr.s; x.e = x.dr.e; delete x.dr; } }); tl(); planUI(); PB.classList.remove('on');
  $$('.tn', TI).forEach(z => was.some(([y, o]) => y.id === z.dataset.k && o.s != null) || go($('.cd', z), [{ scale: 1 }, { scale: 1.02, offset: .35 }, { scale: 1 }], 'suave')); await wait(520); snapP = null; setPlan(false); side(); toast(`${n === 1 ? 'Un plan guardado' : n + ' planes guardados'} en tu día`, 'Deshacer', () => { back(was); if (S.sec === 'hoy') flip($('.hl'), hoyAll, 'amplio'); side(); });
};

/* ───────── panel derecho ───────── */
let asK;
const F = (i, a, b, attr = '') => `<button class="f" ${attr}>${ic(i, 17)}<span>${a}</span><b>${esc(b)}</b></button>`;
const aside = () => {
  const A = $('#aside'), k = S.sec === 'cal' && S.yr ? 'per' + S.y : S.sec === 'rec' ? 'r:' + S.rs + $i(S.rs)?.done : null; if (!k) return;
  if (k.startsWith('per')) {
    if (asK === k) return; const soft = asK === null && $('.pr0', A); asK = k; const L = PR.filter(p => p.b >= dn(S.y, 0, 1) && p.a <= dn(S.y, 11, 31)).sort((a, b) => a.a - b.a);
    A.innerHTML = `<h2>Periodos</h2><p class="pr0">Arrastra sobre los días para pintar uno.</p>${L.map(p => `<button class="per" data-p="${p.id}" style="--c:${p.c}"><i></i><span>${esc(p.t || 'Nuevo periodo')}<small>${rng(p)}</small></span></button>`).join('')}`; roll($('#cS'), pl(L.length, 'periodo', 'periodos'));
    $$('.per', A).forEach(b => { const p = PR.find(z => z.id === b.dataset.p), on = v => yN.forEach(([n, e]) => n >= p.a && n <= p.b && e.classList.toggle('hot', v)); b.onpointerenter = () => on(true); b.onpointerleave = () => on(false); b.onclick = () => { on(false); perEd(p); }; });
    if (!soft) [...A.children].forEach((n, i) => go(n, [{ opacity: 0, translate: '14px 0' }, { opacity: 1, translate: '0 0' }], 'suave', { delay: 60 + i * 22 })); return;
  }
  if (asK === k) return; const same = asK?.startsWith('r:' + S.rs), x = $i(S.rs); asK = k; if (!x) A.innerHTML = ''; if (!x || same) return;
  A.innerHTML = `<h2>${esc(x.t)}</h2>` + F('list', 'Lista', x.cal) + F('cal', 'Fecha', dayName(x.d)) + (x.lim ? F('flag', 'Límite', x.lim) : '') + F('bell', 'Aviso', x.s != null ? 'A las ' + hm(x.s) : 'A las 9:00') + F('rep', 'Repetir', 'Nunca') + (x.nota ? F('note', 'Nota', PG[x.nota].t, 'data-n') : '') + (x.sub ? `<div class="box"><h4>Subtareas</h4>${x.sub.map((s, i) => `<div class="todo${s[1] ? ' done' : ''}" data-i="${i}">${CK}<span><span>${s[0]}</span></span></div>`).join('')}</div>` : '');
  $$('.todo', A).forEach(n => $('.ck', n).onclick = () => { const s = x.sub[n.dataset.i]; s[1] = !s[1]; n.classList.toggle('done', s[1]); }); $('[data-n]', A)?.addEventListener('click', () => { show('notas'); openSub(x.nota); });
  [...A.children].forEach((n, i) => go(n, [{ opacity: 0, translate: '14px 0' }, { opacity: 1, translate: '0 0' }], 'suave', { delay: i * 22 }));
};

/* ───────── calendario ───────── */
const cal = $('#cal'), W = 982, H = 622, G = 58, HD = 40, HH = (H - HD - 8) / 14.4, dn = (y, m, d) => Math.round((Date.UTC(y, m, d) - Date.UTC(2026, 11, 28)) / 864e5), MO = Array.from({ length: 24 }, (_, i) => { const y = 2026 + Math.floor(i / 12), m = i % 12, a = dn(y, m, 1), b = dn(y, m + 1, 1) - 1, m0 = a - mod(a, 7); return { t: cap(MN[m]), y, a, b, m0, r: Math.ceil((b - m0 + 1) / 7) }; });
for (const [k, i] of [['cP', 'left'], ['cN', 'right']]) $('#' + k).innerHTML = ic(i);
cal.append(el(`<div class="hrs">${Array.from({ length: 15 }, (_, i) => `<div style="top:${HD + i * HH - 8}px">${i + 8}:00</div>`).join('')}</div>`));
for (let i = 0; i < 7; i++) cal.append(el(`<div class="wl"></div>`), el(`<div class="wh" style="left:${i * W / 7 + 4}px">${DW[i].slice(0, 3)}</div>`));
/* los días se crean según hacen falta: el mes visible y sus dos vecinos */
const dayN = [], dSet = new Set();
const mkDay = n => { const e = el(`<div class="day${n === HOY ? ' hy' : ''} st"><span>${DW[mod(n, 7)].slice(0, 3)}</span><button aria-label="${DW[mod(n, 7)]} ${D(n).getDate()}">${D(n).getDate()}</button><small></small></div>`); $('button', e).onclick = () => { S.d = n; setMode('dia'); }; dayN.push([n, e]); dSet.add(n); cal.append(e); return e; };
const need = () => { const a = MO[Math.max(S.m - 1, 0)], b = MO[Math.min(S.m + 1, 23)], w = mon(S.d), f = [], add = (x, y) => { for (let n = x; n <= y; n++) if (!dSet.has(n)) { const e = mkDay(n), g = geo(n, S.mode); V(e, g.x, g.y + (S.mode === 'mes' ? 4 : 0), null, null, g.o); f.push(e); } }; add(a.m0, b.m0 + b.r * 7 - 1); add(w - 7, w + 13); if (f.length) { cal.offsetWidth; f.forEach(e => e.classList.remove('st')); } };
const nl = el('<div class="nl"><u></u></div>'), slot = el('<div class="slot"></div>'); cal.append(slot, nl);
const evN = new Map(), mon = d => d - mod(d, 7), colW = m => m === 'dia' ? W - G : (W - G) / 7;
const geo = (n, m, via) => {
  if (m === 'mes') { const M = MO[S.m], r = Math.floor((n - M.m0) / 7), rh = (H - 26) / M.r; return { x: mod(n, 7) * W / 7, y: 26 + r * rh, w: W / 7, o: r >= 0 && r < M.r ? 1 : 0, rh, r }; }
  const w = colW(m), wk = mon(S.d), k = n - (m === 'dia' ? S.d : wk), o = k >= 0 && k < (m === 'dia' ? 1 : 7) ? 1 : 0, far = Math.floor((n - wk) / 7);
  return via && far ? { x: G + mod(n, 7) * (W - G) / 7, y: Math.sign(far) * 170, w: (W - G) / 7, o: 0 } : { x: G + k * w, y: 0, w, o };
};
const V = (n, x, y, w, h, o) => { const s = n.style; s.setProperty('--x', x + 'px'); s.setProperty('--y', y + 'px'); if (w != null) s.setProperty('--w', w + 'px'); if (h != null) s.setProperty('--h', h + 'px'); if (o != null) s.setProperty('--o', o); };
const onCal = x => (x.kind === 'ev' && !x.dr) || (x.s != null && x.e);
const lanes = L => { let end = 0, g = []; const close = () => { const n = Math.max(...g.map(x => x._l)) + 1; g.forEach(x => x._n = n); g = []; }; L.sort((a, b) => a.s - b.s || b.e - a.e).forEach(x => { if (g.length && x.s >= end) close(); let l = 0; while (g.some(y => y._l === l && y.e > x.s)) l++; x._l = l; end = g.length ? Math.max(end, x.e) : x.e; g.push(x); }); if (g.length) close(); };
const evGeo = (x, i, m, via) => {
  const g = geo(x.d, m, via);
  if (m === 'mes') return [g.x, g.y + 33 + i * 19, g.w - 8, 18, i > 3 ? 0 : g.o];
  const w = (g.w - 9) / x._n; return [g.x + 2 + x._l * w, g.y + HD + (x.s / 60 - 8) * HH + 1, w - (x._n > 1 ? 3 : 0), Math.max(20, (x.e - x.s) / 60 * HH - 2), g.o];
};
const apply = ({ m = S.mode, via = false, only = null, wave = false } = {}) => {
  if (!only) need(); const by = {}; items.filter(onCal).forEach(x => (by[x.d] ??= []).push(x));
  const M = MO[S.m], dl = n => wave ? mod(n, 7) * 11 + 'ms' : '0s';
  for (const [n, e] of dayN) { if (only && !only(n)) continue; const g = geo(n, m, via); V(e, g.x, g.y + (m === 'mes' ? 4 : 0), null, null, g.o); e.style.setProperty('--dl', dl(n)); e.style.pointerEvents = g.o ? '' : 'none'; e.inert = !g.o; e.classList.toggle('fu', m === 'mes' && (n < M.a || n > M.b)); $('small', e).textContent = m === 'mes' && (by[n]?.length ?? 0) > 4 ? `${by[n].length - 4} más` : FEST[n] ?? ''; }
  for (const [d, L] of Object.entries(by)) {
    lanes(L); L.forEach((x, i) => {
      let e = evN.get(x.id); if (!e) { e = mkEv(x); evN.set(x.id, e); cal.append(e); e.classList.add('st'); V(e, ...evGeo(x, i, m, via)); e.offsetWidth; e.classList.remove('st'); }
      if (only && !only(+d)) return; const g = evGeo(x, i, m, via); if (S.off[x.cal]) g[4] = 0; V(e, ...g); e.toggleAttribute('data-off', !g[4]); e.tabIndex = g[4] ? 0 : -1; e.style.setProperty('--dl', dl(+d)); e.style.setProperty('--c', col(x)); e.classList.toggle('tall', g[3] > 44); $('b', e).textContent = x.t; $('small', e).textContent = `${hm(x.s)} – ${hm(x.e)}`; e.ariaLabel = `${x.t}, ${when(x)}`;
    });
  }
  evN.forEach((e, id) => { if (!$i(id)) { evN.delete(id); go(e, [{ opacity: 1, scale: 1 }, { opacity: 0, scale: .8 }], 'vivo', { fill: 'forwards' }).end.then(() => e.remove()); } });
  if (only) return;
  const g = geo(HOY, m, via), mes = m === 'mes', r = mes ? clamp(Math.floor((S.d - M.m0) / 7), 0, M.r - 1) : 0, rh = (H - 26) / M.r; cal.className = 'cal ' + m;
  V(nl, g.x, mes ? g.y + 14 : HD + (NOW / 60 - 8) * HH, mes ? 20 : g.w - 4, null, mes ? 0 : g.o);
  $('.hrs').style.cssText = mes ? `translate:0 ${26 + r * rh}px;scale:1 ${(rh / H).toFixed(3)};opacity:0` : ''; $$('.wh', cal).forEach(n => n.style.opacity = mes ? 1 : 0);
  $$('.wl', cal).forEach((n, i) => n.style.cssText = mes ? `translate:0 ${26 + i * rh}px;opacity:${i < M.r ? 1 : 0}` : `translate:0 ${i <= mod(Math.floor((S.d - M.m0) / 7), 7) ? 0 : H}px;opacity:0`);
  heads();
};
const heads = (dir = 1) => {
  if (S.yr) { roll($('#cT'), S.y, dir); $('#cP').disabled = S.y === 2026; $('#cN').disabled = S.y === 2027; return; }
  const m = S.mode, a = D(mon(S.d)), b = D(mon(S.d) + 6), sh = d => MN[d.getMonth()].slice(0, 3);
  roll($('#cT'), m === 'mes' ? MO[S.m].t : m === 'dia' ? `${cap(DW[mod(S.d, 7)])} ${D(S.d).getDate()}` : a.getMonth() === b.getMonth() ? `${a.getDate()} – ${b.getDate()} ${sh(b)}` : `${a.getDate()} ${sh(a)} – ${b.getDate()} ${sh(b)}`, dir);
  const th = D(mon(S.d) + 3), wk = Math.ceil(((th - new Date(th.getFullYear(), 0, 1)) / 864e5 + 1) / 7);
  roll($('#cS'), m === 'mes' ? MO[S.m].y : m === 'dia' ? `${cap(MN[D(S.d).getMonth()])} de ${D(S.d).getFullYear()}` : `Semana ${wk}`, dir);
  $('#cP').disabled = m === 'mes' ? !S.m : S.d <= MO[0].a + 6; $('#cN').disabled = m === 'mes' ? S.m === 23 : S.d >= MO[23].b - 6;
};
/* coloca sin animar lo que ahora no se ve, para que entre desde el sitio correcto */
const prep = via => { need(); const hid = n => !geo(n, S.mode).o, L = [...dayN.filter(([n]) => hid(n)).map(x => x[1]), ...items.filter(x => onCal(x) && hid(x.d)).map(x => evN.get(x.id)).filter(Boolean)]; L.forEach(n => n.classList.add('st')); apply({ via, only: hid }); cal.offsetWidth; L.forEach(n => n.classList.remove('st')); };
const monthOf = d => Math.max(0, MO.findIndex(m => d >= m.a && d <= m.b));
let segM; const setMode = (m, mo) => {
  if (m === 'ano') return S.yr || yOn(); if (S.yr) return yOff(m, mo); if (m === S.mode) return apply(); const o = S.mode; if (m === 'mes') { prep(true); S.m = monthOf(S.d); } else if (o === 'mes') { if (monthOf(S.d) !== S.m) S.d = MO[S.m].a; }
  else prep(false); S.mode = m; segM(m); apply({ via: o === 'mes', wave: true });
};
const pan = k => { if (S.yr) return yPan(S.y + k, k); if (S.mode === 'mes') { S.m = clamp(S.m + k, 0, 23); need(); S.m -= k; prep(false); S.m = clamp(S.m + k, 0, 23); S.d = S.m === 11 ? HOY : MO[S.m].a; } else { prep(false); S.d = clamp(S.d + k * (S.mode === 'dia' ? 1 : 7), MO[0].a, MO[23].b); } apply(); };
$('#cP').onclick = () => pan(-1); $('#cN').onclick = () => pan(1); $('#cH').onclick = () => { if (S.yr) return yPan(2026, -1); prep(false); S.d = HOY; S.m = 11; apply(); go(nl, [{ opacity: 0 }, { opacity: 1 }], 0, { ms: 500 }); };
segM = seg($('#cM'), [['dia', 'Día'], ['semana', 'Semana'], ['mes', 'Mes'], ['ano', 'Año']], 'semana', v => setMode(v));
RN.cal = () => { segM.fit(); apply(); };
/* arrastrar, estirar y crear */
const at = e => { const r = rect(cal); return { x: e.clientX / sc - r.x, y: e.clientY / sc - r.y }; };
const snap = (y, st = 15) => Math.round(((y - HD) / HH + 8) * 60 / st) * st;
const dayAt = (x, y) => S.mode === 'mes' ? MO[S.m].m0 + clamp(Math.floor((y - 26) / ((H - 26) / MO[S.m].r)), 0, MO[S.m].r - 1) * 7 + clamp(Math.floor(x / (W / 7)), 0, 6) : S.mode === 'dia' ? S.d : mon(S.d) + clamp(Math.floor((x - G) / colW('semana')), 0, 6);
const track = (e, n, mv, up) => { try { n.setPointerCapture(e.pointerId); } catch {} const end = v => { n.removeEventListener('pointermove', mv); n.removeEventListener('pointerup', end); n.removeEventListener('pointercancel', end); up(v); }; n.addEventListener('pointermove', mv); n.addEventListener('pointerup', end); n.addEventListener('pointercancel', end); };
const mkEv = x => {
  const n = el(`<div class="ev" role="button" data-e="${x.id}"><i></i><b></b><small></small></div>`);
  n.onkeydown = e => { if (e.key === 'Enter') openSheet(x, n); };
  n.onpointerdown = e => {
    if (e.button) return; e.stopPropagation(); const p0 = at(e), r = rect(n), c = rect(cal), o = { x: r.x - c.x, y: r.y - c.y, h: r.h }, sz = S.mode !== 'mes' && p0.y > o.y + o.h - 9 && o.h > 18, len = x.e - x.s; let on = false, t = null;
    track(e, n, v => {
      const p = at(v), dx = p.x - p0.x, dy = p.y - p0.y; if (!on && Math.hypot(dx, dy) < 4) return;
      if (!on) { on = true; n.style.setProperty('--dl', '0s'); n.classList.add('lift'); n.classList.toggle('sz', sz); slot.style.setProperty('--c', col(x)); }
      if (sz) { t = { d: x.d, s: x.s, e: clamp(snap(o.y + o.h + dy), x.s + 15, 1320) }; n.style.setProperty('--h', Math.max(12, o.h + dy) + 'px'); }
      else { V(n, o.x + dx, o.y + dy); const d = dayAt(o.x + dx + (S.mode === 'mes' ? p0.x - o.x : r.w / 2), p.y), s = S.mode === 'mes' ? x.s : clamp(snap(o.y + dy), 480, 1320 - len); t = { d, s, e: s + len }; }
      const g = geo(t.d, S.mode); if (S.mode === 'mes') V(slot, g.x + 1, g.y + 2, g.w - 4, g.rh - 4); else V(slot, g.x + 2, HD + (t.s / 60 - 8) * HH + 1, g.w - 9, (t.e - t.s) / 60 * HH - 2);
      requestAnimationFrame(() => on && slot.classList.add('on')); $('small', n).textContent = S.mode === 'mes' ? '' : `${hm(t.s)} – ${hm(t.e)}`;
    }, () => { slot.classList.remove('on'); n.classList.remove('lift', 'sz'); if (!on) return openSheet(x, n); on = false; if (t) Object.assign(x, t); apply(); side(); });
  }; return n;
};
cal.onpointerdown = e => {
  if (e.button || e.target.closest('.ev,.day') || S.mode === 'mes') return; const p0 = at(e); if (p0.x < G || p0.y < HD) return; const d = dayAt(p0.x, p0.y), s0 = clamp(Math.floor(((p0.y - HD) / HH + 8) * 4) * 15, 480, 1290); let x = null, n;
  track(e, cal, v => {
    const p = at(v); if (!x && Math.abs(p.y - p0.y) < 6) return; if (!x) { x = E('n' + Date.now(), 'Nuevo evento', 'Personal', d, s0, s0 + 15); items.push(x); apply(); n = evN.get(x.id); go(n, [{ opacity: 0, scale: .9 }, { opacity: 1, scale: 1 }], 'vivo'); }
    x.e = clamp(snap(p.y), x.s + 15, 1320); n.style.transitionDuration = '.09s'; apply({ only: k => k === d });
  }, () => { if (!x) return; n.style.transitionDuration = ''; if (x.e - x.s < 30) x.e = x.s + 30; apply(); wait(160).then(() => openSheet(x, n, true)); });
};

/* ───────── año: cada mes es el mismo calendario visto de lejos, y los periodos se pintan ───────── */
const YR = $('#yr'); let pInk = 0, yN = [];
let PR = [['Vacaciones', '#3E7BFA', 2026, 7, 3, 2026, 7, 30], ['Exámenes de septiembre', '#8A5CF0', 2026, 8, 1, 2026, 8, 11], ['Navidad', '#D6567A', 2026, 11, 23, 2027, 0, 6], ['Exámenes de enero', '#8A5CF0', 2027, 0, 11, 2027, 0, 22], ['Congreso en Lisboa', '#1E9E8A', 2027, 1, 12, 2027, 1, 14], ['Semana Santa', '#3E7BFA', 2027, 2, 22, 2027, 2, 28], ['Exámenes de mayo', '#8A5CF0', 2027, 4, 17, 2027, 4, 28], ['Vacaciones', '#3E7BFA', 2027, 7, 2, 2027, 7, 29]].map(([t, c, ...v], i) => ({ id: 'p' + i, t, c, a: dn(...v.slice(0, 3)), b: dn(...v.slice(3)) }));
const rng = p => { const a = D(p.a), b = D(p.b), f = d => MN[d.getMonth()].slice(0, 3); return p.a === p.b ? `${a.getDate()} ${f(a)}` : a.getMonth() === b.getMonth() ? `${a.getDate()} – ${b.getDate()} ${f(b)}` : `${a.getDate()} ${f(a)} – ${b.getDate()} ${f(b)}`; };
const yBuild = () => {
  YR.innerHTML = MO.slice((S.y - 2026) * 12, (S.y - 2026) * 12 + 12).map((m, i) => `<section class="ym" data-m="${(S.y - 2026) * 12 + i}"><button>${m.t}</button><div>${'<b></b>'.repeat(mod(m.a, 7))}${Array.from({ length: m.b - m.a + 1 }, (_, j) => `<span data-n="${m.a + j}"${m.a + j === HOY ? ' class="hy"' : mod(m.a + j, 7) > 4 ? ' class="we"' : ''}>${j + 1}</span>`).join('')}</div></section>`).join('');
  yN = $$('[data-n]', YR).map(n => [+n.dataset.n, n]); $$('.ym>button', YR).forEach(b => b.onclick = () => setMode('mes', +b.parentNode.dataset.m)); yPaint();
};
const at0 = n => PR.findLast(p => n >= p.a && n <= p.b);
const yPaint = () => yN.forEach(([n, e]) => { const p = at0(n), k = mod(n, 7), d = D(n).getDate(), last = D(n + 1).getDate() === 1; const c = p ? `p${n === p.a || !k || d === 1 ? ' l' : ''}${n === p.b || k === 6 || last ? ' r' : ''}` : ''; if (e.dataset.c !== c + (p?.c ?? '')) { e.dataset.c = c + (p?.c ?? ''); e.classList.remove('p', 'l', 'r'); if (p) { e.classList.add(...c.split(' ')); e.style.setProperty('--c', p.c); } } });
const yCell = m => { const c = $(`[data-m="${m}"]`, YR); return c && { n: c, x: c.offsetLeft, y: c.offsetTop, w: c.offsetWidth, h: c.offsetHeight }; };
const yOn = () => {
  S.yr = true; S.y = S.mode === 'mes' ? MO[S.m].y : D(S.d).getFullYear(); const m = S.mode === 'mes' ? S.m : monthOf(S.d); YR.hidden = false; yBuild(); segM('ano'); heads(); chrome(); aside(); cal.inert = true; const c = yCell(m), k = W / c.w;
  go(cal, [{ translate: '0 0', scale: '1 1', opacity: 1 }, { opacity: 0, offset: .4 }, { translate: `${c.x}px ${c.y}px`, scale: `${1 / k} ${c.h / H}`, opacity: 0 }], 'amplio', { fill: 'forwards' }).id = 'yr';
  $$('.ym', YR).forEach((n, i) => { const d = Math.hypot(n.offsetLeft - c.x, n.offsetTop - c.y); n === c.n ? go(n, [{ translate: `${-c.x}px ${-c.y}px`, scale: `${k * .8} ${H / c.h * .8}`, opacity: 0 }, { opacity: 1, offset: .45 }, { translate: '0 0', scale: '1 1', opacity: 1 }], 'amplio') : go(n, [{ opacity: 0, translate: `${(n.offsetLeft - c.x) * .35}px ${(n.offsetTop - c.y) * .35}px`, scale: 1.25 }, { opacity: 1, translate: '0 0', scale: 1 }], 'amplio', { delay: 40 + d * .05 }); });
};
const yOff = (m, mo) => {
  mo ??= (S.y === D(S.d).getFullYear() ? monthOf(S.d) : (S.y - 2026) * 12); if (monthOf(S.d) !== mo) S.d = MO[mo].a <= HOY && HOY <= MO[mo].b ? HOY : MO[mo].a; S.yr = false; S.m = mo; S.mode = m; segM(m); need(); [...dayN.map(x => x[1]), ...evN.values()].forEach(n => n.classList.add('st')); apply(); cal.offsetWidth; $$('.st', cal).forEach(n => n.classList.remove('st')); chrome(); perOff();
  const c = yCell(mo), k = W / c.w; cal.inert = false; cal.getAnimations().forEach(a => a.id === 'yr' && a.cancel()); go(cal, [{ translate: `${c.x}px ${c.y}px`, scale: `${1 / k} ${c.h / H}`, opacity: 0 }, { opacity: 1, offset: .5 }, { translate: '0 0', scale: '1 1', opacity: 1 }], 'amplio');
  const L = $$('.ym', YR); L.forEach(n => go(n, n === c.n ? [{ translate: '0 0', scale: '1 1', opacity: 1 }, { opacity: 0, offset: .35 }, { translate: `${-c.x}px ${-c.y}px`, scale: `${k * .8} ${H / c.h * .8}`, opacity: 0 }] : [{ opacity: 1, translate: '0 0' }, { opacity: 0, offset: .3 }, { opacity: 0, translate: `${(n.offsetLeft - c.x) * .5}px ${(n.offsetTop - c.y) * .5}px` }], 'amplio', { fill: 'forwards' })); wait(420).then(() => { if (!S.yr) { YR.hidden = true; YR.innerHTML = ''; yN = []; } });
};
const yPan = (y, dir) => { if (y === S.y || y < 2026 || y > 2027) return; const c = YR.cloneNode(true); c.removeAttribute('id'); YR.after(c); go(c, [{ opacity: 1, translate: '0 0' }, { opacity: 0, translate: `0 ${-dir * 50}px` }], 0, { ms: 170, fill: 'forwards' }).end.then(() => c.remove()); S.y = y; yBuild(); perOff(); go(YR, [{ opacity: 0, translate: `0 ${dir * 60}px` }, { opacity: 1, translate: '0 0' }], 'suave', { delay: 40 }); heads(dir); aside(); };
YR.onpointerdown = e => {
  const s = e.target.closest('[data-n]'); if (e.button || !s) return; perOff(); const n0 = +s.dataset.n; let p = null, on = n0;
  track(e, YR, v => {
    const n = document.elementsFromPoint(v.clientX, v.clientY).find(z => z.dataset?.n && YR.contains(z)); if (!n || +n.dataset.n === on) return; on = +n.dataset.n;
    if (!p) { p = { id: 'n' + Date.now(), t: '', c: PAL[pInk % PAL.length], a: n0, b: n0 }; PR.push(p); } p.a = Math.min(n0, on); p.b = Math.max(n0, on); yPaint(); perTip(p, on);
  }, () => { $('#yt').hidden = true; if (p) { pInk++; return perEd(p, true); } const q = at0(n0); q ? perEd(q) : (S.d = n0, setMode('dia', monthOf(n0))); });
};
const near = (n, w, h) => { const e = yN.find(x => x[0] === n)?.[1]; if (!e) return { x: 300, y: 200 }; const r = rect(e), m = rect($('#v-cal')); return { x: clamp(r.x - m.x + r.w / 2 - w / 2, 12, m.w - w - 12), y: r.y - m.y + r.h + h + 14 > m.h ? r.y - m.y - h - 8 : r.y - m.y + r.h + 8 }; };
const perTip = (p, n) => { const T = $('#yt'); T.hidden = false; T.textContent = rng(p); const q = near(n, 120, 30); T.style.translate = `${q.x}px ${q.y}px`; };
const perOff = () => { const o = $('.pe'); if (!o) return; o.classList.remove('pe'); o.save?.(); go(o, [{ opacity: 1, scale: 1 }, { opacity: 0, scale: .95 }], 0, { ms: 120, fill: 'forwards' }).end.then(() => o.remove()); };
const perEd = (p, nu) => {
  perOff(); const vis = clamp(p.b, dn(S.y, 0, 1), dn(S.y, 11, 31)), q = near(vis, 264, 142), n = el(`<form class="glass pe pbx" style="left:${q.x}px;top:${q.y}px"><input aria-label="Nombre del periodo" placeholder="Nombre del periodo" maxlength="28" value="${esc(p.t)}"><small>${rng(p)}</small><div class="sw">${PAL.map((x, i) => `<button type="button" data-c="${x}" style="--c:${x}" aria-label="Color ${i + 1}"></button>`).join('')}</div><div class="acts"><button type="button" class="l">Eliminar</button><button class="blk">Listo</button></div></form>`), T = $('input', n), mk = () => $$('.sw button', n).forEach(b => b.classList.toggle('on', b.dataset.c === p.c));
  $('#v-cal').append(n); mk(); n.save = () => { p.t = T.value.trim() || 'Sin nombre'; asK = null; if (S.yr) aside(); }; $('.sw', n).onclick = e => { const b = e.target.closest('button'); if (b) { p.c = b.dataset.c; mk(); yPaint(); asK = null; aside(); } }; n.onsubmit = e => { e.preventDefault(); perOff(); };
  $('.l', n).onclick = () => { PR = PR.filter(z => z !== p); n.save = null; perOff(); yPaint(); asK = null; aside(); if (!nu) toast('Periodo eliminado', 'Deshacer', () => { PR.push(p); yPaint(); asK = null; aside(); }); }; n.onkeydown = e => { if (e.key === 'Escape') { e.stopPropagation(); perOff(); } };
  go(n, [{ opacity: 0, scale: .88, translate: '0 -6px' }, { opacity: 1, scale: 1, translate: '0 0' }], 'suave'); T.focus({ preventScroll: true }); if (!nu) T.select();
};
/* ───────── recordatorios ───────── */
const rsel = el('<div class="rsel" data-fix="1"></div>'); $('#rL').append(rsel);
const rS = () => { const n = items.filter(x => x.kind === 're' && !x.done && (!S.list || x.cal === S.list)).length; roll($('#rS'), n === 1 ? '1 pendiente' : `${n} pendientes`); };
const recList = () => {
  $('#rL .none')?.remove();
  const L = items.filter(x => x.kind === 're' && (!S.list || x.cal === S.list)), g = new Map(), rows = [];
  (S.by === 'lista' ? [...LS].sort((a, b) => a.o - b.o).map(l => [l.n, L.filter(x => x.cal === l.n), l]) : [['Ayer', L.filter(x => x.d < HOY)], ['Hoy', L.filter(x => x.d === HOY)], ['Más adelante', L.filter(x => x.d > HOY)]]).forEach(([t, l, li]) => { if (l.length) { rows.push({ k: 'h-' + (li?.o ?? t), h: t, li, up: n => { n.lastChild.textContent = t; if (li) n.style.setProperty('--c', li.c); } }); l.sort((a, b) => (a.s ?? 9999) - (b.s ?? 9999)).forEach(x => rows.push({ k: x.id, x, up: n => upRow(n, x, true) })); } });
  sync($('#rL'), rows, r => r.h ? el(`<h2 data-k="${r.k}">${r.li ? '<i class="dot"></i>' : ''}<span></span></h2>`) : mkRow(r.x, true));
  if (!L.some(x => x.id === S.rs)) S.rs = L[0]?.id; selRow();
  if (!L.length) { const n = el('<p class="none">Lista vacía. Pulsa + para añadir el primer recordatorio.</p>'); $('#rL').append(n); go(n, [{ opacity: 0, translate: '0 10px' }, { opacity: 1, translate: '0 0' }], 'suave', { delay: 90 }); }
};
const selRow = () => { const n = $(`#rL .it[data-k="${S.rs}"]`); if (n) rsel.style.translate = `0 ${n.offsetTop}px`; rsel.style.opacity = n ? 1 : 0; };
const pick = id => { S.rs = id; selRow(); aside(); };
RN.rec = f => { roll($('#rT'), S.list ?? 'Recordatorios'); rS(); segR.fit(); if (f) flip($('#rL'), recList, 'amplio'); else recList(); aside(); };
const segR = seg($('#rM'), [['lista', 'Por lista'], ['fecha', 'Por fecha']], 'lista', v => { S.by = v; flip($('#rL'), recList, 'amplio'); });

/* ───────── detalle: la ficha nace del propio elemento ───────── */
const rad = n => parseFloat(getComputedStyle(n).borderTopLeftRadius) || 12;
const sheet = $('#sheet'), scrim = $('#scrim'); let src = null, shX = null;
const openSheet = (x, n, edit) => {
  if (!sheet.hidden) return; src = n; shX = x; const a = inWin(n), pg = x.nota && PG[x.nota];
  sheet.innerHTML = `<div class="in" style="width:336px"><input id="shT" aria-label="Título" value="${esc(x.t)}">` + F('cal', 'Fecha', dayName(x.d)) + (ts(x) != null ? F('clock', 'Hora', hm(ts(x)) + (x.e || x.dr ? ' – ' + hm(te(x)) : '')) : '') + (x.lugar ? F('pin', 'Lugar', x.lugar) : '') + (x.kind === 'bl' ? '' : F('list', x.kind === 'ev' ? 'Calendario' : 'Lista', x.cal, 'data-c')) + (x.pr ? F('flag', 'Prioridad', ['', 'Baja', 'Media', 'Alta'][x.pr]) : '') + F('bell', 'Aviso', x.kind === 'ev' ? '10 min antes' : 'A la hora', 'data-a') + (x.kind !== 'ev' && !x.dr && !x.done && !x.bl ? F('play', 'Concentración', F0?.x === x ? 'Seguir' : 'Empezar', 'data-f') : '')
    + (x.kind === 'bl' && kids(x).length ? `<div class="box"><h4>Tareas</h4>${kids(x).map(y => todoRow(y)).join('')}</div>` : '')
    + (pg ? `<div class="box"><h4 style="display:flex;gap:8px;align-items:center">${ic('page', 16)}${pg.t}</h4><p>${pg.x || pg.b[0][1]}</p></div>` : '') + `<div class="acts"><button class="l" data-del>Eliminar</button>${pg ? '<button data-n>Abrir nota</button>' : ''}<button class="blk" data-ok>Listo</button></div></div>`;
  sheet.hidden = false; sheet.style.cssText = 'left:0;top:0;width:336px'; const h = sheet.offsetHeight, wide = a.w > 420;
  const b = { w: 336, h, x: clamp(!wide && a.x + a.w + 350 > 1270 ? a.x - 350 : wide ? a.x + a.w - 352 : a.x + a.w + 14, 14, 930), y: clamp(a.y - 12, 16, 734 - h) };
  sheet.style.cssText = `left:${b.x}px;top:${b.y}px;width:336px`; scrim.className = 'scrim on cl'; const R0 = rad(n);
  morph(sheet, a, b, R0, 24); go(sheet, [{ opacity: 0 }, { opacity: 1 }], 0, { ms: 110 }); go(n, [{ opacity: 1 }, { opacity: 0 }], 0, { ms: 110, fill: 'forwards' }).id = 'hid';
  [...sheet.firstChild.children].forEach((c, i) => go(c, [{ opacity: 0, translate: '0 8px' }, { opacity: 1, translate: '0 0' }], 'suave', { delay: 70 + i * 24 }));
  const T = $('#shT'); T.oninput = () => { x.t = T.value || 'Sin título'; if (evN.get(x.id)) $('b', evN.get(x.id)).textContent = x.t; }; if (edit) { T.focus({ preventScroll: true }); T.select(); }
  const cyc = (q, L, f) => $(q, sheet).onclick = e => { const b = $('b', e.currentTarget), v = L[(L.indexOf(b.dataset.v ?? b.textContent) + 1) % L.length]; b.dataset.v ??= b.textContent; roll(b, v); f?.(v); };
  if (x.kind !== 'bl') cyc('[data-c]', x.kind === 'ev' ? CAL : LS.map(l => l.n), v => { x.cal = v; repaint(); }); cyc('[data-a]', ['10 min antes', '30 min antes', '1 hora antes', 'A la hora']);
  $('[data-ok]', sheet).onclick = () => closeSheet(); $('[data-del]', sheet).onclick = () => { const K = x.kind === 'bl' ? kids(x) : []; K.forEach(y => delete y.bl); items = items.filter(y => y !== x); closeSheet(true); toast('Eliminado', 'Deshacer', () => { items.push(x); K.forEach(y => y.bl = x.id); repaint(true); }); };
  $('[data-f]', sheet)?.addEventListener('click', () => { const n = src; closeSheet(); wait(230).then(() => foco(x, n)); }); $$('[data-t]', sheet).forEach(n => $('.ck', n).onclick = () => fToggle(n.dataset.t));
  $('[data-n]', sheet)?.addEventListener('click', () => { closeSheet(); show('notas'); openSub(x.nota); });
};
const repaint = f => { hS(); rS(); if (S.sec === 'hoy') f ? flip($('#hL'), () => hoyAll()) : hoyAll(); if (S.sec === 'rec') f ? flip($('#rL'), recList) : recList(); if (S.sec === 'cal') apply(); side(); if (S.sec === 'rec') aside(); };
const closeSheet = async del => {
  if (sheet.hidden || sheet.dataset.x) return; sheet.dataset.x = 1; scrim.className = 'scrim cl'; const n = src, a = inWin(sheet); document.activeElement?.blur?.();
  if (!del) repaint(true); const ok = !del && n.isConnected && n.offsetParent, show1 = () => n.getAnimations().filter(z => z.id === 'hid').forEach(z => z.cancel());
  go(sheet.firstChild, [{ opacity: 1 }, { opacity: 0 }], 0, { ms: 110, fill: 'forwards' });
  if (ok) { const m = morph(sheet, a, inWin(n), 24, rad(n), 'suave', { fill: 'forwards' }); wait(150).then(() => { show1(); go(n, [{ opacity: 0 }, { opacity: 1 }], 0, { ms: 130 }); go(sheet, [{ opacity: 1 }, { opacity: 0 }], 0, { ms: 150, fill: 'forwards' }); }); await Promise.race([m.end, wait(320)]); }
  else { show1(); if (del) repaint(true); await go(sheet, [{ opacity: 1, scale: 1 }, { opacity: 0, scale: .92 }], 0, { ms: 170, fill: 'forwards' }).end; }
  sheet.hidden = true; sheet.innerHTML = ''; sheet.getAnimations().forEach(z => z.cancel()); delete sheet.dataset.x;
};
const toast = (t, b, f) => {
  const T = $('#toast'); T.getAnimations().forEach(a => a.cancel()); T.innerHTML = `<span>${esc(t)}</span><button>${b}</button>`; T.hidden = false; const k = T.dataset.k = Math.random();
  const off = () => { if (T.dataset.k != k) return; T.dataset.k = 0; go(T, [{ opacity: 1, translate: '-50% 0', scale: 1 }, { opacity: 0, translate: '-50% 14px', scale: .96 }], 0, { ms: 180, fill: 'forwards' }).end.then(() => { if (T.dataset.k == 0) T.hidden = true; }); };
  go(T, [{ opacity: 0, translate: '-50% 30px', scale: .9 }, { opacity: 1, translate: '-50% 0', scale: 1 }], 'suave'); $('button', T).onclick = () => { off(); f(); }; wait(4200).then(off);
};

/* ───────── concentración: un bloque cada vez ───────── */
const FO = $('#foco'), NT = $('#nt'); let F0 = null, fT = 0;
const fx = () => F0.x.kind === 'bl' ? kids(F0.x) : [F0.x], mmss = s => `${Math.floor(s / 60)}:${String(Math.floor(s % 60)).padStart(2, '0')}`, fName = () => F0.x.t;
const ringS = (z, w) => `<svg class="rn" width="${z}" height="${z}" viewBox="0 0 40 40" fill="none" aria-hidden="true"><circle cx="20" cy="20" r="16" stroke="currentColor" stroke-opacity=".22" stroke-width="${w}"/><circle class="p" cx="20" cy="20" r="16" stroke="#7C9BFF" stroke-width="${w}" stroke-linecap="round" stroke-dasharray="100.5" transform="rotate(-90 20 20)"/></svg>`;
const todoRow = (x, cls = '') => `<div class="todo ${cls}${x.done ? ' done' : ''}" data-t="${x.id}">${CK}<span><span>${esc(x.t)}</span></span></div>`;
const fPaint = () => {
  if (!F0) return; const m = Math.max(0, Math.ceil(F0.rem / 60 - .001)), k = clamp(1 - F0.rem / F0.tot, 0, 1);
  if (!FO.hidden) { roll($('.big', FO), m, -1); $('.pr u', FO).style.scale = `${k} 1`; }
  $$('.rn .p').forEach(c => c.style.strokeDashoffset = 100.5 * (1 - k)); $$('.tm', NT).forEach(n => n.textContent = mmss(F0.rem)); const t = $('.mn', NT); if (t) t.textContent = m + ' min';
  if (!S.nt) roll($('#mbi span'), `${fName().slice(0, 18)} · ${m} min`); else roll($('#mbi span'), 'Reunión · 25 min');
};
const fTick = () => { clearInterval(fT); let t0 = performance.now(); fT = setInterval(() => { const t = performance.now(), d = (t - t0) / 1000; t0 = t; if (!F0 || F0.pause || !F0.rem) return; F0.rem = Math.max(0, F0.rem - d); fPaint(); if (!F0.rem) { fUI(); toast(`${fName()}: se acabó el tiempo`, '15 min más', () => fMore()); } }, 250); };
const fUI = () => { if (!F0) return; const p = F0.pause; $$('.pz').forEach(b => roll(b, p ? 'Seguir' : 'Pausar')); FO.classList.toggle('pz0', p); NT.classList.toggle('pz0', p); };
const fMore = () => { if (!F0) return; F0.rem += 900; F0.tot += 900; $('.hf', FO) && roll($('.hf', FO), hm(NOW + Math.ceil(F0.rem / 60))); fPaint(); };
const fPause = () => { F0.pause = !F0.pause; fUI(); };
const fToggle = id => { toggle(id); $$(`[data-t="${id}"]`).forEach(n => n.classList.toggle('done', $i(id).done)); };
const foco = (x, from) => {
  if (F0 && F0.x !== x) fEnd(true); if (!F0) { const m = x.s != null ? te(x) - x.s : x.du ?? 30; F0 = { x, tot: m * 60, rem: m * 60, pause: false }; }
  const nx = left().filter(y => y.kind === 'ev' && y.s > NOW && y !== x && y.s >= (x.s ?? NOW)).sort((a, b) => a.s - b.s)[0], K = fx();
  FO.innerHTML = `<div class="ft"><button class="ntb" aria-pressed="${!!S.nt}">${ic('notch', 17)}Muesca</button><button class="bk">Volver a Hoy</button></div><h2>${ic(x.kind === 'bl' ? 'stack' : 'sq', 20)}${esc(x.t)}</h2><div class="nb"><b class="big"></b><span>min</span></div><div class="pr"><u></u></div><div class="hs"><span>${hm(NOW)}</span><span class="hf">${hm(NOW + Math.ceil(F0.rem / 60))}</span></div>${K.length ? `<div class="fc">${K.map(y => todoRow(y)).join('')}</div>` : ''}<div class="glass fb"><button class="pz">Pausar</button><button class="mr">15 min más</button><button class="blk en">Terminar</button></div><p class="fn">${nx ? `Después, ${esc(nx.t)} a las ${hm(nx.s)}. ` : ''}${x.kind === 'bl' ? 'Lo que quede vuelve a «Sin hora».' : ''}</p>`;
  FO.hidden = false; delete $('.big', FO).dataset.v; F0.src = from; fPaint(); fUI(); fTick(); ntUI();
  $$('[data-t]', FO).forEach(n => $('.ck', n).onclick = () => fToggle(n.dataset.t)); $('.pz', FO).onclick = fPause; $('.mr', FO).onclick = fMore; $('.en', FO).onclick = () => fEnd(); $('.bk', FO).onclick = () => fHide();
  $('.ntb', FO).onclick = e => setNt(!S.nt); $('#side').inert = main.inert = $('#aside').inert = true;
  const a = from?.isConnected && from.offsetParent ? inWin(from) : { x: 540, y: 330, w: 200, h: 60 }; F0.a = a; if (!sheet.hidden) sheet.hidden = true;
  go(FO, [{ clipPath: `inset(${a.y}px ${1280 - a.x - a.w}px ${750 - a.y - a.h}px ${a.x}px round 16px)` }, { clipPath: 'inset(0px 0px 0px 0px round 26px)' }], 'amplio'); go(FO, [{ opacity: 0 }, { opacity: 1 }], 0, { ms: 120 });
  $$(':scope>*', FO).forEach((n, i) => go(n, n.matches('.nb') ? [{ opacity: 0, scale: .72 }, { opacity: 1, scale: 1 }] : [{ opacity: 0, translate: '0 18px' }, { opacity: 1, translate: '0 0' }], n.matches('.nb') ? 'amplio' : 'suave', { delay: 90 + i * 34 })); $$('.fc .todo', FO).forEach((n, i) => go(n, [{ opacity: 0, translate: '0 10px' }, { opacity: 1, translate: '0 0' }], 'suave', { delay: 260 + i * 34 })); hint();
};
const fHide = async () => {
  if (FO.hidden || FO.dataset.x) return; FO.dataset.x = 1; $('#side').inert = main.inert = $('#aside').inert = false; const c = F0 && S.sec === 'hoy' ? hoyNode(F0.x.id) : null, a = c?.offsetParent ? inWin(c) : { x: 540, y: 360, w: 200, h: 20 };
  $$(':scope>*', FO).forEach(n => go(n, [{ opacity: 1 }, { opacity: 0 }], 0, { ms: 130, fill: 'forwards' })); go(FO, [{ clipPath: 'inset(0px 0px 0px 0px round 26px)' }, { clipPath: `inset(${a.y}px ${1280 - a.x - a.w}px ${750 - a.y - a.h}px ${a.x}px round 16px)` }], 'suave', { fill: 'forwards' });
  await wait(260); await go(FO, [{ opacity: 1 }, { opacity: 0 }], 0, { ms: 140, fill: 'forwards' }).end; FO.hidden = true; FO.innerHTML = ''; FO.getAnimations().forEach(z => z.cancel()); delete FO.dataset.x; hint();
};
/* al terminar, nada queda como atrasado: lo pendiente vuelve a «Sin hora» */
const fEnd = async quiet => {
  if (!F0) return; const x = F0.x, p = fx().filter(y => !y.done); clearInterval(fT); const hid = quiet ? null : fHide(); F0 = null; ntUI(); roll($('#mbi span'), 'Reunión · 25 min');
  if (quiet || x.kind !== 'bl') return; await hid; p.forEach(y => { delete y.bl; y.d = HOY; }); x.done = true; repaint(true); side(); toast(p.length ? `${pl(p.length, 'tarea vuelve', 'tareas vuelven')} a «Sin hora»` : 'Bloque terminado', p.length ? 'Deshacer' : 'Vale', () => { if (!p.length) return; p.forEach(y => y.bl = x.id); x.done = false; repaint(true); side(); });
};
/* la muesca es opcional: apagada, la cuenta atrás queda en la barra de menús */
const ntUI = () => {
  const on = !!(F0 && S.nt); $$('.ntb').forEach(b => b.ariaPressed = !!S.nt); if (!on) { NT.classList.remove('on', 'op'); NT.inert = true; return; }
  NT.innerHTML = `<div class="n0">${ringS(20, 5)}<span class="mn"></span></div><div class="n1"><div class="nh">${ringS(50, 4)}<div><small>${esc(fName())}</small><b class="tm"></b></div><button class="pz">Pausar</button></div>${fx().map(y => todoRow(y)).join('')}<button class="ab">Abrir en Agendia</button></div>`;
  $$('[data-t]', NT).forEach(n => $('.ck', n).onclick = () => fToggle(n.dataset.t)); $('.pz', NT).onclick = fPause; $('.ab', NT).onclick = () => { NT.classList.remove('op'); mini(false); if (FO.hidden) { if (S.sec !== 'hoy') show('hoy'); foco(F0.x, hoyNode(F0.x.id)); } };
  NT.inert = false; NT.style.setProperty('--nh', $('.n1', NT).offsetHeight + 'px'); requestAnimationFrame(() => NT.classList.add('on')); fUI();
};
const setNt = v => { S.nt = v; if (v) roll($('#mbi span'), 'Reunión · 25 min'); ntUI(); fPaint(); $$('[data-sw=nt]').forEach(b => b.ariaChecked = v); hint(); };
let ntO; NT.onpointerenter = () => { clearTimeout(ntO); NT.classList.add('op'); }; NT.onpointerleave = () => { ntO = setTimeout(() => NT.classList.remove('op'), 220); }; NT.onfocusin = () => NT.classList.add('op'); NT.onfocusout = () => NT.matches(':hover') || NT.classList.remove('op');

/* ───────── añadir desde cualquier app ───────── */
const QK = $('#qk'), OT = $('#otra'); let away = false;
OT.innerHTML = `<div class="lights" aria-hidden="true"><i></i><i></i><i></i></div>${[['46%', 24], ['100%', 11], ['97%', 11], ['99%', 11], ['68%', 11], ['100%', 150], ['98%', 11], ['94%', 11], ['60%', 11]].map(([w, h]) => `<s style="width:${w};height:${h}px"></s>`).join('')}`;
const quick = async () => {
  if (!QK.hidden || QK.dataset.x || busy || stage.classList.contains('out')) return; await Promise.all([closeCmd(), closeSheet()]); pop(false); away = !isMin;
  if (away) { mini(true); roll($('#app'), 'Safari'); OT.hidden = false; go(OT, [{ opacity: 0, scale: .95, translate: '0 20px' }, { opacity: 1, scale: 1, translate: '0 0' }], 'amplio', { delay: 120 }); await wait(480); }
  let k = 're'; QK.innerHTML = '<div class="in"><div class="wr"><div></div><input id="qi" aria-label="Añadir" placeholder="Llamar a Andrea mañana a las 9 @Trabajo !!" autocomplete="off"></div><div class="qf"><div class="chips"></div><button class="ok" aria-label="Guardar"></button></div></div>'; $('.ok', QK).innerHTML = ic('ret', 18, 2);
  const w = $('#qi'), up = () => {
    const p = parse(w.value); let h = '', q = 0; p.mk.forEach(([a, b]) => { h += esc(w.value.slice(q, a)) + `<mark>${esc(w.value.slice(a, a + b))}</mark>`; q = a + b; }); $('.wr div', QK).innerHTML = h + esc(w.value.slice(q));
    const L = [{ k: 'k', i: k === 're' ? 'sq' : 'cal', t: k === 're' ? 'Recordatorio' : 'Evento' }]; if (p.d != null || p.s != null) L.push({ k: 'd', i: k === 're' ? 'bell' : 'clock', t: [dayName(p.d ?? HOY), p.s != null && (k === 'ev' ? `${hm(p.s)} – ${hm(p.e)}` : hm(p.s))].filter(Boolean).join(', ') }); if (p.c) L.push({ k: 'c', i: 'list', t: p.c }); if (p.p) L.push({ k: 'p', i: 'flag', t: PRI[p.p] });
    const ch = $('.chips', QK); flip(ch, () => sync(ch, L.map(x => ({ ...x, up: n => { if (n.dataset.i !== x.i) { n.dataset.i = x.i; $('i', n).innerHTML = ic(x.i, 15); } roll($('span', n), x.t); } })), x => { const n = el(`<button data-k="${x.k}"><i></i><span></span></button>`); if (x.k === 'k') { n.title = 'Cambiar a evento o recordatorio'; n.onclick = () => { k = k === 're' ? 'ev' : 're'; up(); w.focus(); }; } else n.tabIndex = -1; return n; }), 'vivo'); $('.ok', QK).style.opacity = p.t ? 1 : .4;
  };
  const sv = async () => {
    const p = parse(w.value); if (!p.t) return shake(w); const id = 'n' + Date.now(), okc = k === 'ev' ? CAL.includes(p.c) : LS.some(l => l.n === p.c), c = okc ? p.c : 'Personal', x = k === 'ev' ? E(id, cap(p.t), c, p.d ?? HOY, p.s ?? 660, p.e ?? 720) : { ...R(id, cap(p.t), c, p.d ?? HOY), ...(p.s != null ? { s: p.s, ...(p.e - p.s !== 60 ? { e: p.e } : {}) } : {}), ...(p.p ? { pr: p.p } : {}) }; items.push(x); repaint();
    const l = $('#mbi span'), old = F0 && !S.nt ? null : 'Reunión · 25 min'; await qOff(true); roll(l, `Añadido: ${when(x).toLowerCase()}`); go($('#mbi svg'), [{ scale: 1 }, { scale: 1.5, offset: .3 }, { scale: 1 }], 'suave'); await wait(1900); old ? roll(l, old) : fPaint(); qBack();
  };
  w.oninput = up; w.onkeydown = e => { if (e.key === 'Enter') sv(); if (e.key === 'Escape') { e.stopPropagation(); qOff().then(qBack); } }; $('.ok', QK).onclick = sv; up();
  QK.hidden = false; go(QK, [{ opacity: 0, scale: .9, translate: '-50% -14px' }, { opacity: 1, scale: 1, translate: '-50% 0' }], 'suave'); go($('.wr', QK), [{ opacity: 0, translate: '0 8px' }, { opacity: 1, translate: '0 0' }], 'suave', { delay: 70 }); w.focus({ preventScroll: true }); hint();
};
const qOff = async made => {
  if (QK.hidden || QK.dataset.x) return; QK.dataset.x = 1; document.activeElement?.blur?.(); const a = rect(QK), b = rect(mbi);
  if (made) { go(QK.firstChild, [{ opacity: 1 }, { opacity: 0 }], 0, { ms: 120, fill: 'forwards' }); go(QK, [{ opacity: 1 }, { opacity: 1, offset: .55 }, { opacity: 0 }], 0, { ms: 420, fill: 'forwards' }); await Promise.race([go(QK, [{ translate: '-50% 0', scale: '1 1' }, { translate: `${b.x + b.w / 2 - a.x - a.w}px ${b.y + b.h / 2 - a.y - a.h / 2}px`, scale: `${b.w / a.w} ${b.h / a.h}` }], 'suave', { fill: 'forwards' }).end, wait(430)]); }
  else await go(QK, [{ opacity: 1, scale: 1 }, { opacity: 0, scale: .96 }], 0, { ms: 150, fill: 'forwards' }).end;
  QK.hidden = true; QK.innerHTML = ''; QK.getAnimations().forEach(z => z.cancel()); delete QK.dataset.x;
};
const qBack = () => { if (!away) return; away = false; roll($('#app'), 'Agendia'); go(OT, [{ opacity: 1, scale: 1 }, { opacity: 0, scale: .96 }], 0, { ms: 200, fill: 'forwards' }).end.then(() => { OT.hidden = true; OT.getAnimations().forEach(a => a.cancel()); }); mini(false); hint(); };
$('#quick').onclick = () => QK.hidden ? quick() : qOff().then(qBack);
document.addEventListener('pointerdown', e => { if (!QK.hidden && e.isTrusted && !e.target.closest('#qk,#quick')) qOff().then(qBack); });

/* ───────── crear y buscar: la barra crece y se convierte en el panel ───────── */
const cmd = $('#cmd'); let cm = null, cSrc = null, kind = 'ev', calI = { ev: 'Personal', re: 'Personal' }, idx = 0, acts = [];
$('#bar .ph').innerHTML = ic('search') + 'Busca o escribe algo nuevo'; $('#bar .pl').innerHTML = ic('plus', 20, 2);
const parse = t => {
  const mk = [], put = m => { if (!m || mk.some(([a, b]) => m.index < a + b && m.index + m[0].length > a)) return null; mk.push([m.index, m[0].length]); return m; }; let d = null, s = null, e = null, m, c = null, pr = 0; const nz = z => z.normalize('NFD').replace(/\p{M}/gu, '').toLowerCase();
  if (m = /(?<!\S)@(\p{L}{2,})/u.exec(t)) { c = [...LS.map(l => l.n), ...CAL].find(n => nz(n).startsWith(nz(m[1]))) ?? null; if (c) put(m); }
  if (m = put(/(?<!\S)(!{1,3})(?!\S)/.exec(t))) pr = m[1].length;
  const h24 = (h, mi, z) => { h = +h; if (z ? /tarde|noche/i.test(z) && h < 12 : h < 8) h += 12; return h > 23 ? null : h * 60 + +(mi || 0); };
  if (m = put(/(?<!\p{L})(?:de|desde las)\s+(\d{1,2})(?:[:.](\d\d))?\s+a\s+(?:las\s+)?(\d{1,2})(?:[:.](\d\d))?(?![\d:])(?:\s+de la (mañana|tarde|noche))?/iu.exec(t))) { s = h24(m[1], m[2], m[5]); e = h24(m[3], m[4], m[5]); if (e <= s) e = s + 60; }
  else if (m = put(/(?<!\p{L})a las?\s+(\d{1,2})(?:[:.](\d\d))?(?![\d:])(?:\s*h(?!\p{L}))?(?:\s+de la (mañana|tarde|noche))?/iu.exec(t))) s = h24(m[1], m[2], m[3]);
  if ((m = put(/(?<!\p{L})(?:durante\s+)?(\d{1,3})\s*(min(?:utos)?|h(?:oras?)?)(?!\p{L})/iu.exec(t))) && s != null) e = s + m[1] * (/^h/i.test(m[2]) ? 60 : 1);
  if (m = put(/(?<!\p{L})(pasado mañana|mañana|hoy|(?:el\s+)?(?:lunes|martes|mi[ée]rcoles|jueves|viernes|s[áa]bado|domingo))(?!\p{L})/iu.exec(t))) { const w = m[1].toLowerCase().replace(/^el\s+/, ''); d = w === 'hoy' ? 0 : w === 'mañana' ? 1 : w[0] === 'p' ? 2 : (mod(DW.findIndex(z => z.normalize('NFD').slice(0, 3) === w.normalize('NFD').slice(0, 3)) - HOY, 7) || 7); d += HOY; }
  mk.sort((a, b) => a[0] - b[0]); let r = '', p = 0; mk.forEach(([a, b]) => { r += t.slice(p, a); p = a + b; }); r = (r + t.slice(p)).replace(/\s+/g, ' ').trim();
  return { mk, c, p: pr, d, s, e: s != null ? Math.min(e ?? s + 60, 1439) : null, t: r };
};
const grow = (n, fn) => { const h = n.offsetHeight; n.getAnimations().forEach(a => a.id === 'h' && a.cancel()); fn(); const k = n.firstElementChild.offsetHeight; if (h !== k) go(n, [{ height: h + 'px' }, { height: k + 'px' }], 'suave').id = 'h'; };
const crear = (txt = '') => {
  cm = 'crear'; cmd.innerHTML = `<div class="in" style="width:560px"><div id="cK"></div><div class="wr"><div></div><input id="what" aria-label="Qué y cuándo" placeholder="Escribe qué y cuándo"></div><div class="chips"></div><div class="fs"></div><div class="acts"><button data-x>Cancelar</button><button class="pri" data-ok></button></div></div>`;
  seg($('#cK'), [['ev', 'Evento'], ['re', 'Recordatorio']], kind, v => { kind = v; up(); }, false); const w = $('#what'), F2 = $('.fs', cmd);
  const up = () => {
    const p = parse(w.value); let h = '', q = 0; p.mk.forEach(([a, b]) => { h += esc(w.value.slice(q, a)) + `<mark>${esc(w.value.slice(a, a + b))}</mark>`; q = a + b; }); $('.wr div', cmd).innerHTML = h + esc(w.value.slice(q));
    const L = []; if (p.d != null) L.push({ k: 'd', i: 'cal', t: dayName(p.d) }); if (p.s != null) L.push({ k: 's', i: 'clock', t: kind === 'ev' || p.e - p.s !== 60 ? `${hm(p.s)} – ${hm(p.e)}` : hm(p.s) }); if (p.c) L.push({ k: 'c', i: 'list', t: p.c }); if (p.p) L.push({ k: 'p', i: 'flag', t: PRI[p.p] }); if (!w.value) ['Revisar informes mañana a las 17', 'Comprar pan el viernes'].forEach((t, i) => L.push({ k: 'g' + i, g: t }));
    const ch = $('.chips', cmd); flip(ch, () => sync(ch, L.map(x => ({ ...x, up: n => { if (!x.g) roll($('span', n), x.t); } })), x => x.g ? Object.assign(el(`<button class="eg" data-k="${x.k}">${x.g}</button>`), { onclick: () => type(w, x.g) }) : el(`<div data-k="${x.k}">${ic(x.i, 15)}<span></span></div>`)), 'vivo');
    const on = kind === 'ev' ? [['list', 'Calendario'], ['pin', 'Lugar', 'Añadir'], ['bell', 'Aviso', '10 min antes'], ['note', 'Nota', 'Vincular']] : [['list', 'Lista'], ['flag', 'Límite', 'Añadir'], ['bell', 'Aviso', p.s != null ? 'A la hora' : 'Ninguno'], ['note', 'Nota', 'Vincular']];
    flip(F2, () => sync(F2, on.map(([i, a, b]) => ({ k: a, i, a, b, up: n => { if (b) roll($('b', n), b); } })), x => { const n = el(F(x.i, x.a, x.b ?? calI[kind], `data-k="${x.a}"`)); if (!x.b) n.onclick = () => { const K = kind === 'ev' ? CAL : LS.map(l => l.n); calI[kind] = K[(K.indexOf(calI[kind]) + 1) % K.length]; roll($('b', n), calI[kind]); }; else $('b', n).dataset.v = x.b, $('b', n).innerHTML = `<span>${x.b}</span>`; return n; }));
    const ok = $('[data-ok]', cmd); roll(ok, kind === 'ev' ? 'Crear evento' : 'Crear recordatorio'); ok.style.opacity = p.t ? 1 : .45;
  };
  w.value = txt; w.oninput = up; w.onscroll = () => $('.wr div', cmd).scrollLeft = w.scrollLeft; up(); w.onkeydown = e => { if (e.key === 'Enter') save(); }; $('[data-x]', cmd).onclick = () => closeCmd(); $('[data-ok]', cmd).onclick = () => save();
};
const type = async (w, t) => { w.focus({ preventScroll: true }); for (const c of t) { if (!w.isConnected) return; w.value += c; w.dispatchEvent(new Event('input')); await wait(c === ' ' ? 60 : 24 + Math.random() * 30); } };
const save = async () => {
  const w = $('#what'), p = parse(w.value); if (!p.t) return go(w, [{ translate: '0' }, { translate: '-7px' }, { translate: '6px' }, { translate: '-3px' }, { translate: '0' }], 0, { ms: 300 });
  const Lc = kind === 'ev' ? CAL : LS.map(l => l.n), cc = Lc.includes(p.c) ? p.c : calI[kind], id = 'n' + Date.now(), x = kind === 'ev' ? E(id, p.t, cc, p.d ?? HOY, p.s ?? 660, p.e ?? 720) : { ...R(id, p.t, cc, p.d ?? HOY), ...(p.p ? { pr: p.p } : {}), ...(p.s != null ? { s: p.s, ...(p.e - p.s !== 60 ? { e: p.e } : {}) } : {}) }; x.t = cap(x.t); items.push(x); repaint(true);
  const n = S.sec === 'cal' ? (onCal(x) && !evN.get(id)?.hasAttribute('data-off') ? evN.get(id) : null) : S.sec === 'hoy' ? hoyNode(id) : $(`#v-${S.sec} .it[data-k="${id}"]`), sd = x.kind === 'ev' ? 'cal' : 'rec', to = n ?? $(`[data-s=${sd}]`);
  if (n) n.getAnimations().forEach(a => a.cancel()); await closeCmd(to, true); (n ? glow : z => go(z, [{ scale: 1 }, { scale: 1.05, offset: .3 }, { scale: 1 }], 'vivo'))(to);
  if (!n) toast(`Creado: ${when(x).toLowerCase()}`, 'Ver', () => reveal(x));
};
const reveal = async x => {
  if (x.kind === 're') { S.list = null; S.rs = x.id; show('rec', true); selRow(); return glow($(`#rL .it[data-k="${x.id}"]`)); }
  if (S.yr) { S.yr = false; YR.hidden = true; cal.inert = false; perOff(); cal.getAnimations().forEach(a => a.cancel()); chrome(); } if (S.sec !== 'cal') { S.mode = 'semana'; S.d = x.d; S.m = monthOf(x.d); segM('semana'); show('cal'); } else { if (S.mode === 'mes') setMode('semana'); prep(false); S.d = x.d; S.m = monthOf(x.d); apply(); }
  await wait(420); go(evN.get(x.id), [{ scale: 1 }, { scale: 1.07, offset: .3 }, { scale: 1 }], 'suave');
};
const buscar = () => {
  cm = 'buscar'; idx = 0; cmd.innerHTML = `<div class="in" style="width:620px"><div class="srch">${ic('search', 21)}<div class="wr"><input id="q" aria-label="Buscar" placeholder="Busca eventos, tareas y notas"></div></div><div class="res"></div></div>`; const q = $('#q'), Z = $('.res', cmd), nz = s => s.normalize('NFD').replace(/\p{M}/gu, '').toLowerCase();
  const mark = () => { const B = $$('button', Z); B.forEach((b, i) => b.classList.toggle('on', i === idx)); if (B[idx]) $('i', Z).style.translate = `0 ${B[idx].offsetTop}px`; };
  const up = first => (first ? fn => fn() : fn => grow(cmd, () => flip(Z, fn, 'vivo')))(() => {
    const v = nz(q.value.trim()), hit = x => nz(x.t).includes(v), g = []; idx = 0; const row = x => ({ i: x.kind === 'ev' ? 'cal' : 'sq', t: x.t, m: when(x), f: () => reveal(x) });
    if (!v) g.push(['Lo siguiente', left().filter(x => x.s != null && x.s > NOW).sort((a, b) => a.s - b.s).slice(0, 4).map(row)]);
    else { g.push(['Eventos', items.filter(x => x.kind === 'ev' && x.d >= HOY && hit(x)).slice(0, 3).map(row)], ['Recordatorios', items.filter(x => x.kind === 're' && hit(x)).slice(0, 3).map(row)], ['Notas', Object.entries(PG).filter(([, n]) => hit(n)).slice(0, 3).map(([k, n]) => ({ i: 'page', t: n.t, m: '', f: () => { show('notas'); openSub(k); } }))], ['Crear', [{ i: 'plus', t: `Nuevo: «${q.value.trim()}»`, m: '', keep: true, f: () => { const t = q.value.trim(), h = cmd.offsetHeight; crear(t); cmd.style.width = '560px'; cmd.style.left = '360px'; go(cmd, [{ width: '620px', left: '330px', height: h + 'px' }, { width: '560px', left: '360px', height: cmd.offsetHeight + 'px' }], 'suave'); go(cmd.firstChild, [{ opacity: 0 }, { opacity: 1 }], 0, { ms: 220 }); $('#what').focus({ preventScroll: true }); } }]]); }
    const L = g.filter(x => x[1].length); acts = L.flatMap(x => x[1]); let i = 0; Z.innerHTML = '<i></i>' + L.map(([t, l]) => `<h2 data-k="h-${t}">${t}</h2>` + l.map(x => `<button data-k="${x.i === 'plus' ? 'nuevo' : x.i + esc(x.t) + x.m}" data-j="${i++}">${ic(x.i, 17)}<span>${esc(x.t)}</span><em>${x.m}</em></button>`).join('')).join(''); $('i', Z).style.transition = 'none'; mark(); Z.offsetWidth; $('i', Z).style.transition = '';
    $$('button', Z).forEach((b, j) => { b.onpointermove = () => { if (idx !== j) { idx = j; mark(); } }; b.onclick = () => run(j); });
  });
  const run = async j => { const a = acts[j]; if (!a) return; if (!a.keep) await closeCmd(null, true); a.f(); };
  q.oninput = () => up(); q.onkeydown = e => { if (/^Arrow(Up|Down)$/.test(e.key)) { e.preventDefault(); idx = mod(idx + (e.key === 'ArrowDown' ? 1 : -1), acts.length); mark(); } if (e.key === 'Enter') run(idx); }; up(true);
};
const openCmd = (m, n) => {
  if (!FO.hidden || !cmd.hidden || stage.classList.contains('out')) return; if (!sheet.hidden) closeSheet(); cSrc = n; const a = inWin(n), w = m === 'crear' ? 560 : 620; kind = S.sec === 'rec' ? 're' : 'ev'; if (S.sec === 'rec' && S.list) calI.re = S.list; cmd.hidden = false; cmd.style.cssText = `width:${w}px;left:${(1280 - w) / 2}px;top:104px`; m === 'crear' ? crear() : buscar();
  if (m === 'crear') segFit(); const b = inWin(cmd); scrim.className = 'scrim on'; morph(cmd, a, b, 25, 28); go(cmd, [{ opacity: 0 }, { opacity: 1 }], 0, { ms: 120 }); if (n.id === 'bar') go(n, [{ opacity: 1 }, { opacity: 0 }], 0, { ms: 90, fill: 'forwards' }).id = 'hid';
  (m === 'crear' ? [...cmd.firstChild.children] : [$('.srch', cmd), ...$('.res', cmd).children]).forEach((c, i) => go(c, c.tagName === 'I' ? [{ opacity: 0 }, { opacity: 1 }] : [{ opacity: 0, translate: '0 12px' }, { opacity: 1, translate: '0 0' }], 'suave', { delay: 80 + (c.tagName === 'I' ? 3 : i) * 32 })); $('input', cmd).focus({ preventScroll: true });
};
const segFit = () => { const t = $('#cK>i'), b = $('#cK [aria-pressed=true]'); if (b) { t.style.width = b.offsetWidth + 'px'; t.style.translate = b.offsetLeft + 'px 0'; } };
const closeCmd = async (to, made) => {
  if (cmd.hidden || cmd.dataset.x) return; cmd.dataset.x = 1; scrim.className = 'scrim'; const s = cSrc, n = to ?? s, a = inWin(cmd), bar = $('#bar'); cmd.style.height = a.h + 'px'; document.activeElement?.blur?.(); go(cmd.firstChild, [{ opacity: 1 }, { opacity: 0 }], 0, { ms: 110, fill: 'forwards' });
  if (made && !to) go(cmd, [{ opacity: 1, scale: 1 }, { opacity: 0, scale: .97 }], 0, { ms: 150, fill: 'forwards' });
  else { morph(cmd, a, inWin(n), 28, to ? 12 : 25, 'suave', { fill: 'forwards' }); wait(to ? 210 : 150).then(() => go(cmd, [{ opacity: 1 }, { opacity: 0 }], 0, { ms: 150, fill: 'forwards' })); }
  wait(to ? 60 : 170).then(() => { bar.getAnimations().filter(z => z.id === 'hid').forEach(z => z.cancel()); if (s === bar) go(bar, [{ opacity: 0 }, { opacity: 1 }], 0, { ms: 160 }); });
  await wait(made && !to ? 150 : 370); cmd.hidden = true; cmd.innerHTML = ''; cmd.style.height = ''; cmd.getAnimations().forEach(z => z.cancel()); delete cmd.dataset.x;
};
$('#bar').onclick = e => openCmd(e.target.closest('.ph') ? 'buscar' : 'crear', $('#bar')); scrim.onclick = () => { closeCmd(); closeSheet(); };

/* ───────── notas ───────── */
const lk = l => l ? ic(l[0], 14) + esc(l[1]) : '';
$('#v-notas').innerHTML = `<header><div><h1>Notas</h1><p>${Object.keys(PG).length} páginas y un tablero</p></div></header><h2 class="s">Para hoy</h2><div class="cards">${['orden', 'memoria', 'guion'].map(k => `<button class="nc" data-p="${k}"><b>${PG[k].t}</b><p>${PG[k].x}</p><span>${lk(PG[k].l[0])}</span></button>`).join('')}</div><h2 class="s">Todas</h2><button class="nr" data-p="proyectos">${ic('board', 17)}<b>Proyectos</b><span>${P.length} fichas</span><em>Hoy</em></button>${['plan', 'lisboa', 'regalos', 'diario'].map(k => `<button class="nr" data-p="${k}">${ic('page', 17)}<b>${PG[k].t}</b><span>${lk(PG[k].l[0])}</span><em>${PG[k].w}</em></button>`).join('')}`;
$('#v-notas').onclick = e => { const b = e.target.closest('[data-p]'); if (b) openSub(b.dataset.p, b); };
const blk = (b, i) => ({ h: () => `<h2>${esc(b[1])}</h2>`, p: () => `<p>${esc(b[1])}</p>`, todo: () => `<div class="todo${b[2] ? ' done' : ''}" data-i="${i}">${CK}<span><span>${esc(b[1])}</span></span></div>`, call: () => `<div class="call">${ic('bulb', 20)}${esc(b[1])}</div>`, tb: () => '<div class="tb"><div><span>Bloque</span><span>Estado</span><span>Semanas</span></div><div><span>Teoría</span><span>Listo</span><span>8</span></div><div><span>Prácticas</span><span>En curso</span><span>6</span></div></div>', lk: () => `<div class="lk"><button data-x="padel">${ic('cal', 15)}Pádel, hoy a las 20:00</button></div>` })[b[0]]();
const SL = [['text', 'Texto', ['p', 'Un párrafo nuevo.']], ['head', 'Encabezado', ['h', 'Nuevo apartado']], ['sq', 'Lista de tareas', ['todo', 'Nueva tarea']], ['bulb', 'Aviso', ['call', 'Algo que no conviene olvidar.']], ['table', 'Tabla', ['tb']], ['cal', 'Evento o recordatorio', ['lk']]];
/* lo de detrás se apaga mientras la nota crece, y un borde con sombra acompaña al recorte */
const dim = out => $$('#v-notas>:not(.sub):not(.rim)').forEach(n => go(n, out ? [{ opacity: 1 }, { opacity: 0 }] : [{ opacity: 0 }, { opacity: 1 }], 0, { ms: out ? 150 : 260, delay: out ? 0 : 90, fill: out ? 'both' : 'backwards' }).end.then(() => out && wait(500).then(() => n.getAnimations().forEach(x => x.effect.getTiming().fill === 'both' && x.cancel()))));
const rim = (n, f, r, open) => {
  const g = el('<div class="rim"></div>'), a = { x: f.x - r.x, y: f.y - r.y, w: f.w, h: f.h }, b = { x: 0, y: 0, w: r.w, h: r.h }; n.before(g);
  morph(g, open ? a : b, open ? b : a, open ? 20 : 0, open ? 0 : 20, open ? 'amplio' : 'suave', { fill: 'both' }); go(g, open ? [{ opacity: 1 }, { opacity: 1, offset: .5 }, { opacity: 0 }] : [{ opacity: 0 }, { opacity: 1, offset: .3 }, { opacity: 1, offset: .8 }, { opacity: 0 }], 0, { ms: open ? 420 : 460, fill: 'both' }).end.then(() => g.remove());
};
const openSub = (id, from) => {
  if (S.sub === id) return; const V0 = $('#v-notas'), old = $('.sub', V0), pg = PG[id], n = el(`<div class="sub ${pg ? 'pg' : 'kbv'}"><div class="crumb"><button data-b>${ic('left', 16, 2)}Notas</button></div></div>`); S.sub = id; n.dataset.id = id;
  if (pg) {
    n.append(el(`<article class="art"><h1>${pg.t}</h1>${pg.l.length ? `<div class="lk">${pg.l.map(l => `<button data-x="${l[2]}">${lk(l)}</button>`).join('')}</div>` : '<br>'}<div class="bs">${pg.b.map(blk).join('')}</div><div class="wl2"><input id="wr" aria-label="Escribir" placeholder="Escribe, o pulsa / para insertar"></div></article>`));
    n.addEventListener('click', e => { const t = e.target.closest('.todo'); if (t && e.target.closest('.ck')) { const b = pg.b[t.dataset.i]; b[2] = !b[2]; t.classList.toggle('done', b[2]); } const x = e.target.closest('[data-x]'); if (x && $i(x.dataset.x)) openSheet($i(x.dataset.x), x); }); slash(n, pg);
  } else { n.append(el('<div style="position:absolute;right:28px;top:26px;z-index:3" id="kM"></div>'), el('<div class="kb" id="kb"></div>')); $('.crumb', n).after(el('<h1 style="position:absolute;left:28px;top:48px;font-size:28px">Proyectos</h1>')); }
  V0.append(n); $('[data-b]', n).onclick = () => closeSub(); if (!pg) board();
  const r = rect(n), f = from && rect(from), done = () => old?.remove();
  if (f && !RM) {
    const clip = `inset(${f.y - r.y}px ${r.x + r.w - f.x - f.w}px ${r.y + r.h - f.y - f.h}px ${f.x - r.x}px round 20px)`; n.dataset.clip = clip; go(n, [{ clipPath: clip }, { clipPath: 'inset(0 0 0 0 round 0px)' }], 'amplio').end.then(done); go(n, [{ opacity: 0 }, { opacity: 1 }], 0, { ms: 100 });
    dim(1); rim(n, f, r, 1); const h = $('h1', n), a = rect($('b', from)), b = rect(h), k = a.h / b.h; h.style.transformOrigin = '0 0'; go(h, [{ translate: `${a.x - b.x}px ${a.y - b.y}px`, scale: k }, { translate: '0 0', scale: 1 }], 'amplio');
    $$('.crumb,.lk,.bs>*,.wl2,#kM', n).forEach((c, i) => go(c, [{ opacity: 0, translate: '0 16px' }, { opacity: 1, translate: '0 0' }], 'suave', { delay: 130 + i * 26 }));
  } else go(n, [{ opacity: 0, translate: '26px 0' }, { opacity: 1, translate: '0 0' }], 'suave').end.then(done);
  side();
};
const closeSub = async () => {
  const n = $('#v-notas .sub:last-child'), id = S.sub; if (!n || !id) return; S.sub = null; side(); const t = $(`#v-notas>.cards [data-p="${id}"],#v-notas>.nr[data-p="${id}"]`), r = rect(n); n.style.pointerEvents = 'none';
  if (t && !RM) { const f = rect(t); dim(0); rim(n, f, r, 0); $$('.crumb,.lk,.bs,.wl2,#kM,#kb', n).forEach(c => go(c, [{ opacity: 1 }, { opacity: 0 }], 0, { ms: 120, fill: 'forwards' })); const h = $('h1', n), a = rect(h), b = rect($('b', t)); go(h, [{ translate: '0 0', scale: 1 }, { translate: `${b.x - a.x}px ${b.y - a.y}px`, scale: b.h / a.h }], 'suave', { fill: 'forwards' }); go(n, [{ clipPath: 'inset(0 0 0 0 round 0px)' }, { clipPath: `inset(${f.y - r.y}px ${r.x + r.w - f.x - f.w}px ${r.y + r.h - f.y - f.h}px ${f.x - r.x}px round 20px)` }], 'suave', { fill: 'forwards' }); await wait(300); await go(n, [{ opacity: 1 }, { opacity: 0 }], 0, { ms: 140, fill: 'forwards' }).end; }
  else await go(n, [{ opacity: 1, translate: '0 0' }, { opacity: 0, translate: '26px 0' }], 0, { ms: 170, fill: 'forwards' }).end; n.remove();
};
const slash = (n, pg) => {
  const w = $('#wr', n); let M = null, L = [], j = 0;
  const mark = () => { const B = $$('button', M); B.forEach((b, i) => b.classList.toggle('on', i === j)); M.firstChild.style.translate = `0 ${B[j]?.offsetTop ?? 0}px`; };
  const shut = () => { if (!M) return; const m = M; M = null; go(m, [{ opacity: 1, scale: 1 }, { opacity: 0, scale: .94 }], 0, { ms: 120, fill: 'forwards' }).end.then(() => m.remove()); };
  const add = b => { pg.b.push([...b]); const x = el(blk(b, pg.b.length - 1)); $('.bs', n).append(x); const h = x.offsetHeight; go(x, [{ height: 0, opacity: 0, overflow: 'hidden' }, { height: h + 'px', opacity: 1, overflow: 'hidden' }], 'suave'); w.value = ''; shut(); w.focus({ preventScroll: true }); wait(80).then(() => n.scrollTo({ top: n.scrollHeight, behavior: 'smooth' })); };
  w.oninput = () => {
    if (w.value[0] !== '/') return shut(); L = SL.filter(x => x[1].toLowerCase().includes(w.value.slice(1).toLowerCase())); if (!L.length) return shut(); const nu = !M; if (nu) { M = el(`<div class="slash glass ${inWin(w).y > 440 ? 'up' : 'dn'}" role="listbox"></div>`); w.parentNode.append(M); }
    j = 0; M.innerHTML = '<i></i>' + L.map(x => `<button role="option">${ic(x[0], 17)}${x[1]}</button>`).join(''); mark(); $$('button', M).forEach((b, i) => { b.onpointermove = () => { j = i; mark(); }; b.onclick = e => { e.stopPropagation(); add(L[i][2]); }; if (nu) go(b, [{ opacity: 0, translate: '0 8px' }, { opacity: 1, translate: '0 0' }], 'vivo', { delay: 30 + i * 20 }); }); if (nu) go(M, [{ opacity: 0, scale: .86 }, { opacity: 1, scale: 1 }], 'vivo');
  };
  w.onkeydown = e => { if (M && /^Arrow(Up|Down)$/.test(e.key)) { e.preventDefault(); j = mod(j + (e.key === 'ArrowDown' ? 1 : -1), L.length); mark(); } if (e.key === 'Escape' && M) { e.stopPropagation(); w.value = ''; shut(); } if (e.key === 'Enter') M ? add(L[j][2]) : w.value.trim() && add(['p', w.value.trim()]); };
};
/* tablero y tabla: las mismas fichas */
const ST = ['Por empezar', 'En curso', 'Terminado'];
const board = () => {
  const K = $('#kb'), N = new Map(); ST.forEach((t, i) => K.append(el(`<div class="kc" style="left:${i * 333}px">${t}<span></span></div>`))); K.append(el('<div class="kh"><span>Nombre</span><span style="left:430px">Estado</span><span style="left:596px">Ámbito</span><span style="left:800px">Fecha</span></div>'));
  const put = skip => {
    const tab = S.kb === 'tabla'; K.classList.toggle('tab', tab); let row = 0;
    ST.forEach((_, c) => { const L = P.filter(x => x.st === c); roll($('span', $$('.kc', K)[c]), L.length); L.forEach((x, i) => { const n = N.get(x.id); $('.es', n).textContent = ST[c]; const r = row++; if (x !== skip) V(n, tab ? 0 : c * 333 + 10, tab ? 34 + r * 54 : 48 + i * 96, tab ? W : 296, tab ? 54 : 86); }); });
  };
  P.forEach(x => {
    const n = el(`<div class="k" style="--c:${C[x.cal]}"><b>${x.t}</b><span class="es"></span><span class="am"><i class="dot"></i>${x.cal}</span><span class="fe">${x.f}</span></div>`); N.set(x.id, n); K.append(n);
    n.onpointerdown = e => {
      if (e.button || S.kb === 'tabla') return; const r = rect(n), k = rect(K), p0 = { x: e.clientX / sc, y: e.clientY / sc }, o = { x: r.x - k.x, y: r.y - k.y }; let on = false;
      track(e, n, v => {
        const dx = v.clientX / sc - p0.x, dy = v.clientY / sc - p0.y; if (!on && Math.hypot(dx, dy) < 4) return; if (!on) { on = true; n.classList.add('lift'); } V(n, o.x + dx, o.y + dy);
        const c = clamp(Math.floor((o.x + dx + 148) / 333), 0, 2), i = clamp(Math.round((o.y + dy - 48) / 96), 0, 9), rest = P.filter(y => y !== x), col = rest.filter(y => y.st === c), at = col[i] ? rest.indexOf(col[i]) : rest.length, nx = [...rest.slice(0, at), x, ...rest.slice(at)]; if (x.st !== c || nx.some((y, z) => y !== P[z])) { x.st = c; P = nx; put(x); }
      }, () => { n.classList.remove('lift'); put(); });
    };
  });
  K.style.visibility = 'hidden'; put(); K.offsetWidth; K.style.visibility = ''; $$('.k,.kc', K).forEach((n, i) => go(n, [{ opacity: 0, translate: getComputedStyle(n).translate === 'none' ? '0 18px' : getComputedStyle(n).translate.split(' ').map((v, j) => j ? parseFloat(v) + 18 + 'px' : v).join(' ') }, { opacity: 1 }], 'suave', { delay: 90 + i * 24 }));
  seg($('#kM'), [['tablero', 'Tablero'], ['tabla', 'Tabla']], S.kb, v => { S.kb = v; put(); });
};

/* ───────── ajustes ───────── */
$('#v-aj').innerHTML = '<header><div><h1>Ajustes</h1><p>nombre@ejemplo.com</p></div><div id="jM"></div></header><div class="aj2"></div>';
const ajB = () => {
  const B = $('.aj2');
  if (S.aj === 'cuentas') { B.innerHTML = `<h2>Cuentas de este Mac</h2><p>Agendia lee y edita los calendarios y recordatorios que ya tienes aquí.</p>${[['P', '#3569DE', 'Personal', 'Gmail', '3 calendarios'], ['T', '#B4660A', 'Trabajo', 'Gmail', '2 calendarios'], ['U', '#7A4FE0', 'Universidad', 'Google', '4 calendarios'], ['C', '#17806F', 'iCloud', 'Apple', '1 calendario, 5 listas']].map(a => `<div class="ac" style="--c:${a[1]}"><i>${a[0]}</i><div><b>${a[2]}</b><span>${a[3]}</span></div><span>${a[4]}</span></div>`).join('')}<h2>Tu cuenta de Agendia</h2><p>Guarda en la nube tus notas, subtareas y preferencias.</p><br><button class="bt" id="out">Cerrar sesión</button>`; $('#out').onclick = () => logout(); }
  else if (S.aj === 'foco') {
    S.av ??= true; const sw = (k, t, d) => `<div class="ln two"><div>${t}<small>${d}</small></div><button class="swi" role="switch" data-sw="${k}" aria-checked="${!!S[k]}" aria-label="${t}"><i></i></button></div>`;
    B.innerHTML = sw('nt', 'Mostrar en la muesca', 'Apágalo si otra app ya la usa. La cuenta atrás seguirá en la barra de menús.') + sw('av', 'Avisar al empezar y al terminar', 'Un aviso suave en cada bloque.');
    $$('.swi', B).forEach(b => b.onclick = () => { const k = b.dataset.sw; k === 'nt' ? setNt(!S.nt) : b.ariaChecked = S.av = !S.av; });
  } else {
    B.innerHTML = `<div class="ln">Tema<div id="tM"></div></div><div class="ln">Color de acento<div class="sw">${['#2F5CF0', '#D6452B', '#1B7F5C', '#7A4FE0', '#C23A7C'].map(c => `<button data-c="${c}" style="--c:${c}" aria-label="Color ${c}"></button>`).join('')}</div></div>`; seg($('#tM'), [['light', 'Claro'], ['dark', 'Oscuro'], ['auto', 'Automático']], S.th, (v, e) => theme(v, e));
    const mk = () => $$('.aj2 .sw button').forEach(b => b.classList.toggle('on', b.dataset.c === (S.ac ?? '#2F5CF0'))); mk(); $$('.aj2 .sw button').forEach(b => b.onclick = () => { S.ac = b.dataset.c; root.style.setProperty('--ac', S.ac); mk(); });
  }
};
let segJ; RN.aj = () => { segJ ??= seg($('#jM'), [['cuentas', 'Cuentas'], ['aspecto', 'Aspecto'], ['foco', 'Concentración']], S.aj, v => { S.aj = v; ajB(); [...$('.aj2').children].forEach((n, i) => go(n, [{ opacity: 0, translate: '18px 0' }, { opacity: 1, translate: '0 0' }], 'suave', { delay: i * 20 })); }); ajB(); segJ.fit(); };
const isDark = () => S.th !== 'auto' ? S.th === 'dark' : root.dataset.theme ? root.dataset.theme === 'dark' : matchMedia('(prefers-color-scheme:dark)').matches;
const theme = (v, e) => {
  const set = () => { S.th = v; root.style.colorScheme = v === 'auto' ? '' : v; }, x = e?.clientX || innerWidth / 2, y = e?.clientY || innerHeight / 2; if (!document.startViewTransition || RM) return set();
  document.startViewTransition(set).ready.then(() => root.animate({ clipPath: [`circle(0 at ${x}px ${y}px)`, `circle(${Math.hypot(Math.max(x, innerWidth - x), Math.max(y, innerHeight - y))}px at ${x}px ${y}px)`] }, { duration: 620 / rate(), easing: 'cubic-bezier(.4,0,.2,1)', pseudoElement: '::view-transition-new(root)' })).catch(() => {});
};

/* ───────── entrada: el logo se abre y sus piezas pasan a ser el día ───────── */
const intro = () => {
  const L = $('#login'), q = c => $(c, L); L.classList.remove('busy'); $$('*', L).forEach(n => n.getAnimations().forEach(a => a.id !== 'x' && !(a instanceof CSSAnimation) && a.cancel()));
  go(L, [{ opacity: 0, scale: .96, translate: '0 14px' }, { opacity: 1, scale: 1, translate: '0 0' }], 'amplio');
  const o = (n, x, y) => { n.style.transformBox = 'view-box'; n.style.transformOrigin = `${x}px ${y}px`; };
  const l1 = q('.l1'); l1.style.strokeDasharray = 500; go(l1, [{ strokeDashoffset: 500 }, { strokeDashoffset: 0 }], 'sereno', { delay: 200 });
  go(q('.l2'), [{ translate: '0 -250px', opacity: 0 }, { opacity: 1, offset: .15 }, { translate: '0 0', opacity: 1 }], 'amplio', { delay: 330 });
  [['.l4', 512, 560], ['.l3', 318, 640], ['.l5', 706, 700]].forEach(([c, y, d]) => { const n = q(c); o(n, 452, y); go(n, [{ scale: '0 .6', opacity: 0 }, { opacity: 1, offset: .2 }, { scale: '1 1', opacity: 1 }], 'suave', { delay: d }); });
  $$('h1,label,.go,.alt', L).forEach((n, i) => go(n, [{ opacity: 0, translate: '0 12px' }, { opacity: 1, translate: '0 0' }], 'suave', { delay: 720 + i * 55 })); hint();
};
let busy = false;
const enter = async () => {
  if (busy || !stage.classList.contains('out')) return; busy = true; const L = $('#login'); L.classList.add('busy'); document.activeElement?.blur?.(); await wait(780);
  const card = inWin(L), pill = inWin($('.l4', L)), dt = inWin($('.l2', L)), pv = [$('.l3', L), $('.l5', L)].map(inWin); stage.classList.remove('out'); $$('.view').forEach(v => v.hidden = v.id !== 'v-hoy'); S.sec = 'hoy'; S.hd = HOY; if (S.plan) back(snapP); S.plan = false; snapP = null; asK = null; $('#aside').innerHTML = ''; tN.forEach(n => n.remove()); tN.clear(); $('.ds').innerHTML = ''; delete $('.ds').dataset.w; win.style.transition = 'none'; main.style.transition = $('#aside').style.transition = $('#bar').style.transition = 'none'; chrome(); RN.hoy(); main.offsetWidth; moveSel(true);
  const mr = inWin(main), nr = inWin($('#now')), or = inWin($('.td')), rows = $$('#hL .it'), cards = $$('#tli .cd'), tr = $$('#tli .tn,#tli .tp,#tli .tg'); win.offsetWidth; win.style.transition = main.style.transition = $('#aside').style.transition = $('#bar').style.transition = '';
  L.style.visibility = 'visible'; go(L, [{ opacity: 1 }, { opacity: 0 }], 0, { ms: 220, fill: 'forwards' }).end.then(() => { L.style.visibility = ''; L.getAnimations().forEach(a => a.cancel()); });
  morph(main, card, mr, 32, 18); go(main, [{ opacity: 0 }, { opacity: 1 }], 0, { ms: 160 });
  $$('#side nav button,#side .aj,#low>*,#sel').forEach((n, i) => go(n, n.id === 'sel' ? [{ opacity: 0 }, { opacity: 1 }] : [{ opacity: 0, translate: '-22px 0' }, { opacity: 1, translate: '0 0' }], 'suave', { delay: 120 + i * 20 }));
  $$('.bd,.lo h2,#hR').forEach((n, i) => go(n, [{ opacity: 0, translate: '0 12px' }, { opacity: 1, translate: '0 0' }], 'suave', { delay: 210 + i * 60 })); $$('.ds button').forEach((n, i) => go(n, [{ opacity: 0, translate: '0 -10px' }, { opacity: 1, translate: '0 0' }], 'suave', { delay: 260 + i * 26 })); go($('.ds i'), [{ opacity: 0 }, { opacity: 1 }], 0, { ms: 260, delay: 380 }); $$('#hP,#hN').forEach(n => go(n, [{ opacity: 0 }, { opacity: 1 }], 0, { ms: 260, delay: 420 })); go($('#bar'), [{ opacity: 0, translate: '-50% 26px' }, { opacity: 1, translate: '-50% 0' }], 'suave', { delay: 420 });
  const gh = (a, b, ra, rb, bg, sp, d = 0) => { const g = el(`<div class="gh" style="background:${bg};${Object.entries(box(b, rb)).map(([k, v]) => k.replace(/[A-Z]/g, c => '-' + c.toLowerCase()) + ':' + v).join(';')}"></div>`); win.append(g); return [g, morph(g, a, b, ra, rb, sp, { delay: d })]; };
  const now = $('#now'); go(now, [{ opacity: 0 }, { opacity: 0 }], 0, { ms: MS.amplio * .8 }); const [g1, a1] = gh(pill, nr, 14, 22, 'var(--nb)', 'amplio'), [g2, a2] = gh(dt, or, 20, 5, 'var(--ac)', 'amplio', 40), dc = $('.td'); go(dc, [{ opacity: 0 }, { opacity: 0 }], 0, { ms: MS.amplio + 30 });
  [cards[0], cards[1]].forEach((n, i) => { if (!n) return; const r = inWin(n), [g] = gh(pv[i], r, 10, 16, 'var(--soft)', 'amplio', 20 + i * 30); go(g, [{ opacity: 1 }, { opacity: 0 }], 0, { ms: 520, fill: 'forwards' }).end.then(() => g.remove()); });
  rows.forEach((n, i) => go(n, [{ opacity: 0, translate: '0 16px' }, { opacity: 1, translate: '0 0' }], 'suave', { delay: 250 + i * 32 }));
  tr.forEach((n, i) => go(n, [{ opacity: 0 }, { opacity: 1 }], 0, { ms: 320, delay: 240 + i * 34 })); cards.forEach((n, i) => go(n, [{ translate: '26px 0' }, { translate: '0 0' }], 'suave', { delay: 240 + i * 42 })); go($('.vl'), [{ scale: '1 0' }, { scale: '1 1' }], 'sereno', { delay: 260 });
  wait(MS.amplio * .8).then(() => { $$('span', now).forEach((n, i) => go(n, [{ opacity: 0, translate: '0 6px' }, { opacity: 1, translate: '0 0' }], 'suave', { delay: i * 40 })); go($('u', now), [{ width: '0%' }, { width: '58.3%' }], 0, { ms: 900, ease: 'cubic-bezier(.2,.7,.1,1)' }); g1.remove(); });
  a2.end.then(() => g2.remove()); await wait(1000); busy = false;
};
const logout = async () => {
  if (busy || stage.classList.contains('out')) return; busy = true; if (F0) { clearInterval(fT); F0 = null; ntUI(); FO.hidden = true; $('#side').inert = main.inert = $('#aside').inert = false; roll($('#mbi span'), 'Reunión · 25 min'); } await Promise.all([closeCmd(), closeSheet()]); pop(false); perOff(); S.sub = null; $$('#v-notas .sub').forEach(n => n.remove());
  const a = inWin(main), b = { x: 440, y: 112, w: 400, h: 526 }; $$('#side>*,#aside').forEach(n => go(n, [{ opacity: 1 }, { opacity: 0 }], 0, { ms: 160, fill: 'forwards' }).id = 'z'); $$('#main>*').forEach(n => go(n, [{ opacity: 1 }, { opacity: 0 }], 0, { ms: 130, fill: 'forwards' }).id = 'z');
  morph(main, a, b, 18, 32, 'suave', { fill: 'forwards' }).id = 'z'; await wait(250); await go(main, [{ opacity: 1 }, { opacity: 0 }], 0, { ms: 150, fill: 'forwards' }).end; stage.classList.add('out'); $$('#main,#main>*,#side>*,#aside').forEach(n => n.getAnimations().forEach(x => x.cancel())); busy = false; intro();
};
$('#login').onsubmit = e => { e.preventDefault(); enter(); }; $('#google').onclick = enter; $('#lR').onclick = logout; $('#lG').onclick = () => (document.fullscreenElement ? document.exitFullscreen() : root.requestFullscreen?.())?.catch?.(() => {});

/* ───────── barra de menús ───────── */
const Pp = $('#pop'), mbi = $('#mbi');
const pop = on => {
  if (on === !Pp.hidden || Pp.dataset.x) return; mbi.ariaExpanded = on;
  if (!on) { Pp.dataset.x = 1; return go(Pp, [{ opacity: 1, scale: 1 }, { opacity: 0, scale: .93 }], 0, { ms: 140, fill: 'forwards' }).end.then(() => { Pp.hidden = true; Pp.getAnimations().forEach(a => a.cancel()); delete Pp.dataset.x; }); }
  const nx = items.filter(x => x.d === HOY && x.s > NOW && !x.done && x !== F0?.x).sort((a, b) => a.s - b.s).slice(0, 5); Pp.innerHTML = `<div class="now" style="margin:0"><span class="a"><small>${F0 ? 'Concentración' : 'Ahora'}</small><b>${F0 ? esc(fName()) : 'Reunión de departamento'}</b></span><span class="z"><small>${F0 ? `Quedan ${Math.ceil(F0.rem / 60)} min` : 'Quedan 25 min'}</small></span><i><u></u></i></div><ul>${nx.map(x => `<li style="--c:${col(x)}"><span>${hm(x.s)}</span><i></i><span>${esc(x.t)}</span></li>`).join('')}</ul><button class="op">Abrir Agendia</button>`;
  Pp.hidden = false; const r = rect(mbi); Pp.style.left = r.x + r.w - 300 + 'px'; Pp.style.transformOrigin = `${300 - r.w / 2}px -8px`; go(Pp, [{ opacity: 0, scale: .72 }, { opacity: 1, offset: .25 }, { opacity: 1, scale: 1 }], 'suave');
  $$('li,.op', Pp).forEach((n, i) => go(n, [{ opacity: 0, translate: '0 -8px' }, { opacity: 1, translate: '0 0' }], 'suave', { delay: 70 + i * 26 })); go($('u', Pp), [{ width: 0 }, { width: F0 ? (1 - F0.rem / F0.tot) * 100 + '%' : '58.3%' }], 0, { ms: 800, ease: 'cubic-bezier(.2,.7,.1,1)', delay: 80 }); if (F0) $('u', Pp).style.width = (1 - F0.rem / F0.tot) * 100 + '%'; $('.op', Pp).onclick = () => { pop(false); mini(false); if (F0 && FO.hidden) { if (S.sec !== 'hoy') show('hoy'); foco(F0.x, hoyNode(F0.x.id)); } };
};
let isMin = false; const mini = on => {
  if (on === isMin) return; isMin = on; win.style.visibility = ''; win.inert = on; const w = rect(win), b = rect(mbi); if (on) win._o = `${b.x + b.w / 2 - w.x}px ${b.y - w.y}px`; win.style.transformOrigin = win._o; const K = [{ scale: 1, opacity: 1 }, { scale: '.05 .03', opacity: 0 }];
  go(win, on ? K : K.reverse(), 'amplio', { fill: on ? 'forwards' : 'backwards' }).end.then(() => { if (isMin) win.style.visibility = 'hidden'; }); if (!on) win.getAnimations().slice(0, -1).forEach(a => a.cancel());
};
$('#lY').onclick = () => { mini(true); roll($('#hint'), 'La ventana está recogida en la barra de menús, arriba a la derecha.'); }; mbi.onclick = () => pop(Pp.hidden);
document.addEventListener('pointerdown', e => { if (!Pp.hidden && !e.target.closest('#pop,#mbi')) pop(false); });

/* ───────── teclado, tamaño y controles ───────── */
document.addEventListener('keydown', e => {
  if (e.altKey && e.code === 'Space') { e.preventDefault(); return QK.hidden ? quick() : qOff().then(qBack); } if (!QK.hidden) return;
  if (e.key === 'Escape') { if (!FO.hidden) return fHide(); if (ctx) return shutMenu(); if (!cmd.hidden) return closeCmd(); if (!sheet.hidden) return closeSheet(); if (!Pp.hidden) return pop(false); if (S.sub) return closeSub(); if ($('.pe')) return perOff(); if (S.plan && S.sec === 'hoy') return endPlan(); } if (!FO.hidden) return;
  if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === 'k') { e.preventDefault(); return openCmd('buscar', $('#bar')); } if (e.target.matches('input') || e.metaKey || e.ctrlKey || e.altKey || !cmd.hidden || !sheet.hidden || stage.classList.contains('out')) return;
  if (e.key === 'n') { e.preventDefault(); openCmd('crear', $('#bar')); } if (e.key === 'p' && S.sec === 'hoy') $('#pl').click(); if (/^[1-4]$/.test(e.key)) show(ORD[e.key - 1]); if (e.key === 'ArrowLeft' || e.key === 'ArrowRight') { const k = e.key === 'ArrowLeft' ? -1 : 1; if (S.sec === 'hoy') setDay(S.hd + k); if (S.sec === 'cal') pan(k); }
});
const fit = () => { sc = Math.min(innerWidth / 1360, innerHeight / 860, 1.3); const w = innerWidth / sc, h = innerHeight / sc; stage.style.cssText = `width:${w}px;height:${h}px;transform:scale(${sc})`; const x = (w - 1280) / 2; win.style.left = x + 'px'; win.style.top = 32 + (h - 78 - 750) / 2 + 'px'; $('.dock').style.left = $('.dock').style.right = x + 6 + 'px'; hint(); };
addEventListener('resize', fit);
$('#slow').onclick = e => { slow = !slow; e.currentTarget.ariaPressed = slow; if (slow) tick(); else document.getAnimations().forEach(a => a.playbackRate = 1); };
$('#theme').onclick = e => theme(isDark() ? 'light' : 'dark', e); $('#again').onclick = () => { stopTour(); if (isMin) mini(false); stage.classList.contains('out') ? intro() : logout(); };

/* ───────── recorrido automático ───────── */
const cur = $('#cur'); let run = 0, cx = 700, cy = 700;
const stopTour = () => { run++; cur.hidden = true; $('#tour').textContent = 'Ver recorrido'; };
const tour = async () => {
  const me = ++run; $('#tour').textContent = 'Parar'; cur.hidden = false; const ok = () => { if (me !== run) throw 0; }, W8 = async t => { await wait(t); ok(); };
  const to = async (n, fx = .5, fy = .5, t = 520) => { ok(); const r = n.x != null && !n.nodeType ? n : rect(n), x = r.x + (r.w ?? 0) * fx, y = r.y + (r.h ?? 0) * fy; go(cur, [{ translate: `${cx}px ${cy}px` }, { translate: `${x}px ${y}px` }], 0, { ms: t, ease: 'cubic-bezier(.45,.05,.2,1)', fill: 'forwards' }); cx = x; cy = y; await W8(t + 40); };
  const tap = async (q, fx, fy) => { const n = typeof q === 'string' ? $(q) : q; if (!n) return; await to(n, fx, fy); go(cur.firstChild, [{ scale: 1 }, { scale: .82 }, { scale: 1 }], 0, { ms: 200 }); await W8(70); n.click(); };
  const drag = async (n, dx, dy, ms = 800, fy = .4) => { await to(n, .5, fy); const x0 = cx, y0 = cy, ev = (t, x, y) => n.dispatchEvent(new PointerEvent(t, { bubbles: true, pointerId: 77, clientX: x * sc, clientY: y * sc, button: 0 })); ev('pointerdown', x0, y0); const N = Math.round(ms / 16); let raf; for (let i = 1; i <= N; i++) { const k = i / N, q = k < .5 ? 4 * k ** 3 : 1 - (-2 * k + 2) ** 3 / 2; cx = x0 + dx * q; cy = y0 + dy * q; cur.getAnimations().forEach(a => a.cancel()); cur.style.translate = `${cx}px ${cy}px`; ev('pointermove', cx, cy); await new Promise(r => raf = requestAnimationFrame(r)); if (me !== run) { ev('pointerup', cx, cy); ok(); } } await wait(180); ev('pointerup', cx, cy); ok(); };
  try {
    if (!stage.classList.contains('out')) { await logout(); ok(); await W8(1500); } else await W8(300);
    await tap('#enter'); await W8(2300);
    await tap('#tli [data-k=taller] .ck'); await W8(700); await tap('#now'); await W8(1400); await tap('#sheet [data-ok]'); await W8(800);
    await tap('#pl'); await W8(1100); const dt = async (id, h) => { const n = $(`#hL [data-k=${id}]`), a = rect(n), T = rect(TI); await drag(n, T.x + 330 - a.x - a.w / 2, T.y + P0 + (h - 8) * PH + 22 - a.y - a.h * .4, 900); await W8(620); }; await dt('memoria', 11); await dt('seguro', 18.25); await dt('billetes', 17.8); await tap('#pA'); await W8(1900);
    const bk = items.find(x => x.kind === 'bl' && x.d === HOY); if (bk) { TL.scrollTo({ top: 200, behavior: 'smooth' }); await W8(500); await tap($('.ply', tN.get(bk.id))); await W8(1500); await tap('#foco .todo .ck'); await W8(700); if (!S.nt) await tap('.ntb'); await W8(800); await to({ x: rect(stage).w / 2, y: 14 }); NT.classList.add('op'); await W8(1900); NT.classList.remove('op'); await W8(400); await tap('#foco .en'); await W8(1500); }
    await tap('[data-s=cal]'); await W8(1100); await drag(evN.get('comida'), colW('semana'), -HH * 3.5); await W8(900); await tap('#cM [data-v=mes]'); await W8(1200); await tap('#cM [data-v=ano]'); await W8(1500); await tap('#cN'); await W8(1100); const ya = $(`[data-n="${dn(2027, 5, 14)}"]`), yb = $(`[data-n="${dn(2027, 5, 18)}"]`); await drag(ya, rect(yb).x - rect(ya).x, 0, 800); await W8(400); await type($('.pe input'), 'Curso de verano'); await W8(400); $('.pe')?.requestSubmit(); await W8(800); await tap($(`[data-m="12"]>button`, YR)); await W8(1300); await tap('#cH'); await W8(900); await tap('#cM [data-v=semana]'); await W8(1000);
    await tap('#bar'); await W8(700); await type($('#what'), 'Revisar informes mañana a las 17'); await W8(800); await tap('#cmd [data-ok]'); await W8(1500);
    await tap('[data-s=rec]'); await W8(900); await tap('#low .ad'); await W8(500); await type($('.nw input'), 'Compras'); await W8(300); $('.nw')?.requestSubmit(); await W8(1200); await tap('[data-s=rec]'); await W8(700); await tap('#rM [data-v=fecha]'); await W8(1200);
    await tap('[data-s=notas]'); await W8(900); await tap('.nc[data-p=memoria]'); await W8(1300); await tap('#wr'); $('#wr').focus({ preventScroll: true }); await type($('#wr'), '/'); await W8(900); await tap('.slash button:nth-of-type(3)'); await W8(900); await tap('.sub [data-b]'); await W8(900);
    await tap('.nr[data-p=proyectos]'); await W8(1300); await drag($$('#kb .k')[0], 333, 60, 900); await W8(800); await tap('#kM [data-v=tabla]'); await W8(1400);
    await tap('[data-s=hoy]'); await W8(900); quick(); await W8(1300); await type($('#qi'), 'Llamar a Andrea mañana a las 9 @Trabajo !!'); await W8(900); await tap('#qk .ok'); await W8(3200); await tap('#mbi'); await W8(1600); pop(false); await tap('#theme'); await W8(1800); await tap('#theme'); await W8(900);
  } catch (e) { if (e !== 0) console.error(e); } if (me === run) stopTour();
};
$('#tour').onclick = e => { e.stopPropagation(); run && $('#tour').textContent === 'Parar' ? stopTour() : tour(); };
document.addEventListener('pointerdown', e => { if (e.isTrusted && $('#tour').textContent === 'Parar' && e.target.id !== 'tour') stopTour(); }, true);

const start = d => { fit(); if (d?.th) { S.th = d.th; root.style.colorScheme = d.th === 'auto' ? '' : d.th; } intro(); };
const hot = window.claude?.hot; hot?.snapshot?.(() => ({ th: S.th })); hot?.ready ? hot.ready(start) : start(hot?.data);
window.agendia = { S, items: () => items, parse, PR: () => PR, F: () => F0 };
}

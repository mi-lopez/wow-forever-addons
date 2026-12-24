// k = ya lo tiene (nivel 24) | f = futuro (nivel/talento/entrenador) | a = asiste al tanque | m = raton
const S = (n, o = {}) => ({ n, ...o });
const BT = String.fromCharCode(96); // tecla a la izquierda del 1
const rows = [
  ['zone', 'Lo que más pulsas — sin mover la mano'],
  ['E', 'Principal (el que más spameas)', S('Holy Strike', { k: 1 }), S('Heal', { k: 1, m: 1, f: '→ Greater Heal (nv 40)' }), S('Arcane Blast', { k: 1, a: 1 }), S('Searing Pain', { k: 1, a: 1, f: '→ Incinerate (nv 40)' }), S('Wrath', { k: 1, a: 1 })],
  ['R', 'Segundo principal', S('Judgement', { k: 1 }), S('Flash Heal', { k: 1, m: 1 }), S('Arcane Wrath', { k: 1, a: 1 }), S('Shadow Bolt', { k: 1, a: 1 }), S('Starfire', { k: 1, a: 1 })],
  ['Q', 'Instantáneo / DoT / HoT', S('Seal of Fury', { k: 1 }), S('Renew', { k: 1, m: 1 }), S('Fire Blast', { k: 1, a: 1 }), S('Immolate', { k: 1, a: 1 }), S('Moonfire', { k: 1, a: 1 })],
  ['F', '2º DoT / escudo', S('Holy Shield', { f: 'talento' }), S('Power Word: Shield', { k: 1, m: 1 }), S('Arcane Missiles', { k: 1, a: 1 }), S('Conflagrate', { f: 'talento', a: 1 }), S('Insect Swarm', { k: 1, a: 1 })],
  ['S', 'Remate (execute)', S('Hammer of Wrath', { f: 'si existe en Forever' }), S('Shadow Word: Death', { f: 'si existe en Forever', a: 1 }), null, S('Soul Fire', { a: 1, f: 'enemigo < 35%' }), null],
  ['zone', 'Frecuentes — estirando un poco'],
  ['1', 'Interrumpir / aturdir', S('Hammer of Justice', { k: 1 }), S('Smite', { k: 1, a: 1 }), S('Counterspell', { f: 'entrenador', a: 1 }), S('Spell Lock', { f: 'Felhunter', a: 1 }), null],
  ['2', '3º DoT / extra', S('Exorcism', { k: 1 }), S('Mind Blast', { k: 1, a: 1 }), S('Frostbolt', { f: 'entrenador', a: 1 }), S('Bane of Agony', { k: 1, a: 1 }), S('Faerie Fire', { k: 1, a: 1 })],
  ['3', 'AoE a tu alrededor', S('Consecration', { k: 1 }), S('Holy Nova', { f: 'talento' }), S('Arcane Explosion', { k: 1 }), S('Hellfire', { f: 'nv 30' }), null],
  ['4', 'AoE grande / grupal', null, S('Prayer of Healing', { f: 'nv 30' }), S('Blizzard', { k: 1 }), S('Rain of Fire', { k: 1 }), S('Hurricane', { f: 'nv 40' })],
  ['5', 'Cooldown de daño', S('Swift Judgement', { k: 1 }), S('Inner Focus', { f: 'talento' }), S('Arcane Power + trinkets', { f: 'talento' }), null, null],
  ['T', 'Control (CC)', S('Turn Undead', { f: 'entrenador', m: 1 }), S('Psychic Scream', { k: 1 }), S('Polymorph', { k: 1, m: 1 }), S('Fear', { k: 1, m: 1 }), S('Entangling Roots', { k: 1, m: 1 })],
  ['G', 'Quitar maldición / magia', S('Purify', { k: 1, m: 1, f: '→ Cleanse' }), S('Dispel Magic', { k: 1, m: 1 }), S('Remove Lesser Curse', { k: 1, m: 1 }), S('Devour Magic', { f: 'Felhunter' }), S('Remove Curse', { f: 'nv 24', m: 1 })],
  [BT, 'Seguir al main (follow)', null, S('Follow al líder', { k: 1 }), S('Follow al líder', { k: 1 }), S('Follow al líder', { k: 1 }), S('Follow al líder', { k: 1 })],
  ['zone', 'Situacionales — fila de abajo'],
  ['V', 'Debuff / maldición', null, S('Shadow Word: Pain', { k: 1, a: 1 }), null, S('Curse of the Elements', { k: 1, a: 1 }), null],
  ['C', 'Defensa', S("Templar's Bulwark", { k: 1 }), S('Desperate Prayer', { f: 'según raza' }), S('Mana Shield', { f: 'entrenador' }), S('Death Coil', { f: 'nv 42', a: 1 }), S('Barkskin', { f: 'nv 44' })],
  ['X', 'Escape / soltar amenaza', S('Blessing of Protection', { k: 1, m: 1 }), S('Fade', { k: 1 }), S('Frost Nova', { k: 1 }), S('Howl of Terror', { f: 'nv 40' }), S("Nature's Grasp", { k: 1 })],
  ['Z', 'Maná / gran cooldown', S('Lay on Hands', { k: 1 }), null, S('Evocation', { k: 1 }), S('Life Tap', { k: 1 }), S('Innervate', { f: 'nv 40', m: 1 })],
  ['zone', 'Con Shift (meñique)'],
  ['⇧E', 'Buff principal', S('Blessing of Kings', { k: 1, m: 1 }), S('PW: Fortitude', { k: 1, m: 1 }), S('Arcane Intellect', { k: 1, m: 1 }), S('Demon Armor', { k: 1 }), S('Mark of the Wild', { k: 1, m: 1 })],
  ['⇧R', 'Armadura / aura / mascota', S('Righteous Fury', { k: 1 }), S('Inner Fire', { k: 1 }), S('Frost Armor', { k: 1, f: '→ Mage Armor (nv 34)' }), S('Summon Imp', { k: 1 }), S('Thorns', { k: 1, m: 1 })],
  ['⇧F', 'Comida de +5% XP', S('Brilliant Smallfish', { k: 1, f: 'si no hay: comida/bebida' }), S('Brilliant Smallfish', { k: 1 }), S('Brilliant Smallfish', { k: 1 }), S('Brilliant Smallfish', { k: 1 }), S('Brilliant Smallfish', { k: 1 })],
  ['⇧Q', 'Curación de emergencia', S('Healthstone / poción', { k: 1 }), S('Healthstone / poción', { k: 1 }), S('Healthstone / poción', { k: 1 }), S('Healthstone / poción', { k: 1 }), S('Rejuvenation', { k: 1, m: 1 })],
  ['⇧G', '2º dispel', null, S('Cure Disease', { k: 1, m: 1 }), null, null, S('Abolish Poison', { f: 'nv 26', m: 1 })],
  ['⇧S', '2º control', null, S('Shackle Undead', { k: 1, m: 1 }), null, S('Banish', { f: 'nv 28', m: 1 }), S('Hibernate', { k: 1, m: 1 })],
  ['⇧4', '2º AoE', null, null, S('Flamestrike', { k: 1 }), S('Inferno', { f: 'nv 50' }), null],
  ['⇧V', 'Otra maldición / aura', S('Devotion Aura', { k: 1 }), S('Fear Ward', { k: 1, m: 1 }), null, S('Curse of Weakness', { f: 'entrenador', a: 1 }), null],
  ['⇧C', '2ª curación', S('Flash of Light', { k: 1, m: 1 }), S('Lesser Heal', { k: 1, m: 1, f: '→ Penance / PoM' }), null, S('Drain Life', { k: 1, a: 1 }), S('Regrowth', { k: 1, m: 1 })],
  ['⇧X', '2º escape', S('Blessing of Freedom', { k: 1, m: 1 }), null, S('Blink', { k: 1 }), null, null],
  ['⇧Z', 'Resucitar / utilidad', S('Redemption', { k: 1, m: 1 }), S('Resurrection', { k: 1, m: 1 }), null, S('Create Healthstone', { k: 1 }), S('Rebirth / Revive', { k: 1, m: 1 })],
  ['⇧T', 'Racial principal', S('Will of the Forsaken', { k: 1 }), S('Will of the Forsaken', { k: 1 }), S('Will of the Forsaken', { k: 1 }), S('Will of the Forsaken', { k: 1 }), S('War Stomp', { k: 1 })],
  ['⇧1', 'Racial secundario', S('Cannibalize', { k: 1 }), S('Cannibalize', { k: 1 }), S('Cannibalize', { k: 1 }), S('Cannibalize', { k: 1 }), null],
  ['⇧5', 'Cooldown instantáneo', S('Divine Shield', { f: 'nv 34' }), S('Power Infusion', { f: 'talento', m: 1 }), S('PoM + Arcane Wrath', { f: 'talento', a: 1 }), S('Demonic Sacrifice', { k: 1 }), null],
];
const cls = ['Paladín (main)<small>Severian · tanque · solo con /cm binds force</small>', 'Priest<small>Mordain · healer</small>', 'Mago<small>Lucien · arcano</small>', 'Brujo<small>Malachar · fuego</small>', 'Druida<small>Aureon · balance</small>'];
const esc = s => s.replace(/&/g, '&amp;').replace(/</g, '&lt;');
function cell(c) {
  if (!c) return '<td class="empty">—</td>';
  const tags = (c.a ? '<span class="tag a">asiste</span>' : '') + (c.m ? '<span class="tag m">ratón</span>' : '');
  const fut = c.f ? `<span class="fut">${c.k ? '' : '('}${esc(c.f)}${c.k ? '' : ')'}</span>` : '';
  return `<td class="${c.k ? 'k' : 'nk'}"><span class="sp">${esc(c.n)}</span>${tags}${fut}</td>`;
}
let body = '';
for (const r of rows) {
  if (r[0] === 'zone') { body += `<tr class="zone"><td colspan="7">${r[1]}</td></tr>`; continue; }
  body += `<tr><td class="key">${esc(r[0])}</td><td class="fn">${r[1]}</td>${r.slice(2).map(cell).join('')}</tr>`;
}
const html = `<!doctype html><html lang="es"><head><meta charset="utf-8"><title>Mapa de binds</title><style>
@page{size:A4 landscape;margin:7mm}
body{font-family:"Segoe UI",Arial,sans-serif;font-size:8.3pt;color:#111;margin:0}
h1{font-size:14pt;margin:0 0 1mm}
.sub{font-size:8pt;color:#444;margin:0 0 2mm}
table{width:100%;border-collapse:collapse;table-layout:fixed}
th,td{border:0.6pt solid #999;padding:0.9mm 1.3mm;vertical-align:top}
th{background:#222;color:#fff;font-size:9pt;text-align:left}
th small{display:block;font-weight:normal;font-size:6.8pt;color:#ccc}
col.key{width:10mm}col.fn{width:36mm}
td.key{font-weight:800;font-size:12pt;text-align:center;background:#eee}
td.fn{color:#333;font-weight:600}
tr.zone td{background:#d9e6f2;font-weight:700;font-size:7.8pt;padding:0.6mm 1.3mm}
td.k .sp{font-weight:700}
td.nk .sp{color:#888;font-style:italic}
td.empty{color:#bbb;text-align:center}
.fut{display:block;font-size:6.8pt;color:#777}
.tag{display:inline-block;font-size:6.2pt;font-weight:700;border-radius:2px;padding:0 1mm;margin-left:1mm;border:0.5pt solid}
.tag.a{color:#a02020;border-color:#a02020}
.tag.m{color:#1d5fa0;border-color:#1d5fa0}
.foot{margin-top:2mm;font-size:7.4pt;color:#333;columns:2;column-gap:6mm}
.foot p{margin:0 0 1mm}
</style></head><body>
<h1>Mapa de binds — Horda Morthevan</h1>
<p class="sub">Cada tecla significa lo mismo en los 5 personajes. <b>Negrita</b> = ya lo tienes (nivel 24) · <i style="color:#888">gris</i> = llegará (nivel, talento o entrenador) ·
<span class="tag a">asiste</span> lanza al objetivo del tanque · <span class="tag m">ratón</span> lanza sobre lo que tengas bajo el ratón, sin cambiar de objetivo</p>
<table><colgroup><col class="key"><col class="fn"><col><col><col><col><col></colgroup>
<thead><tr><th>Tecla</th><th>Función</th>${cls.map(c => `<th>${c}</th>`).join('')}</tr></thead><tbody>${body}</tbody></table>
<div class="foot">
<p><b>Comandos:</b> /cm binds aplica el mapa (repítelo al aprender hechizos) · /cm binds undo deshace · /cm binds force en el paladín · /cm ui muestra u oculta la interfaz de los alts.</p>
<p><b>Rotaciones:</b> Mago E-E-E y luego R (Arcane Wrath con 3-4 cargas). Druida E (Wrath) y luego R (Starfire), con Eclipse. Brujo Q (Immolate) y luego E/R; F (Conflagrate) cuando lo tengas; S (Soul Fire) para rematar bajo el 35%.</p>
<p><b>Para entrenar:</b> Mago: Frostbolt, Counterspell y Mana Shield. Brujo: Curse of Weakness. Druida: Remove Curse a nivel 24.</p>
<p><b>Follow:</b> pasa el ratón sobre cada ventana (hover del WoW Switcher) y pulsa ${BT}. Se corta al lanzar o moverte: repítelo tras cada pelea.</p>
</div></body></html>`;
require('fs').writeFileSync(__dirname + '/binds.html', html);
console.log('ok');

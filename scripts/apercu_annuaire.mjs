#!/usr/bin/env node
// Aperçu local de la page « Annuaire des partenaires Elsee », sans Apps Script.
//
// Remplace google.script.run par des réponses fixes, lues dans un fichier CSV
// d'agrégats (aucun identifiant de personne) tel que le renvoie :
//   bq query --format=csv --max_rows=200000 "SELECT mesure, groupe, cle, detail,
//     FORMAT_DATE('%F', jour) AS jour, nombre, personnes, nom
//     FROM \`ga4-chemin-form.elsee_funnel.annuaire\`(DATE '…', DATE '…')"
//
// Usage : node scripts/apercu_annuaire.mjs agregats.csv premier-jour dernier-jour sortie.html
// La page s'ouvre sur « 28 jours » ; aujourd'hui = lendemain du dernier jour.
// Toutes les périodes affichent les chiffres du CSV, quelle que soit la période choisie.

import { readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const [csv, premierJour, dernierJour, sortie] = process.argv.slice(2);
if (!sortie) {
  console.error("Usage : node scripts/apercu_annuaire.mjs agregats.csv premier-jour dernier-jour sortie.html");
  process.exit(1);
}
const racine = join(dirname(fileURLToPath(import.meta.url)), "..");
const page = readFileSync(join(racine, "apps-script-annuaire/Page.html"), "utf8");

// Lecture CSV (champs entre guillemets possibles : noms de partenaires avec virgules).
function lireCsv(texte) {
  const lignes = [];
  let ligne = [], champ = "", guillemets = false;
  for (let i = 0; i < texte.length; i++) {
    const c = texte[i];
    if (guillemets) {
      if (c === '"' && texte[i + 1] === '"') { champ += '"'; i++; }
      else if (c === '"') guillemets = false;
      else champ += c;
    } else if (c === '"') guillemets = true;
    else if (c === ",") { ligne.push(champ); champ = ""; }
    else if (c === "\n") { ligne.push(champ); lignes.push(ligne); ligne = []; champ = ""; }
    else if (c !== "\r") champ += c;
  }
  if (champ || ligne.length) { ligne.push(champ); lignes.push(ligne); }
  return lignes;
}

// Même mise en forme que lireAnnuaire : la fonction mettreEnForme_ de Code.gs elle-même.
const mettreEnForme = new Function(readFileSync(join(racine, "apps-script-annuaire/Code.gs"), "utf8") + "; return mettreEnForme_;")();
const lignes = lireCsv(readFileSync(csv, "utf8").trim()).slice(1).map((l) => l.map((v) => (v === "" ? null : v)));
const donnees = Object.assign({ debut: premierJour, fin: dernierJour, calculeLe: new Date().toISOString() }, mettreEnForme(lignes));
const etat = {
  premierJour,
  dernierJour,
  miseAJour: new Date().toISOString(),
  aujourdhui: new Date(Date.parse(dernierJour) + 86400000).toISOString().slice(0, 10),
};

const imitation = `<script>
window.google = { script: { run: (() => {
  const reponses = { lireEtat: () => (${JSON.stringify(etat)}), lireAnnuaire: () => (${JSON.stringify(donnees)}) };
  const appel = (succes, echec) => new Proxy({}, { get: (_, nom) => {
    if (nom === 'withSuccessHandler') return (f) => appel(f, echec);
    if (nom === 'withFailureHandler') return (f) => appel(succes, f);
    return (...args) => setTimeout(() => { try { succes(reponses[nom](...args)); } catch (e) { echec(e); } }, 50);
  } });
  return appel(() => {}, (e) => console.error(e));
})() } };
</script>`;

writeFileSync(sortie, page.replace("<body>", "<body>\n" + imitation));
console.log(`Aperçu écrit : ${sortie}`);

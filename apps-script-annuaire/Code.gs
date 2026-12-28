/**
 * Annuaire des partenaires Elsee : tableau de bord, application web Apps Script.
 *
 * La page (Page.html) demande au serveur l'état des données (lireEtat), puis
 * les chiffres d'une période (lireAnnuaire). Le serveur interroge BigQuery avec
 * le compte du propriétaire du script : la fonction elsee_funnel.annuaire ne
 * renvoie que des totaux, aucun identifiant de personne ne sort de BigQuery.
 * Les résultats sont gardés en cache quelques heures.
 *
 * Règles de calcul : docs/regles_annuaire.md du dépôt data-engineering.
 */

const PROJET = 'ga4-chemin-form';
const LIEU = 'EU';
const FONCTION = '`ga4-chemin-form.elsee_funnel.annuaire`';
const TABLES_EXPORT = '`ga4-chemin-form.analytics_383563328.__TABLES__`';
const DOMAINE_AUTORISE = 'elsee.care';
const FUSEAU = 'Europe/Paris';
const DUREE_CACHE_ETAT = 15 * 60; // secondes
const DUREE_CACHE_ANNUAIRE = 6 * 60 * 60; // le maximum permis par CacheService
const PERIODE_MAX_JOURS = 400;
const VERSION_CALCUL = '9'; // à changer quand la fonction BigQuery change : vide le cache

/** Page d'accueil de l'application web. */
function doGet() {
  try {
    verifierAcces_();
  } catch (e) {
    return HtmlService.createHtmlOutput(
      '<p style="font-family:sans-serif;padding:24px">' + e.message + '</p>'
    ).setTitle('Annuaire des partenaires Elsee');
  }
  return HtmlService.createHtmlOutputFromFile('Page')
    .setTitle('Annuaire des partenaires Elsee')
    .addMetaTag('viewport', 'width=device-width, initial-scale=1');
}

/** État des données : date du jour à Paris, premier et dernier jour de l'export GA4. */
function lireEtat() {
  verifierAcces_();
  return Object.assign({}, etatDonnees_(), { aujourdhui: aujourdhui_() });
}

function etatDonnees_() {
  const cle = 'etat_annuaire';
  let etat = lireCache_(cle);
  if (!etat) {
    const [ligne] = requete_(
      "SELECT\n" +
        "  FORMAT_DATE('%F', PARSE_DATE('%Y%m%d', MIN(SUBSTR(table_id, 8)))),\n" +
        "  FORMAT_DATE('%F', PARSE_DATE('%Y%m%d', MAX(SUBSTR(table_id, 8)))),\n" +
        "  FORMAT_TIMESTAMP('%FT%TZ', TIMESTAMP_MILLIS(MAX(last_modified_time)))\n" +
        'FROM ' + TABLES_EXPORT + '\n' +
        "WHERE REGEXP_CONTAINS(table_id, r'^events_\\d{8}$')"
    );
    etat = {
      premierJour: ligne ? ligne[0] : null,
      dernierJour: ligne ? ligne[1] : null,
      miseAJour: ligne ? ligne[2] : null,
    };
    ecrireCache_(cle, etat, DUREE_CACHE_ETAT);
  }
  return etat;
}

/**
 * Chiffres de l'annuaire du jour debut au jour fin (inclus), au format AAAA-MM-JJ.
 * Voir mettreEnForme_ pour le contenu.
 */
function lireAnnuaire(debut, fin) {
  verifierAcces_();
  verifierPeriode_(debut, fin);
  const etat = etatDonnees_();
  const cle = ['annuaire', debut, fin, etat.miseAJour, VERSION_CALCUL].join('|');
  let resultat = lireCache_(cle);
  if (!resultat) {
    const lignes = requete_(
      "SELECT mesure, groupe, cle, detail, FORMAT_DATE('%F', jour), nombre, personnes, nom\n" +
        'FROM ' + FONCTION + '(@debut, @fin)',
      [parametreDate_('debut', debut), parametreDate_('fin', fin)]
    );
    resultat = Object.assign({ debut: debut, fin: fin, calculeLe: new Date().toISOString() }, mettreEnForme_(lignes));
    ecrireCache_(cle, resultat, DUREE_CACHE_ANNUAIRE);
  }
  return resultat;
}

// Provenances des vues de fiches, dans l'ordre d'affichage (voir la fonction BigQuery).
const PROVENANCES = ['recherche', 'recherche_tags', 'tags', 'liste', 'direct'];

/**
 * Range les comptages de la fonction BigQuery (lignes [mesure, groupe, cle, detail, jour,
 * nombre, personnes, nom]) pour la page :
 * fiches  : [rubrique, chemin, nom, vues, personnes, clics, personnes_clic,
 *            vues par provenance dans l'ordre de PROVENANCES]
 * liens   : [chemin, domaine, clics, personnes_clic]
 * filtres : [paramètre, valeur, utilisations, personnes, utilisations choisies sur la page,
 *            personnes correspondantes]
 * totaux  : [categorie, jour (null = toute la période), vues ou pages, personnes, clics,
 *            personnes_clic] ; categorie = rubrique, « fiches » (toutes),
 *            « annuaire » (personnes venues sur l'annuaire), ou usage de l'annuaire :
 *            « page » (pages vues), « recherche », « tags » (pages vues où la personne a tapé ou
 *            changé une recherche, ajouté un tag),
 *            « defilement » (défilements à 90 % de la page, personnes)
 */
function mettreEnForme_(lignes) {
  const fiches = {};
  const filtres = {};
  const totaux = {};
  const liens = [];
  const conversion = {};
  const ligne = (table, cle, vide) => (table[cle] = table[cle] || vide.slice());
  for (const l of lignes) {
    const [mesure, groupe, cle, detail, jour] = l;
    const nombre = Number(l[5]);
    const personnes = Number(l[6]);
    const clic = mesure === 'clic';
    if (mesure === 'conversion') {
      // personnes venues sur l'annuaire, selon ce qu'elles y ont fait : venues, fiche, clic
      ligne(conversion, groupe, [groupe, 0, 0, 0])[['venus', 'fiche', 'clic'].indexOf(cle) + 1] = personnes;
    } else if (mesure === 'annuaire') {
      // usages de l'annuaire ; sans usage : seules les personnes de toute la période servent
      if (groupe === null && jour !== null) continue;
      ligne(totaux, (groupe || 'annuaire') + '|' + jour, [groupe || 'annuaire', jour, groupe ? nombre : null, personnes, null, null]);
    } else if (cle === null && detail === null) {
      // total des fiches : par rubrique ou en tout, sur la période ou par jour
      const categorie = groupe || 'fiches';
      const t = ligne(totaux, categorie + '|' + jour, [categorie, jour, 0, 0, 0, 0]);
      t[clic ? 4 : 2] = nombre;
      t[clic ? 5 : 3] = personnes;
    } else if (mesure === 'filtre') {
      if (detail === 'arrivee') continue;
      const f = ligne(filtres, groupe + '\t' + cle, [groupe, cle, 0, 0, 0, 0]);
      f[detail === 'page' ? 4 : 2] = nombre;
      f[detail === 'page' ? 5 : 3] = personnes;
    } else if (clic && detail !== null) {
      liens.push([cle, detail, nombre, personnes]);
    } else {
      const f = ligne(fiches, cle, [groupe, cle, null, 0, 0, 0, 0, PROVENANCES.map(() => 0)]);
      if (detail !== null) { f[7][PROVENANCES.indexOf(detail)] = nombre; continue; }
      if (clic) { f[5] = nombre; f[6] = personnes; } else { f[3] = nombre; f[4] = personnes; }
      if (!clic || f[2] === null) f[2] = l[7]; // le nom vient de la vue (à défaut, du chemin)
    }
  }
  return { fiches: Object.values(fiches), liens: liens, filtres: Object.values(filtres), totaux: Object.values(totaux),
    conversion: Object.values(conversion) };
}

/**
 * À lancer depuis l'éditeur (bouton Exécuter) pour vérifier l'installation :
 * accès à BigQuery, données disponibles, calcul de la dernière journée.
 */
function testerInstallation() {
  const etat = lireEtat();
  console.log('Compte : ' + Session.getActiveUser().getEmail());
  console.log('Données disponibles du ' + etat.premierJour + ' au ' + etat.dernierJour + '.');
  const r = lireAnnuaire(etat.dernierJour, etat.dernierJour);
  const total = r.totaux.find((l) => l[0] === 'fiches' && l[1] === null);
  console.log('Le ' + etat.dernierJour + ' : ' + r.fiches.length + ' fiches vues, ' +
    (total ? total[2] : 0) + ' vues, ' + (total ? total[4] : 0) + ' clics vers des sites partenaires, ' +
    r.filtres.length + ' filtres utilisés.');
  console.log('Installation correcte.');
}

// ---------------------------------------------------------------------------

function aujourdhui_() {
  return Utilities.formatDate(new Date(), FUSEAU, 'yyyy-MM-dd');
}

function verifierAcces_() {
  const email = (Session.getActiveUser().getEmail() || '').toLowerCase();
  if (!email.endsWith('@' + DOMAINE_AUTORISE)) {
    throw new Error('Page réservée aux comptes @' + DOMAINE_AUTORISE + '.');
  }
  return email;
}

function verifierPeriode_(debut, fin) {
  const format = /^\d{4}-\d{2}-\d{2}$/;
  if (!format.test(debut) || !format.test(fin)) throw new Error('Dates invalides.');
  const jours = (Date.parse(fin) - Date.parse(debut)) / 86400000;
  if (!(jours >= 0)) throw new Error('La date de début doit précéder la date de fin.');
  if (jours > PERIODE_MAX_JOURS) throw new Error('Période trop longue.');
}

function parametreDate_(nom, valeur) {
  return { name: nom, parameterType: { type: 'DATE' }, parameterValue: { value: valeur } };
}

/** Lance une requête BigQuery et renvoie toutes les lignes (tableaux de valeurs). */
function requete_(sql, parametres) {
  const demande = { query: sql, useLegacySql: false, location: LIEU, timeoutMs: 60000 };
  if (parametres) {
    demande.parameterMode = 'NAMED';
    demande.queryParameters = parametres;
  }
  let reponse = BigQuery.Jobs.query(demande, PROJET);
  const job = reponse.jobReference;
  const options = { location: job.location || LIEU };
  const limite = Date.now() + 4 * 60 * 1000;
  while (!reponse.jobComplete) {
    if (Date.now() > limite) {
      throw new Error('BigQuery met trop de temps à répondre. Réessayez dans quelques minutes.');
    }
    Utilities.sleep(1000);
    reponse = BigQuery.Jobs.getQueryResults(PROJET, job.jobId, options);
  }
  let lignes = reponse.rows || [];
  let jeton = reponse.pageToken;
  while (jeton) {
    const page = BigQuery.Jobs.getQueryResults(
      PROJET, job.jobId, Object.assign({ pageToken: jeton }, options)
    );
    lignes = lignes.concat(page.rows || []);
    jeton = page.pageToken;
  }
  return lignes.map((l) => l.f.map((c) => c.v));
}

// Cache : valeur JSON compressée, découpée en morceaux (100 Ko au plus par clé).

function lireCache_(cle) {
  const cache = CacheService.getScriptCache();
  const nombre = cache.get(cle + ':n');
  if (!nombre) return null;
  const cles = [];
  for (let i = 0; i < Number(nombre); i++) cles.push(cle + ':' + i);
  const morceaux = cache.getAll(cles);
  if (cles.some((c) => !(c in morceaux))) return null;
  const octets = Utilities.base64Decode(cles.map((c) => morceaux[c]).join(''));
  const texte = Utilities.ungzip(Utilities.newBlob(octets, 'application/x-gzip')).getDataAsString();
  return JSON.parse(texte);
}

function ecrireCache_(cle, valeur, duree) {
  const compresse = Utilities.gzip(Utilities.newBlob(JSON.stringify(valeur), 'application/json'));
  const texte = Utilities.base64Encode(compresse.getBytes());
  const TAILLE = 90000;
  const morceaux = {};
  let n = 0;
  for (let i = 0; i < texte.length; i += TAILLE) morceaux[cle + ':' + n++] = texte.slice(i, i + TAILLE);
  morceaux[cle + ':n'] = String(n);
  try {
    CacheService.getScriptCache().putAll(morceaux, duree);
  } catch (e) {
    console.warn('Cache non écrit : ' + e.message);
  }
}

# Journal des décisions

L'état du projet, les questions ouvertes et, en bref, l'historique des
décisions d'Eglantine. Les règles qui en résultent sont toutes décrites dans
[`regles.md`](regles.md), qui fait foi.

Le détail de chaque décision (chiffres, essais, variantes écartées) est dans
l'historique Git : journal complet, brief initial et comptes rendus des étapes
1 et 2 au commit `cdcb229` (avant le tri du 8 octobre).

## État du projet

| Étape | État |
|---|---|
| 0. Informations et accès | Faite (5 – 6 oct.) |
| 1. Découverte des données | Faite et validée (6 oct.) |
| 2. Calcul dans BigQuery | Fait (7 oct.) : fonction `elsee_funnel.agregats`, mise à jour le 8 oct. |
| 3. Page Apps Script | En ligne, publiée par Eglantine ; dernière mise à jour le 8 oct. |
| 4. Alertes | Écrites et testées hors ligne ; installation du déclencheur à confirmer (section 6 de [`deploiement_apps_script.md`](deploiement_apps_script.md)) |
| 5. Documentation | Faite (8 oct.) : [`README`](../README.md), [`regles.md`](regles.md), tri du dépôt |
| Recette | À faire (voir ci-dessous) |
| Annuaire (tableau de bord) | Fonction `elsee_funnel.annuaire` à jour (28 déc. : tableau « Recherche, tags et conversion ») ; `Code.gs` et `Page.html` à recoller dans Apps Script (top 10 global, conversion) |

## Questions ouvertes

- **Annuaire** : recoller `Code.gs` et `Page.html` dans le projet Apps Script et publier une
  nouvelle version ([`deploiement_annuaire.md`](deploiement_annuaire.md)) ; libellés des options
  (`new`, `remote`, `athome`, `network`, `reimbursment_percentage`) à confirmer.

- **Recette** : comparer les arrivées du schéma aux explorations GA4 sur une
  période d'au moins 7 jours couverte par l'export (au plus tôt du 5 au 11
  oct.). Il faut pour cela :
  - l'export des quatre explorations (long form, compléments, offre directe,
    bloc compléments) sur cette période ;
  - leur définition : entonnoir ouvert ou fermé, « suivie directement de » ou
    « suivie de », pages de l'étape « Entrée ».

  L'ancien export (8 sept. – 5 oct.) est antérieur à l'export BigQuery,
  il ne peut pas servir.
- **Réglages GA4**, pour expliquer les écarts à la recette : mode de
  consentement, identité utilisée pour les rapports.
- **Alertes** : le déclencheur `verifierChaqueJour` est-il installé ?
- **À signaler à la personne qui gère GTM** (nous n'y touchons pas) :
  - GA4 perd la personne entre www.elsee.care et app.elsee.care ;
  - l'événement `order_paid` n'est envoyé que sur `/bienvenue-chez-elsee`, pas
    sur `/success`.

## Historique des décisions

Le plus récent en haut.

### 28 décembre 2026

- **Annuaire : clics rapportés aux personnes qui ouvrent une fiche** (demande d'Eglantine). Dans
  le tableau de conversion, « Puis cliquent vers un site partenaire » = parmi les personnes qui
  ont ouvert une fiche depuis l'annuaire, celles qui ont cliqué vers un partenaire. La fonction
  ne compte plus que ces clics (sur 28 jours au 27 déc. : 157 personnes au lieu de 174, 36 % des
  432 qui ouvrent une fiche) ; autres lignes inchangées. Fonction à remplacer avec l'accord
  d'Eglantine.
- **Annuaire : part de chaque comportement** (demande d'Eglantine : les nombres seuls ne
  suffisent pas). Dans le tableau de conversion, la colonne Personnes devient « Part des
  personnes venues » : le pourcentage des personnes venues sur l'annuaire, avec leur nombre.
  Page seulement.
- **Annuaire : chiffres du haut sur une rangée** (demande d'Eglantine). Les trois tuiles
  (défilement, vues des fiches, clics) sont alignées sur une rangée de même largeur et hauteur,
  avec une étiquette Annuaire ou Fiches partenaires ; le « i » est dans la tuile défilement ; le
  nombre de défilements est retiré de la tuile. Le tableau « Recherche, tags et conversion »
  reste un tableau (l'essai en barres est annulé, à la demande d'Eglantine). Page seulement.
- **Annuaire : tuiles recherche et tags retirées** (demande d'Eglantine) : le tableau
  « Recherche, tags et conversion » les remplace. Reste la tuile défilement, dont le
  pourcentage se calcule sur le même total de personnes venues que le tableau (953 au lieu de
  955 sur 28 jours : 2 personnes n'avaient qu'un défilement, sans page vue de l'annuaire).
  Page seulement.
- **Annuaire : tableau « Recherche, tags et conversion »** (demande d'Eglantine). Pour les
  personnes venues sur l'annuaire, rangées selon ce qu'elles y ont fait elles-mêmes (recherche
  seulement, tags seulement, les deux, aucun) : part qui ouvre une fiche depuis l'annuaire et
  part qui clique vers un site partenaire. Calculé dans la même fonction, sans relire l'export :
  12 lignes de plus (mesure « conversion »), toutes les autres inchangées ; même durée (environ
  3 s sur 60 jours). Fonction remplacée avec l'accord d'Eglantine : identique à la requête
  testée (6 000 lignes, 29 oct. – 27 déc.). Reste à recoller `Code.gs` (VERSION_CALCUL 9) et
  `Page.html` dans Apps Script.
- **Annuaire : top 10 global** (demande d'Eglantine). Bouton « Toutes les rubriques », affiché
  d'abord : les 10 fiches les plus vues toutes rubriques confondues, avec la rubrique de chaque
  fiche et la barre de provenance. Page seulement : la fonction BigQuery ne change pas.

### 23 décembre 2026

- **Annuaire : code et explications simplifiés** (demande d'Eglantine : « pas trop compliqué »).
  Les trois textes « i » sont raccourcis. La fonction lit une seule fois la recherche et les tags
  de chaque adresse (page de l'annuaire, ou page d'où vient une fiche), trie chaque visite une
  seule fois, et une seule règle dit ce qui vient de la personne (comparaison avec la page de
  référence : l'annuaire précédent pour une page de l'annuaire, l'arrivée pour une fiche).
  Résultats identiques sur 60 jours, 28 jours et une journée ; calcul 40 % moins coûteux
  (17 s de calcul cumulé au lieu de 28, 10 étapes au lieu de 13, environ 2 s). Fonction
  remplacée avec l'accord d'Eglantine, avec les deux règles « démarche de la personne » (tuiles
  et barres) : identique à la requête testée (3 393 lignes, 25 nov. – 22 déc.). Reste à
  recoller `Code.gs` et `Page.html` dans Apps Script.

- **Annuaire : barres des fiches = démarche de la personne aussi** (demande d'Eglantine :
  « tags ou recherche seulement quand c'est une démarche de l'utilisateur »). La recherche et les
  tags de la page d'où vient la personne ne comptent que s'ils n'étaient pas sur la première
  page de l'annuaire de la visite ; arrivée inconnue : rien ne compte. Sur 60 jours (10 272
  vues, total inchangé) : recherche 2 222 → 1 904, tags 834 → 560, recherche et tags 240 → 180,
  liste 3 644 → 4 296, direct 3 332 inchangé. Fonction à remplacer avec l'accord d'Eglantine.

- **Annuaire : tuiles Recherche et Tags = actions de la personne** (question d'Eglantine : les
  visiteurs arrivés sur une page avec un tag déjà présent ne doivent pas compter). Seules
  comptent une recherche tapée ou changée et un tag ajouté sur l'annuaire, par rapport à la
  page de l'annuaire précédente dans la visite ; la première page de la visite ne compte pas.
  Sur 60 jours : recherche 1 098 → 1 004 personnes, tags 1 091 → 490 (surtout des liens du site
  avec `new=true`, 412 personnes, ou `network=true`, 229). Les fiches, filtres et défilements
  ne changent pas. Barres des fiches inchangées (adresse de la page précédente). Fonction à
  remplacer avec l'accord d'Eglantine, puis `Code.gs` et `Page.html` à recoller.

- **Annuaire : « scroll » = vrai défilement** (question d'Eglantine : « comment tu détermines un
  scroll ? »). Jusqu'ici, la tuile Scroll comptait les personnes ayant vu la liste sans
  recherche ni tag, sans savoir si elles avaient fait défiler. Choix d'Eglantine :
  - tuile : événement `scroll` de GA4 (90 % de la hauteur de la page, seul signal disponible
    sans toucher à GTM) : « Personnes qui font défiler la page jusqu'en bas (scroll à 90 %) »,
    1 140 personnes sur 2 431 (47 %) du 24 oct. au 22 déc. ;
  - barres des fiches : la case jaune devient « Liste sans recherche ni tag » (même calcul),
    car seules 43 % de ces vues suivent un défilement à 90 % ; la couper en deux a été écarté.
  Les autres lignes de la fonction ne changent pas. Fonction remplacée avec l'accord
  d'Eglantine (identique à la requête testée, 6 665 lignes sur le 24 oct. – 22 déc.) ;
  `Code.gs` et `Page.html` à recoller. 4 personnes ont un défilement de l'annuaire sans page
  vue de l'annuaire (onglet ouvert avant l'accord sur les cookies, ou avant le début de
  l'historique) : gardées parmi les personnes venues sur l'annuaire.

- **Annuaire : usage de l'annuaire et provenance des vues de fiches** (demande d'Eglantine :
  savoir si la barre de recherche, les tags et la liste servent). Choix d'Eglantine :
  - recherche et tags sur la même page : catégorie à part, « Recherche + tags » ;
  - champ « Où ? » (`geo…`) : compte comme scroll, comme les onglets de type ;
  - scroll (tuiles) : même définition que pour les fiches (annuaire vu sans recherche ni tag),
    et non l'événement `scroll` de GA4 (bas de page atteint) ;
  - direct : tout ce qui ne vient pas de l'annuaire, en une seule couleur.
  Provenance tirée de la page précédente selon GA4 (`page_referrer`), plus juste que l'ordre
  des pages de la visite quand la fiche s'ouvre dans un nouvel onglet. Vérifié : la barre de
  recherche passe par `q=` (994 recherches GA4 sur 994). Sur 60 jours : 10 044 vues de
  fiches = 2 169 recherche + 232 recherche et tags + 815 tags + 3 566 scroll + 3 262 direct ;
  2 367 personnes sur l'annuaire, dont 1 074 ont cherché, 1 064 utilisé des tags, 2 010
  parcouru la liste. Toutes les lignes déjà renvoyées par la fonction restent identiques.
  Fonction (avec la simplification du 22 déc.) à remplacer avec l'accord d'Eglantine, puis
  `Code.gs` et `Page.html` à recoller. Règles : [`regles_annuaire.md`](regles_annuaire.md).
- **Annuaire : explications repliées et tuile des filtres précisée** (demande d'Eglantine).
  Les longues explications des 10 fiches et des filtres se déplient avec un petit « i ». La
  tuile « Utilisations de filtres (onglets de type et tags) » donne la part de chacun, pour la
  distinguer de la tuile « Personnes qui utilisent les tags » (différence expliquée sous le
  « i » des filtres).
- **Annuaire : tuile « Utilisations de filtres » retirée** (demande d'Eglantine). La fonction
  ne calcule plus les totaux de filtres (en tout, par paramètre, par jour), devenus inutiles ;
  le détail par valeur ne change pas.
- **Annuaire : fonction BigQuery remplacée** avec l'accord d'Eglantine (simplification,
  usage de l'annuaire, provenance des vues, sans totaux de filtres). Résultats identiques à la
  requête testée sur 60 jours (6 470 lignes) et 28 jours (3 474 lignes). Reste : recoller
  `Code.gs` et `Page.html` dans le projet Apps Script et publier une nouvelle version.

### 22 décembre 2026

- **Annuaire : fonction BigQuery simplifiée** (question d'Eglantine : « le code le plus
  simple ? »). La fonction remettait ses comptages dans l'ancien format (vues et clics sur une
  même ligne), avec un bloc de mise en forme, trois exclusions et un second regroupement ; elle
  calculait aussi des totaux par rubrique et par jour que la page n'affiche pas. Elle renvoie
  maintenant les comptages tels quels (colonnes mesure, groupe, cle, detail, jour, nombre,
  personnes, nom) et `Code.gs` les range pour la page (`mettreEnForme_`, reprise telle quelle
  par l'aperçu local). 109 lignes au lieu de 140, même rapidité (2 s sur 60 jours). La page
  reçoit exactement les mêmes données sur 60 jours, 28 jours et une journée, et rien pour une
  période sans données. Fonction à remplacer avec l'accord d'Eglantine, et `Code.gs` à recoller
  juste après (format des colonnes changé).

### 21 décembre 2026

- **Annuaire : filtres du panneau de droite** (demande d'Eglantine : le but est de savoir si
  ces filtres sont utilisés). Ajout de `jobs` (« Vous cherchez un.e … »), `prestations` et des
  options. Le contenu du bloc « Options » n'est pas visible sans navigateur connecté : les
  paramètres retenus sont ceux trouvés dans les adresses de l'annuaire (`new`, `remote`,
  `athome`, `network`, `reimbursment_percentage`), affichés sous leur nom en attendant leurs
  libellés. Nouvelle colonne « dont choisies sur la page » : sur 60 jours, 82 % des
  utilisations de `network` et 70 % de `new` viennent d'une adresse qui contenait déjà
  l'option en arrivant sur l'annuaire, contre 13 % pour `jobs` et 24 % pour les spécialités.
  Les fiches, clics et totaux ne changent pas. Fonction BigQuery remplacée avec l'accord
  d'Eglantine (résultats identiques à la requête testée sur 60 jours, 3 103 lignes) ;
  `Code.gs` et `Page.html` à recoller dans le projet Apps Script de l'annuaire. Libellés
  des options à confirmer.

- **Tableau de bord de l'annuaire des partenaires** (demande d'Eglantine) : page web à jour
  comme celle du tunnel, avec les 10 fiches les plus vues, l'utilisation des filtres et une
  recherche par partenaire (vues de la fiche, clics vers des liens externes). Choix
  d'Eglantine :
  - **top 10 par rubrique** de fiche, d'après l'adresse (praticiens, marques, programmes,
    annuaire du sport, salles de sport), au choix sur la page. Les 8 types de l'annuaire ne
    sont pas dans GA4 (il faudrait lire le type de chaque partenaire dans Algolia) : Eglantine
    garde les 5 rubriques ;
  - **filtres `type=` et `specialities=`, valeur par valeur** (puis `jobs`, `prestations` et
    les options, voir plus haut) : l'onglet Marques compte pour ses quatre catégories ;
  - **une utilisation = une valeur ajoutée** aux filtres par rapport à la page de
    l'annuaire vue juste avant dans la visite (pas chaque page vue avec le filtre), avec le
    nombre de personnes. Précision d'Eglantine : `type=Compléments` puis
    `type=Compléments,Soins` = une utilisation de chacun, pas deux de Compléments. (Une
    variante qui recomptait toutes les valeurs à chaque changement a été essayée puis
    abandonnée après cette précision.) ;
  - **nouvelle page Apps Script**, séparée de celle du tunnel.

  - **`type=` : seulement les 8 types de l'annuaire** ; « Applications et programme »
    (1 utilisation, adresse avec une faute) est supprimé à la demande d'Eglantine.

  - **Fonction BigQuery `elsee_funnel.annuaire` créée** avec l'accord d'Eglantine ; résultats
    identiques, ligne à ligne, à la requête testée (23 nov. – 20 déc., 1 480 lignes).

  - **Calcul allégé** (question d'Eglantine) : la première version relisait l'export GA4
    9 fois (44 étapes, 40 s de calcul cumulé pour 2,5 s d'attente sur 60 jours), car BigQuery
    recalcule un bloc `WITH` à chaque lecture. La nouvelle version lit l'export une fois, le
    réduit tout de suite aux pages de l'annuaire et des fiches, et fait tous les comptages en un
    seul `GROUP BY` : 8 étapes, 7 s de calcul cumulé, environ 2 s d'attente sur 60 jours et
    1,3 s sur 28 jours. Résultats identiques ligne à ligne sur cinq périodes (28 j, 60 j, 7 j,
    1 jour, période sans données). Fonction BigQuery remplacée avec l'accord d'Eglantine :
    mêmes résultats que l'ancienne version sur 28 et 60 jours (inutile de vider le cache de la
    page).

  Données : clics externes = événement GA4 `click` avec `outbound = true` (mesure
  améliorée, déjà active) ; noms des partenaires tirés du titre des pages. Fonction de table
  `elsee_funnel.annuaire` écrite et testée en simple requête (lecture seule) : 7 s et 200 Mo
  lus sur 60 jours. Règles : [`regles_annuaire.md`](regles_annuaire.md). Le 23 nov. – 20
  déc. : 3 719 vues de fiches (1 166 personnes), 761 clics externes (317 personnes), 3 648
  utilisations de filtres (786 personnes).

### 8 octobre 2026

- **Calcul accéléré** (demande d'Eglantine : plus rapide, sans perte de
  qualité ni approximation) : de 20 – 40 s à environ 4 s. Aucune règle ne
  change : les blocs intermédiaires du calcul ne sont plus lus qu'une fois
  (BigQuery les recalculait à chaque lecture : 1 518 étapes d'exécution, 121
  maintenant). Résultats identiques, ligne à ligne, à ceux de la fonction en
  place sur cinq périodes (5 – 7 oct., 5 oct., 6 oct., 7 – 12 oct., une période
  sans données) ; contrôle de cohérence sans écart négatif. Fonction BigQuery
  remplacée avec l'accord d'Eglantine (3 s sur les 5 – 7 oct., mêmes
  résultats).
- **Textes de la page allégés** (même demande) : bulles des 4 pages de
  `/obtenir-mon-offre` réduites à « page N sur 4 » ; texte des pages sans
  parcours connu remis à jour ; messages « indisponible » prévus pour une
  ancienne fonction BigQuery retirés. `Page.html` publiée par Eglantine.
- **Les 4 pages de `/obtenir-mon-offre`** (demande d'Eglantine, développée sur
  la branche `etapes-obtenir-mon-offre`, fusionnée dans `main` puis supprimée) :
  - le formulaire, à adresse unique, est suivi par l'événement GA4
    `step_form` (balise GTM d'Eglantine : envoyé à chaque nouvelle page
    affichée, avec `form_derniere_page`) ;
  - il est dessiné en 4 étapes au-dessus de `/signup` : page 1 (arrivées
    d'après les pages vues), pages 2 à 4 (d'après l'événement) ;
  - page 4 → `/signup` non mesurable, sans taux d'abandon sur la page 4 : une
    partie des personnes de la page 4 est passée sur `/signup` (remarque
    d'Eglantine).

  Précision d'Eglantine : atteindre une page, c'est avoir vu toutes celles
  d'avant. Les personnes arrivées à la page 2 sans que GA4 ait vu leur page 1
  (12, sans doute des cookies acceptés en cours de formulaire) comptent donc
  aussi à la page 1 et dans le passage page 1 → page 2.

  Les 5 – 7 oct. : page 1 134 (abandon 48 %), page 2 67 (abandon 7 %), page 3
  62 (0 %), page 4 62. Le reste du calcul est identique ; contrôle de cohérence sans
  écart négatif sur les 61 étapes. Fonction BigQuery remplacée avec l'accord
  d'Eglantine (résultats identiques au test). `Page.html` publiée par
  Eglantine ; remplacement de `Graphe.gs` à confirmer.
- **Encadré « Clients »** à côté du nombre de leads : personnes arrivées sur
  « paiement ok » sur la période, tous chemins (somme des cases de fin ;
  identique au nombre de personnes distinctes sur les 5 – 7 oct. : 7, 3 et 4).
  Calculé dans la page : la fonction BigQuery ne change pas. Bulle d'aide par
  chemin, courbe par jour, repris dans l'export PNG. Publié par Eglantine.
- **Tri du dépôt** (demande d'Eglantine) :
  - règles regroupées dans [`regles.md`](regles.md) ;
  - README complet ;
  - journal résumé ;
  - supprimés car dépassés : brief initial, comptes rendus des étapes 1 et 2,
    requêtes de découverte et résultats du 5 oct., PDF de référence (schéma du
    6 oct., explorations GA4 du 8 sept. – 5 oct.).
- **Carte cadeau** : une branche `/pricing/cartecadeau` → `/mon-panier` →
  paiement ok après chaque `/mon-offre` (offre directe, long form, MAIL),
  plutôt qu'une branche commune. Pas d'entrée www.elsee.care/carte-cadeau. La
  règle du détour par la carte cadeau est gardée sur les trois branches.
- **Retours** : une personne qui revient (e-mail, plus tard) sur `/mon-offre`
  et les pages suivantes ne compte que dans le chemin MAIL, plus dans son
  ancien chemin. But : distinguer les personnes qui arrivent après avoir
  répondu au formulaire. Exception : le paiement en revenant de Stripe garde
  son chemin. Cela remplace la règle du 7 oct.
- **Paiement ok** remplace `/bienvenue-chez-elsee` en fin de chaque chemin :
  `/bienvenue-chez-elsee` ou `/success`, juste après `/mon-panier` ou en
  revenant de Stripe. Ventes réelles données par Eglantine : 6, 4 et 3 les 5,
  6 et 7 oct. Cette règle, la plus proche, donne 7, 3 et 4.
- **Tableau « Pages vues par personne »** : seulement les personnes qui
  commencent le formulaire par `/signup`, `/social_signup` ou `/signup-corpo` ;
  sans les entrées de www.elsee.care (GA4 y perd la plupart des personnes).
  Créé le même jour, avec la colonne « dont ont vu leur offre ».
- **Chemin MAIL** : `/mon-bilan-elsee` → `/mon-offre` → `/mon-panier` → paiement
  ok, avec des flèches d'entrée pour les personnes arrivées directement. Il
  remplace la liste des pages « sans parcours connu ». Flèche www → app en
  pointillés. Pas de flèche `/obtenir-mon-offre` → `/mon-bilan-elsee` (ce lien
  n'existe pas).
- **Nombre leads** : trois moments de recueil des coordonnées ; la pop-up avant
  `bilan` est obligatoire ; l'offre directe n'est pas comptée ; un lead au plus
  par personne ; une personne revenue en cours de formulaire n'est pas
  comptée.
- **Premier essai de la page** : « Hier » sans données d'hier, périodes vides,
  période libre corrigés ; message d'arrivée des données « dans le courant du
  lendemain ».

### 7 octobre 2026

- **Alertes** : à hello@elsee.care, seulement en cas de gros problème (export
  arrêté depuis plus de 2 jours, calcul en échec, tunnel à zéro), vérification
  entre 15 h et 16 h, rappel tous les 3 jours.
- **Affichage des taux** : tous les taux d'abandon dans les étapes, jamais sur
  les flèches. La répartition en % des sorties fait toujours 100 %.
- **Page Apps Script** :
  - propriétaire et exécution : hello@elsee.care ;
  - accès : comptes @elsee.care ;
  - mise en ligne par Eglantine, par copier-coller.

  L'étape 2 est validée.
- **BigQuery** : dataset `elsee_funnel` (EU) et fonction de table
  `agregats(date_debut, date_fin)` créés. Ils remplacent les vues et la
  requête programmée prévues, impossibles ou inutiles en bac à sable.
- Rattachement des personnes qui reviennent à leur ancien parcours, sur 60
  jours (remplacé le 8 oct. par le chemin MAIL).

### 6 octobre 2026

- **Correspondance schéma ↔ données validée** :
  - seuls app.elsee.care et www.elsee.care comptent ;
  - raccourci NON de `depenses_complements` vers `sante_mentale_seances` ;
  - `en_savoir_plus_sur_vous` n'est montrée qu'aux personnes sans coordonnées ;
  - entrées vers `/signup` (et `/social_signup` vers `depenses_complements`) ;
  - seuls les raccourcis du schéma sont dessinés ;
  - pages hors schéma ignorées ;
  - aucun chiffre sur les flèches www → app.
- **Carte cadeau** : un aller-retour vers `/pricing/cartecadeau` avant
  `/mon-panier` compte comme un passage direct.
- **Affichage** : page web Apps Script plutôt qu'un module Odoo.
- **Bac à sable BigQuery gardé** : pas de DML ni de requête programmée,
  expiration à 60 jours.
- **Page** :
  - période éditable ;
  - libellé du seuil compléments retiré ;
  - les arrivées sans page précédente ne sont pas affichées (remplacé le 8 oct.
    par le chemin MAIL).
- **Branche Git principale** : `main`. Chaque session y fusionne son travail.

### 5 octobre 2026

- **Étape 0** : liste des informations et accès manquants (accès BigQuery,
  fichier de référence, choix d'affichage).

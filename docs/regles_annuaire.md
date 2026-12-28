# Annuaire des partenaires : règles de calcul et d'affichage

Tableau de bord « Annuaire des partenaires Elsee » : page Apps Script
([`apps-script-annuaire/`](../apps-script-annuaire/)) qui lit la fonction BigQuery
`elsee_funnel.annuaire(date_debut, date_fin)`
([`sql/annuaire/creer_fonction.sql`](../sql/annuaire/creer_fonction.sql)). Choix validés par
Eglantine le 21 décembre 2026 (voir [`decisions.md`](decisions.md)).

## 1. Les données

- **Source** : l'export quotidien GA4 → BigQuery (`analytics_383563328`), lecture seule.
  Bac à sable : **60 jours d'historique au plus** (le 21 déc. 2026 : du 22 oct. au 20 déc.).
- **Pages** : seules celles de `elsee.care` / `www.elsee.care` comptent. Chemin sans
  paramètres, en minuscules, sans « / » final.
- **Personnes** : identifiant GA4 (`user_pseudo_id`, un navigateur sur un appareil),
  distinctes sur la période. Les personnes qui refusent les cookies ne sont pas vues.
- **Confidentialité** : la fonction ne renvoie que des totaux.

## 2. Fiches partenaires

- **Fiche** : une page `/praticiens/…`, `/marques/…`, `/programme/…`, `/annuaire-du-sport/…`
  ou `/salles-de-sport/…`. La **rubrique** est le premier segment du chemin (Praticiens,
  Marques, Programmes, Annuaire du sport, Salles de sport).
- **Vues** : pages vues (`page_view`) de la fiche, toutes provenances confondues (annuaire,
  moteurs de recherche, e-mails, accès direct…). Une même personne peut faire plusieurs vues.
- **Nom du partenaire** : tiré du titre de la page vue en dernier sur la période, sans le
  texte commun à la rubrique (« | remboursé.e avec elsee… », « Elsee rembourse … (minimum
  50 %) »…) ; à défaut, le dernier segment du chemin.
- **Les 10 fiches les plus vues** : un classement de toutes les fiches (« Toutes les
  rubriques », affiché d'abord) et un par rubrique, par nombre de vues (à égalité : par
  personnes).

- **Provenance d'une vue** (validée par Eglantine le 23 décembre 2026) : d'après la page
  d'où vient la personne, telle que GA4 l'enregistre (`page_referrer`). C'est la page où le
  lien a été cliqué, même si la fiche s'ouvre dans un nouvel onglet ; l'ordre des pages de la
  visite, lui, se trompe dans ce cas (environ 4 vues sur 10 venues de l'annuaire).
- **Recherche et tags = démarche de la personne** (choix d'Eglantine, 23 déc.) : la recherche
  et les tags de la page d'où vient la personne ne comptent que s'ils n'étaient pas sur la
  première page de l'annuaire de la visite (l'arrivée). Une recherche comptée : présente et
  différente de celle de l'arrivée. Un tag compté : une valeur de tag absente de l'arrivée.
  Sans page de l'annuaire plus tôt dans la visite (onglet resté ouvert plus de 30 minutes…),
  l'arrivée est inconnue et rien ne compte : 441 vues sur 6 940 venues de l'annuaire en
  60 jours, dont 219 avec une recherche ou un tag dans l'adresse, rangées en Liste.

  | Provenance | Page précédente |
  |---|---|
  | Recherche | l'annuaire, avec un texte de recherche (`q=`) mis par la personne |
  | Tags | l'annuaire, avec au moins un tag ajouté par la personne : `specialities`, `jobs`, `prestations`, `new`, `remote`, `athome`, `network`, `reimbursment_percentage` |
  | Recherche + tags | l'annuaire, avec les deux |
  | Liste sans recherche ni tag | l'annuaire, sans recherche ni tag mis par la personne, avec ou sans onglet de type (`type=`), champ « Où ? » (`geo…`) ou filtres déjà là en arrivant. On ne sait pas si la personne a fait défiler la page avant de cliquer : sur 60 jours, 43 % de ces vues viennent d'une personne qui avait fait défiler l'annuaire jusqu'à 90 % plus tôt dans la visite. D'où le nom « Liste » et non « Scroll » (choix d'Eglantine, 23 déc.). |
  | Direct | une autre page, ou aucune : Google, e-mail, autre page du site, réseaux sociaux, adresse tapée… |

## 3. Clics vers des liens externes

- Événement GA4 `click` avec `outbound = true` (mesure améliorée de GA4 : clic sur un lien
  vers un autre domaine qu'Elsee), envoyé depuis la page d'une fiche.
- Tous les liens externes comptent : site du partenaire, prise de rendez-vous (Doctolib,
  Calendly…), réseaux sociaux, liens d'affiliation.
- **Clics** : nombre de clics ; **personnes ayant cliqué** : personnes distinctes.
- Le détail par site (domaine du lien, sans « www. ») s'affiche dans la recherche.

## 4. Filtres de l'annuaire

But : savoir si les filtres de l'annuaire, en particulier ceux du panneau de droite, sont
utilisés.

- Page `/lannuaire-des-partenaires-elsee` ; filtres lus dans l'adresse, regroupés comme sur la
  page :

  | Bloc | Paramètres de l'adresse |
  |---|---|
  | Type (onglets) | `type` |
  | Spécialités | `specialities` |
  | Vous cherchez un.e … | `jobs` |
  | Prestations | `prestations` |
  | Options | `new`, `remote`, `athome`, `network`, `reimbursment_percentage` |

  Les options sont affichées sous le nom de leur paramètre (`new`, `reimbursment_percentage=80`…),
  en attendant leurs libellés sur le site. La recherche libre (`q`) et le lieu (`geo`) ne sont pas
  comptés.
- **Valeurs** : décodées (`%C3%A9` → é, `+` → espace) et séparées aux virgules ; chaque
  valeur compte à part, telle que le site l'envoie (« Diététicien(ne) » et « Diététicien.ne »
  font deux lignes). L'onglet Marques (quatre catégories à la fois) compte donc une
  utilisation pour Compléments alimentaires, Cosmétiques, Soins & protections et Matériel &
  santé connectée. L'ancienne valeur `type=Marques` vaut ces quatre catégories.
- **Utilisation** : une valeur présente sur une page vue de l'annuaire et absente de la page
  de l'annuaire vue juste avant dans la même visite (session GA4) : **seules les valeurs
  ajoutées comptent**. Exemples :
  - `type=Compléments alimentaires`, puis `type=Compléments alimentaires,Soins & protections` :
    une utilisation de Compléments alimentaires et une de Soins & protections ;
  - type Thérapeutes actif, ajout de la spécialité Endométriose : une utilisation
    d'Endométriose (Thérapeutes a déjà compté) ;
  - recherche tapée, page suivante, retour depuis une fiche sans changer les filtres : rien ;
  - filtre retiré puis remis : il compte à nouveau.

- **Dont choisies sur la page** : utilisations faites sur l'annuaire même (onglets, panneau de
  droite), c'est-à-dire après une première page de l'annuaire dans la visite. Les filtres déjà
  présents dans l'adresse de la première page de l'annuaire de la visite (lien d'un menu, d'un
  e-mail, d'une autre page, d'une autre application) comptent dans les utilisations, mais pas
  dans cette colonne. C'est elle qui dit si le panneau est utilisé.
- **Personnes** : personnes distinctes ayant utilisé la valeur sur la période.
- **Type** : seules les 8 valeurs de l'annuaire comptent (Thérapeutes, Compléments
  alimentaires, Cosmétiques, Soins & protections, Matériel & santé connectée, Applications et
  programmes, Sports, Salons esthétiques / Centres bien-être). Une autre valeur (adresse avec
  une faute, comme « Applications et programme ») est ignorée. Les spécialités sont
  affichées telles que le site les envoie.

## 5. Usage de l'annuaire

- Chaque page vue de l'annuaire (`/lannuaire-des-partenaires-elsee`, filtres compris) est
  classée selon son adresse, avec les mêmes définitions que la provenance des vues : recherche
  (`q=`), tags, ou liste (ni l'un ni l'autre). Une page avec recherche et tags compte pour
  les deux.
- **Personnes qui font une recherche / utilisent les tags** (règle du 23 déc., demande
  d'Eglantine) : seul compte ce que la personne fait elle-même sur l'annuaire. Recherche : une
  page de l'annuaire dont le texte de recherche (`q=`) est apparu ou a changé par rapport à la
  page de l'annuaire vue juste avant dans la visite. Tags : une page où au moins un tag
  (`specialities`, `jobs`, `prestations`, options) a été ajouté par rapport à cette page
  précédente. La première page de l'annuaire de la visite ne compte jamais : sa recherche ou
  ses tags étaient déjà dans l'adresse en arrivant (menu, e-mail, autre page). Sur 60 jours
  (24 oct. – 22 déc.), cela retire 94 personnes de la recherche (1 098 → 1 004) et 601 des tags
  (1 091 → 490), surtout des arrivées par des liens du site avec `new=true` (412 personnes) ou
  `network=true` (229).
- **Modifications de la recherche / ajouts de tags** : nombre de pages vues de l'annuaire où
  la recherche a changé (la barre met l'adresse à jour pendant la frappe : ce n'est pas un
  nombre de recherches terminées) / où au moins un tag a été ajouté.
- **Personnes qui font défiler la page jusqu'en bas (scroll à 90 %)** : personnes distinctes
  ayant au moins un événement `scroll` sur l'annuaire. GA4 (mesure améliorée) l'envoie quand
  la personne atteint 90 % de la hauteur de la page, une fois par page. C'est le seul signal de
  défilement disponible : un défilement plus court (« un peu ») n'est pas mesuré, il faudrait
  pour cela un déclencheur de profondeur de défilement dans GTM, auquel nous ne touchons pas.
  La hauteur de la page dépend du nombre de résultats affichés : 90 % est atteint plus vite
  sur une liste filtrée courte.
- Une personne peut faire les trois : les pourcentages ne s'additionnent pas.
- La provenance des vues de fiches (barres) suit la même idée : voir 2.
- **Personnes venues sur l'annuaire** : personnes distinctes ayant vu au moins une page de
  l'annuaire, ou ayant un défilement enregistré dessus (4 personnes sur 60 jours n'ont que le
  défilement : cookies acceptés en cours de page).
- La barre de recherche met l'adresse à jour pendant la frappe : les « pages vues avec une
  recherche » comptent ces mises à jour, pas des recherches terminées. Seules les personnes
  sont à lire comme un nombre de chercheurs.
- Une recherche présente dans un lien (quelques e-mails) compte comme une recherche : une
  quinzaine de personnes sur 60 jours.

### Recherche, tags et conversion

Chaque personne venue sur l'annuaire (une page vue au moins) est rangée dans **une seule**
ligne, selon ce qu'elle y a fait elle-même sur toute la période (même règle que les tuiles) :
recherche seulement, tags seulement, recherche et tags, ni recherche ni tag. Pour chaque
ligne : la part des personnes qui ont ouvert une fiche depuis l'annuaire (toute provenance
sauf Direct), puis, **parmi elles**, la part qui a cliqué vers un site partenaire depuis une
fiche (28 déc., à la demande d'Eglantine ; avant : part de toutes les personnes venues, clics
de personnes arrivées directement sur une fiche compris). La fiche ou le clic peuvent
venir avant ou après la recherche, dans la période.

Ce tableau montre ce qui va avec la recherche ou les tags, pas ce qu'ils provoquent : une
personne qui cherche sait souvent déjà ce qu'elle veut.

Sur 60 jours (29 oct. – 27 déc.), 2 330 personnes : recherche seulement 639 (67 % ouvrent une
fiche, 29 % cliquent), tags seulement 143 (64 %, 31 %), recherche et tags 314 (79 %, 49 %), ni
recherche ni tag 1 234 (38 %, 11 %).

## 6. La page

- **Accès** : comptes @elsee.care seulement ; la page interroge BigQuery avec le compte
  propriétaire du script (hello@elsee.care).
- **Périodes** : hier, 7 jours, 28 jours (par défaut), mois en cours, mois précédent, période
  libre, ramenées aux jours disponibles. Mêmes règles que la page du tunnel.
- **Tuiles** : trois chiffres clés sur une même rangée, à hauteur égale (une colonne sur
  téléphone), chacun avec une étiquette (Annuaire, Fiches partenaires) : personnes qui font défiler la page jusqu'en bas (avec leur part
  des personnes venues sur l'annuaire, le même total que le tableau de conversion) ; les tuiles
  recherche et tags sont retirées (28 déc., à la demande d'Eglantine : le tableau « Recherche,
  tags et conversion » les remplace) ; puis vues des
  fiches, clics vers les sites partenaires (avec la part des personnes venues sur une fiche
  qui ont cliqué). Courbe jour par jour au survol. Pas de tuile « utilisations de filtres »
  (retirée le 23 déc. à la demande d'Eglantine) : les utilisations se lisent valeur par valeur
  dans la partie Filtres.
- **Recherche, tags et conversion** : sous les tuiles, le tableau décrit en 5., avec la ligne
  « Toutes » (somme des quatre). Pour chaque ligne, la part des personnes venues sur l'annuaire
  (et leur nombre), puis les deux taux.
- **Tags (tableau de conversion) et utilisations de filtres, la différence** : le tableau compte
  des personnes, sans les onglets de type, et seulement les tags qu'elles ont ajoutés ; la
  partie Filtres compte chaque valeur ajoutée (voir 4.), onglets de type compris.
- **Tuiles et tableau de conversion** : les tuiles Vues et Clics comptent toutes les personnes,
  passées par l'annuaire ou non ; le tableau, seulement celles venues sur l'annuaire (sur 28
  jours au 27 déc. : 283 personnes cliquent, dont 174 venues sur l'annuaire).
- **Explications** : celles des tuiles, de la conversion, des 10 fiches les plus vues et des filtres sont repliées derrière
  un petit « i » à côté du titre ; un clic les déplie.
- **Provenance des vues** : barre en couleurs pour toute la rubrique choisie, pour chacune des
  10 fiches les plus vues (longueur = vues) et pour chaque résultat de la recherche (toute la
  largeur = vues de la fiche, détail chiffré en cliquant sur la ligne). Chiffres au survol.
  Couleurs : Recherche bleu, Recherche + tags orange, Tags vert d'eau, Liste sans recherche ni tag jaune, Direct
  gris (couleurs vérifiées pour les daltoniens, dans cet ordre).
- **Recherche** : sur le nom et le chemin de la fiche, sans tenir compte des accents ni des
  majuscules ; tous les mots tapés doivent s'y trouver. 30 résultats au plus, les plus vus
  d'abord. Une fiche sans vue ni clic sur la période n'apparaît pas.
- **Cache** : résultats gardés 6 heures, vidés à l'arrivée d'une nouvelle journée GA4. Un
  calcul prend environ 2 secondes (60 jours).

## 7. Limites connues

- 60 jours d'historique au plus (bac à sable BigQuery).
- Consentement : sans cookies acceptés, ni les vues ni les clics ne sont vus.
- Provenance : si le navigateur n'envoie pas la page précédente, ce qui est rare entre deux
  pages d'Elsee, la vue compte comme « Direct ».
- Un clic sur un lien qui ouvre le même onglet peut parfois ne pas être envoyé par GA4 avant le
  changement de page : les clics sont plutôt sous-estimés.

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
- **Les 10 fiches les plus vues** : un classement par rubrique, par nombre de vues (à
  égalité : par personnes).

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

## 5. La page

- **Accès** : comptes @elsee.care seulement ; la page interroge BigQuery avec le compte
  propriétaire du script (hello@elsee.care).
- **Périodes** : hier, 7 jours, 28 jours (par défaut), mois en cours, mois précédent, période
  libre, ramenées aux jours disponibles. Mêmes règles que la page du tunnel.
- **Tuiles** : vues des fiches, clics vers les sites partenaires (avec la part des personnes
  venues sur une fiche qui ont cliqué), utilisations de filtres ; courbe jour par jour au
  survol.
- **Recherche** : sur le nom et le chemin de la fiche, sans tenir compte des accents ni des
  majuscules ; tous les mots tapés doivent s'y trouver. 30 résultats au plus, les plus vus
  d'abord. Une fiche sans vue ni clic sur la période n'apparaît pas.
- **Cache** : résultats gardés 6 heures, vidés à l'arrivée d'une nouvelle journée GA4. Un
  calcul prend environ 2 secondes (60 jours).

## 6. Limites connues

- 60 jours d'historique au plus (bac à sable BigQuery).
- Consentement : sans cookies acceptés, ni les vues ni les clics ne sont vus.
- Un clic sur un lien qui ouvre le même onglet peut parfois ne pas être envoyé par GA4 avant le
  changement de page : les clics sont plutôt sous-estimés.

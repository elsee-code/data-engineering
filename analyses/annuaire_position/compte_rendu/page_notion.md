<callout icon="💡" color="blue_bg">
**En bref** (GA4, 22 oct. → 20 déc. 2026, 60 jours ; ordre de l'annuaire rejoué dans Algolia)

- **Les premières cartes captent l'essentiel des clics.** Sur la page annuaire sans onglet, les 12 premières fiches reçoivent 44 % des visiteurs venus de cette page, les 48 premières 76 %.
- **L'écart vient bien de la position**, pas seulement de l'attrait des partenaires mis en avant. En positions 1–12, une fiche reçoit 6,5 visiteurs venus de l'annuaire par mois, contre 0,14 en positions 49–96 (÷ 47). Leurs visites venues d'ailleurs sont pourtant comparables : 2,3 contre 4,2.
- **Le bouton « Voir plus » (48ᵉ carte) est une falaise** : au-delà, une fiche ne reçoit quasiment plus de visites de l'annuaire, quelle que soit sa position exacte.
- **Dans les petits onglets** (Cosmétiques, Soins & protections, Salons : ≤ 31 partenaires, tout tient dans les 48 premières cartes), **l'ordre ne change pas grand-chose**.
- **Le gain du mois « nouveau partenaire » est surtout un effet nouveauté**, pas un effet de position : les visites hors annuaire chutent autant que celles venues de l'annuaire quand le partenaire redescend.
</callout>

## Ce qu'on a mesuré

- **L'annuaire** est une seule page, `/lannuaire-des-partenaires-elsee`, avec des onglets (`?type=…`). Sans texte tapé, l'ordre est fixe : tri par `ranking` (fixé à la main), puis `network_new` (partenaire entré depuis moins d'un mois), puis départage d'Algolia. 48 cartes s'affichent, puis « Voir plus ». Algolia n'affiche jamais au-delà de la 1 000ᵉ position.
- **Position** : la requête exacte du site est rejouée dans Algolia pour chaque onglet. L'ordre est reconstruit **jour par jour** sur la période, pour tenir compte du mois où un nouveau partenaire est remonté. On utilise la position moyenne sur les jours où le partenaire était dans le réseau. Hypothèse validée : `ranking` n'a pas changé sur la période.
- **Visites** : utilisateurs GA4 distincts arrivés sur la fiche du partenaire, ramenés à 30 jours de présence. On distingue :
	- **venus de l'onglet** : page précédente = l'annuaire avec ce seul onglet, sans recherche, géolocalisation ni autre filtre (c'est la seule situation où l'ordre est connu) ;
	- **venus d'ailleurs** (témoin) : Google, e-mails, accès direct… Si une fiche bien placée n'était vue que parce que le partenaire est attractif, ces visites-là seraient aussi plus élevées.
- **Corrélation** : Spearman (ρ, sur les rangs ; −1 = plus on est haut, plus on est vu). Elle est aussi calculée sur les seuls partenaires **jamais mis en avant** (`ranking = 0`, jamais « nouveau » sur la période). Leur ordre ne dépend que du départage d'Algolia : c'est une sorte d'expérience naturelle.

Pour situer : sur 60 jours, les fiches partenaires ont reçu 10 453 vues, dont 3 135 depuis un onglet de l'annuaire, 3 951 depuis l'annuaire avec une recherche, une géolocalisation ou un filtre, et 3 367 d'ailleurs.

## 1. Page annuaire sans onglet

<image source="IMAGE:nuage_sans_onglet.png">Chaque point est une fiche. En orange, les partenaires mis en avant à la main (ranking > 0), qui occupent les 35 premières places.</image>

| Position | Fiches | Visiteurs venus de la page / fiche / 30 j | Visiteurs venus d'ailleurs / fiche / 30 j | Part venue de l'annuaire |
|---|---|---|---|---|
| 1–12 | 12 | 6,5 | 2,3 | 73 % |
| 13–24 | 12 | 3,2 | 3,5 | 48 % |
| 25–48 | 27 | 0,7 | 3,2 | 19 % |
| 49–96 | 62 | 0,14 | 4,2 | 3 % |
| 97–200 | 116 | 0,07 | 1,0 | 7 % |
| 201–1 000 | 767 | 0,05 | 0,55 | 8 % |

Les fiches de tête ne sont pas plus populaires ailleurs que celles des positions 49–96. Pourtant, elles reçoivent 47 fois plus de visiteurs depuis l'annuaire. C'est l'argument le plus solide en faveur d'un **effet propre de la position**. Ici, le test « jamais mis en avant » ne dit rien (ρ = −0,01) : ces partenaires sont tous après la 130ᵉ place, où presque personne ne clique.

## 2. Onglet par onglet

<image source="IMAGE:tranches_par_onglet.png">Pour chaque tranche de position : à gauche (bleu) les visiteurs venus de l'onglet, à droite ceux venus d'ailleurs, empilés par source. En orange, la page principale de l'annuaire (sans onglet ni filtre) ; pour le panneau « Sans onglet », c'est la barre bleue.</image>

| Onglet | Partenaires | Visiteurs venus de l'onglet | ρ (tous) | ρ jamais mis en avant (n) | ρ témoin hors annuaire, jamais mis en avant | Part des visiteurs, 12 premières cartes | Part des visiteurs, 48 premières cartes |
|---|---|---|---|---|---|---|---|
| Sans onglet | 2 014 | 352 | −0,22 | −0,01 (771) | −0,02 | 44 % | 76 % |
| Thérapeutes | 1 516 | 104 | −0,24 | −0,14 (881) | −0,02 | 16 % | 36 % |
| Marques (4 catégories) | 192 | 574 | −0,28 | −0,22 (150) | −0,18 | 30 % | 51 % |
| Compléments alimentaires | 140 | 204 | **−0,73** | **−0,50** (108) | −0,24 | 43 % | 85 % |
| Applications et programmes | 184 | 207 | −0,49 | **−0,47** (142) | −0,03 | 13 % | 76 % |
| Sports | 90 | 158 | −0,49 | −0,37 (65) | −0,19 | 34 % | 82 % |
| Salons + Sports | 121 | 96 | −0,54 | −0,41 (86) | −0,20 | 31 % | 82 % |
| Matériel & santé connectée | 64 | 194 | −0,04 (ns) | −0,10 (ns) | −0,01 | 24 % | 83 % |
| Salons esthétiques / Centres bien-être | 31 | 138 | −0,21 (ns) | +0,06 (ns) | +0,08 | 51 % | 100 % |
| Soins & protections | 31 | 54 | +0,11 (ns) | −0,06 (ns) | −0,14 | 44 % | 100 % |
| Cosmétiques | 22 | 106 | +0,44 | +0,53 (12, ns) | +0,13 | 52 % | 100 % |

ns : non significatif (p > 0,05). Tous les autres coefficients ont p \< 0,01, sauf Cosmétiques « tous » (p = 0,04).

Ce qu'on en lit :

- **Applications et programmes** : effet de position net. ρ = −0,47 chez les partenaires jamais mis en avant, alors que leurs visites venues d'ailleurs ne suivent pas la position (−0,03).
- **Compléments alimentaires** : corrélation la plus forte (−0,73), dont une partie seulement s'explique par l'attrait des partenaires : le témoin baisse aussi (−0,24), mais deux fois moins.
- **Sports** et **Salons + Sports** : même schéma, plus modéré.
- **Petits onglets** (Cosmétiques, Soins & protections, Salons, et Matériel en grande partie) : tout tient avant « Voir plus », et l'ordre n'a pas d'effet mesurable.
- **Thérapeutes** : l'onglet sans filtre est très peu utilisé (104 visiteurs en 60 jours). Les thérapeutes sont trouvés par géolocalisation ou recherche, où l'ordre dépend d'autre chose. Conclusion fragile pour eux.

### D'où viennent les visiteurs qui ne viennent pas de l'onglet

Répartition des visiteurs des fiches de chaque onglet arrivés par un autre chemin que l'onglet lui-même (utilisateurs distincts par source, additionnés).

| Onglet | Venus de l'onglet | Venus d'ailleurs | Page principale de l'annuaire (sans onglet ni filtre) | Autres onglets de l'annuaire | Annuaire avec recherche, géoloc. ou filtres | Google et moteurs | E-mails | Site et app Elsee | Réseaux sociaux et autres sites | Accès direct |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Sans onglet | 352 | 4 743 | — (c'est l'onglet étudié) | 33 % | 38 % | 7 % | 7 % | 5 % | 2 % | 8 % |
| Thérapeutes | 104 | 1 148 | 4 % | 1 % | 59 % | 14 % | 0 % | 7 % | 3 % | 12 % |
| Marques (4 catégories) | 574 | 3 178 | 7 % | 24 % | 39 % | 9 % | 6 % | 3 % | 4 % | 7 % |
| Compléments alimentaires | 204 | 2 294 | 8 % | 29 % | 37 % | 6 % | 6 % | 4 % | 3 % | 7 % |
| Cosmétiques | 106 | 514 | 4 % | 34 % | 37 % | 2 % | 9 % | 4 % | 0 % | 9 % |
| Soins & protections | 54 | 550 | 6 % | 33 % | 34 % | 5 % | 6 % | 1 % | 8 % | 6 % |
| Matériel & santé connectée | 194 | 1 393 | 5 % | 29 % | 34 % | 12 % | 8 % | 2 % | 4 % | 7 % |
| Applications et programmes | 207 | 845 | 3 % | 3 % | 36 % | 23 % | 16 % | 4 % | 2 % | 11 % |
| Sports | 158 | 511 | 13 % | 25 % | 37 % | 4 % | 8 % | 5 % | 2 % | 6 % |
| Salons esthétiques / Centres bien-être | 138 | 244 | 1 % | 7 % | 66 % | 2 % | 3 % | 8 % | 1 % | 11 % |
| Salons + Sports | 96 | 955 | 7 % | 36 % | 37 % | 3 % | 5 % | 5 % | 1 % | 6 % |

Ce qu'on en lit :

- <b>L'annuaire reste la première source, même hors de l'onglet</b> : environ trois visiteurs sur quatre arrivent par la page principale, un autre onglet ou l'annuaire avec une recherche, une géolocalisation ou un filtre. Exceptions : Thérapeutes et Salons (surtout par géolocalisation ou filtres) et Applications et programmes, où Google (23 %) et les e-mails (16 %) pèsent davantage.
- <b>La page principale pèse peu pour les fiches d'un onglet</b> (1 à 8 % des visiteurs venus d'ailleurs, 13 % pour Sports). Ces visites vont surtout aux fiches des 12 premières positions de l'onglet (68 à 97 % selon l'onglet), qui sont aussi en tête de la page principale (même <code>ranking</code>) ; exceptions : Applications et programmes (35 %) et Thérapeutes (5 %, sur seulement 43 visiteurs). L'essentiel vient des autres onglets, surtout des sélections de plusieurs types produits.
- <b>Ces visites venues d'autres pages de l'annuaire suivent aussi la position</b> (ρ entre −0,2 et −0,6 selon l'onglet) : le même <code>ranking</code> s'applique partout dans l'annuaire, donc un partenaire en tête d'un onglet l'est aussi ailleurs. C'est pour cela qu'elles ne sont pas comptées dans le témoin.
- <b>Google est le témoin le plus propre, et il ne suit pas la position</b> : ρ entre −0,12 et +0,12 dans la plupart des onglets, non significatif (exceptions : Compléments alimentaires, −0,23 ; Salons, +0,32 sur 30 fiches, non significatif). Les partenaires bien placés ne sont pas plus cherchés sur Google que les autres : leur avance dans l'annuaire tient bien à leur place.
- <b>Les e-mails et l'accès direct suivent en partie la position</b> (ρ souvent entre −0,2 et −0,6). Hypothèse à vérifier : les partenaires mis en avant dans l'annuaire seraient aussi ceux mis en avant dans les e-mails, et une partie de l'accès direct correspondrait à des liens d'e-mails sans page précédente. Si c'est le cas, le témoin « venus d'ailleurs » est en partie influencé par la mise en avant, et l'effet de position mesuré plus haut est plutôt sous-estimé.

## 3. Même partenaire, deux positions : les nouveaux partenaires

Un partenaire qui entre dans le réseau est remonté en tête des partenaires non mis en avant pendant un mois (`network_new`), puis redescend. Pour 84 partenaires, on a observé les deux phases dans la période. Leur position médiane sur la page sans onglet est passée de 69 à 841.

<image source="IMAGE:avant_apres_nouveaux.png">Visiteurs par fiche et par 30 jours, pendant puis après le mois « nouveau ».</image>

Les visites venues des onglets sont divisées par 5,2. Mais celles venues d'ailleurs le sont par 6,9 : l'essentiel de la baisse est un **effet nouveauté** (communication de lancement, bloc « Nouveaux partenaires », e-mails), pas un effet de position. C'est cohérent avec la partie 1 : les positions 69 et 841 sont toutes deux après « Voir plus », là où la position ne joue presque plus. Ce test ne contredit donc pas l'effet de tête de liste ; il montre que remonter un partenaire **au-delà de la 48ᵉ place** ne lui apporte rien de mesurable.

## Ce qu'on peut en conclure

- La position compte **surtout dans les 48 premières cartes**, et d'autant plus que l'onglet est long (page sans onglet, Compléments, Applications, Sports).
- Les places de tête sont une vraie ressource : sur la page sans onglet, les 12 premières cartes prennent 44 % des visiteurs.
- Au-delà de « Voir plus », une fiche dépend presque entièrement des autres sources (recherche dans l'annuaire, Google, e-mails).
- Pour aller plus loin sans deviner, il faudrait une vraie expérience : faire tourner l'ordre des partenaires à `ranking = 0`, ou un test A/B Algolia.

## Limites

- **60 jours, pas 1 an** : l'export BigQuery de GA4 est en bac à sable (60 jours glissants) et l'API GA4 Data n'est pas activée. Pour 12 mois : activer l'API « Google Analytics Data » sur le projet ga4-chemin-form et donner au compte de service un accès Lecteur à la propriété GA4.
- **Ordre reconstruit, pas observé** : on suppose `ranking` stable (confirmé) et un départage d'Algolia stable. Les partenaires sortis du réseau pendant la période ne sont pas dans l'index et manquent à l'analyse.
- **Position cliquée par partenaire indisponible** : les analytics Algolia (30 jours) ne donnent la position de clic qu'en moyenne par recherche, pas par partenaire.
- **Provenance déduite de la page précédente** (`page_referrer` de GA4) : un retour arrière ou un nouvel onglet du navigateur peut la brouiller. Visiteurs refusant les cookies non comptés.
- **Petits volumes** dans plusieurs onglets (54 à 207 visiteurs) : les chiffres par tranche sont à lire comme des ordres de grandeur.
- Les recherches avec texte, géolocalisation ou filtres (38 % des vues des fiches) ne sont pas analysées : l'ordre y dépend de la requête.

## Sources et reproduction

Dépôt `elsee-code/data-engineering`, dossier `analyses/annuaire_position/` :

- `ordre_algolia.py` : rejoue l'ordre de chaque onglet dans Algolia (même requête que `algolia-search.js` du dépôt elsee-webflow) ;
- `visites_fiches.sql` et `visites_fiches_par_jour.sql` : agrégats GA4, lecture seule, aucun identifiant ;
- `analyse.py` : positions jour par jour, corrélations, graphiques.

Documentation du tri : <mention url="https://app.notion.com/p/3ec6e7f0bdd9808ebc01cec91a440071">Tri Algolia</mention>.

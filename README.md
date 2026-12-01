# Taxi Ride – LindaLuna

**Taxi de portails, vente d'eau et caisse pour les mages de World of Warcraft** (client _forever_, Interface 16001).
Les voyageurs appellent un mage en un clic ; le mage trouve ses clients, les groupe, encaisse et suit ses ventes.

*[English summary below](#english)*

**Installer :** télécharge **TaxiRide-x.y.z.zip** dans [Releases](../../releases), décompresse-le dans
`World of Warcraft/_forever_/Interface/AddOns/` (tu obtiens un dossier `TaxiRide`), active *Taxi Ride* dans la liste
des addons, puis tape `/taxi` en jeu.
*(Avec « Code → Download ZIP », renomme le dossier `TaxiRide-main` en `TaxiRide`.)*

---

## Sommaire

- [Côté mage : vendre des portails](#côté-mage--vendre-des-portails)
  - [Trouver les clients](#1-trouver-les-clients)
  - [Inviter et gérer le groupe](#2-inviter-et-gérer-le-groupe)
  - [Le portail](#3-le-portail)
  - [Encaisser : la Caisse](#4-encaisser--la-caisse)
  - [Mauvais payeurs : avertissements, dettes, bannissement](#5-mauvais-payeurs--avertissements-dettes-bannissement)
  - [Guildes et « Qui ? »](#6-guildes-et--qui-)
  - [Vente d'eau](#7-vente-deau-niveau-55)
  - [Des messages de vendeur, pas de bot](#8-des-messages-de-vendeur-pas-de-bot)
  - [Historique, statistiques, session](#9-historique-statistiques-session)
- [Côté voyageur : appeler un taxi](#côté-voyageur--appeler-un-taxi)
- [La fenêtre](#la-fenêtre)
- [Commandes](#commandes)
- [Bon à savoir](#bon-à-savoir)

---

## Côté mage : vendre des portails

L'onglet **Mage** n'apparaît qu'aux mages qui connaissent un portail (niveau 40). En haut, un gros bouton
**EN SERVICE / HORS SERVICE**, une ligne d'état (ville · lieu de rendez-vous · stock d'eau · clients à payer)
et un bouton **Réglages** qui regroupe toutes les options.

### 1. Trouver les clients

- **Le chat est lu pour toi** : Commerce, /dire, /crier, chuchotements. Formes reconnues :
  « WTB port UC », « LF mage org pls », « WTB Port UC -> ORG », « TB - UC », « from TB to UC »,
  fautes de frappe comprises (« Under city », « orgi », « thunder », « protal »…).
- **La route de chaque demande** s'affiche comme dans Commerce : **OG » UC**. Quand on ne sait pas d'où part
  le client, un bouton **Où ?** lui demande sa ville.
- **« inv »** chuchoté (« inv », « invite pls », « inv me svp »…) : invitation immédiate.
- **Ne sont pas des clients** :
  - les annonces des autres mages (« WTS portals », « water and portals for a tip ») ;
  - les mages qui demandent un portail : un mage de niveau 40 ou plus ouvre les siens. Sa demande reste dans
    la liste, et tu peux l'accepter à la main ;
  - **Stonard** et les villes des extensions suivantes (Theramore, Shattrath, Dalaran, Silvermoon, Exodar).
    En chuchotement, la personne reçoit une réponse polie ;
  - une demande vers **la ville où tu te trouves** (« WTB to OG » quand tu es à Orgrimmar).
- **De : tous / ici** : ne voir que les clients de ta ville.
- **Le réseau Taxi Ride** : les joueurs qui ont l'addon t'appellent directement, avec leur position.

### 2. Inviter et gérer le groupe

- **Invitation automatique**, même quand tu as déjà un groupe. Elle ne concerne que les clients de ta ville.
- **Déjà dans un groupe ?** Le client est prévenu, et son prochain chuchotement le réinvite.
- **Personne qui ne vient pas** : l'invitation est annulée au bout de 90 secondes, l'historique note « Pas venu »
  et la place va à la demande suivante. On peut aussi annuler à la main.
- **Groupe plein (5)** : il passe **en raid** et l'invitation continue. Si l'option est décochée, ou si le jeu
  refuse la conversion, le service se met en **pause** et revient tout seul quand une place se libère.
- **File d'attente** : un client qui attend reçoit sa place (« full atm, you're #2 - inv soon :) »).
- **Retrait automatique** : 25 secondes après son portail, un client qui a payé est retiré du groupe, et sa place
  va au suivant.
- **Tête de mort** sur toi pour qu'on te repère (raccourci clavier dans *Touches → AddOns*).

### 3. Le portail

- **Bouton portail** avec l'icône du sort : un clic lance le portail chargé. Le choix de la ville se fait à la
  main ou automatiquement.
- **Ordre des portails** : la Caisse affiche qui attend quelle ville (« UC 3 · TB 1 »), et le bouton passe tout
  seul sur la ville qui a le plus de clients ayant payé. Une ville que tu as cliquée reste choisie.
- **Pas de portail sans paiement** : tant que quelqu'un du groupe n'a pas payé, le bouton est rouge
  (« 2 pas payé(s) »). Le clic gauche dit qui doit encore payer ; le clic droit lance quand même.
- **Annonces** : « UC portal up » au début du cast. Les nouveaux clients reçoivent un merci en privé
  (« ty! add me :) I can come take u from any inn to OG/UC/TB »).
- **Prix du portail** réglable (50 pa par défaut). Si un client a proposé un pourboire plus élevé, c'est son
  montant qui compte.

### 4. Encaisser : la Caisse

Une petite fenêtre s'ouvre dès que ton groupe se forme en service. Elle affiche **une ligne par client** :
nom, **destination**, puis son statut :

| Statut | Signification |
|---|---|
| 🟡 À payer | invité, pas encore payé |
| 🟢 Payé 50 pa | l'échange est détecté tout seul |
| 🟢 Gratuit (guilde) | membre d'une guilde gratuite |
| 🔴 Pas payé ! | portail lancé, toujours rien |

- **Rappel** en un clic (« Thrall 50s pls :) » dans le groupe). **OK** marque un client comme réglé à la main.
- **« waiting for X & Y to pay before I open UC »** est envoyé au groupe quand plusieurs clients attendent le même
  portail et que certains n'ont pas payé.
- **Ville inconnue au paiement** : l'addon la demande dans le groupe (« ty Kro! where to? OG/UC/TB ») et lit la
  réponse.
- Un paiement, ou un clic sur **OK**, valide aussi la demande dans l'onglet Mage, qui se vide tout seul.
- **Partis sans payer** : la liste reste visible deux heures.
- Bilan du jour en bas de la fenêtre.

### 5. Mauvais payeurs : avertissements, dettes, bannissement

- **Parti sans payer** : la personne reçoit un **avertissement** automatique, sans aucun message de ta part. Elle
  porte un « ! » orange partout, et les autres mages qui ont l'addon sont prévenus par un **signalement partagé**.
- **Quand elle revient** : alerte rouge dans ta Caisse et dans ton chat, sans message envoyé.
- **Le message privé** (« you took my portal without paying (1g) - pls trade or mail it, or I'll have to blacklist
  you ») ne part **que si tu cliques sur Avertir dans l'Historique**, avec le montant qu'elle doit.
- **Tout argent reçu**, par échange ou par courrier, paie d'abord ses anciennes dettes ; une fois tout réglé,
  l'avertissement est **retiré automatiquement**.
- **Bannir / débannir**, avertir / retirer : depuis l'Historique.

### 6. Guildes et « Qui ? »

- **La guilde** de chaque client est lue dès qu'il rejoint le groupe.
- **Bouton « Qui ? »** sur une demande : un `/who` qui donne la guilde, le niveau et la classe *avant*
  l'invitation (un clic par recherche, comme le jeu l'exige).
- **Guildes gratuites** (onglet Prix, « WaR LegenD » par défaut) : portail et eau gratuits. Le voyage est réglé
  d'office et le client est prévenu (« WaR LegenD rides free, no need to pay :) »).

### 7. Vente d'eau (niveau 55)

- Détection des demandes d'eau (« wtb mage water », « need water », « anyone selling water »…), y compris le
  nombre de stacks.
- Offre envoyée en privé (prix pour 6 stacks, réglable), invitation automatique, l'eau est posée dans la
  fenêtre d'échange.
- Vente comptée (nombre d'eaux et or reçu), merci en privé.
- **Stock** affiché dans l'en-tête, alerte quand il passe sous 240, bouton **Créer de l'eau**.

### 8. Des messages de vendeur, pas de bot

- **Messages courts**, plusieurs variantes au hasard, envoyés après un **délai humain** (1,5 à 6 s) :
  « inv sent :) 50s to Undercity, I'm top of OG bank ».
- **Dans la langue du client** : français, allemand, espagnol, russe, sinon anglais. Les montants sont écrits à sa
  façon (50 pa / 1 po en français).
- **Réponses automatiques** à « how much? », « price? », « where are you? ».
- **Annonce Commerce** en un clic, avec un rappel toutes les 10 minutes.
- **Lieu de rendez-vous** (« top of OG bank ») et **messages modifiables** dans l'onglet Prix.
- Villes écrites **OG / UC / TB**.

### 9. Historique, statistiques, session

- **Historique** : chaque voyage avec sa date, le nom, la destination et ce qui a été payé (« (courrier) » si
  c'est le cas). Il propose :
  - des filtres **Tous / Clients / Payés / Pas payés / Bannis-avertis** ;
  - la vue **Clients** : une ligne par joueur, avec ses portails pris, ses eaux achetées, son total payé et ses
    impayés ;
  - une **recherche par nom**, des **pages**, et une bulle de détail au survol ;
  - **Avertir / Bannir** sur chaque ligne ;
  - un **export** texte.
- **Stats** : un graphique des **heures de pointe** (demandes, portails, eau, or, or par heure) et une vue
  **Jours** (or par jour sur 14 jours, meilleurs jours, totaux sur 7 et 14 jours).
- **Session** : or reçu et **or par heure** en direct ; bilan quand tu passes hors service.
- **Clients fidèles** : « Kro revient : 3e voyage avec toi », et un « x3 » à côté de son nom.
- **Sons** différents pour une demande, un paiement, un départ sans payer et un groupe plein.

---

## Côté voyageur : appeler un taxi

- Onglet **Voyageur** : choisis ta capitale, propose un pourboire si tu veux, puis **Appeler un taxi**.
- Ton appel part sur le réseau Taxi Ride (ta faction seulement) et est répété toutes les 30 secondes pendant
  10 minutes. Tu vois quel mage vient, et son invitation est acceptée toute seule.
- **Carte des taxis** : tous les mages en service, leur zone, la distance à pied et leurs portails.
  Clic droit sur un mage pour lui demander un voyage directement.
- **Carte du monde** : les mages en service y apparaissent sous forme de points violets.
- **Taxi à proximité** : un petit message quand un mage en service est à environ une minute.
- Si le mage demande un prix plus élevé, tu choisis **Accepter** ou **Refuser**.

---

## La fenêtre

- Grande fenêtre (640 × 660) sur fond noir, avec six onglets : **Mage, Voyageur, Carte, Prix, Stats,
  Historique**.
- **Mode compact** (bouton « _ ») : la fenêtre fermée devient une petite barre (service, demandes, à payer,
  or par heure).
- **Bouton de la minicarte** et **bouton flottant de Luna** : clic pour ouvrir, clic droit pour passer en
  service ou hors service.
- Roue dentée : taille et transparence de la fenêtre. Textes en français, anglais et italien.

---

## Commandes

| Commande | Effet |
|---|---|
| `/taxi` (ou `/ride`) | ouvre / ferme la fenêtre |
| `/taxi mage` · `rider` · `taximap` | onglets Mage, Voyageur, Carte des taxis |
| `/taxi prix` · `stats` · `historique` | onglets Prix, Stats, Historique |
| `/taxi caisse` | ouvre / ferme la Caisse |
| `/taxi lieu <texte>` | lieu de rendez-vous (ex. `/taxi lieu top of OG bank`) |
| `/taxi eau on` · `off` | vente d'eau |
| `/taxi dire` | annonces du portail dans le groupe (on / off) |
| `/taxi session` | remet à zéro le compteur d'or de la session |
| `/taxi map` | montre la demande en cours sur la carte |
| `/taxi help` | aide |

Les autres options se trouvent dans l'onglet Mage → **Réglages** : invitation automatique, raid, retrait
automatique, ordre des portails, file d'attente, langue des réponses, signalements partagés, verrou du portail,
annonces, pause en donjon, lecture du chat…

---

## Bon à savoir

- **Le jeu interdit à un addon de lancer un sort ou d'accepter un échange tout seul.** Le portail, l'eau
  conjurée et l'échange demandent toujours ton clic ; l'addon prépare tout le reste.
- Une annonce dans Commerce demande aussi un clic, et chaque `/who` (« Qui ? ») également.
- Sur ce serveur, les noms s'écrivent « Prénom Nom » : l'addon reconnaît la même personne dans le chat, le
  groupe et la fenêtre d'échange.
- Tes données (historique, liste noire, stats) restent dans tes *SavedVariables* et ne quittent pas ton
  ordinateur. Seuls les signalements « n'a pas payé » passent par le réseau des mages, si l'option est cochée.

---

## English

**Taxi Ride** turns a mage into a portal and water shop, and lets riders call a mage in one click.

- **Find riders**: portal and water requests read in Trade, say, yell and whispers (typos, routes like
  "UC -> ORG"); other mages' ads, mages, Stonard and your own city are ignored; whisper "inv" to get invited.
- **Group**: auto invite, invite withdrawn after 90 s, party turned into a raid when full (or duty paused),
  riders removed 25 s after their portal, queue position whispered.
- **Cash box**: every rider with destination and status (to pay / paid / free / not paid); the portal button
  stays locked until everyone paid; "waiting for X & Y to pay" in the group.
- **Bad payers**: automatic warning (silent), report shared with other mages; the warning whisper is sent only
  from the History ("Warn"); any later payment (trade or mail) clears the debt and the warning; ban from the History.
- **Guilds**: read when riders join, or before the invite with "Who?"; free guilds (default "WaR LegenD").
- **Water** (level 55): offers, auto invite, trade filled, sales counted, stock alert, conjure button.
- **Human-like messages**: short, varied, delayed, in the rider's language (FR/DE/ES/RU/EN); auto answers;
  Trade ad in one click.
- **History** (per ride and per player, search, pages, export), **Stats** (rush hours, gold per day), session
  gold per hour.
- **Rider side**: call a taxi, taxi map of mages on duty, world map dots, "Taxi nearby" alert.

**Install:** download the ZIP from Releases, extract it into `World of Warcraft/_forever_/Interface/AddOns/`
(folder `TaxiRide`), then type `/taxi` in game.

---

## Tests (développeurs)

Les tests tournent hors du jeu avec Python et [lupa](https://pypi.org/project/lupa/) : voir
[`tests/README.md`](tests/README.md). Le jeu ignore ce dossier.

## Licence

GPL-3.0 — voir [`LICENSE`](LICENSE). Auteur : **LindaLuna**.

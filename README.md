# Taxi Ride – LindaLuna

**Mage portal taxi, water seller and cash box for World of Warcraft (_forever_ client, Interface 16001).**
Made for Horde mages who sell portals and water in the capitals.

*[English below](#english)*

---

## Français

### Ce que fait l'addon

**Trouver les clients**
- Détecte les demandes de portail dans Commerce, /dire, /crier et les chuchotements (« WTB port UC », « LF mage org pls », « WTB Port UC -> ORG », fautes de frappe comprises).
- Détecte les demandes d'eau niveau 55 (« wtb mage water », « need water ») et propose le prix.
- Ignore les annonces des autres mages, les demandes vers Stonard (ou les villes d'extensions plus récentes) et vers la ville où tu te trouves déjà.
- Un chuchotement « inv » invite directement.

**Grouper**
- Invitation automatique (même déjà en groupe), passage en raid quand le groupe est plein (ou pause du service).
- Invitation annulée au bout de 90 s si la personne ne vient pas ; la place va à la demande suivante.
- Les mages ne sont pas invités automatiquement (un mage niveau 40+ ouvre ses propres portails).
- Bouton « Qui ? » : guilde, niveau et classe avant l'invitation. Guildes gratuites configurables.

**Encaisser**
- **Caisse** : qui est dans le groupe, sa destination, payé / à payer / pas payé, rappel en un clic.
- Le bouton portail reste verrouillé tant que quelqu'un n'a pas payé (clic droit pour forcer).
- Message au groupe « waiting for X & Y to pay before I open UC ».
- Parti sans payer : avertissement automatique, message privé, signalement partagé avec les autres mages qui ont l'addon.
- Tout argent reçu (échange ou courrier) règle d'abord les anciennes dettes et retire l'avertissement.

**Parler comme un vendeur, pas comme un bot**
- Messages courts, plusieurs variantes, délai humain avant l'envoi.
- Réponse dans la langue du client (français, allemand, espagnol, russe, sinon anglais).
- Réponses automatiques à « how much? » / « where are you? », annonce Commerce en un clic.

**Suivre**
- **Historique** : chaque client, sa destination, ce qu'il a payé ; vue « Clients » (portails pris, eaux achetées, total payé) ; recherche, pages, bannir / avertir ; export texte.
- **Stats** : heures de pointe sur 24 h, or par jour sur 14 jours.
- Bilan de session quand tu passes hors service, or par heure en direct.

### Installation

1. Télécharge le dépôt (**Code → Download ZIP**) ou la dernière version dans **Releases**.
2. Décompresse-le dans `World of Warcraft/_forever_/Interface/AddOns/`.
3. Le dossier doit s'appeler exactement **`TaxiRide`** (renomme `TaxiRide-main` si besoin).
4. Lance le jeu, active « Taxi Ride » dans la liste des addons.

### Commandes

| Commande | Effet |
|---|---|
| `/taxi` | ouvre / ferme la fenêtre |
| `/taxi prix` | onglet Prix (prix, lieu de rendez-vous, messages, guildes gratuites) |
| `/taxi historique` | onglet Historique |
| `/taxi stats` | onglet Stats |
| `/taxi caisse` | ouvre / ferme la Caisse |
| `/taxi eau on` · `off` | vente d'eau |
| `/taxi dire` | annonce du portail dans le groupe (on / off) |
| `/taxi lieu <texte>` | lieu de rendez-vous (ex. « top of OG bank ») |

Tous les autres réglages sont dans l'onglet Mage → **Réglages**.

---

## English

**Taxi Ride** turns a mage into a portal and water shop:

- spots portal and water requests in chat (Trade, say, yell, whispers), invites automatically and turns the party into a raid when it is full;
- a **cash box** shows who paid, who did not, and where everyone goes; the portal button stays locked until everyone has paid;
- riders who leave without paying get a warning, a whisper, and are reported to other mages using the addon; any later payment (trade or mail) clears the debt;
- short, varied, human-paced messages, in the rider's language;
- a **History** tab (per-ride and per-player totals, search, ban / warn, export) and a **Stats** tab (rush hours, gold per day).

**Install:** download the ZIP, extract it into `World of Warcraft/_forever_/Interface/AddOns/`, and make sure the folder is named `TaxiRide`. Type `/taxi` in game.

---

## Tests (développeurs)

Les tests tournent hors du jeu avec Python et [lupa](https://pypi.org/project/lupa/) : voir [`tests/README.md`](tests/README.md). Le jeu ignore ce dossier.

## Licence

GPL-3.0 — voir [`LICENSE`](LICENSE). Auteur : **LindaLuna**.

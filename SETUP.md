# ff-geo — mise en route sur l'infrastructure réelle

L'application parle directement au projet Firebase **`geolocal-app`** :
Authentication (email / mot de passe), Cloud Firestore et Google Maps.
Aucun émulateur, aucun conteneur.

## Prérequis

| Outil | Version installée | Vérifier |
|---|---|---|
| Flutter | 3.47.0 (Dart 3.13.0) | `flutter --version` |
| Node | 20.20.2 | `node --version` |
| Firebase CLI | 15.27.0 | `firebase --version` |

Le SDK Flutter est dans `~/sdks/flutter` et ajouté au `PATH` par `~/.zshrc`.
`pubspec.lock` impose `dart >=3.13.0`, ce qui correspond à Flutter 3.47.0 :
une version antérieure refusera `flutter pub get`.

## Lancer l'application

```bash
flutter pub get

# Web
flutter run -d chrome
# ou, à partir d'un build de production :
flutter build web --release
python3 -m http.server 8091 --directory build/web

# Android (appareil ou émulateur connecté)
flutter run -d <device-id>
flutter devices          # liste les cibles disponibles
```

Contrôles de qualité :

```bash
flutter analyze     # doit rester à « No issues found! »
flutter test        # 10 tests sur les modèles
```

## Les deux actions à faire côté Firebase

### 1. Verrouiller les règles Firestore — à faire en priorité

Les règles actuelles du projet laissent **tout le monde lire la collection
`users`**, c'est-à-dire les emails et les positions GPS en temps réel de tous
les comptes, avec la seule clé web publique embarquée dans l'application.

[`firestore.rules`](firestore.rules) referme cela :

| Collection | Lecture | Écriture |
|---|---|---|
| `etablissements` | publique (l'écran « Explorer » marche sans compte) | refusée au client |
| `users/{uid}` | propriétaire uniquement | propriétaire uniquement |
| `reservations/{id}` | auteur uniquement (`uid`) | auteur uniquement |
| tout le reste | refusé | refusé |

```bash
firebase login                                        # une seule fois
firebase use geolocal-app
firebase deploy --only firestore:rules,firestore:indexes
```

> **Ordre important** : le déploiement interdit l'écriture cliente sur
> `etablissements`. Si vous voulez utiliser le script de peuplement
> ci-dessous, lancez-le **avant** ce déploiement.

### 2. Peupler `etablissements`

La collection est vide, donc la carte et la liste n'affichent rien
(l'application le dit maintenant explicitement au lieu de rester muette).

```bash
node tools/seed_etablissements.mjs --dry-run   # aperçu, n'écrit rien
node tools/seed_etablissements.mjs            # écrit 8 établissements
node tools/seed_etablissements.mjs --delete   # retire ce qui a été semé
```

Le script est idempotent : chaque établissement a un identifiant fixe, donc le
relancer met à jour au lieu de dupliquer. Il passe par l'API REST avec la clé
web, sans compte de service — ce qui suppose que les règles autorisent encore
l'écriture.

Une fois les règles verrouillées, alimenter le catalogue depuis la console
Firebase ou avec l'Admin SDK et un compte de service (qui contourne les
règles).

## Google Maps

La carte web a besoin de l'API **Maps JavaScript**. Le script est déclaré dans
[`web/index.html`](web/index.html) et réutilise la clé déjà présente dans
[`android/app/src/main/AndroidManifest.xml`](android/app/src/main/AndroidManifest.xml).

Deux points à vérifier dans Google Cloud Console :

1. **Maps JavaScript API** doit être activée sur le projet (l'API Android est
   distincte de l'API navigateur).
2. Une clé de navigateur est publique par nature — elle part dans le bundle.
   La protection ne vient pas du secret mais de la restriction : restreindre la
   clé **par référent HTTP** aux domaines qui servent l'application, et limiter
   les API autorisées.

Si la carte reste grise avec une erreur `RefererNotAllowedMapError` ou
`ApiNotActivatedMapError` dans la console du navigateur, c'est l'un de ces deux
points. Le reste de l'écran (recherche, filtres, liste, réservation) fonctionne
indépendamment de la carte.

## Ce qui a été câblé entre le frontend et le backend

| Écran | Avant | Maintenant |
|---|---|---|
| Accueil | boutons figés, aucune notion de session | `authStateChanges` : affiche le compte connecté, bouton de déconnexion, accès à « Mes réservations » |
| Connexion | message de succès puis on restait sur le formulaire | revient à l'écran précédent, qui se met à jour seul |
| Explorer | les établissements ne se chargeaient **qu'après** l'obtention du GPS | catalogue et position sont deux chargements indépendants ; flux Firestore temps réel |
| Explorer (GPS refusé) | liste vide, sans explication | bandeau « position indisponible » + bouton Réessayer, liste utilisable |
| Réserver | un simple `SnackBar`, rien n'était enregistré | formulaire date / heure / nombre de personnes / commentaire → document `reservations` dans Firestore |
| Mes réservations | inexistant | liste temps réel, statut, annulation |

Fichiers ajoutés : [`lib/models/reservation.dart`](lib/models/reservation.dart),
[`lib/services/reservation_service.dart`](lib/services/reservation_service.dart),
[`lib/pages/reservation_page.dart`](lib/pages/reservation_page.dart),
[`lib/pages/mes_reservations_page.dart`](lib/pages/mes_reservations_page.dart),
[`test/models_test.dart`](test/models_test.dart),
[`tools/seed_etablissements.mjs`](tools/seed_etablissements.mjs).

## Points restants, non bloquants

* `applicationId` est encore `com.example.geolocal_app`, et le build release
  est signé avec la clé de debug (`android/app/build.gradle.kts`) : à changer
  avant toute publication sur le Play Store.
* iOS : les descriptions de permission de localisation ont été ajoutées à
  `Info.plist`, mais la clé Google Maps iOS n'est pas encore renseignée dans
  `AppDelegate.swift` — à faire si la cible iOS est visée.
* Les navigateurs installés (`chromium`, `firefox`) sont des snaps qui refusent
  de démarrer en ligne de commande sur cette machine
  (« snap-confine has elevated permissions and is not confined »). Cela
  n'affecte pas `flutter build web`, seulement le lancement automatisé d'un
  navigateur ; `flutter run -d chrome` peut donc échouer tant que ce point
  n'est pas corrigé.

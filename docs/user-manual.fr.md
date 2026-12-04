# Dashcam Replay — Manuel d'utilisation

Comment utiliser l'appli, et comment la lancer dans chaque environnement :
sur un téléphone Android, dans un navigateur, sur un iPhone, dans
l'émulateur Android, et à partir du code source.

Version décrite : 0.6.0. *English version: [user-manual.md](user-manual.md).*

---

## Sommaire

1. [Ce que fait l'appli](#1-ce-que-fait-lappli)
2. [Utiliser l'appli](#2-utiliser-lappli)
3. [La lancer : quelle option pour quel appareil](#3-la-lancer--quelle-option-pour-quel-appareil)
4. [Téléphone Android (APK)](#4-téléphone-android-apk)
5. [Navigateur (ordinateur ou téléphone)](#5-navigateur-ordinateur-ou-téléphone)
6. [iPhone](#6-iphone)
7. [Pour les développeurs : à partir du code source](#7-pour-les-développeurs--à-partir-du-code-source)
8. [Émulateur Android](#8-émulateur-android)
9. [Publication](#9-publication)
10. [Dépannage](#10-dépannage)

---

## 1. Ce que fait l'appli

Dashcam Replay transforme un téléphone en dashcam. Elle filme en continu
mais ne garde que les **dernières minutes** (2 par défaut) : le stockage ne
se remplit jamais. Quand il se passe quelque chose, touchez **15s, 30s, 1m
ou 1m50** pour garder ce moment dans un clip. L'enregistrement continue
pendant ce temps.

Elle peut aussi enregistrer des clips **toute seule** (0.5.0) :
- **Mode Surveillance** (Android, appli iPhone) : le téléphone surveille une scène et
  enregistre chaque « visite » quand quelque chose bouge : des animaux au
  jardin (tout a commencé avec un testeur qui filme des tortues), des
  oiseaux à la mangeoire, un animal de compagnie, une porte.
- **Détection de choc** (applis téléphone) : en voiture, un choc ou un
  freinage brusque enregistre les 30 secondes d'avant et d'après.

---

## 2. Utiliser l'appli

### L'écran en direct

```text
┌──────────────────────────────────────────────┐
│ ● REC 🎤   Mémoire 1:42 / 2:00   14:31  🎞  ⚙ │  ← état, clips, réglages
│                                              │
│                image caméra                  │
│                                        [2×]  │  ← zoom (si disponible)
│                                        [1×]  │
│                                        [⟲]   │  ← changer de caméra
│ [⤓ 15s] [⤓ 30s] [⤓ 1m] [⤓ 1m50]        (✂)   │  ← boutons de temps, logo
└▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬────────────────────────────┘  ← la mémoire se remplit
```

- **REC** indique que l'enregistrement tourne ; l'icône **micro** apparaît
  quand le son est enregistré aussi.
- **Mémoire 1:42 / 2:00** : jusqu'où vous pouvez revenir en arrière en ce
  moment. Elle se remplit pendant les premières minutes.
- **Boutons de temps** : gardent les 15 s, 30 s, 1 min ou 1 min 50 s
  précédentes dans un clip (une confirmation apparaît en haut). Un bouton
  reste grisé tant que la mémoire ne contient pas assez de vidéo.
  L'enregistrement prend jusqu'à 5 secondes (le morceau en cours de
  tournage est inclus).
- **🎞 Clips enregistrés** (avec le nombre de clips), **⚙ Réglages**.
- Le **zoom** (0,5×, 1×, 2×) et le **changement de caméra** n'apparaissent
  que si l'appareil les permet.

### Clips enregistrés

Touchez l'icône des clips. Pour chaque clip :
- **touchez le clip** pour le regarder (pause, ±5 s, ralenti, faire glisser
  la barre de temps) ;
- **⤓ Exporter la vidéo** :
  - Android : enregistrée dans la galerie, dossier **Movies/Dashcam
    Replay** ;
  - navigateur sur ordinateur : **Télécharger** ;
  - navigateur sur téléphone : **Partager / enregistrer la vidéo** (sur
    iPhone, choisissez « Enregistrer la vidéo » pour la mettre dans
    Photos) ;
- **🗑 Supprimer**.

Dans le navigateur, les clips ne sont gardés que jusqu'à la fermeture ou au
rechargement de l'onglet : exportez ceux que vous voulez garder.

### Mode replay

Dans les Réglages, les « Boutons de temps » peuvent passer en **Ouvrir le
replay** : un bouton de temps affiche alors tout de suite les secondes
passées à l'écran (l'enregistrement continue en dessous). Touchez
**DIRECT** pour revenir.

### Réglages

| Réglage | Ce qu'il fait |
|---|---|
| Boutons de temps | Enregistrer un clip (par défaut) ou ouvrir le replay |
| Détection automatique | Désactivée (par défaut), quand quelque chose bouge (mode Surveillance, Android et appli iPhone), ou lors d'un choc (voiture). Voir plus bas |
| Durée de la mémoire | 2, 5, 10, 30 minutes ou 1 heure d'historique (navigateur : jusqu'à 10 minutes). 1 heure en 720p occupe environ 1,8 Go |
| Qualité vidéo | 720p (par défaut) ou 1080p : plus net, mais des fichiers plus gros et un téléphone plus chaud |
| Enregistrer le son | Désactivé par défaut (il enregistre aussi les passagers). L'autorisation du micro est demandée la première fois |
| Toujours en paysage | Pour un téléphone fixé à l'horizontale (appli téléphone uniquement) |
| Garder l'écran allumé | L'écran reste allumé pendant l'enregistrement (activé par défaut) |
| Langue | Langue du téléphone (par défaut), English ou Français |
| À propos | Version et commit (touchez pour voir le code), l'Instagram du salon |

### Mode Surveillance : enregistrer chaque visite automatiquement (Android, appli iPhone)

Pour une scène où il ne se passe quelque chose que de temps en temps : des
animaux au jardin, des oiseaux à la mangeoire, un animal de compagnie, une
porte.

1. Posez le téléphone sur un support, **branché**, tourné vers la scène.
2. Réglages → Détection automatique → **Quand quelque chose bouge**.
3. Facultatif : **Zone de détection** → faites glisser un rectangle sur la
   zone à surveiller (par exemple le sol devant un abri) ; les mouvements
   ailleurs (arbres, ciel, une route) sont ignorés.
4. De retour sur l'écran en direct, l'appli enregistre mais **ne détecte
   pas encore** (« Surveillance en attente ») : prenez le temps de placer
   le téléphone. La petite jauge montre quelle part de l'image change en ce
   moment (le trait blanc est le seuil) : quand le téléphone est immobile
   et la scène calme, elle doit rester bien en dessous du trait.
5. Touchez **Lancer la surveillance**. Un compte à rebours de 10 secondes
   vous laisse reculer (pour que votre main ne soit pas la première
   « visite »), puis la pastille affiche **Surveillance**. Quand quelque
   chose bouge au-delà du seuil, **Visite en cours** apparaît.
6. Pour déplacer le téléphone, touchez **Arrêter la surveillance** (pas de
   fausses visites), puis à nouveau **Lancer la surveillance**. À chaque
   ouverture de l'appli, elle démarre en « Surveillance en attente ».

Chaque visite devient un clip toute seule :

```text
  30 s avant      le visiteur bouge        2 min après le dernier mouvement
 |<---------->|------------------------|<------------------------------>|
 [============================== un clip ==============================]
```

| Réglage | Par défaut | Signification |
|---|---|---|
| Sensibilité | Moyenne | Plus élevée, elle détecte des visiteurs plus petits ou plus lents, mais aussi le vent et les ombres |
| Gardé avant la détection | 30 s (10 s, 1 min) | Pris dans la mémoire : le clip montre l'arrivée du visiteur |
| Gardé après le dernier mouvement | 2 min (30 s, 1 min, 5 min) | L'enregistrement continue tant que ça bouge ; une pause reste dans le même clip |
| Durée maximale d'un clip | 10 min (5, 20 min) | Une visite plus longue est découpée en plusieurs clips |
| Zone de détection | Toute l'image | Seuls les mouvements dans le rectangle comptent |
| Ignorer le vent | Activé | Les feuilles et l'herbe qui frémissent, et les petits mouvements dispersés, ne comptent pas : un animal forme une seule tache qui bouge |
| Durée de la mémoire | 5 min | Le mode Surveillance a sa propre durée de mémoire, distincte de celle de la voiture : chaque mode garde la sienne |

Les valeurs par défaut conviennent aux animaux lents comme les tortues :
elles arrivent lentement et s'arrêtent souvent sans partir.

Bon à savoir :
- Un visiteur qui reste parfaitement immobile pendant environ **5 minutes**
  finit par « faire partie du décor » ; la visite se termine alors
  2 minutes plus tard. S'il bouge à nouveau, une nouvelle visite commence.
- Quand toute l'image change d'un coup (un nuage, une lumière allumée), ce
  n'est pas compté comme une visite.
- Dans la liste des clips, les clips automatiques ont une vignette du
  moment de la détection. Seuls les **50** clips automatiques les plus
  récents sont gardés ; les clips enregistrés avec les boutons de temps ne
  sont jamais effacés.
- S'il reste moins de 500 Mo libres sur le téléphone, aucun nouveau clip
  automatique n'est enregistré (un message le signale).
- La notification affiche le nombre de visites (« Surveillance ·
  3 visites »).
- Un appui long sur la pastille **Surveillance** simule une détection (pour
  essayer).
- Les téléphones voient mal la nuit sans lumière.
- Certains téléphones anciens ne peuvent pas analyser l'image en
  enregistrant : un message le signale, et l'enregistrement continue
  normalement.
- **iPhone :** iOS coupe la caméra quand l'appli quitte l'écran ou que
  l'écran se verrouille ; gardez donc l'appli ouverte avec **Garder
  l'écran allumé** (et le téléphone branché). Un téléphone Android peut
  surveiller écran éteint.
- Sur la jauge, une barre pâle derrière la barre colorée correspond aux
  mouvements que le filtre vent ignore.

#### Ajuster les réglages avec le journal de détection

Réglages → Détection automatique → **Journal de détection** liste ce qui
s'est passé, du plus récent au plus ancien :

| Ligne | Ce qu'elle vous dit |
|---|---|
| Surveillance démarrée | les réglages utilisés |
| Visite · a bougé pendant 0:45 | un clip a été enregistré ; *Pic 3,2 % · seuil 1 %* indique avec quelle netteté il a été vu |
| Ignoré : vent (23×) | dans cette minute, des mouvements que le filtre vent n'a pas comptés |
| Petit mouvement, sous le seuil (4×) | quelque chose a bougé, mais trop peu pour compter |
| Changement de lumière ignoré | un nuage ou une lampe a changé toute l'image |

Comment le lire :
- **Un visiteur a été manqué** (vous l'avez vu, pas de clip) : regardez les
  lignes à cette heure-là. *Petit mouvement* avec un pic proche du seuil →
  passez la sensibilité sur **Élevée**. *Ignoré : vent* alors qu'il n'y
  avait pas de vent → désactivez **Ignorer le vent**.
- **Trop de clips vides** : si leur *pic* est juste au-dessus du seuil,
  passez la sensibilité sur **Faible**, ou dessinez une **zone de
  détection** à l'écart des plantes qui bougent.

Le bouton **Copier** (en haut à droite) copie tout le journal en texte :
collez-le dans un message à la personne qui vous aide à régler l'appli. Le
journal garde les 300 dernières lignes ; l'icône corbeille l'efface.

### Détection de choc (voiture)

Réglages → Détection automatique → **Lors d'un choc (voiture)**. Un choc ou
un freinage brusque enregistre 30 s avant et 30 s après (plus si les chocs
continuent). La sensibilité choisit la force : Faible ≈ 3 g, Moyenne ≈ 2 g,
Élevée ≈ 1,5 g (Élevée peut aussi réagir aux nids-de-poule et aux
dos-d'âne). Le téléphone doit être bien fixé, sinon un téléphone qui tombe
de son support comptera comme un choc.

### Enregistrement en arrière-plan (Android)

Sur Android, l'enregistrement continue quand vous passez à une autre appli
(GPS, musique) ou éteignez l'écran. Une notification **« Dashcam Replay
enregistre »** reste visible :
- **touchez-la** pour revenir dans l'appli ;
- **Arrêter l'enregistrement** l'arrête (l'appli affiche alors
  « Enregistrement arrêté » avec un bouton **Démarrer l'enregistrement** ;
  la mémoire est gardée, vous pouvez donc encore enregistrer un clip) ;
- **balayer l'appli** dans les applis récentes la quitte complètement.

Dans le navigateur et sur iPhone, la page doit rester à l'écran pour
enregistrer.

### Conseils pour la voiture

- Fixez le téléphone pour que la caméra voie la route, et branchez-le :
  filmer consomme beaucoup de batterie.
- Pour lancer l'enregistrement automatiquement en montant en voiture,
  utilisez les automatisations du téléphone pour **ouvrir l'appli** quand
  il se connecte au Bluetooth ou au chargeur de la voiture (Modes et
  routines Samsung, mode conduite de Google, Tasker...). L'appli démarre
  l'enregistrement dès son ouverture.
- Si l'enregistrement s'arrête tout seul au bout d'un moment, l'économiseur
  de batterie du téléphone la ferme peut-être : dans les réglages Android,
  mettez l'utilisation de la batterie de l'appli sur « Non restreinte ».

---

## 3. La lancer : quelle option pour quel appareil

```mermaid
flowchart TD
  Q{Qu'avez-vous ?}
  Q -->|Téléphone Android| A[Installer l'APK<br/>section 4]
  Q -->|Ordinateur| W[Ouvrir le site<br/>section 5]
  Q -->|iPhone| I[Ouvrir le site dans Safari<br/>section 6]
  Q -->|PC de développement| D[Lancer depuis le code<br/>section 7]
  D --> E[Émulateur Android<br/>section 8]
  D --> C[Chrome / Edge]
  D --> P[Téléphone Android branché]
```

| Environnement | Idéal pour | Enregistrement en arrière-plan | Clips gardés après fermeture |
|---|---|---|---|
| Appli Android (APK) | usage réel en voiture, mode Surveillance | ✅ | ✅ |
| Navigateur sur ordinateur | essayer avec une webcam | ❌ | ❌ |
| Navigateur sur téléphone | test rapide, utilisateurs d'iPhone | ❌ | ❌ |
| Émulateur Android | développement et tests | ✅ | ✅ |

---

## 4. Téléphone Android (APK)

L'APK est le fichier de l'appli Android. Elle n'est pas encore sur le Play
Store : elle s'installe à la main.

1. Récupérez l'APK (compilé en section 7, dans `build/apks/`). Il y en a
   deux :
   - `dashcam-replay-<version>-arm64.apk` (~18 Mo) : utilisez celui-ci, il
     fonctionne sur presque tous les téléphones sortis depuis 2017 ;
   - `dashcam-replay-<version>-universal.apk` (~50 Mo) : seulement si le
     téléphone affiche **Application non installée** avec le premier
     (anciens téléphones 32 bits). Personne n'a besoin de connaître le
     processeur de son téléphone.
2. Copiez-le sur le téléphone : câble USB, Google Drive, ou en vous
   l'envoyant (e-mail, WhatsApp...).
3. Ouvrez-le sur le téléphone. Android demande d'autoriser **l'installation
   d'applis inconnues** pour l'appli depuis laquelle vous l'ouvrez
   (Fichiers, Drive, Chrome...) : autorisez-la.
4. Touchez **Installer**, puis **Ouvrir**.
5. Autorisez la **caméra** (obligatoire), les **notifications** (pour voir
   la notification d'enregistrement) et, si vous activez le son, le
   **micro**.

**Mise à jour :** installez le nouvel APK par-dessus l'ancien ; les clips et
les réglages sont gardés. Android refuse un APK dont le numéro de version
est plus petit que celui installé. S'il dit que l'appli est « signée
différemment », désinstallez d'abord l'ancienne (cela efface ses clips :
exportez-les avant).

Nécessite Android 7.0 ou plus récent. L'enregistrement en arrière-plan et
le zoom 0,5× fonctionnent mieux à partir d'Android 11.

---

## 5. Navigateur (ordinateur ou téléphone)

Ouvrez **https://messan.github.io/dashcam-replay/** et autorisez la caméra
(et le micro si vous activez le son dans les Réglages).

- **Conseillé :** Chrome ou Edge (ordinateur ou Android), Safari sur
  iPhone.
- **HTTPS est obligatoire** pour la caméra : le site officiel l'utilise. Une
  copie locale ne fonctionne que sur `http://localhost`.
- **Gardez l'onglet visible :** les navigateurs mettent en pause la caméra
  des onglets cachés.
- **Mémoire :** la vidéo est gardée dans la mémoire du navigateur (environ
  20 Mo par minute en 720p). Préférez une mémoire de 2 minutes sur
  téléphone.
- **Les clips disparaissent** à la fermeture ou au rechargement de
  l'onglet : exportez-les.
- Pas de détection automatique dans le navigateur.
- Le site se met à jour tout seul à chaque nouvelle version ; rechargez la
  page pour l'obtenir (Réglages > À propos affiche la version et le commit).

**Ajouter à l'écran d'accueil** (fonctionne comme une appli) : menu Chrome →
« Ajouter à l'écran d'accueil » / « Installer l'appli » ; Safari → Partager
→ « Sur l'écran d'accueil ».

---

## 6. iPhone

Aujourd'hui, la version iPhone est le **site** (section 5) dans **Safari** :

1. Ouvrez https://messan.github.io/dashcam-replay/ dans Safari.
2. Autorisez la caméra.
3. Facultatif : Partager → **Sur l'écran d'accueil** pour l'ouvrir comme
   une appli.
4. Pour garder un clip : Clips enregistrés → ⤓ → **Partager / enregistrer
   la vidéo** → **Enregistrer la vidéo** (elle va dans Photos).

Limites : Safari arrête la caméra quand l'écran se verrouille ou que Safari
passe en arrière-plan (l'enregistrement reprend tout seul au retour, mais
le temps écoulé entre-temps n'est pas enregistré). Le zoom 2× fonctionne
sur un iOS récent ; le 0,5× n'est pas encore disponible.

### Version de test de l'appli iPhone (sans Mac)

L'appli peut aussi être installée comme une vraie appli iPhone, pour les
tests. Depuis la 0.6.0, elle a son propre enregistreur, comme l'appli
Android : pas de coupure entre les fichiers, **mode Surveillance**,
détection de choc, et clips exportés dans **Photos**. Elle n'enregistre
que tant que l'appli est à l'écran (iOS n'autorise pas la caméra en
arrière-plan).

1. **Compilation :** GitHub → Actions → **Build iOS (unsigned IPA)** →
   **Run workflow** (environ 5 minutes). Téléchargez l'artefact
   **dashcam-replay-ios** et décompressez-le :
   `dashcam-replay-unsigned.ipa`.
2. **Installation depuis Windows :** installez iTunes et iCloud depuis
   apple.com (pas depuis le Microsoft Store) et **Sideloadly**. Branchez
   l'iPhone, glissez le `.ipa` dans Sideloadly, saisissez un compte Apple,
   cliquez sur Start.
3. **Sur l'iPhone :** Réglages → Confidentialité et sécurité → **Mode
   développeur** (iOS 16+), puis Réglages → Général → VPN et gestion de
   l'appareil → faire confiance au développeur.

Avec un compte Apple gratuit, l'appli ne s'ouvre plus au bout de
**7 jours** : réinstallez-la (les clips sont gardés).

**Si l'enregistrement se passe mal** (image noire, erreur, plantage) :
Réglages → Enregistrement → désactivez **Nouvel enregistreur iPhone** pour
revenir à l'ancien (courtes coupures toutes les 5 secondes, pas de mode
Surveillance). L'appli le fait d'elle-même si le nouvel enregistreur
n'arrive pas à démarrer ou a fait fermer l'appli ; un message le signale.
Merci de raconter ce qui s'est passé (captures d'écran, modèle d'iPhone,
version d'iOS).

Publier l'appli (TestFlight, App Store) nécessite un compte Apple
Developer (99 $/an).

---

## 7. Pour les développeurs : à partir du code source

### Installer les outils (une fois)

| Outil | Pourquoi | Où |
|---|---|---|
| Git | récupérer le code | https://git-scm.com |
| Flutter SDK 3.50.1 (stable) | compiler l'appli | https://docs.flutter.dev/get-started/install |
| Android Studio | SDK Android, émulateur | https://developer.android.com/studio |
| Chrome ou Edge | version navigateur | — |

Vérifiez tout avec :

```bash
flutter doctor
```

Corrigez ce qu'il signale (en général : accepter les licences Android avec
`flutter doctor --android-licenses`).

### Récupérer le code et les dépendances

```bash
git clone https://github.com/Messan/dashcam-replay.git
cd dashcam-replay
flutter pub get
```

### Lancer

| Cible | Commande |
|---|---|
| Chrome (webcam) | `flutter run -d chrome` |
| Edge | `flutter run -d edge` |
| Téléphone Android branché (débogage USB activé) | `flutter run` |
| Émulateur Android (démarré) | `flutter run -d emulator-5554` |
| Lister les cibles disponibles | `flutter devices` |

Pendant que `flutter run` tourne : **r** = rechargement à chaud (applique
les changements Dart en une seconde), **R** = redémarrage complet,
**q** = quitter. Les changements Kotlin demandent un nouveau `flutter run`.

### Vérifier

```bash
flutter analyze     # doit afficher "No issues found!"
flutter test        # tests unitaires
```

### Compiler

```bash
# Les deux APK à partager (arm64 + universel), avec la version, le commit
# et la date affichés dans Réglages > À propos (Git Bash, ~10 min)
tool/build-apks.sh
# → build/apks/dashcam-replay-<version>-arm64.apk et -universal.apk

# Ou un seul APK universel (release, signé avec la clé de débogage)
flutter build apk --release
# → build/app/outputs/flutter-apk/app-release.apk

# Version web
flutter build web --release
# → build/web/  (à servir en HTTPS, ou sur localhost pour tester)
```

**Version et commit dans Réglages > À propos :** ajoutez les infos de
compilation (bash) :

```bash
flutter build apk --release \
  --dart-define=APP_VERSION=$(grep '^version:' pubspec.yaml | cut -d' ' -f2) \
  --dart-define=GIT_COMMIT=$(git rev-parse HEAD) \
  --dart-define=BUILD_DATE=$(date -u +%Y-%m-%d)
```

Sans elles, À propos affiche « Compilée en local ».

**Tester la version web en local :**

```bash
cd build/web
python -m http.server 8765
# ouvrir http://localhost:8765
```

### Régénérer les icônes

Après avoir modifié le logo O'Katana (`lib/ui/widgets/okatana_mark.dart`) :

```bash
flutter test tool/generate_icons_test.dart
```

---

## 8. Émulateur Android

1. Android Studio → **Device Manager** → créez un appareil (par ex.
   « Medium Phone », API 36).
2. Dans ses réglages avancés, mettez la **caméra arrière** sur
   **VirtualScene** (une pièce virtuelle dans laquelle on peut regarder
   autour) et la caméra avant sur **Emulated**.
3. Démarrez-le depuis Device Manager, ou depuis un terminal :

   ```bash
   emulator -avd Medium_Phone_API_36
   ```

4. Lancez l'appli (`flutter run`) ou installez un APK compilé :

   ```bash
   adb install -r build/app/outputs/flutter-apk/app-debug.apk
   adb shell am start -n com.okatana.dashcamreplay/.MainActivity
   ```

Commandes utiles :

| Quoi | Commande |
|---|---|
| Capture d'écran | `adb exec-out screencap -p > shot.png` |
| Faire pivoter le téléphone virtuel | `adb emu rotate` (90° à chaque appel) |
| Accueil / écran éteint | `adb shell input keyevent KEYCODE_HOME` / `KEYCODE_POWER` |
| Lister les segments enregistrés | `adb exec-out run-as com.okatana.dashcamreplay ls cache/segments` |
| Vidéos exportées | `adb shell ls "/sdcard/Movies/Dashcam Replay/"` |
| Journaux de l'enregistreur | `adb logcat -s GaplessRecorder RecorderService` |
| Tester le mode Surveillance | la caméra **avant** (Emulated) montre une image qui bouge ; la pièce de la caméra arrière est immobile |
| Tester la détection de choc | `adb emu sensor set acceleration 25:9.8:0`, puis revenir à `0:9.81:0` |

Pour regarder autour de soi dans la VirtualScene : maintenez **Alt** et
utilisez la souris et les touches W/A/S/D dans la fenêtre de l'émulateur.

Sous Windows, Git Bash réécrit les chemins qui commencent par `/` :
préfixez les commandes adb qui contiennent des chemins de l'appareil par
`MSYS_NO_PATHCONV=1`.

---

## 9. Publication

- **Site :** chaque push sur la branche `main` de GitHub recompile et
  publie https://messan.github.io/dashcam-replay/ (environ 3 minutes ;
  voir l'onglet **Actions** du dépôt).
- **APK Android :** compilez les deux avec `tool/build-apks.sh`
  (section 7) et partagez l'arm64 (l'universel en solution de secours).
  Pour le Play Store, il faut une vraie clé de signature et une fiche
  (Phase 4).
- **iPhone :** Phase 4 (Mac ou Codemagic, compte Apple Developer).

---

## 10. Dépannage

| Problème | Que faire |
|---|---|
| « L'accès à la caméra a été refusé » | Autorisez la caméra dans les réglages du téléphone (Applis → Dashcam Replay → Autorisations) ou dans les réglages du site du navigateur, puis touchez Réessayer |
| Écran noir dans le navigateur | Vérifiez que la page est en HTTPS (ou localhost) et qu'aucune autre appli n'utilise la caméra |
| Le son n'est pas enregistré | Activez Réglages → Enregistrer le son et autorisez le micro ; la pastille REC affiche 🎤 quand ça fonctionne |
| L'enregistrement s'arrête en arrière-plan (Android) | Autorisez les notifications ; mettez l'utilisation de la batterie sur « Non restreinte » ; ne balayez pas l'appli (cela la quitte) |
| L'aperçu paraît très zoomé (navigateur iPhone) | Corrigé en 0.2.0 : rechargez la page (À propos affiche la version) |
| Un bouton de temps reste grisé | La mémoire ne contient pas encore assez de vidéo : patientez |
| Le mode Surveillance enregistre trop de clips (vent, ombres) | Baissez la sensibilité, ou dessinez une zone de détection qui exclut les plantes qui bougent et le ciel |
| Le mode Surveillance rate le visiteur | Augmentez la sensibilité ; vérifiez que le visiteur n'est pas minuscule dans l'image (rapprochez le téléphone) ; regardez la jauge pendant son passage |
| Rien n'est détecté alors que ça bouge | Avez-vous touché **Lancer la surveillance** ? À l'ouverture, l'appli est toujours en « Surveillance en attente » |
| « La caméra de ce téléphone ne peut pas détecter les mouvements en enregistrant » | La caméra ne peut pas fournir un troisième flux d'images ; le mode Surveillance n'est pas disponible sur ce téléphone |
| Le 1080p ressemble à du 720p | La caméra ne propose pas le 1080p pour filmer ; l'appli se rabat sur la meilleure taille disponible |
| L'APK ne s'installe pas | Autorisez « installer des applis inconnues » ; s'il dit « signée différemment », désinstallez d'abord l'ancienne version (exportez les clips avant) |
| Clips disparus dans le navigateur | Les clips du navigateur durent jusqu'à la fermeture ou au rechargement de l'onglet : exportez-les |
| « Échec de l'export » dans le navigateur | Essayez Chrome/Edge ou Safari ; de très vieux navigateurs peuvent filmer dans un format impossible à assembler |

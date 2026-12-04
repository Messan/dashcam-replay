// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get clipSaveFailed => 'Impossible d\'enregistrer le clip';

  @override
  String clipSaved(String duration) {
    return '✓ Clip enregistré : $duration';
  }

  @override
  String bufferPill(String available, String max) {
    return 'Mémoire $available / $max';
  }

  @override
  String get savingClip => 'Enregistrement du clip…';

  @override
  String get savedClips => 'Clips enregistrés';

  @override
  String get settings => 'Réglages';

  @override
  String get switchCamera => 'Changer de caméra';

  @override
  String get recordingStopped => 'Enregistrement arrêté';

  @override
  String get startRecording => 'Démarrer l\'enregistrement';

  @override
  String get cameraError => 'Erreur de caméra';

  @override
  String get cameraPermissionDenied =>
      'L\'accès à la caméra a été refusé. Autorisez-le dans les réglages du téléphone ou du navigateur, puis touchez Réessayer.';

  @override
  String get retry => 'Réessayer';

  @override
  String get startingCamera => 'Démarrage de la caméra…';

  @override
  String get sectionTimeButtons => 'Boutons de temps (15s, 30s, 1m, 1m50)';

  @override
  String get saveClipTitle => 'Enregistrer un clip (par défaut)';

  @override
  String get saveClipSubtitle =>
      'Garde les dernières secondes dans un clip. La vue en direct continue ; regardez les clips plus tard depuis l\'écran des clips.';

  @override
  String get openReplayTitle => 'Ouvrir le replay';

  @override
  String get openReplaySubtitle =>
      'Affiche tout de suite les secondes passées à l\'écran. L\'enregistrement continue en arrière-plan.';

  @override
  String get sectionRecording => 'Enregistrement';

  @override
  String get bufferLengthTitle => 'Durée de la mémoire';

  @override
  String get bufferLengthSubtitle =>
      'Jusqu\'où vous pouvez revenir en arrière. Plus c\'est long, plus cela prend de place (mémoire dans le navigateur : environ 20 Mo par minute).';

  @override
  String minutes(int count) {
    return '$count min';
  }

  @override
  String get videoQualityTitle => 'Qualité vidéo';

  @override
  String get videoQualitySubtitle =>
      'Le 1080p est plus net (plaques d\'immatriculation) mais donne des fichiers plus gros et chauffe davantage le téléphone.';

  @override
  String get recordSoundTitle => 'Enregistrer le son';

  @override
  String get recordSoundSubtitle =>
      'Enregistre aussi ce qui se dit dans la voiture. L\'autorisation du micro est demandée la première fois.';

  @override
  String get sectionDisplay => 'Affichage';

  @override
  String get alwaysLandscapeTitle => 'Toujours en paysage';

  @override
  String get alwaysLandscapeSubtitle =>
      'Pour un téléphone fixé à l\'horizontale. Appli téléphone uniquement.';

  @override
  String get keepScreenOnTitle => 'Garder l\'écran allumé';

  @override
  String get keepScreenOnSubtitle =>
      'L\'écran reste allumé tant que la vue en direct est affichée.';

  @override
  String get languageTitle => 'Langue';

  @override
  String get languageSystem => 'Langue du téléphone';

  @override
  String get sectionAbout => 'À propos';

  @override
  String get taglineStart =>
      'Une coupe ratée, ça ne se rembobine pas. Passez direct chez ';

  @override
  String version(String version) {
    return 'Version $version';
  }

  @override
  String get builtLocally => 'Compilée en local';

  @override
  String get deleteClipQuestion => 'Supprimer ce clip ?';

  @override
  String get cancel => 'Annuler';

  @override
  String get delete => 'Supprimer';

  @override
  String get browserVersionTitle => 'Version navigateur';

  @override
  String get browserVersionSubtitle =>
      'Les clips ne sont gardés que jusqu\'à la fermeture ou au rechargement de cet onglet.';

  @override
  String get noClips =>
      'Aucun clip pour l\'instant.\nTouchez un bouton de temps (15s, 30s, …) sur l\'écran en direct pour garder les dernières secondes.';

  @override
  String get exportVideo => 'Exporter la vidéo';

  @override
  String exportFailed(String error) {
    return 'Échec de l\'export : $error';
  }

  @override
  String get preparingVideo => 'Préparation de la vidéo…';

  @override
  String savedInGallery(String where) {
    return 'Enregistrée dans la galerie :\n$where';
  }

  @override
  String videoReady(String size) {
    return 'Vidéo prête ($size Mo).';
  }

  @override
  String get shareOrSaveVideo => 'Partager / enregistrer la vidéo';

  @override
  String get download => 'Télécharger';

  @override
  String get ok => 'OK';

  @override
  String get close => 'Fermer';

  @override
  String get recContinues => 'REC continue';

  @override
  String get replayAgain => 'Revoir';

  @override
  String get play => 'Lecture';

  @override
  String get pause => 'Pause';

  @override
  String get live => 'DIRECT';

  @override
  String get cannotPlay => 'Impossible de lire cette vidéo';

  @override
  String watchingStatus(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Surveillance · $count visites',
      one: 'Surveillance · 1 visite',
      zero: 'Surveillance · aucune visite',
    );
    return '$_temp0';
  }

  @override
  String shockStatus(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Détection de choc active · $count incidents',
      one: 'Détection de choc active · 1 incident',
      zero: 'Détection de choc active',
    );
    return '$_temp0';
  }

  @override
  String get watching => 'Surveillance';

  @override
  String get shockWatch => 'Détection de choc';

  @override
  String get visitInProgress => 'Visite en cours';

  @override
  String get shockInProgress => 'Choc détecté · enregistrement';

  @override
  String get motionUnavailable =>
      'La caméra de ce téléphone ne peut pas détecter les mouvements en enregistrant.';

  @override
  String get lowStorageDetection =>
      'Téléphone presque plein : plus de nouveaux clips automatiques.';

  @override
  String get sectionDetection => 'Détection automatique';

  @override
  String get detectionTitle => 'Enregistrer un clip automatiquement';

  @override
  String get detectionOff => 'Désactivée';

  @override
  String get detectionMotion => 'Quand quelque chose bouge';

  @override
  String get detectionShock => 'Lors d\'un choc (voiture)';

  @override
  String get detectionSubtitleOff =>
      'Seuls les boutons de temps enregistrent des clips.';

  @override
  String get detectionSubtitleMotion =>
      'Mode Surveillance : pour des animaux, un jardin… Posez le téléphone sur un support, branché, puis touchez Lancer la surveillance sur l\'écran en direct : chaque visite est enregistrée.';

  @override
  String get detectionSubtitleShock =>
      'En voiture : un choc ou un freinage brusque enregistre 30 s avant et 30 s après.';

  @override
  String get detectionMotionAndroidOnly =>
      'La détection de mouvement nécessite l\'appli Android pour l\'instant.';

  @override
  String get sensitivityTitle => 'Sensibilité';

  @override
  String get sensitivitySubtitleMotion =>
      'Plus élevée, elle détecte des visiteurs plus petits ou plus lents, avec plus de fausses alertes (vent, ombres).';

  @override
  String get sensitivitySubtitleShock =>
      'Plus élevée, elle détecte des chocs plus légers, mais aussi les nids-de-poule et les dos-d\'âne.';

  @override
  String get sensitivityLow => 'Faible';

  @override
  String get sensitivityMedium => 'Moyenne';

  @override
  String get sensitivityHigh => 'Élevée';

  @override
  String get beforeTitle => 'Gardé avant la détection';

  @override
  String get beforeSubtitle =>
      'Pris dans le tampon : le clip commence avant que le visiteur soit repéré.';

  @override
  String get afterTitle => 'Gardé après le dernier mouvement';

  @override
  String get afterSubtitle =>
      'L\'enregistrement continue tant que ça bouge, puis s\'arrête après ce temps sans mouvement.';

  @override
  String get maxClipTitle => 'Durée maximale d\'un clip';

  @override
  String get maxClipSubtitle =>
      'Une visite plus longue est découpée en plusieurs clips.';

  @override
  String seconds(int count) {
    return '$count s';
  }

  @override
  String hours(int count) {
    return '$count h';
  }

  @override
  String get zoneTitle => 'Zone de détection';

  @override
  String get zoneWhole => 'Toute l\'image';

  @override
  String get zonePart => 'Une partie de l\'image';

  @override
  String get zoneEditTitle => 'Zone à surveiller';

  @override
  String get zoneEditHint =>
      'Faites glisser sur l\'image pour dessiner la zone à surveiller. Les mouvements ailleurs sont ignorés.';

  @override
  String get zoneNeedsCamera => 'Lancez l\'enregistrement pour voir l\'image.';

  @override
  String get save => 'Enregistrer';

  @override
  String get clipMotion => 'Mouvement détecté';

  @override
  String get clipShock => 'Choc détecté';

  @override
  String get autoClipsKept =>
      'Clips automatiques : seuls les 50 plus récents sont gardés. Les clips enregistrés avec les boutons de temps ne sont jamais effacés.';

  @override
  String get bufferLongHint => '1 h en 720p occupe environ 1,8 Go.';

  @override
  String get notWatching => 'Surveillance en attente';

  @override
  String get startWatching => 'Lancer la surveillance';

  @override
  String get stopWatching => 'Arrêter la surveillance';

  @override
  String startingIn(int seconds) {
    return 'Départ dans $seconds s · reculez';
  }

  @override
  String get notificationNotWatching =>
      'Prête · touchez Lancer la surveillance dans l\'appli';

  @override
  String get windTitle => 'Ignorer le vent';

  @override
  String get windSubtitle =>
      'Les feuilles et l\'herbe qui frémissent, et les petits mouvements dispersés, ne comptent pas. Un animal forme une seule tache qui bouge.';

  @override
  String get detectionLogTitle => 'Journal de détection';

  @override
  String get detectionLogSubtitle =>
      'Ce qui a déclenché chaque clip, et ce qui a été ignoré : utile pour ajuster les réglages.';

  @override
  String get detectionLogEmpty =>
      'Rien pour l\'instant. Une fois la surveillance démarrée, les visites et les mouvements ignorés s\'affichent ici.';

  @override
  String get logWatchStarted => 'Surveillance démarrée';

  @override
  String get logWatchStopped => 'Surveillance arrêtée';

  @override
  String logVisit(String duration) {
    return 'Visite · a bougé pendant $duration';
  }

  @override
  String get logShock => 'Choc';

  @override
  String logWind(int count) {
    return 'Ignoré : vent ($count×)';
  }

  @override
  String logNearMiss(int count) {
    return 'Petit mouvement, sous le seuil ($count×)';
  }

  @override
  String logLighting(int count) {
    return 'Changement de lumière ignoré ($count×)';
  }

  @override
  String get logPhoneFull => 'Non enregistré : téléphone presque plein';

  @override
  String logPeak(String peak, String threshold) {
    return 'Pic $peak · seuil $threshold';
  }

  @override
  String logPeakRaw(String peak, String raw, String threshold) {
    return 'Pic $peak ($raw sans le filtre vent) · seuil $threshold';
  }

  @override
  String logSettings(String sensitivity, String wind, String zone) {
    return 'Sensibilité : $sensitivity · filtre vent : $wind · zone : $zone';
  }

  @override
  String get logOn => 'activé';

  @override
  String get logOff => 'désactivé';

  @override
  String get logCopy => 'Copier le journal';

  @override
  String get logCopied => 'Journal copié : collez-le dans un message.';

  @override
  String get logClear => 'Effacer le journal';

  @override
  String get logClearQuestion => 'Effacer le journal de détection ?';

  @override
  String get clear => 'Effacer';

  @override
  String get iosRecorderTitle => 'Nouvel enregistreur iPhone';

  @override
  String get iosRecorderSubtitle =>
      'Pas de coupure entre les fichiers, et le mode Surveillance. Désactivez-le pour revenir à l\'ancien enregistreur en cas de problème.';

  @override
  String get iosRecorderCrashed =>
      'Le nouvel enregistreur iPhone s\'est arrêté brutalement la dernière fois : l\'ancien enregistreur est utilisé. Vous pouvez le réactiver dans les Réglages.';

  @override
  String iosRecorderFailed(String message) {
    return 'Le nouvel enregistreur iPhone n\'a pas pu démarrer ($message) : l\'ancien enregistreur est utilisé pour l\'instant.';
  }

  @override
  String get detectionMotionNeedsNative =>
      'Nécessite le nouvel enregistreur iPhone (Réglages > Enregistrement).';
}

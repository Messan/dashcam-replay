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
}

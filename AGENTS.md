# Color Game

## Conventions

- Travaille depuis la racine du projet Flutter. Le code Dart est dans `lib/`, les tests dans `test/` et les ressources natives dans `android/` et `ios/`. Le prototype Vue est archivé sur `archive/vue-prototype`.
- Garde les règles de jeu dans `lib/game.dart` et `lib/sprint.dart`, les animations dans `lib/board_motion.dart` et `lib/answer_feedback.dart`, et les appels à Rustrak dans `lib/telemetry.dart`.
- Écris les textes de l’interface en français. Préserve le jeu hors ligne et la clé `sprint_record` pour conserver les records déjà enregistrés.
- Applique les règles de `analysis_options.yaml` et formate les fichiers Dart modifiés avec `dart format`.

## Commandes Flutter

```sh
flutter pub get
flutter devices
flutter run
flutter analyze
flutter test
```

## APK Android avec Rustrak

1. Crée un fichier local `.env.rustrak.json` à la racine. Git l’ignore via `/.env.*`. Remplace la valeur d’exemple par le DSN du projet **Color Game Flutter**.

   ```json
   {
     "SENTRY_DSN": "<DSN du projet Color Game Flutter>",
     "SENTRY_ENVIRONMENT": "production"
   }
   ```

2. Compile l’APK depuis la racine.

   ```sh
   flutter build apk --release --dart-define-from-file=.env.rustrak.json
   ```

L’APK est généré dans `build/app/outputs/flutter-apk/app-release.apk` sans signature. Le workflow Android release signe et publie les versions taguées via GitHub Actions. Ne réactive pas la signature de développement pour les releases. Le DSN reste hors du dépôt Git et est intégré à l’APK à la compilation. Pour compiler sans télémétrie, utilise `flutter build apk --release`.

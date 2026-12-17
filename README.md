# Color Game

Jeu de nuances en Flutter. Trouve la case différente avant la fin du chrono.
Tu démarres avec 10 secondes. Une bonne réponse donne 1 point et 1 seconde
supplémentaire. Le record est enregistré sur l’appareil et le jeu fonctionne
hors ligne.

## Développement

Le projet Flutter se lance depuis la racine du dépôt.

```sh
flutter pub get
flutter run
flutter analyze
flutter test
```

Le [prototype Vue](https://github.com/SimonMeia/color-game/tree/archive/vue-prototype)
est conservé dans une branche d’archive.

## APK Android

Les versions prêtes à installer sont disponibles dans les
[releases GitHub](https://github.com/SimonMeia/color-game/releases).
La V1 utilise la signature de développement pour la distribution directe sur GitHub.

```sh
flutter build apk --release
```

Pour une compilation avec Rustrak, passer un fichier de configuration local à
`--dart-define-from-file`, avec les clés `SENTRY_DSN` et
`SENTRY_ENVIRONMENT`. Sans DSN, aucune télémétrie n’est activée.

## Télémétrie

Rustrak reçoit les erreurs et exceptions, des événements de début et de fin de
partie, ainsi que le score final. L’application ne renseigne aucun compte ou
identifiant de joueur et n’enregistre ni captures d’écran ni replays. Les
remontées peuvent échouer en l’absence de réseau sans gêner le jeu ni
l’enregistrement du record.

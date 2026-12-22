# Color Game

Repère la nuance différente dans ce jeu Flutter hors ligne.

- **Survival** commence avec trois vies. Une erreur ou un chrono à zéro coûte une vie.
- **Time Attack** commence avec dix secondes. Chaque plateau réussi rapporte un point et une seconde.

Choisis un plateau **Normal**, **2×2** ou **Mirror**. Les aperçus de la fenêtre
« Nouvelle partie » montrent les gestes à réaliser. La page « Personnalisation »
permet de tester les palettes et les animations ensemble.

Le jeu conserve sur l’appareil les trois meilleures parties de chaque mode,
tous plateaux confondus, ainsi que le record de chaque combinaison de mode et
de plateau.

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
Les builds de développement s’installent séparément sous le nom **Color Game Dev**
et disposent de leurs propres données. L’APK de release utilise la clé de
développement locale. Pour que les mises à jour Android conservent les données,
les builds successifs doivent utiliser la même clé de signature.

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

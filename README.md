# Color Game

Repère la nuance différente dans ce jeu Flutter hors ligne.

- **Survival** commence avec trois vies. Une erreur ou un chrono à zéro coûte une vie.
- **Time Attack** commence avec dix secondes. Chaque plateau réussi rapporte un point et une seconde.

Choisis un plateau **Normal**, **2×2** ou **Mirror**. Les aperçus de la fenêtre
« Nouvelle partie » montrent les gestes à réaliser. La page « Personnalisation »
permet de tester les palettes et les animations ensemble.

La page « Meilleurs scores » affiche le record de chaque plateau dans les deux
modes, soit six records enregistrés sur l’appareil. Un tiret indique qu’aucun
point n’a encore été marqué pour cette combinaison.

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
et disposent de leurs propres données.

### Publier une version

Pousse les changements sur `main`, puis crée un tag de version sur ce commit.
Exemple pour la première version avec la clé de production dédiée :

```sh
git push origin main
git tag v1.1.1
git push origin v1.1.1
```

Utilise une nouvelle version supérieure à la précédente au format `vX.Y.Z`.
Chaque composante est un entier de 0 à 999 sans zéro initial et X commence à 1.
Le tag fournit le nom de version et le code Android (`X × 1 000 000 + Y × 1 000 + Z`).
Le workflow [Android release](https://github.com/SimonMeia/color-game/actions/workflows/android-release.yml)
vérifie le commit, analyse le projet, lance les tests, compile l’APK et vérifie
sa signature. Il publie ensuite l’APK et son empreinte SHA-256 sur GitHub Releases.

Pour tester sans publier, lance **Actions → Android release → Run workflow** sur
`main`. Ce test utilise le nom de version de `pubspec.yaml`. L’artefact
`signed-apk` reste disponible pendant un jour.

### Signature

La commande locale `flutter build apk --release` génère une APK non signée.
Seule l’étape de signature utilise les secrets de l’environnement
`android-production`. Conserve une sauvegarde indépendante du fichier PKCS#12
(alias `color-game`) et de son mot de passe. Ne les ajoute jamais au dépôt.
Les secrets `ANDROID_KEYSTORE_BASE64` et `ANDROID_STORE_PASSWORD` permettent de
restaurer la configuration du workflow à partir de cette sauvegarde.

Les APK 1.0.0 et 1.1.0 utilisaient des clés de développement différentes.
Android ne peut pas les mettre à jour directement avec cette nouvelle signature.
Une désinstallation efface les données locales.

Pour une compilation avec Rustrak, passer un fichier de configuration local à
`--dart-define-from-file`, avec les clés `SENTRY_DSN` et
`SENTRY_ENVIRONMENT`. Sans DSN, aucune télémétrie n’est activée.

## Télémétrie

Rustrak reçoit les erreurs et exceptions, des événements de début et de fin de
partie, ainsi que le score final. L’application ne renseigne aucun compte ou
identifiant de joueur et n’enregistre ni captures d’écran ni replays. Les
remontées peuvent échouer en l’absence de réseau sans gêner le jeu ni
l’enregistrement du record.

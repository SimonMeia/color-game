# Color Game mobile

Jeu de nuances en Flutter et Dart. Le mode Classique se joue hors ligne et enregistre son record sur l’appareil. Les paliers se règlent dans `lib/game.dart`.

Depuis ce dossier, avec l’émulateur Android ou le téléphone déjà démarré :

```sh
flutter pub get
flutter devices
flutter run
```

```sh
flutter analyze
flutter test
flutter build apk --debug
```

La cible iOS se compile avec Flutter et Xcode sur macOS.

Si Flutter sélectionne le JDK 25 et que le build échoue avec Gradle 8.14,
la compilation Android peut être lancée avec le JDK 17 pour cette seule commande :

```sh
cd android
JAVA_HOME=/chemin/vers/jdk-17 ./gradlew :app:assembleDebug
```

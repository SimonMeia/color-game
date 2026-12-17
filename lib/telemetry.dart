import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

const _dsn = String.fromEnvironment('SENTRY_DSN');
const _environment = String.fromEnvironment(
  'SENTRY_ENVIRONMENT',
  defaultValue: 'development',
);
const _smokeTest = bool.fromEnvironment('SENTRY_SMOKE_TEST');

Future<void> runWithTelemetry(Future<void> Function() launch) async {
  if (_dsn.isEmpty) {
    await launch();
    return;
  }

  var launched = false;
  try {
    await SentryFlutter.init(
      (options) => options
        ..dsn = _dsn
        ..environment = _environment
        ..sendDefaultPii = false
        ..attachScreenshot = false
        ..enableAutoNativeBreadcrumbs = false
        ..enableAutoPerformanceTracing = false
        ..enableLogs = true
        ..enableMetrics = true
        ..tracesSampleRate = 0
        ..beforeSend = (event, hint) => event..user = null,
      appRunner: () async {
        launched = true;
        await launch();
        if (_smokeTest && _environment == 'validation') {
          unawaited(
            Sentry.captureException(
              StateError('Color Game V1 telemetry smoke test'),
              stackTrace: StackTrace.current,
            ),
          );
        }
      },
    );
  } catch (error) {
    if (launched) rethrow;
    // A telemetry initialization failure must not stop the game opening.
    debugPrint('Télémétrie indisponible au démarrage.');
    await launch();
  }
}

void recordGameStarted() {
  if (_dsn.isEmpty) return;
  Sentry.logger.info('game.started');
}

void recordGameCompleted(int score) {
  if (_dsn.isEmpty) return;
  Sentry.logger.info(
    'game.completed',
    attributes: {'game.score': SentryAttribute.int(score)},
  );
  Sentry.metrics.distribution('game.score', score);
}

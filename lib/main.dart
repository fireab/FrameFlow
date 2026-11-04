import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'app/app_session.dart';
import 'app/bootstrap.dart';

void main() async {
  await bootstrap();
  runApp(
    // A new ProviderScope per data space: when the active recovery key
    // changes, every provider is recreated against the new database.
    ValueListenableBuilder<int>(
      valueListenable: AppSession.instance.generation,
      builder: (context, generation, _) =>
          ProviderScope(key: ValueKey(generation), child: const FrameFlowApp()),
    ),
  );
}

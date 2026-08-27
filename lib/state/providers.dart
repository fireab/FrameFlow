import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/service_locator.dart';
import '../services/storage/entities/photo_entity.dart';
import '../services/storage/entities/settings_entity.dart';
import '../services/storage/entities/weight_entry_entity.dart';
import '../services/storage/entities/workout_log_entity.dart';
import '../services/storage/repositories/photo_repository.dart';
import '../services/storage/repositories/settings_repository.dart';
import '../services/storage/repositories/weight_entry_repository.dart';
import '../services/storage/repositories/workout_log_repository.dart';
import 'app_notifier.dart';
import 'app_state.dart';

final appNotifierProvider = NotifierProvider<AppNotifier, AppState>(
  AppNotifier.new,
);

/// Persisted domain data is exposed as its own stream, watched directly
/// from the repository — never copied into [AppState] — so a background
/// sync/backup/notification event updates the UI the moment it commits,
/// with no separate "refresh" step for the UI layer to remember to call.
final photosProvider = StreamProvider<List<PhotoEntity>>((ref) {
  return getIt<PhotoRepository>().watchAll();
});

final settingsProvider = StreamProvider<SettingsEntity>((ref) {
  return getIt<SettingsRepository>().watch();
});

final workoutCountProvider = StreamProvider<int>((ref) {
  return getIt<WorkoutLogRepository>().watchCount();
});

final workoutLogsProvider = StreamProvider<List<WorkoutLogEntity>>((ref) {
  return getIt<WorkoutLogRepository>().watchAll();
});

final weightEntriesProvider = StreamProvider<List<WeightEntryEntity>>((ref) {
  return getIt<WeightEntryRepository>().watchAll();
});

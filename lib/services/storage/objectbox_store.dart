import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../objectbox.g.dart';

/// Thin holder around the generated ObjectBox [Store]. Must be reopened
/// per isolate — the main-isolate instance created via [open] is NOT
/// usable from the `workmanager` background callback isolate, which calls
/// [open] again on its own fresh instance (ObjectBox allows multiple
/// `Store` handles onto the same file across isolates).
class ObjectBoxStore {
  final Store store;
  const ObjectBoxStore._(this.store);

  static Future<ObjectBoxStore> open() async {
    final docsDir = await getApplicationDocumentsDirectory();
    final dbDir = p.join(docsDir.path, 'frameflow-db');
    final store = await openStore(directory: dbDir);
    return ObjectBoxStore._(store);
  }

  void close() => store.close();
}

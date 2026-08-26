import 'package:connectivity_plus/connectivity_plus.dart';

/// Thin wrapper reducing `connectivity_plus`'s `List<ConnectivityResult>`
/// (one entry per active network interface) down to a single "are we
/// online at all" boolean, which is all the sync queue needs.
class ConnectivityMonitor {
  final Connectivity _connectivity;

  ConnectivityMonitor({Connectivity? connectivity})
      : _connectivity = connectivity ?? Connectivity();

  Future<bool> isOnlineNow() async {
    final results = await _connectivity.checkConnectivity();
    return _anyOnline(results);
  }

  Stream<bool> onConnectivityChanged() {
    return _connectivity.onConnectivityChanged.map(_anyOnline);
  }

  bool _anyOnline(List<ConnectivityResult> results) =>
      results.any((r) => r != ConnectivityResult.none);
}

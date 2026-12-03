import '../models/station.dart';
import 'dmc_api.dart';
import 'store.dart';

class Repository {
  final DmcApi api;
  final Store store;
  Repository(this.store, [DmcApi? api]) : api = api ?? DmcApi();

  Snapshot? _memo;
  DateTime? _memoAt;

  /// Latest published bulletin, falling back to the last one saved on the phone.
  /// Kept for 2 minutes so one screen asking for many stations makes one request.
  Future<Snapshot> snapshot({bool force = false}) async {
    final at = _memoAt;
    if (!force && _memo != null && at != null && DateTime.now().difference(at) < const Duration(minutes: 2)) {
      return _memo!;
    }
    try {
      final body = await api.fetchBody();
      final snap = DmcApi.parse(body);
      if (snap.stations.isNotEmpty) {
        await store.cacheBody(body);
        return _remember(snap);
      }
    } catch (_) {
      // fall through to the saved copy
    }
    final cached = store.cachedBody();
    if (cached != null) {
      try {
        final snap = DmcApi.parse(cached);
        if (snap.stations.isNotEmpty) return _remember(snap);
      } catch (_) {}
    }
    throw Exception('Could not load river levels. Check your internet connection.');
  }

  Snapshot _remember(Snapshot s) {
    _memo = s;
    _memoAt = DateTime.now();
    return s;
  }

  Future<List<Station>> stations() async => (await snapshot()).stations;

  Future<List<Station>> watchedStations() async {
    final keys = store.watched.toSet();
    if (keys.isEmpty) return const [];
    return (await stations()).where((s) => keys.contains(s.deviceKey)).toList();
  }

  Future<StationState> state(Station s) async {
    if (store.demoMode) {
      final stage = FloodStatus.values.firstWhere((e) => e.name == store.demoStage, orElse: () => FloodStatus.normal);
      return StationState(s, DemoData.readingsFor(s, forceStatus: stage == FloodStatus.normal ? null : stage));
    }
    try {
      final snap = await snapshot();
      final pts = snap.readings[s.deviceKey] ?? const <Reading>[];
      return StationState(s, pts, error: pts.isEmpty ? 'No reading in the latest bulletin' : null);
    } catch (e) {
      return StationState(s, const [], error: '$e'.replaceFirst('Exception: ', ''));
    }
  }

  Future<List<StationState>> watchedStates() async {
    final list = await watchedStations();
    return Future.wait(list.map(state));
  }
}

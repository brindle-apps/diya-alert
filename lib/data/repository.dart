import '../models/station.dart';
import 'rivernet_api.dart';
import 'store.dart';

class Repository {
  final RiverNetApi api;
  final Store store;
  Repository(this.store, [RiverNetApi? api]) : api = api ?? RiverNetApi();

  /// Live station list, falling back to the last list saved on the phone.
  Future<List<Station>> stations() async {
    try {
      final body = await api.fetchStationsBody();
      final list = RiverNetApi.parseStations(body);
      if (list.isNotEmpty) {
        await store.cacheStationsJson(body);
        return list;
      }
    } catch (_) {
      // fall through to cache
    }
    final cached = store.cachedStations();
    if (cached.isEmpty) {
      throw Exception('Could not load river gauges. Check your internet connection.');
    }
    return cached;
  }

  Future<List<Station>> watchedStations() async {
    final keys = store.watched.toSet();
    if (keys.isEmpty) return const [];
    final all = await stations();
    return all.where((s) => keys.contains(s.deviceKey)).toList();
  }

  Future<StationState> state(Station s) async {
    if (store.demoMode) return StationState(s, DemoData.readingsFor(s));
    try {
      return StationState(s, await api.fetchReadings(s));
    } catch (e) {
      return StationState(s, const [], error: '$e'.replaceFirst('Exception: ', ''));
    }
  }

  Future<List<StationState>> watchedStates() async {
    final list = await watchedStations();
    return Future.wait(list.map(state));
  }
}

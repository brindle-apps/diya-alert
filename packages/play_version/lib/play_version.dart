import 'package:flutter/services.dart';

const _channel = MethodChannel('lk.diyaalert/play_version');

/// The version code of a newer version on Google Play, or 0 when this one is the newest.
/// Unlike in_app_update, which needs the app on screen, this also works from the background check.
/// Throws when Play cannot say: no connection, or a copy not installed from Play.
Future<int> newerPlayVersion() async => await _channel.invokeMethod<int>('newer') ?? 0;

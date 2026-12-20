import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;

import '../../data/run_tracking_map_tile_client.dart';

/// Keeps successful tiles and the map camera intact during network outages.
class LiveMapTiles extends StatefulWidget {
  const LiveMapTiles({super.key, this.tileProvider});
  final TileProvider? tileProvider;

  @override
  State<LiveMapTiles> createState() => _LiveMapTilesState();
}

class _LiveMapTilesState extends State<LiveMapTiles>
    with WidgetsBindingObserver {
  final _client = MapTileClient(http.Client());
  late final _layer = TileLayer(
    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    userAgentPackageName: 'com.trailhead.mobile',
    tileProvider:
        widget.tileProvider ?? NetworkTileProvider(httpClient: _client),
    errorTileCallback: _onFailure,
  );

  final _pending = Map<TileImage, Timer?>.identity();
  final _attempts = Expando<int>();
  bool _visible = false;
  bool _foreground = true;
  bool get _active => _visible && _foreground;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final state = WidgetsBinding.instance.lifecycleState;
    _foreground = state == null || state == AppLifecycleState.resumed;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = TickerMode.valuesOf(context).enabled;
    if (_visible == visible) return;
    _visible = visible;
    _syncRetries();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final foreground = state == AppLifecycleState.resumed;
    if (foreground == _foreground) return;
    _foreground = foreground;
    _syncRetries();
  }

  void _onFailure(TileImage tile, Object error, StackTrace? stack) {
    if (!mounted ||
        tile.cancelLoading.isCompleted ||
        _pending.containsKey(tile)) {
      return;
    }
    if (error is NetworkImageLoadException &&
        error.statusCode >= 400 &&
        error.statusCode < 500 &&
        error.statusCode != 408) {
      return;
    }
    final attempt = _attempts[tile] ?? 0;
    _attempts[tile] = attempt + 1;
    if (attempt == 0) {
      tile.cancelLoading.future.then((_) => _pending.remove(tile)?.cancel());
    }
    // A weak attempt counter avoids retaining tiles after a pan or zoom.
    final delay = Duration(seconds: attempt >= 4 ? 30 : 2 << attempt);
    _pending[tile] = _active ? Timer(delay, () => _retry(tile)) : null;
  }

  void _syncRetries() {
    for (final tile in _pending.keys) {
      _pending[tile]?.cancel();
      _pending[tile] = _active
          ? Timer(Duration.zero, () => _retry(tile))
          : null;
    }
  }

  void _retry(TileImage tile) {
    _pending.remove(tile);
    if (mounted &&
        _active &&
        !tile.cancelLoading.isCompleted &&
        tile.loadError) {
      tile.load();
    }
  }

  @override
  Widget build(BuildContext context) => _layer;

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    for (final timer in _pending.values) {
      timer?.cancel();
    }
    _pending.clear();
    _client.close();
    super.dispose();
  }
}

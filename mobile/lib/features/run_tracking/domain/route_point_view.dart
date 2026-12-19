import 'dart:collection';
import 'package:latlong2/latlong.dart';

/// Read-only range over a fixed or append-only route. The captured end keeps
/// an older frame stable when a later GPS fix extends the source buffer.
class RoutePointView extends ListBase<LatLng> {
  RoutePointView(
    this._source, {
    int start = 0,
    int? end,
    List<LatLng> before = const [],
    List<LatLng> after = const [],
  }) : _start = start,
       _end = RangeError.checkValidRange(start, end, _source.length),
       _before = before,
       _after = after;

  final List<LatLng> _source, _before, _after;
  final int _start, _end;

  @override
  int get length => _before.length + _end - _start + _after.length;

  @override
  LatLng operator [](int index) {
    RangeError.checkValidIndex(index, this);
    if (index < _before.length) return _before[index];
    final offset = _start + index - _before.length;
    return offset < _end ? _source[offset] : _after[offset - _end];
  }

  @override
  set length(int value) => throw UnsupportedError('Immutable route');

  @override
  void operator []=(int index, LatLng value) =>
      throw UnsupportedError('Immutable route');
}

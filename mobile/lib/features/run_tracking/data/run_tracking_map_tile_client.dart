import 'dart:async';

import 'package:http/http.dart' as http;

/// Limits stalled map GETs without changing the timeout of other app traffic.
class MapTileClient extends http.BaseClient {
  MapTileClient(
    this._client, {
    this.timeoutDuration = const Duration(seconds: 15),
  });
  final http.Client _client;
  final Duration timeoutDuration;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final timeout = Completer<void>();
    final abort = request is http.Abortable ? request.abortTrigger : null;
    final tile = http.AbortableRequest(
      'GET',
      request.url,
      abortTrigger: abort == null
          ? timeout.future
          : Future.any([abort, timeout.future]),
    )..headers.addAll(request.headers);

    try {
      final response = await _client.send(tile).timeout(timeoutDuration);
      return http.StreamedResponse(
        _read(response.stream, timeout),
        response.statusCode,
        contentLength: response.contentLength,
        headers: response.headers,
        request: response.request,
        reasonPhrase: response.reasonPhrase,
      );
    } on TimeoutException {
      timeout.complete();
      rethrow;
    } on http.ClientException catch (error) {
      _handleFailure(error);
    }
  }

  Stream<List<int>> _read(Stream<List<int>> stream, Completer<void> timeout) =>
      stream
          .timeout(
            timeoutDuration,
            onTimeout: (sink) {
              timeout.complete();
              sink.addError(
                TimeoutException('Map tile stalled', timeoutDuration),
              );
              sink.close();
            },
          )
          .handleError(
            _handleFailure,
            test: (error) => error is http.ClientException,
          );

  // flutter_map treats "closed" client errors as an intentional cancellation
  // and substitutes a transparent tile, even when a remote connection dropped.
  Never _handleFailure(Object error) {
    if (error is! http.ClientException ||
        error is http.RequestAbortedException ||
        !error.message.contains('closed')) {
      throw error;
    }
    throw http.ClientException('Map tile transport failure', error.uri);
  }

  @override
  void close() => _client.close();
}

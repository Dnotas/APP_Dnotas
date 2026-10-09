import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';

typedef Responder = ResponseBody Function(RequestOptions req);

class FakeAdapter implements HttpClientAdapter {
  FakeAdapter(this.responder);
  final Responder responder;
  final List<RequestOptions> chamadas = [];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    chamadas.add(options);
    return responder(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody respJson(int status, Object body) => ResponseBody.fromString(
      jsonEncode(body), status,
      headers: {Headers.contentTypeHeader: [Headers.jsonContentType]},
    );

ResponseBody respBytes(int status, List<int> data, String contentType) => ResponseBody.fromBytes(
      data, status,
      headers: {Headers.contentTypeHeader: [contentType]},
    );

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:dnotas_app/services/api_service.dart';

void main() {
  group('ApiService.sendMessage — anexo', () {
    late Directory tempDir;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('api_service_chat_test');
    });

    tearDown(() {
      tempDir.deleteSync(recursive: true);
    });

    test('áudio .m4a é enviado com content-type real, não octet-stream', () async {
      final arquivo = File('${tempDir.path}/audio.m4a');
      arquivo.writeAsBytesSync([1, 2, 3, 4]);

      String corpoMultipart = '';
      final mockClient = MockClient.streaming((request, bodyStream) async {
        final bytes = await bodyStream.toBytes();
        corpoMultipart = latin1.decode(bytes);
        return http.StreamedResponse(
          Stream.value(utf8.encode(json.encode({
            'success': true,
            'data': {'mensagem_id': 'm1'},
          }))),
          200,
        );
      });

      await http.runWithClient(() async {
        await ApiService.sendMessage(
          conversationId: 'c1',
          cnpj: '12345678900000',
          content: '🎤 Áudio',
          file: arquivo,
          tipoConteudo: 'audio',
        );
      }, () => mockClient);

      expect(corpoMultipart, isNot(contains('application/octet-stream')));
    });
  });
}

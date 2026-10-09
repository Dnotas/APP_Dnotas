import 'dart:io';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../data/models.dart';

/// Grava o documento na pasta temporária e abre a folha de compartilhamento nativa.
/// `origem` posiciona o popover no iPad.
Future<void> compartilharDocumento(Documento d, {Rect? origem}) async {
  final dir = await getTemporaryDirectory();
  final arquivo = File('${dir.path}/${d.nomeArquivo}');
  await arquivo.writeAsBytes(d.bytes, flush: true);
  await SharePlus.instance.share(ShareParams(
    files: [XFile(arquivo.path, mimeType: d.mimeType)],
    subject: d.nomeArquivo,
    sharePositionOrigin: origem,
  ));
}

/// Retângulo global do widget de `context` (para `sharePositionOrigin`).
Rect? origemDe(BuildContext context) {
  final box = context.findRenderObject();
  if (box is! RenderBox || !box.hasSize) return null;
  return box.localToGlobal(Offset.zero) & box.size;
}

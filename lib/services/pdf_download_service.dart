import 'dart:typed_data';

import 'pdf_download_service_stub.dart'
    if (dart.library.html) 'pdf_download_service_web.dart';

class PdfDownloadService {
  /// Baixa ou abre o PDF de forma nativa e segura para a plataforma atual.
  static Future<void> baixarPdf(Uint8List bytes, String filename) async {
    await downloadPdf(bytes, filename);
  }
}

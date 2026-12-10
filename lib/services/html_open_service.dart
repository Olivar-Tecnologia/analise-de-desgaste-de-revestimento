import 'html_open_service_stub.dart'
    if (dart.library.html) 'html_open_service_web.dart';

class HtmlOpenService {
  /// Abre a página HTML gerada no navegador para que o usuário possa
  /// editar informações, adicionar/excluir KPIs e imprimir ou salvar em PDF.
  static Future<void> abrirHtml(String htmlContent, String filename) async {
    await openHtml(htmlContent, filename);
  }
}

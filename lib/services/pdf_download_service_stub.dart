import 'dart:typed_data';
import 'package:printing/printing.dart';

Future<void> downloadPdf(Uint8List bytes, String filename) async {
  await Printing.layoutPdf(
    onLayout: (format) async => bytes,
    name: filename,
  );
}

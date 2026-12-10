import 'package:flutter_test/flutter_test.dart';
import 'package:revestimento_app/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('RevestimentoApp smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const RevestimentoApp());
    await tester.pumpAndSettle();

    // Verifica se os elementos principais da tela carregaram
    expect(find.text('Vida Útil de Revestimento'), findsOneWidget);
    expect(find.text('Dashboard Geral'), findsOneWidget);
    expect(find.text('Revestimentos Ativos'), findsOneWidget);
    expect(find.text('Histórico de Trocas'), findsOneWidget);
    expect(find.text('BRITADORES EM OPERAÇÃO'), findsOneWidget);
  });
}

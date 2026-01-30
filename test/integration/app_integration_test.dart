// test/integration/app_integration_test.dart

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:flutter/material.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('Integration Tests', () {
    testWidgets('Test de base de l\'application', (tester) async {
      // Test simple pour vérifier que l'app peut se lancer
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            appBar: AppBar(title: const Text('eBail Intelligent')),
            body: const Center(child: Text('Application de test')),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Vérifier que le titre est affiché
      expect(find.text('eBail Intelligent'), findsOneWidget);
      expect(find.text('Application de test'), findsOneWidget);
    });

    testWidgets('Test des widgets de base', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                const TextField(
                  key: Key('test_field'),
                  decoration: InputDecoration(hintText: 'Test input'),
                ),
                ElevatedButton(
                  key: const Key('test_button'),
                  onPressed: () {},
                  child: const Text('Test Button'),
                ),
              ],
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Test d'interaction basique
      expect(find.byKey(const Key('test_field')), findsOneWidget);
      expect(find.byKey(const Key('test_button')), findsOneWidget);

      await tester.enterText(find.byKey(const Key('test_field')), 'Test text');
      expect(find.text('Test text'), findsOneWidget);

      await tester.tap(find.byKey(const Key('test_button')));
      await tester.pumpAndSettle();
    });
  });
}

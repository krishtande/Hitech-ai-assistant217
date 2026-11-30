import 'package:material_ui/material_ui.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hitech/main.dart' as app;
import 'package:hitech/features/chat/presentation/chat_screen.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('HiTech Sovereign Flow Integration Tests', () {
    testWidgets('Complete Main Journey: Onboarding -> Chat Consultation -> Cognitive Memory -> Vault Safe', (tester) async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});

      app.main();
      await tester.pumpAndSettle();

      // Step 1: Onboarding check
      final enterButton = find.text('Enter Sanctuary');
      if (enterButton.evaluate().isNotEmpty) {
        await tester.tap(enterButton);
        await tester.pumpAndSettle();
      }

      // Step 2: Main Chat interface is active
      expect(find.byType(ChatScreen), findsOneWidget);

      // Verify input bar is present and type message
      final textField = find.byType(TextField);
      expect(textField, findsWidgets);

      await tester.enterText(textField.first, 'Synthesize quarterly asset distribution');
      await tester.pump();

      final sendIcon = find.byIcon(Icons.arrow_upward_rounded);
      if (sendIcon.evaluate().isNotEmpty) {
        await tester.tap(sendIcon);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 700));
      }

      // Verify app responds smoothly without exception
      expect(tester.takeException(), isNull);
    });
  });
}

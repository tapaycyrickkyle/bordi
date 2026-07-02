import 'package:bh_management/widgets/payment_confirm_modal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'Payment confirm modal renders due months without extra controls',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1440, 2200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () {
                    showDialog<void>(
                      context: context,
                      builder: (_) => PaymentConfirmModal(
                        boarderName: 'Juan Dela Cruz',
                        payments: const [
                          {'id': 1, 'amount': 3500.0, 'due_date': '2026-06-15'},
                          {'id': 2, 'amount': 3500.0, 'due_date': '2026-07-15'},
                        ],
                      ),
                    );
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.text('Record Payment'), findsOneWidget);
      expect(find.text('June 2026'), findsOneWidget);
      expect(find.text('July 2026'), findsOneWidget);
      expect(find.text('Show all months'), findsNothing);
      expect(find.text('Show due month only'), findsNothing);
      expect(find.text('Select all'), findsNothing);
    },
  );
}

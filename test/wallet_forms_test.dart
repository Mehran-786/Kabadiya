import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kabadiaapp/models/wallet.dart';
import 'package:kabadiaapp/screens/collector/topup_screen.dart';
import 'package:kabadiaapp/screens/common/withdraw_screen.dart';
import 'package:kabadiaapp/utils/validators.dart';

void main() {
  testWidgets('Top-up form shows an error for every missing field', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: TopupScreen()));
    await tester.tap(find.text('Submit request'));
    await tester.pump();
    expect(find.text('Enter the amount'), findsOneWidget);
    expect(find.text('Sender name is required'), findsOneWidget);
    expect(find.text('Transaction ID is required'), findsOneWidget);
    expect(find.text('Payment screenshot is required'), findsOneWidget);
  });

  testWidgets('Top-up form rejects an amount of zero', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: TopupScreen()));
    await tester.enterText(find.widgetWithText(TextFormField, 'Amount (Rs)'), '0');
    await tester.tap(find.text('Submit request'));
    await tester.pump();
    expect(find.text('Amount must be greater than zero'), findsOneWidget);
  });

  testWidgets('Withdraw form: Easypaisa needs a mobile number, bank needs a bank name', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: WithdrawScreen(balance: 500)));
    expect(find.text('Easypaisa'), findsOneWidget);
    expect(find.text('JazzCash'), findsOneWidget);
    expect(find.text('Bank account'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextFormField, 'Amount to withdraw (Rs)'), '900');
    await tester.enterText(find.widgetWithText(TextFormField, 'Account holder name'), 'Ali');
    await tester.enterText(find.widgetWithText(TextFormField, 'Easypaisa account number'), '123');
    await tester.scrollUntilVisible(find.text('Request withdrawal'), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Request withdrawal'));
    await tester.pump();
    expect(find.textContaining('More than your balance'), findsOneWidget);
    expect(find.text('Enter the 11 digit number, like 03001234567'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Bank account'), -200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Bank account'));
    await tester.pump();
    expect(find.text('Bank name'), findsOneWidget);
    expect(find.text('Account number or IBAN'), findsOneWidget);
  });

  test('Validators', () {
    expect(Validators.amount('100.5'), isNull);
    expect(Validators.amount('-5'), isNotNull);
    expect(Validators.amount('abc'), isNotNull);
    expect(Validators.mobileAccount('0300 1234567'), isNull);
    expect(Validators.mobileAccount('0300123'), isNotNull);
    expect(Validators.bankAccount('PK36SCBL0000001123456702'), isNull);
    expect(Validators.bankAccount('12'), isNotNull);
  });

  test('Wallet models read the new fields', () {
    final w = Withdrawal.fromMap({
      'id': 'w1', 'user_id': 'u1', 'amount': 300, 'method': 'bank', 'account_title': 'Ali',
      'account_number': 'PK36SCBL0000001123456702', 'bank_name': 'HBL', 'status': 'requested',
      'created_at': '2026-12-20T10:00:00+00:00', 'profiles': {'full_name': 'Ali', 'email': 'a@b.c', 'phone': ''},
    });
    expect(w.methodName, 'Bank account');
    expect(w.accountLine, 'HBL, PK36SCBL0000001123456702');
    final l = LedgerEntry.fromMap({'id': 1, 'amount': -5, 'kind': 'refund', 'note': '', 'reference': 'REF-1', 'created_at': null});
    expect(l.kindText, 'Refund');
    expect(l.reference, 'REF-1');
    final t = TopupRequest.fromMap({
      'id': 't1', 'collector_id': 'c1', 'amount': 1500, 'sender_name': 'Ali', 'transaction_id': 'TXN1',
      'screenshot_path': 'c1/a.jpg', 'status': 'pending', 'created_at': '2026-12-20T10:00:00+00:00',
      'profiles': {'full_name': 'Col', 'email': 'c@x.y', 'phone': '0300'},
    });
    expect(t.collector.name, 'Col');
    expect(t.status, 'pending');
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kabadiaapp/screens/auth/login_screen.dart';
import 'package:kabadiaapp/screens/auth/register_screen.dart';
import 'package:kabadiaapp/screens/auth/welcome_screen.dart';
import 'package:kabadiaapp/widgets/math_captcha.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Login form shows validation errors when empty', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Kabadiya'), findsOneWidget);
    await tester.ensureVisible(find.text('Log in'));
    await tester.tap(find.text('Log in'));
    await tester.pump();
    expect(find.text('Enter your email'), findsOneWidget);
    expect(find.text('Enter your password'), findsOneWidget);
    expect(find.text('Solve the sum to continue'), findsOneWidget);
  });

  testWidgets('Login CAPTCHA refuses a wrong answer and accepts the right one', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
    await tester.pumpAndSettle();
    final captcha = tester.state<MathCaptchaState>(find.byType(MathCaptcha));
    final answer = find.descendant(of: find.byType(MathCaptcha), matching: find.byType(TextFormField));
    await tester.enterText(answer, '${captcha.expected + 1}');
    await tester.ensureVisible(find.text('Log in'));
    await tester.tap(find.text('Log in'));
    await tester.pump();
    expect(find.text('Wrong answer, try the new sum'), findsOneWidget);
    await tester.pump(); // the new sum appears and the box is emptied
    await tester.enterText(answer, '${captcha.expected}');
    await tester.ensureVisible(find.text('Log in'));
    await tester.tap(find.text('Log in'));
    await tester.pump();
    expect(find.text('Wrong answer, try the new sum'), findsNothing);
    expect(find.text('Solve the sum to continue'), findsNothing);
  });

  testWidgets('Register form checks password length and business fields', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: RegisterScreen()));
    await tester.tap(find.text('Business'));
    await tester.pump();
    expect(find.text('Business name'), findsOneWidget);
    await tester.ensureVisible(find.text('Register'));
    await tester.tap(find.text('Register'));
    await tester.pump();
    expect(find.text('Enter the business name'), findsOneWidget);
    expect(find.text('Password must be at least 8 characters'), findsOneWidget);
  });

  testWidgets('Tutorial has three slides and finishes with Get started', (tester) async {
    var done = false;
    await tester.pumpWidget(MaterialApp(home: WelcomeScreen(role: 'collector', onDone: () => done = true)));
    expect(find.text('Browse'), findsOneWidget); // step chips
    expect(find.text('Top up'), findsOneWidget);
    expect(find.text('Pickup'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Get started'), findsOneWidget);
    await tester.tap(find.text('Get started'));
    expect(done, isTrue);
  });
}

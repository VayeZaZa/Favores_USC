import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:favores_usc/config/app_theme.dart';
import 'package:favores_usc/screens/auth/welcome_screen.dart';

void main() {
  testWidgets('la bienvenida lleva a iniciar sesión y a crear cuenta', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const WelcomeScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Tu universidad'), findsOneWidget);

    await tester.tap(find.text('Comenzar'));
    await tester.pumpAndSettle();
    expect(find.text('Correo electrónico'), findsOneWidget);

    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Crear cuenta'));
    await tester.pumpAndSettle();
    expect(find.text('Datos personales'), findsOneWidget);
  });
}

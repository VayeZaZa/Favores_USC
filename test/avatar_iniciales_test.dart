import 'package:favores_usc/screens/favores/widgets/favor_presentacion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('el avatar sin foto usa las iniciales de las dos primeras palabras', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Column(
          children: [
            FavorAvatar(foto: '', nombre: 'Estudiante USC'),
            FavorAvatar(foto: '', nombre: 'Jesús'),
          ],
        ),
      ),
    );

    expect(find.text('EU'), findsOneWidget);
    expect(find.text('J'), findsOneWidget);
  });
}

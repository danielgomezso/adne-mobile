import 'package:adne/core/brand.dart';
import 'package:adne/data/app_state.dart';
import 'package:adne/data/local_store.dart';
import 'package:adne/presentation/academic/important_documents.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class UnusedStore extends Fake implements LocalStore {}

void main() {
  testWidgets('Document fields and actions fit above a phone keyboard', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    final state = AppState(UnusedStore());
    addTearDown(state.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: brandTheme(),
        home: Scaffold(body: ImportantDocuments(state)),
      ),
    );
    await tester.tap(find.text('Important documents'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New document'));
    await tester.pumpAndSettle();

    final type = find.byType(DropdownButtonFormField<String>);
    final content = find.byType(TextFormField).last;
    expect(tester.getRect(type).bottom, lessThan(tester.getRect(content).top));
    await tester.enterText(content, 'First line\nSecond line\nThird line');
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.widgetWithText(FilledButton, 'Save')).bottom,
      lessThanOrEqualTo(340),
    );
    expect(tester.takeException(), isNull);
  });
}

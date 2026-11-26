import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:borderless_local_assistant/app_language.dart';
import 'package:borderless_local_assistant/practical_guides.dart';

class LibraryBundle extends CachingAssetBundle {
  @override
  Future<String> loadString(String key, {bool cache = true}) => SynchronousFuture(
    key == 'assets/travel/credits.json' ? '[]' : File(key).readAsStringSync());
  @override
  Future<ByteData> load(String key) => throw UnsupportedError('Use loadString');
}

void main() {
  setUp(() => AppLanguage.code = 'en');
  test('Native and website share valid bilingual guide data', () {
    final raw = File('assets/guide_library.json').readAsStringSync();
    expect(File('../src/main/resources/web/guide_library.json').readAsStringSync(), raw);
    final rows = (jsonDecode(raw) as Map)['items'] as List;
    expect(rows.length, 64);
    expect(rows.map((e) => e['id']).toSet().length, rows.length);
    for (final row in rows) {
      expect(['local','rules','students'], contains(row['topic']));
      for (final field in ['title','body']) {
        expect(row[field]['en'], isNotEmpty);
        expect(row[field]['bn'], isNotEmpty);
      }
      if (row['kind'] == 'country') {
        expect(Uri.parse(row['source']).scheme, 'https');
        expect(row['checked'], '2026-11-26');
      } else {
        expect(row['country'], isEmpty);
      }
    }
  });

  Future<void> open(WidgetTester tester, GuideTopic topic, String country) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(
      child: PracticalGuides(topic: topic, country: country, bundle: LibraryBundle())))));
    await tester.pumpAndSettle();
  }
  testWidgets('Rules search filters cards and expands the matched sourced rule', (tester) async {
    await open(tester, GuideTopic.rules, 'Singapore');
    expect(find.text('17 guide cards · tap to read'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'vapes');
    await tester.pumpAndSettle();
    expect(find.text('1 guide cards · tap to read'), findsOneWidget);
    expect(find.text('Vapes are prohibited'), findsOneWidget);
    expect(find.text('Passport and visa copies'), findsNothing);
    final tile=find.widgetWithText(ExpansionTile, 'Vapes are prohibited');
    await tester.ensureVisible(tile);
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(find.textContaining('Do not bring, possess or use vapes'), findsOneWidget);
    expect(find.text('Read official source'), findsOneWidget);
  });
  testWidgets('Country-only filter does not show another country rules', (tester) async {
    await open(tester, GuideTopic.rules, 'Japan');
    final chip=find.widgetWithText(FilterChip, 'Country notes only');
    await tester.ensureVisible(chip);
    await tester.tap(chip);
    await tester.pumpAndSettle();
    // Five new cards plus the preserved JNTO country note from the earlier library.
    expect(find.text('6 guide cards · tap to read'), findsOneWidget);
    expect(find.text('Carry the required ID'), findsOneWidget);
    expect(find.text('Vapes are prohibited'), findsNothing);
    expect(find.text('Passport and visa copies'), findsNothing);
  });
  testWidgets('Unsupported country retains general preparation and an honest coverage note', (tester) async {
    await open(tester, GuideTopic.students, 'Bangladesh');
    expect(find.text('12 guide cards · tap to read'), findsOneWidget);
    expect(find.text('Understand your own visa conditions'), findsOneWidget);
    expect(find.textContaining('Country-specific notes for this topic are not available'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

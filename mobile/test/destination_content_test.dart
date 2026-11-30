import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:borderless_local_assistant/destination_content.dart';

void main() {
  final data = jsonDecode(File('assets/destinations.json').readAsStringSync()) as List;
  final catalogue = data.expand((country) => (country['cities'] as List).map(
      (city) => <String, dynamic>{...Map<String, dynamic>.from(city), 'country': country['country']})).toList();
  test('Old Osaka directory bookmarks regain sights, food and transport', () {
    final city = enrichDestination({'name':'Ōsaka', 'country':'Japan', 'directory':true,
      'directoryId':'JP|old', 'sights':[], 'foods':[], 'transit':[]}, catalogue);
    expect(city['sights'], containsAll(['Osaka Castle', 'Dotonbori']));
    expect(city['foods'], containsAll(['Takoyaki', 'Okonomiyaki', 'Kushikatsu']));
    expect((city['transit'] as List).length, greaterThanOrEqualTo(3));
    expect(city['directoryId'], 'JP|old');
    expect(city['directory'], false);
  });
  test('Same-name cities in another country do not inherit Osaka content', () {
    final city = {'name':'Osaka', 'country':'Other', 'sights':[], 'foods':[], 'transit':[]};
    expect(enrichDestination(city, catalogue)['sights'], isEmpty);
  });
  test('Existing content is retained without duplicating a sight', () {
    final city = enrichDestination({'name':'Osaka','country':'Japan',
      'sights':['Osaka Castle','My saved place'],'foods':[],'transit':[]}, catalogue);
    expect((city['sights'] as List).where((s) => s == 'Osaka Castle').length, 1);
    expect(city['sights'], contains('My saved place'));
  });
}

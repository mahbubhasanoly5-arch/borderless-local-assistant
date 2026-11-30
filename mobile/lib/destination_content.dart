// Directory rows describe locations. Enrich them with bundled travel content
// before opening a guide, including records saved by an older app version.
String destinationNameKey(Object? value) => value.toString().toLowerCase()
    .replaceAll('ō', 'o').replaceAll('Ō', 'o')
    .replaceAll(RegExp(r'[^a-z0-9\u0080-\uffff]'), '');

Map<String, dynamic> enrichDestination(Map<String, dynamic> city,
    Iterable<Map<String, dynamic>> catalogue) {
  final names = [city['name'], city['alternateName']]
      .where((name) => name != null && name.toString().isNotEmpty)
      .map(destinationNameKey).toSet();
  final matches = catalogue.where((entry) =>
      destinationNameKey(entry['country']) == destinationNameKey(city['country']) &&
      names.contains(destinationNameKey(entry['name'])));
  if (matches.length != 1) return city;
  final known = matches.single;
  return {
    ...city,
    if (known['sources'] != null) 'sources': known['sources'],
    for (final field in ['sights', 'foods', 'transit'])
      field: {
        ...List<String>.from(known[field] as List? ?? const []),
        ...List<String>.from(city[field] as List? ?? const []),
      }.toList(),
    if ((known['sights'] as List? ?? const []).isNotEmpty) 'directory': false,
  };
}

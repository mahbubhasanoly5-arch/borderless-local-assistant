// Main native home screen: destination search, saved/recent cities, location and bottom navigation.
import 'travel_cover.dart';
import 'travel_scenery.dart';
import 'country_scenery.dart';
import 'destination_content.dart';
import 'practical_guides.dart';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'server_settings.dart';
import 'world_directory.dart';
import 'city_visuals.dart';
import 'travel_checklist.dart';
import 'app_language.dart';
import 'account.dart';
import 'place_details.dart';

// A callback lets Home open a city without importing the root app and creating a circular dependency.
typedef OpenCity = void Function(
  BuildContext context,
  Map<String, dynamic> city,
  bool bangla,
  String api,
  int section,
);

class NativeHome extends StatefulWidget {
  const NativeHome({super.key, required this.openCity});
  final OpenCity openCity;
  @override
  State<NativeHome> createState() => _NativeHomeState();
}

class _NativeHomeState extends State<NativeHome> {
  // Controllers keep typed text and scroll position across rebuilds; dispose them when Home is removed.
  final _search = TextEditingController();
  final _scroll = ScrollController();
  List<Map<String, dynamic>> _cities = [];
  // A Set prevents duplicate bookmarks; Recent stays ordered in a List.
  Set<String> _saved = {};
  List<String> _recent = [];
  int _section = 0;
  List<Map<String, dynamic>> _directory = [];
  List<Map<String, dynamic>> _storedDirectory = [];
  bool _savingLibrary = false;
  bool _directoryLoading = false;
  String? _directoryError;
  int _directoryRequest = 0;
  // Map readable country names to two-letter codes used by the bundled city directory.
  final _countryCodes = <String, String>{
    'Bangladesh': 'BD',
    'Australia': 'AU',
    'Canada': 'CA',
    'China': 'CN',
    'Egypt': 'EG',
    'France': 'FR',
    'Germany': 'DE',
    'Greece': 'GR',
    'India': 'IN',
    'Indonesia': 'ID',
    'Italy': 'IT',
    'Japan': 'JP',
    'Malaysia': 'MY',
    'Mexico': 'MX',
    'Myanmar': 'MM',
    'Morocco': 'MA',
    'Portugal': 'PT',
    'Singapore': 'SG',
    'South Korea': 'KR',
    'Spain': 'ES',
    'Thailand': 'TH',
    'Türkiye': 'TR',
    'United Arab Emirates': 'AE',
    'United Kingdom': 'GB',
    'United States': 'US',
    'Vietnam': 'VN',
    'Argentina': 'AR',
    'Austria': 'AT',
    'Brazil': 'BR',
    'Cambodia': 'KH',
    'Czechia': 'CZ',
    'Ireland': 'IE',
    'Nepal': 'NP',
    'Netherlands': 'NL',
    'New Zealand': 'NZ',
    'Norway': 'NO',
    'Peru': 'PE',
    'Philippines': 'PH',
    'Qatar': 'QA',
    'South Africa': 'ZA',
    'Sri Lanka': 'LK',
    'Sweden': 'SE',
    'Switzerland': 'CH',
    'Taiwan': 'TW',
  };
  bool _bn = false;
  bool _locating = false;
  bool _loading = true;
  String? _error;
  String _country = '';
  String _api = '';
  int _tab = 0;
  String t(String en, String bn) => AppLanguage.text(en, bn, useBangla: _bn);
  // Update visible labels immediately, then ask the platform bridge to remember the language.
  Future<void> _chooseLanguage(String value) async {
    if (!AppLanguage.names.containsKey(value)) return;
    setState(() {
      AppLanguage.code = value;
      _bn = value == 'bn';
    });
    try {
      await ServerSettings.channel.invokeMethod<void>('setAppLanguage', value);
    } catch (_) {
      /* The language remains usable for this session. */
    }
  }

  // Use a stable directory ID, or a country/name pair, to identify saved cities.
  String keyFor(Map<String, dynamic> c) =>
      c['directoryId'] as String? ?? '${c['country']}|${c['name']}';
  List<Map<String, dynamic>> get _cloudCities => Account.instance.bookmarks
      .where((b) => b['kind'] == 'city' && b['data'] is Map)
      .map((b) => Map<String, dynamic>.from(b['data'] as Map))
      .toList();
  Map<String, dynamic> _cityBookmark(Map<String, dynamic> city) => {
        'kind': 'city',
        'name': city['name'],
        'city': city['name'],
        'country': city['country'],
        'data': city,
      };
  bool _isSaved(Map<String, dynamic> city) => Account.instance.signedIn
      ? Account.instance.contains(_cityBookmark(city))
      : _saved.contains(keyFor(city));
  void _accountChanged() {
    if (mounted) setState(() {});
  }

  // Merge bundled, saved and newly loaded directory records by city key to avoid duplicate cards.
  List<Map<String, dynamic>> get _available => {
        for (final city in [
          ..._cities,
          ..._storedDirectory,
          ..._directory,
          ..._cloudCities
        ])
          keyFor(city): city,
      }.values.toList();
  // Resolve stored city keys back to the full records needed to display their cards.
  List<Map<String, dynamic>> _recordsFor(Set<String> keys) => _available
      .where((city) => city['directory'] == true && keys.contains(keyFor(city)))
      .toList();
  // Load the chosen country directory and ignore results if the user has already selected another country.
  Future<void> _selectCountry(String name) async {
    final request = ++_directoryRequest;
    setState(() {
      _country = name;
      _directory = [];
      _directoryError = null;
      _directoryLoading = name.isNotEmpty;
    });
    if (name.isEmpty) return;
    try {
      final code = _countryCodes[name];
      if (code == null)
        throw const FormatException('Country mapping unavailable');
      final raw = await ServerSettings.channel.invokeMethod<String>(
        'getCountryDirectory',
        code,
      );
      final rows = jsonDecode(raw ?? '[]') as List;
      final region = _cities.firstWhere(
        (city) => city['country'] == name,
        orElse: () => {'region': 'World'},
      )['region'];
      final directory = <Map<String, dynamic>>[];
      for (var index = 0; index < rows.length; index++) {
        final row = rows[index] as List;
        directory.add({
          'name': row[0],
          'alternateName': row[1],
          'admin': row[2],
          'country': name,
          'region': region,
          'directoryId': '$code|$index',
          'sights': <String>[],
          'foods': <String>[],
          'transit': <String>[],
          'directory': true,
        });
      }
      if (mounted && request == _directoryRequest)
        setState(() => _directory = directory);
    } catch (_) {
      if (mounted && request == _directoryRequest)
        setState(
          () => _directoryError = t(
            'Could not load this country directory. Try selecting the country again.',
            'এই দেশের city directory লোড হয়নি। দেশটি আবার বেছে দেখো।',
          ),
        );
    } finally {
      if (mounted && request == _directoryRequest)
        setState(() => _directoryLoading = false);
    }
  }

  // Flutter calls this once when the screen is created; start its initial loading here.
  @override
  void initState() {
    super.initState();
    Account.instance.addListener(_accountChanged);
    _load();
  }

  // Release controllers, timers or requests when this screen leaves the widget tree.
  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    Account.instance.removeListener(_accountChanged);
    super.dispose();
  }

  // Open the searchable world directory and handle the city returned by that screen.
  Future<void> _world(String action) async {
    if (action == 'location') {
      await _nearMe();
      return;
    }
    final row = await Navigator.of(context).push<List<dynamic>>(
      MaterialPageRoute(
        builder: (_) =>
            WorldCitySearch(bangla: _bn, query: _search.text.trim()),
      ),
    );
    if (row != null && mounted) await _openWorldRow(row);
  }

  // Convert a compact directory row into the city record expected by the native guide screen.
  Future<void> _openWorldRow(List<dynamic> row) async {
    final names = await WorldDirectory.countries();
    if (!mounted) return;
    final name = names[row[2]] ?? row[2].toString();
    final known = _cities
        .where(
          (city) =>
              _countryCodes[city['country']] == row[2] &&
              city['name'].toString().toLowerCase() ==
                  row[0].toString().toLowerCase(),
        )
        .toList();
    final city = known.isNotEmpty
        ? known.first
        : <String, dynamic>{
            'name': row[0],
            'alternateName': row[1],
            'admin': row[5],
            'country': name,
            'region': 'World',
            'directoryId': '${row[2]}|${row[3]}|${row[4]}',
            'sights': <String>[],
            'foods': <String>[],
            'transit': <String>[],
            'directory': true,
          };
    setState(() {
      _storedDirectory = [
        ..._storedDirectory.where((entry) => keyFor(entry) != keyFor(city)),
        city,
      ];
    });
    await _open(city);
  }

  // Request a foreground position, compare city-centre distances locally, then let the user confirm the suggestion.
  Future<void> _nearMe() async {
    if (_locating) return;
    setState(() => _locating = true);
    try {
      final fix = await ServerSettings.channel.invokeMapMethod<String, dynamic>(
        'getCurrentPosition',
      );
      if (fix == null) throw const FormatException('No location');
      final accuracy = (fix['accuracy'] as num).toDouble();
      if (!accuracy.isFinite || accuracy > 20000)
        throw const FormatException('Imprecise location');
      final rows = await WorldDirectory.load();
      List<dynamic>? nearest;
      var firstDistance = double.infinity, secondDistance = double.infinity;
      for (final row in rows) {
        if (row[7] == 'PPLX') continue;
        final distance = WorldDirectory.distance(
          (fix['latitude'] as num).toDouble(),
          (fix['longitude'] as num).toDouble(),
          row,
        );
        if (distance < firstDistance) {
          secondDistance = firstDistance;
          firstDistance = distance;
          nearest = row;
        } else if (distance < secondDistance) {
          secondDistance = distance;
        }
      }
      if (!mounted) return;
      if (nearest == null ||
          firstDistance > 50 ||
          secondDistance - firstDistance < accuracy / 500) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              t(
                'Location is uncertain. Search and choose your city.',
                'শহর নিশ্চিত করা যাচ্ছে না। Search করে নিজের শহর বেছে নাও।',
              ),
            ),
          ),
        );
        return;
      }
      final picked = nearest;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(t('Nearby city', 'কাছের শহর')),
          content: Text(
            '${picked[0]} · ${picked[2]}\n${firstDistance.toStringAsFixed(1)} km · ±${accuracy.round()} m\n${t('Approximate city match. Is this the right place?', 'এটি আনুমানিক city match। এই জায়গাটিই কি ঠিক?')}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(t('Search instead', 'নিজে খুঁজি')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(t('Open guide', 'গাইড খোলো')),
            ),
          ],
        ),
      );
      if (!mounted) return;
      if (confirmed == true) {
        await _openWorldRow(picked);
      } else if (confirmed == false) {
        await _world('search');
      }
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              t(
                'Could not get a precise location. Check location permission and device location, or search your city.',
                'অবস্থান পাওয়া যায়নি। Location permission ও GPS দেখো, অথবা নিজের শহর search করো।',
              ),
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  // Select the bottom-navigation section and clear the previous topic filter.
  void _changeTab(int value) {
    setState(() {
      _tab = value;
      _section = 0;
      _search.clear();
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  // Restore local preferences and bundled city data needed by Home, Saved and Recent.
  Future<void> _load() async {
    try {
      final data = jsonDecode(
        await rootBundle.loadString('assets/destinations.json'),
      ) as List;
      final cities = <Map<String, dynamic>>[];
      for (final country in data) {
        for (final city in country['cities'] as List) {
          cities.add({
            ...Map<String, dynamic>.from(city as Map),
            'country': country['country'],
            'region': country['region'],
          });
        }
      }
      final api = await ServerSettings.load();
      try {
        final savedLanguage = await ServerSettings.channel.invokeMethod<String>(
          'getAppLanguage',
        );
        if (AppLanguage.names.containsKey(savedLanguage)) {
          AppLanguage.code = savedLanguage!;
          _bn = savedLanguage == 'bn';
        }
      } catch (_) {
        /* Use English when no saved language can be restored. */
      }
      final countryNames = await WorldDirectory.countries();
      for (final entry in countryNames.entries) {
        _countryCodes.putIfAbsent(entry.value, () => entry.key);
      }
      List<String> saved = [];
      List<String> recent = [];
      List<Map<String, dynamic>> records = [];
      try {
        saved = await ServerSettings.channel.invokeListMethod<String>(
              'getSavedCities',
            ) ??
            [];
      } on PlatformException {
        /* Saved guides are optional until Android is available. */
      } on MissingPluginException {
        /* Allows non-Android previews. */
      }
      try {
        recent = await ServerSettings.channel.invokeListMethod<String>(
              'getRecentCities',
            ) ??
            [];
      } catch (_) {
        /* Optional history. */
      }
      try {
        final raw = await ServerSettings.channel.invokeMethod<String>(
          'getDirectoryRecords',
        );
        records = (jsonDecode(raw ?? '[]') as List)
            .map((entry) => Map<String, dynamic>.from(entry as Map))
            .toList();
      } catch (_) {
        /* Older versions have no stored directory records. */
      }
      if (mounted)
        setState(() {
          _cities = cities;
          _api = api;
          _saved = saved.toSet();
          _recent = recent;
          _storedDirectory = records;
          _loading = false;
          _error = null;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          _loading = false;
          _error = t('Could not load guides.', 'গাইড লোড করা যায়নি।');
        });
    }
  }

  // Toggle a city bookmark and persist its record; preserve the previous state if saving fails.
  Future<void> _save(Map<String, dynamic> city) async {
    if (Account.instance.signedIn) {
      try {
        await Account.instance.toggle(_cityBookmark(city));
      } catch (e) {
        if (mounted)
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(e.toString())));
      }
      return;
    }
    if (_savingLibrary) return;
    final next = Set<String>.from(_saved);
    final key = keyFor(city);
    next.contains(key) ? next.remove(key) : next.add(key);
    final records = _recordsFor({...next, ..._recent});
    setState(() => _savingLibrary = true);
    try {
      await ServerSettings.channel.invokeMethod<void>('setSavedGuideLibrary', {
        'keys': next.toList(),
        'records': jsonEncode(records),
      });
      if (mounted)
        setState(() {
          _saved = next;
          _storedDirectory = records;
        });
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              t(
                'Could not save. Please try again.',
                'Save হয়নি। আবার চেষ্টা করো।',
              ),
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => _savingLibrary = false);
    }
  }

  // Open the connection settings and reload them after the user returns.
  Future<void> _settings() async {
    final value = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => ServerSettingsPage(currentUrl: _api, bangla: _bn),
      ),
    );
    if (mounted && value != null) setState(() => _api = value);
  }

  // Remember this city in Recent, then open its native guide with the selected topic.
  Future<void> _open(Map<String, dynamic> city) async {
    city = enrichDestination(city, _cities);
    final key = keyFor(city);
    final recent = [
      key,
      ..._recent.where((entry) => entry != key),
    ].take(12).toList();
    setState(() => _recent = recent);
    final records = _recordsFor({..._saved, ...recent});
    try {
      await ServerSettings.channel.invokeMethod<void>('setRecentGuideLibrary', {
        'keys': recent,
        'records': jsonEncode(records),
      });
      if (mounted) setState(() => _storedDirectory = records);
    } catch (_) {
      /* Opening a guide does not require history storage. */
    }
    if (mounted)
      widget.openCity(
        context,
        city,
        _bn,
        _api,
        _tab == 3
            ? 3
            : _tab == 4
                ? 4
                : _section,
      );
  }

  // Reuse one destination card with its photo, name and bookmark action.
  Widget _photoCard(Map<String, dynamic> city, {double width = 244}) =>
      SizedBox(
        width: width,
        child: Card(
            margin: EdgeInsets.zero,
            elevation: 0,
            color: const Color(0xffffedce),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
                side: const BorderSide(color: Color(0xffddb078))),
            clipBehavior: Clip.antiAlias,
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Stack(children: [
                    CityPhoto(
                        city: city['name'] as String,
                        contextName: city['country'] as String,
                        height: 174),
                    Positioned(
                        right: 10,
                        top: 40,
                        child: IconButton.filledTonal(
                            style: IconButton.styleFrom(
                                backgroundColor: Colors.white),
                            tooltip: t('Save guide', 'গাইড সেভ'),
                            onPressed: () => _save(city),
                            icon: Icon(
                                _isSaved(city)
                                    ? Icons.bookmark
                                    : Icons.bookmark_border,
                                size: 21))),
                  ]),
                  Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(city['name'] as String,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xff4d2b17))),
                            const SizedBox(height: 4),
                            Text(city['country'] as String,
                                style: const TextStyle(
                                    color: Color(0xff815a3b), fontSize: 12)),
                            const SizedBox(height: 14),
                            SizedBox(
                                width: double.infinity,
                                child: FilledButton.icon(
                                    onPressed: () => _open(city),
                                    icon:
                                        const Icon(Icons.north_east, size: 16),
                                    label: Text(t('Open guide', 'গাইড খোলো')))),
                          ])),
                ])),
      );

  // Keep the typed query in a controller and rebuild the filtered city results as it changes.
  Widget _searchField() => TextField(
        controller: _search,
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) => _world('search'),
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
            hintText: t('Search city or country', 'শহর বা দেশ খোঁজো'),
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _search.text.isEmpty
                ? null
                : IconButton(
                    tooltip: t('Clear', 'মুছো'),
                    onPressed: () => setState(_search.clear),
                    icon: const Icon(Icons.close)),
            filled: true,
            fillColor: const Color(0xfffff0d8),
            contentPadding:
                const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none)),
      );

  // Connect the photo banner Explore action to the Explore tab.
  Widget _hero() => TravelCover(onExplore: () => _changeTab(1));

  // Provide direct access to local advice, rules and student preparation inside the app.
  Widget _guideShortcuts() => Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Wrap(spacing: 10, runSpacing: 10, children: [
          FilledButton.tonalIcon(
              onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                      builder: (_) => PracticalGuidePage(
                          topic: GuideTopic.local, country: _country))),
              icon: const Icon(Icons.explore_outlined, size: 19),
              label: Text(t('Local guide', 'স্থানীয় গাইড'))),
          FilledButton.tonalIcon(
              onPressed: () => _changeTab(3),
              icon: const Icon(Icons.fact_check_outlined, size: 19),
              label: Text(t('Rules', 'নিয়ম'))),
          FilledButton.tonalIcon(
              onPressed: () => _changeTab(4),
              icon: const Icon(Icons.school_outlined, size: 19),
              label: Text(t('Students', 'শিক্ষার্থী'))),
        ]),
      );

  // Describe the visible widgets from the current state; Flutter can call this many times.
  Widget _accountLibrary() {
    final account = Account.instance;
    final places =
        account.bookmarks.where((b) => b['kind'] == 'place').toList();
    return Card(
        child: Padding(
            padding: const EdgeInsets.all(16),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                  account.signedIn
                      ? 'Cloud bookmarks · ${account.email}'
                      : 'Your saved guides',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text(account.signedIn
                  ? 'Your account bookmarks are stored separately from device-only saves.'
                  : 'These guides are saved on this device. Sign in to keep cities and tourist spots in your personal account.'),
              TextButton.icon(
                  onPressed: () => openAccount(context),
                  icon: const Icon(Icons.person_outline),
                  label: Text(account.signedIn
                      ? 'My account'
                      : 'Sign in / Create account')),
              if (account.signedIn) ...[
                TextButton.icon(
                    onPressed: () async {
                      try {
                        await account.refresh();
                      } catch (e) {
                        if (mounted)
                          ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(e.toString())));
                      }
                    },
                    icon: const Icon(Icons.sync),
                    label: const Text('Refresh cloud bookmarks')),
                if (_saved.isNotEmpty)
                  TextButton(
                      onPressed: () async {
                        try {
                          final items = _available
                              .where((c) => _saved.contains(keyFor(c)))
                              .map(_cityBookmark)
                              .toList();
                          for (final item in items) {
                            if (!account.contains(item))
                              await account.toggle(item);
                          }
                          if (mounted)
                            ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                    content: Text(
                                        'Device guides copied to your account.')));
                        } catch (e) {
                          if (mounted)
                            ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(e.toString())));
                        }
                      },
                      child: const Text(
                          'Copy device-only saved cities to my account')),
                for (final place in places)
                  ListTile(
                    leading: const Icon(Icons.place_outlined),
                    title: Text(place['name'] as String),
                    subtitle: Text('${place['city']} · ${place['country']}'),
                    trailing: PlaceBookmarkButton(
                        name: place['name'] as String,
                        city: place['city'] as String,
                        country: place['country'] as String),
                    onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                            builder: (_) => PlaceDetails(
                                name: place['name'] as String,
                                city: place['city'] as String,
                                country: place['country'] as String,
                                bangla: _bn))),
                  ),
              ],
            ])));
  }

  @override
  Widget build(BuildContext context) {
    final countries = _countryCodes.keys.toList()..sort();
    final query = _search.text.trim().toLowerCase();
    final filtered = _available
        .where((c) =>
            (_country.isEmpty || c['country'] == _country) &&
            (_tab != 2 || _isSaved(c)) &&
            '${c['name']} ${c['alternateName'] ?? ''} ${c['country']} ${c['region']} ${c['admin'] ?? ''}'
                .toLowerCase()
                .contains(query))
        .toList();
    final titles = [
      t('Your next journey', 'তোমার পরের যাত্রা'),
      t('Explore destinations', 'গন্তব্য খুঁজো'),
      t('Saved guides', 'সেভ করা গাইড'),
      t('Know before you go', 'যাওয়ার আগে জেনে নাও'),
      t('Study abroad', 'বিদেশে পড়াশোনা')
    ];
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xfffffaf1),
        surfaceTintColor: Colors.transparent,
        toolbarHeight: 56,
        titleSpacing: 20,
        title: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.explore, color: Color(0xffbf650c), size: 24),
          const SizedBox(width: 8),
          const Text('Borderless',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 19))
        ]),
        actions: [
          IconButton(
              tooltip: Account.instance.signedIn ? 'My account' : 'Sign in',
              onPressed: () => openAccount(context),
              icon: Icon(Account.instance.signedIn
                  ? Icons.account_circle
                  : Icons.person_outline)),
          PopupMenuButton<String>(
              tooltip: t('Language', 'ভাষা'),
              onSelected: _chooseLanguage,
              itemBuilder: (_) => [
                    for (final entry in AppLanguage.names.entries)
                      CheckedPopupMenuItem(
                          value: entry.key,
                          checked: AppLanguage.code == entry.key,
                          child: Text(entry.value))
                  ],
              child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(children: [
                    const Icon(Icons.language, size: 19),
                    const SizedBox(width: 4),
                    Text(AppLanguage.names[AppLanguage.code] ?? 'English',
                        style: const TextStyle(fontSize: 12)),
                    const Icon(Icons.expand_more, size: 16)
                  ]))),
          IconButton(
              onPressed: _settings,
              tooltip: t('Settings', 'সেটিংস'),
              icon: const Icon(Icons.tune_rounded, size: 21)),
        ],
      ),
      bottomNavigationBar: Container(
          decoration: const BoxDecoration(
              color: const Color(0xffffedce),
              border: Border(top: BorderSide(color: Color(0xffddb078)))),
          child: NavigationBar(
              backgroundColor: const Color(0xfffffaf1),
              indicatorColor: const Color(0xffeed8b5),
              height: 68,
              selectedIndex: _tab,
              onDestinationSelected: _changeTab,
              destinations: [
                NavigationDestination(
                    icon: const Icon(Icons.home_outlined),
                    selectedIcon: const Icon(Icons.home_rounded),
                    label: t('Home', 'হোম')),
                NavigationDestination(
                    icon: const Icon(Icons.travel_explore),
                    label: t('Explore', 'খুঁজো')),
                NavigationDestination(
                    icon: const Icon(Icons.bookmark_border),
                    selectedIcon: const Icon(Icons.bookmark),
                    label: t('Saved', 'সেভ')),
                NavigationDestination(
                    icon: const Icon(Icons.fact_check_outlined),
                    label: t('Rules', 'নিয়ম')),
                NavigationDestination(
                    icon: const Icon(Icons.school_outlined),
                    label: t('Students', 'শিক্ষার্থী')),
              ])),
      body: TravelScenery(
          country:
              sceneryCountry(_search.text, _country, countries, _available),
          child: SafeArea(
              child: Center(
                  child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1040),
                      child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                              color: const Color(0xe6fffaf1),
                              borderRadius: BorderRadius.circular(28)),
                          clipBehavior: Clip.antiAlias,
                          child:
                              CustomScrollView(controller: _scroll, slivers: [
                            SliverToBoxAdapter(
                                child: Padding(
                                    padding:
                                        const EdgeInsets.fromLTRB(20, 8, 20, 0),
                                    child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          if (_tab == 2) ...[
                                            _accountLibrary(),
                                            const SizedBox(height: 12)
                                          ],
                                          if (_tab != 0) ...[
                                            Text(titles[_tab],
                                                style: const TextStyle(
                                                    fontSize: 26,
                                                    fontWeight: FontWeight.w800,
                                                    letterSpacing: -.6)),
                                            const SizedBox(height: 16)
                                          ],
                                          if (_tab == 0 &&
                                              query.isEmpty &&
                                              _country.isEmpty) ...[
                                            _hero(),
                                            _guideShortcuts()
                                          ],
                                          _searchField(),
                                          const SizedBox(height: 10),
                                          Wrap(
                                              spacing: 8,
                                              runSpacing: 4,
                                              children: [
                                                TextButton.icon(
                                                    onPressed: _locating
                                                        ? null
                                                        : () =>
                                                            _world('location'),
                                                    icon: Icon(
                                                        _locating
                                                            ? Icons
                                                                .hourglass_top
                                                            : Icons.my_location,
                                                        size: 17),
                                                    label: Text(_locating
                                                        ? t('Locating…',
                                                            'অবস্থান খুঁজছি…')
                                                        : t('Use my location',
                                                            'আমার অবস্থান'))),
                                                TextButton.icon(
                                                    onPressed: () =>
                                                        _world('search'),
                                                    icon: const Icon(
                                                        Icons.public,
                                                        size: 17),
                                                    label: Text(t(
                                                        'World search',
                                                        'বিশ্বজুড়ে খোঁজো'))),
                                              ]),
                                          const SizedBox(height: 12),
                                          if (!['bn', 'en']
                                              .contains(AppLanguage.code))
                                            Padding(
                                                padding: const EdgeInsets.only(
                                                    bottom: 12),
                                                child: Text(
                                                    t('Interface language only. Guide content may be in English.',
                                                        'শুধু interface-এর ভাষা বদলাবে। Guide-এর লেখা English-এ থাকতে পারে।'),
                                                    style: const TextStyle(
                                                        fontSize: 12,
                                                        color: Color(
                                                            0xff815a3b)))),
                                          SingleChildScrollView(
                                              scrollDirection: Axis.horizontal,
                                              child: Row(children: [
                                                for (final category in [
                                                  (
                                                    0,
                                                    Icons.landscape_outlined,
                                                    t('Places', 'ঘোরাঘুরি')
                                                  ),
                                                  (
                                                    1,
                                                    Icons.restaurant_outlined,
                                                    t('Food', 'খাবার')
                                                  ),
                                                  (
                                                    2,
                                                    Icons.train_outlined,
                                                    t('Transport', 'যাতায়াত')
                                                  ),
                                                  (
                                                    3,
                                                    Icons.fact_check_outlined,
                                                    t('Rules', 'নিয়ম')
                                                  ),
                                                  (
                                                    4,
                                                    Icons.school_outlined,
                                                    t('Students', 'শিক্ষার্থী')
                                                  )
                                                ])
                                                  Padding(
                                                      padding:
                                                          const EdgeInsets.only(
                                                              right: 8),
                                                      child: ChoiceChip(
                                                          label:
                                                              Text(category.$3),
                                                          avatar: Icon(
                                                              category.$2,
                                                              size: 17),
                                                          selected: (_tab == 3
                                                                  ? 3
                                                                  : _tab == 4
                                                                      ? 4
                                                                      : _section) ==
                                                              category.$1,
                                                          onSelected: (_) =>
                                                              setState(() {
                                                                _section =
                                                                    category.$1;
                                                                _tab = category
                                                                            .$1 ==
                                                                        3
                                                                    ? 3
                                                                    : category.$1 ==
                                                                            4
                                                                        ? 4
                                                                        : 1;
                                                              }))),
                                              ])),
                                          const SizedBox(height: 16),
                                          ExpansionTile(
                                              tilePadding: EdgeInsets.zero,
                                              childrenPadding:
                                                  const EdgeInsets.only(
                                                      bottom: 16),
                                              initiallyExpanded:
                                                  _country.isNotEmpty,
                                              title: Text(
                                                  _country.isEmpty
                                                      ? t('Choose a country',
                                                          'দেশ বেছে নাও')
                                                      : _country,
                                                  style: const TextStyle(
                                                      fontSize: 14,
                                                      fontWeight:
                                                          FontWeight.w600)),
                                              leading: const Icon(Icons.public,
                                                  size: 20),
                                              children: [
                                                DropdownButtonFormField<String>(
                                                    initialValue: _country,
                                                    isExpanded: true,
                                                    decoration:
                                                        const InputDecoration(
                                                            border:
                                                                OutlineInputBorder()),
                                                    items: [
                                                      DropdownMenuItem(
                                                          value: '',
                                                          child: Text(t(
                                                              'All curated guides',
                                                              'বাছাই করা সব গাইড'))),
                                                      ...countries.map((c) =>
                                                          DropdownMenuItem(
                                                              value: c,
                                                              child: Text(c)))
                                                    ],
                                                    onChanged: (v) =>
                                                        _selectCountry(
                                                            v ?? '')),
                                                const SizedBox(height: 8),
                                                Text(
                                                    t('Country directories use GeoNames; not every settlement is included.',
                                                        'দেশের তালিকা GeoNames থেকে; প্রতিটি ছোট বসতি এতে নেই।'),
                                                    style: const TextStyle(
                                                        fontSize: 12)),
                                              ]),
                                          if (_directoryLoading)
                                            const LinearProgressIndicator(),
                                          if (_directoryError != null)
                                            Text(_directoryError!),
                                          if (_tab == 3 || _tab == 4)
                                            PracticalGuides(
                                                topic: _tab == 3
                                                    ? GuideTopic.rules
                                                    : GuideTopic.students,
                                                country: _country),
                                          if (_tab == 0 &&
                                              filtered.isNotEmpty) ...[
                                            const SizedBox(height: 12),
                                            Row(children: [
                                              Expanded(
                                                  child: Text(
                                                      t('Find your next favourite place',
                                                          'পরের প্রিয় গন্তব্য খুঁজে নাও'),
                                                      style: const TextStyle(
                                                          fontWeight:
                                                              FontWeight.w800,
                                                          fontSize: 20))),
                                              TextButton(
                                                  onPressed: () =>
                                                      _changeTab(1),
                                                  child: Text(
                                                      t('Explore', 'খুঁজো')))
                                            ]),
                                            const SizedBox(height: 12),
                                            SizedBox(
                                                height: MediaQuery.textScalerOf(
                                                                context)
                                                            .scale(1) >
                                                        1.3
                                                    ? 410
                                                    : 326,
                                                child: ListView.separated(
                                                    scrollDirection:
                                                        Axis.horizontal,
                                                    itemCount:
                                                        filtered.take(8).length,
                                                    separatorBuilder:
                                                        (_, index) =>
                                                            const SizedBox(
                                                                width: 14),
                                                    itemBuilder: (_, index) =>
                                                        _photoCard(
                                                            filtered[index]))),
                                            const SizedBox(height: 18),
                                            Card(
                                                color: const Color(0xffefd0a5),
                                                elevation: 0,
                                                child: ListTile(
                                                    leading: const Icon(
                                                        Icons.luggage_outlined),
                                                    title: Text(t(
                                                        'Ready for take-off?',
                                                        'যাত্রার জন্য প্রস্তুত?')),
                                                    subtitle: Text(t(
                                                        'Your personal trip checklist',
                                                        'তোমার ব্যক্তিগত প্রস্তুতির checklist')),
                                                    trailing: const Icon(
                                                        Icons.arrow_forward,
                                                        size: 20),
                                                    onTap: () => Navigator.of(
                                                            context)
                                                        .push(MaterialPageRoute<void>(builder: (_) => TravelChecklist(bangla: _bn))))),
                                            if (_recent.isNotEmpty) ...[
                                              const SizedBox(height: 16),
                                              Text(
                                                  t('Recently opened',
                                                      'সম্প্রতি দেখা'),
                                                  style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w700)),
                                              Wrap(spacing: 8, children: [
                                                for (final key in _recent)
                                                  for (final city in _available
                                                      .where((city) =>
                                                          keyFor(city) == key))
                                                    ActionChip(
                                                        label: Text(city['name']
                                                            as String),
                                                        onPressed: () =>
                                                            _open(city))
                                              ])
                                            ],
                                          ],
                                          const SizedBox(height: 24),
                                          Text(
                                              t('${filtered.length} cities and guides',
                                                  '${filtered.length}টি city ও guide'),
                                              style: const TextStyle(
                                                  fontSize: 17,
                                                  fontWeight: FontWeight.w700)),
                                          const SizedBox(height: 12),
                                          if (!_loading && filtered.isEmpty)
                                            Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        vertical: 24),
                                                child: Text(_tab == 2
                                                    ? t('Tap the bookmark beside a city to keep its guide here.',
                                                        'শহরের পাশের bookmark চাপলে গাইড এখানে থাকবে।')
                                                    : t('No matching city. Try another name.',
                                                        'কোনো শহর মেলেনি। অন্য নাম দিয়ে খোঁজো।'))),
                                          if (_error != null)
                                            TextButton(
                                                onPressed: _load,
                                                child: Text(_error!)),
                                          if (_loading)
                                            const Center(
                                                child:
                                                    CircularProgressIndicator()),
                                        ]))),
                            SliverPadding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 20),
                                sliver: SliverList.builder(
                                    itemCount: filtered.length,
                                    itemBuilder: (context, index) {
                                      final city = filtered[index];
                                      return Padding(
                                          padding:
                                              const EdgeInsets.only(bottom: 12),
                                          child: Card(
                                              margin: EdgeInsets.zero,
                                              elevation: 0,
                                              color: const Color(0xffffedce),
                                              shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(20),
                                                  side: const BorderSide(
                                                      color:
                                                          Color(0xffddb078))),
                                              child: ListTile(
                                                  contentPadding:
                                                      const EdgeInsets.all(12),
                                                  leading: SizedBox(
                                                      width: 76,
                                                      height: 72,
                                                      child: ClipRRect(
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                  14),
                                                          child: CityPhoto(
                                                              city: city['name']
                                                                  as String,
                                                              contextName: city['country']
                                                                  as String,
                                                              height: 72,
                                                              compact: true))),
                                                  title: Text(city['name'] as String, style: const TextStyle(fontWeight: FontWeight.w700)),
                                                  subtitle: Text('${city['country']} · ${city['directory'] == true ? city['admin'] : city['region']}'),
                                                  onTap: () => _open(city),
                                                  trailing: IconButton(tooltip: t('Save guide', 'গাইড সেভ'), onPressed: () => _save(city), icon: Icon(_isSaved(city) ? Icons.bookmark : Icons.bookmark_border, color: const Color(0xffbf650c))))));
                                    })),
                            SliverToBoxAdapter(
                                child: Padding(
                                    padding: const EdgeInsets.all(20),
                                    child: Column(children: [
                                      Text(
                                          t('Core city guides stay on your phone. Current rules, online photos and maps may need internet.',
                                              'মূল সিটি গাইড ফোনে থাকে। হালনাগাদ নিয়ম, online ছবি ও maps-এর জন্য internet লাগতে পারে।'),
                                          style: const TextStyle(
                                              fontSize: 12,
                                              color: Color(0xff815a3b))),
                                      TextButton.icon(
                                          onPressed: () => _world('search'),
                                          icon: const Icon(Icons.public,
                                              size: 17),
                                          label: Text(t(
                                              'Full world city directory',
                                              'সম্পূর্ণ world city directory'))),
                                      TextButton(
                                          onPressed: () async {
                                            try {
                                              await ServerSettings.channel
                                                  .invokeMethod<void>(
                                                      'openExternalUrl',
                                                      'https://www.geonames.org/');
                                            } catch (_) {}
                                          },
                                          child: const Text(
                                              'GeoNames · CC BY 4.0',
                                              style: TextStyle(fontSize: 11))),
                                    ]))),
                          ])))))),
    );
  }
}

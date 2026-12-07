// App entry point, shared theme and the city guide screens.
// Reading tip: async/await waits for data without blocking the screen; setState rebuilds changed UI.
// import makes another library available; class groups data and behavior; final prevents reassignment.
// List is an ordered collection; Map stores key/value pairs; ? allows null; _ names are library-private.
// StatelessWidget has no separate mutable State object; StatefulWidget creates one for changing screen data.
import 'practical_guides.dart';
import 'app_language.dart';

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'server_settings.dart';
import 'native_home.dart';
import 'city_visuals.dart';
import 'native_discovery.dart';
import 'place_details.dart';
import 'travel_scenery.dart';
import 'account.dart';

// Dart starts here. runApp attaches our root widget to the Flutter engine.
void main() => runApp(const BorderlessApp());

// This root widget configures the app; changing search and navigation state belongs to its child screens.
class BorderlessApp extends StatelessWidget {
  const BorderlessApp({super.key, this.guideBundle});
  final AssetBundle? guideBundle;
  // Describe the visible widgets from the current state; Flutter can call this many times.
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Borderless Local',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xffdb810c),
            surface: const Color(0xffffefdc),
          ).copyWith(primary: const Color(0xffa8490c), onPrimary: Colors.white),
          // Keep the warm travel palette in one theme instead of repeating colors in every screen.
          scaffoldBackgroundColor: const Color(0xffd7a56d),
          appBarTheme: const AppBarTheme(
            backgroundColor: Color(0xffd7a56d),
            foregroundColor: Color(0xff593018),
            surfaceTintColor: Colors.transparent,
          ),
          navigationBarTheme: const NavigationBarThemeData(
            backgroundColor: Color(0xfffffaf1),
            indicatorColor: Color(0xffeed8b5),
            labelTextStyle: WidgetStatePropertyAll(TextStyle(
                color: Color(0xff593018),
                fontSize: 11,
                fontWeight: FontWeight.w600)),
            iconTheme:
                WidgetStatePropertyAll(IconThemeData(color: Color(0xff593018))),
          ),
          filledButtonTheme: FilledButtonThemeData(
            style: FilledButton.styleFrom(
                minimumSize: const Size(48, 44),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12))),
          ),
          outlinedButtonTheme: OutlinedButtonThemeData(
            style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
          ),
        ),
        // Normal startup uses NativeHome; a supplied bundle selects the testable bundled-guide screen.
        home: guideBundle == null
            ? NativeHome(
                openCity: (context, city, bangla, api, section) {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => CityGuide(
                        city: city,
                        bangla: bangla,
                        apiBaseUrl: api,
                        initialSection: section,
                      ),
                    ),
                  );
                },
              )
            : GuideHome(guideBundle: guideBundle),
      );
}

// Alternative bundled-guide screen used when an AssetBundle is supplied, including widget tests.
class GuideHome extends StatefulWidget {
  const GuideHome({super.key, this.guideBundle});
  final AssetBundle? guideBundle;
  @override
  State<GuideHome> createState() => _GuideHomeState();
}

class _GuideHomeState extends State<GuideHome> {
  List<Map<String, dynamic>> _cities = [];
  String _query = '';
  String? _loadError;
  bool _bangla = false;
  String _apiUrl = ServerSettings.defaultUrl;
  String t(String en, String bn) =>
      AppLanguage.text(en, bn, useBangla: _bangla);
  // Flutter calls this once when the screen is created; start its initial loading here.
  @override
  void initState() {
    super.initState();
    _load();
    _loadSettings();
  }

  // Restore the selected server address before requesting online city information.
  Future<void> _loadSettings() async {
    final value = await ServerSettings.load();
    if (mounted) setState(() => _apiUrl = value);
  }

  // Open Settings and use the address returned when the user saves it.
  Future<void> _settings() async {
    final value = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) =>
            ServerSettingsPage(currentUrl: _apiUrl, bangla: _bangla),
      ),
    );
    if (mounted && value != null) setState(() => _apiUrl = value);
  }

  // Decode the bundled destination JSON into city records, so starter guides do not depend on the server.
  Future<void> _load() async {
    try {
      final countries = jsonDecode(
        await (widget.guideBundle ?? rootBundle).loadString(
          'assets/destinations.json',
        ),
      ) as List;
      final cities = <Map<String, dynamic>>[];
      for (final country in countries) {
        for (final city in country['cities']) {
          cities.add({
            ...Map<String, dynamic>.from(city),
            'country': country['country'],
            'region': country['region'],
          });
        }
      }
      if (mounted)
        setState(() {
          _cities = cities;
          _loadError = null;
        });
    } catch (_) {
      if (mounted)
        setState(
          () => _loadError = t('Could not load guides.', 'গাইড লোড করা যায়নি।'),
        );
    }
  }

  // Describe the visible widgets from the current state; Flutter can call this many times.
  @override
  Widget build(BuildContext context) {
    final filtered = _cities
        .where(
          (c) => '${c['name']} ${c['country']} ${c['region']}'
              .toLowerCase()
              .contains(_query.toLowerCase()),
        )
        .toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Borderless Local'),
        actions: [
          IconButton(
            onPressed: _settings,
            tooltip: t('Rules connection', 'নিয়মের সেবার সংযোগ'),
            icon: const Icon(Icons.settings_outlined),
          ),
          TextButton(
            onPressed: () => setState(() {
              _bangla = !_bangla;
              AppLanguage.code = _bangla ? 'bn' : 'en';
            }),
            child: Text(_bangla ? 'English' : 'বাংলা'),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t(
                          'Feel local. Wherever you go.',
                          'পৃথিবীর যেখানেই যাও, সহজে মানিয়ে নাও।',
                        ),
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        t(
                          'City guides for travellers and students abroad',
                          'ভ্রমণকারী ও বিদেশে পড়তে যাওয়া শিক্ষার্থীদের সিটি গাইড',
                        ),
                      ),
                      const SizedBox(height: 20),
                      TextField(
                        onChanged: (v) => setState(() => _query = v),
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.search),
                          hintText: t(
                            'Search city or country',
                            'শহর বা দেশের নাম ইংরেজিতে খোঁজো',
                          ),
                          border: const OutlineInputBorder(),
                          filled: true,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        t(
                          '${filtered.length} city guides',
                          '${filtered.length}টি শহরের গাইড',
                        ),
                      ),
                    ],
                  ),
                ),
                if (_loadError != null)
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(_loadError!),
                  )
                else if (_cities.isEmpty)
                  const Expanded(
                    child: Center(child: CircularProgressIndicator()),
                  )
                else
                  Expanded(
                    child: filtered.isEmpty
                        ? Center(
                            child: Text(
                              t(
                                'No matching city. Try another name.',
                                'কোনো শহর পাওয়া যায়নি। অন্য নাম দিয়ে খোঁজো।',
                              ),
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.all(12),
                            itemCount: filtered.length,
                            itemBuilder: (context, i) {
                              final city = filtered[i];
                              return Card(
                                child: ListTile(
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 10,
                                  ),
                                  leading: const CircleAvatar(
                                    child: Icon(Icons.explore_outlined),
                                  ),
                                  title: Text(city['name'] as String),
                                  subtitle: Text(
                                    '${city['country']} · ${city['region']}',
                                  ),
                                  trailing: const Icon(Icons.chevron_right),
                                  onTap: () => Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => CityGuide(
                                        city: city,
                                        bangla: _bangla,
                                        apiBaseUrl: _apiUrl,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// A city page receives the selected city, language, server address and starting tab from Home.
class CityGuide extends StatefulWidget {
  const CityGuide({
    super.key,
    required this.city,
    required this.bangla,
    this.apiBaseUrl = '',
    this.initialSection = 0,
  });
  final int initialSection;
  final String apiBaseUrl;
  final Map<String, dynamic> city;
  final bool bangla;
  @override
  State<CityGuide> createState() => _CityGuideState();
}

class _CityGuideState extends State<CityGuide> {
  String get _api => widget.apiBaseUrl;
  List<dynamic> _rules = [];
  List<dynamic> _transit = [];
  bool _loading = false;
  String? _message;
  // Each new load gets a number, so an older network response cannot overwrite a newer selection.
  int _request = 0;
  String t(String en, String bn) =>
      AppLanguage.text(en, bn, useBangla: widget.bangla);
  // Flutter calls this once when the screen is created; start its initial loading here.
  @override
  void initState() {
    super.initState();
    _loadRules();
  }

  // Perform a timed HTTP GET, reject unsuccessful responses and decode UTF-8 JSON into Dart data.
  Future<dynamic> _get(HttpClient client, Uri uri) async {
    final request =
        await client.getUrl(uri).timeout(const Duration(seconds: 12));
    final response = await request.close().timeout(const Duration(seconds: 12));
    if (response.statusCode != 200)
      throw const HttpException('Guide unavailable');
    return jsonDecode(
      await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 12)),
    );
  }

  // Show the bundled city/language snapshot first, so available rules also work without an online update.
  Future<void> _loadOfflineRules() async {
    try {
      final data =
          jsonDecode(await rootBundle.loadString('assets/city_guides.json'))
              as Map;
      if (widget.city['country'] != data['country']) return;
      final city = (data['cities'] as Map)[widget.city['name']] as Map?;
      final guide = city?[widget.bangla ? 'bn' : 'en'] as Map?;
      if (guide == null || !mounted) return;
      setState(() {
        _rules = guide['rules'] as List? ?? [];
        _transit = guide['transitGuides'] as List? ?? [];
      });
    } catch (_) {/* The preparation guide remains available. */}
  }

  // Keep offline content visible, then ask the Java API for newer rules and transit notes for this city.
  Future<void> _loadRules() async {
    await _loadOfflineRules();
    if (!mounted) return;
    if (_api.isEmpty) {
      _message = t(
        'Offline guides are ready. Add a rules server in Settings for online updates.',
        'Offline গাইড দেখতে পারবে। Online update-এর জন্য Settings-এ rules server যোগ করো।',
      );
      return;
    }
    final requestId = ++_request;
    setState(() {
      _loading = true;
      _message = null;
    });
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 12);
    try {
      final base = Uri.parse(_api.endsWith('/') ? _api : '$_api/');
      final cities = await _get(client, base.resolve('api/cities')) as List;
      final matches = cities
          .where(
            (c) =>
                c['cityName'].toString().toLowerCase() ==
                widget.city['name'].toString().toLowerCase(),
          )
          .toList();
      if (matches.length != 1) {
        if (mounted && requestId == _request)
          setState(() => _message = t(
              'Use the preparation guide above. Extra online city notes are not available here yet.',
              'উপরের প্রস্তুতির গাইড দেখো। এই শহরের বাড়তি online notes এখনো নেই।'));
        return;
      }
      // The API returns one JSON object containing the city, its rules and its transit guides.
      final overview = await _get(
        client,
        base.resolve(
          'api/cities/${matches.single['cityId']}?language=${widget.bangla ? 'bn' : 'en'}',
        ),
      );
      // Do not update a removed screen or apply results from an obsolete request.
      if (!mounted || requestId != _request) return;
      setState(() {
        _rules = overview['rules'] as List;
        _transit = overview['transitGuides'] as List;
        if (_rules.isEmpty)
          _message = t(
            'No local rules in this language yet.',
            'এই ভাষায় স্থানীয় নিয়ম এখনো যোগ করা হয়নি।',
          );
      });
    } catch (_) {
      if (mounted && requestId == _request)
        setState(
          () => _message = t(
            'Online updates are unavailable. Your offline guide remains below.',
            'Online update পাওয়া যাচ্ছে না। Offline গাইড নিচে দেখতে পারবে।',
          ),
        );
    } finally {
      client.close(force: true);
      if (mounted && requestId == _request) setState(() => _loading = false);
    }
  }

  // Reuse the same card layout for lists of practical travel advice.
  Widget section(String title, IconData icon, List<String> items) => Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              for (final item in items)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text('• $item', style: const TextStyle(height: 1.5)),
                ),
            ],
          ),
        ),
      );
  // Open a link only after a user action and show a message if the platform cannot launch it.
  Future<void> _openLink(String url) async {
    try {
      await ServerSettings.channel.invokeMethod<void>('openExternalUrl', url);
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(t('Could not open link.', 'লিংক খোলা যায়নি।')),
          ),
        );
    }
  }

  // Use a scrollable, padded page so long guides remain readable on smaller displays.
  Widget _page(List<Widget> children) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 30),
        // Keep the page itself transparent. Only content has a reading surface,
        // leaving the country's photograph visible around and between cards.
        children: [
          for (final child in children)
            if (child is SizedBox)
              child
            else
              Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding:
                    child is Text ? const EdgeInsets.all(12) : EdgeInsets.zero,
                decoration: BoxDecoration(
                    color: const Color(0xf5fffaf1),
                    borderRadius: BorderRadius.circular(20)),
                clipBehavior: Clip.antiAlias,
                child: child,
              ),
        ],
      );
  // Describe the visible widgets from the current state; Flutter can call this many times.
  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 5,
        initialIndex: widget.initialSection.clamp(0, 4).toInt(),
        child: Scaffold(
          appBar: AppBar(
            backgroundColor: const Color(0xf5fffaf1),
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.city['name'] as String,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                Text(
                  widget.city['country'] as String,
                  style: const TextStyle(fontSize: 12),
                ),
              ],
            ),
            bottom: TabBar(
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              tabs: [
                Tab(
                  icon: const Icon(Icons.landscape_outlined),
                  text: t('Places', 'দর্শনীয় স্থান'),
                ),
                Tab(
                  icon: const Icon(Icons.restaurant_outlined),
                  text: t('Food', 'খাবার'),
                ),
                Tab(
                  icon: const Icon(Icons.train_outlined),
                  text: t('Transport', 'যাতায়াত'),
                ),
                Tab(
                  icon: const Icon(Icons.fact_check_outlined),
                  text: t('Rules', 'নিয়ম'),
                ),
                Tab(
                  icon: const Icon(Icons.school_outlined),
                  text: t('Students', 'শিক্ষার্থী'),
                ),
              ],
            ),
          ),
          body: TravelScenery(
              country: widget.city['country'] as String,
              child: SafeArea(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: TabBarView(
                      children: [
                        _page([
                          ClipRRect(
                            borderRadius: BorderRadius.circular(24),
                            child: CityPhoto(
                              city: widget.city['name'] as String,
                              contextName: widget.city['country'] as String,
                              height: 220,
                              overlay: Positioned(
                                left: 18,
                                right: 18,
                                bottom: 18,
                                child: Text(
                                  '${widget.city['name']} · ${widget.city['country']}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 24,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          FilledButton.tonalIcon(
                              onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                      builder: (_) => PracticalGuidePage(
                                          topic: GuideTopic.local,
                                          country:
                                              widget.city['country'] as String,
                                          city:
                                              widget.city['name'] as String))),
                              icon: const Icon(Icons.explore_outlined),
                              label: Text(t('Local guide', 'স্থানীয় গাইড'))),
                          const SizedBox(height: 16),
                          Text(
                            t('Places to explore', 'দর্শনীয় স্থান'),
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 12),
                          if (widget.city['directory'] == true)
                            section(
                              t('Directory city', 'City directory'),
                              Icons.info_outline,
                              [
                                t(
                                  'This city comes from GeoNames. Online place information appears below; it is article discovery, not a verified recommendation or live listing.',
                                  'এই city GeoNames থেকে এসেছে। নিচে app-এর ভেতরেই online জায়গার তথ্য দেখাবে; এগুলো article-এর ফল, যাচাই করা recommendation বা live listing নয়।',
                                ),
                              ],
                            ),
                          for (final sight
                              in List<String>.from(widget.city['sights']))
                            Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: Card(
                                margin: EdgeInsets.zero,
                                clipBehavior: Clip.antiAlias,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(24),
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    CityPhoto(
                                      city: sight,
                                      contextName:
                                          '${widget.city['name']}, ${widget.city['country']}',
                                      height: 218,
                                      overlay: Positioned(
                                        left: 18,
                                        right: 18,
                                        bottom: 18,
                                        child: Text(
                                          sight,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 22,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        12,
                                        10,
                                        12,
                                        12,
                                      ),
                                      child: Wrap(
                                        spacing: 8,
                                        runSpacing: 4,
                                        children: [
                                          PlaceBookmarkButton(
                                              name: sight,
                                              city:
                                                  widget.city['name'] as String,
                                              country: widget.city['country']
                                                  as String),
                                          TextButton.icon(
                                            onPressed: () =>
                                                Navigator.of(context).push(
                                              MaterialPageRoute<void>(
                                                builder: (_) => PlaceDetails(
                                                  name: sight,
                                                  city: widget.city['name']
                                                      as String,
                                                  country:
                                                      widget.city['country']
                                                          as String,
                                                  bangla: widget.bangla,
                                                ),
                                              ),
                                            ),
                                            icon:
                                                const Icon(Icons.info_outline),
                                            label:
                                                Text(t('Details', 'বিস্তারিত')),
                                          ),
                                          FilledButton.tonalIcon(
                                            onPressed: () => _openLink(
                                              'https://www.google.com/maps/dir/?api=1&destination=${Uri.encodeComponent('$sight, ${widget.city['name']}, ${widget.city['country']}')}',
                                            ),
                                            icon: const Icon(
                                                Icons.near_me_outlined),
                                            label: Text(
                                                t('Directions', 'পথ দেখো')),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          NativeDiscovery(
                            city: widget.city['name'] as String,
                            country: widget.city['country'] as String,
                            bangla: widget.bangla,
                          ),
                          Text(
                            t(
                              'Curated suggestions. Check current hours before visiting.',
                              'বাছাই করা পরামর্শ। যাওয়ার আগে বর্তমান সময়সূচি যাচাই করো।',
                            ),
                          ),
                        ]),
                        _page([
                          if (List<String>.from(widget.city['foods'])
                              .isNotEmpty)
                            section(
                              t('Local food', 'স্থানীয় খাবার'),
                              Icons.restaurant_outlined,
                              List<String>.from(widget.city['foods']),
                            )
                          else
                            section(
                              t('Find local food', 'স্থানীয় খাবার খুঁজো'),
                              Icons.restaurant_outlined,
                              [
                                t(
                                  'A curated food guide is not available for this directory city. Find restaurants, menus and current listings on Maps.',
                                  'এই directory city-র বাছাই করা food guide নেই। Maps-এ restaurant, menu ও বর্তমান listing খুঁজো।',
                                ),
                              ],
                            ),
                          NativeDiscovery(
                            city: widget.city['name'] as String,
                            country: widget.city['country'] as String,
                            bangla: widget.bangla,
                            food: true,
                          ),
                          for (final food
                              in List<String>.from(widget.city['foods']))
                            Card(
                              clipBehavior: Clip.antiAlias,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  CityPhoto(
                                    city: food,
                                    contextName:
                                        widget.city['country'] as String,
                                    height: 180,
                                  ),
                                  ListTile(
                                    title: Text(food),
                                    trailing: const Icon(Icons.chevron_right),
                                    subtitle: Text(t('Details', 'বিস্তারিত')),
                                    onTap: () => Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => PlaceDetails(
                                          name: food,
                                          city: widget.city['name'] as String,
                                          country:
                                              widget.city['country'] as String,
                                          bangla: widget.bangla,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ]),
                        _page([
                          section(
                            t('Getting around', 'যাতায়াত'),
                            Icons.train_outlined,
                            [
                              ...List<String>.from(widget.city['transit']),
                              ..._transit.map(
                                (g) =>
                                    '${g['transportType']}: ${g['instructions']}',
                              ),
                            ],
                          ),
                          for (final source
                              in widget.city['sources'] as List? ?? const [])
                            TextButton.icon(
                              onPressed: () =>
                                  _openLink(source['url'] as String),
                              icon: const Icon(Icons.open_in_new),
                              label: Text(source['label'] as String),
                            ),
                          if (widget.city['directory'] == true)
                            Text(
                              t(
                                'Check the local operator for routes, fares and last services. This directory entry does not contain verified transit instructions.',
                                'Route, fare ও শেষ service স্থানীয় operator-এর কাছে যাচাই করো। এই directory entry-তে যাচাই করা transit instruction নেই।',
                              ),
                            ),
                          TextButton.icon(
                            onPressed: () => _openLink(
                              'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent('public transport in ${widget.city['name']}, ${widget.city['country']}')}',
                            ),
                            icon: const Icon(Icons.map_outlined),
                            label: Text(
                              t('Explore transport on Maps',
                                  'Maps-এ যাতায়াত দেখো'),
                            ),
                          ),
                        ]),
                        _page([
                          if (_rules.isNotEmpty)
                            section(
                              t('Local city notes', 'শহরের স্থানীয় নিয়ম'),
                              Icons.storage_outlined,
                              _rules
                                  .map((r) =>
                                      '${r['title']}\n${r['description']}')
                                  .toList(),
                            ),
                          PracticalGuides(
                              topic: GuideTopic.rules,
                              country: widget.city['country'] as String,
                              city: widget.city['name'] as String),
                          if (_loading)
                            const Padding(
                              padding: EdgeInsets.all(16),
                              child: Center(child: CircularProgressIndicator()),
                            ),
                          if (_message != null)
                            Padding(
                              padding: const EdgeInsets.all(12),
                              child: Text(_message!),
                            ),
                          if (_api.isNotEmpty && !_loading)
                            TextButton.icon(
                              onPressed: _loadRules,
                              icon: const Icon(Icons.refresh),
                              label:
                                  Text(t('Refresh rules', 'নিয়ম আবার লোড করো')),
                            ),
                        ]),
                        _page([
                          PracticalGuides(
                              topic: GuideTopic.students,
                              country: widget.city['country'] as String,
                              city: widget.city['name'] as String),
                        ]),
                      ],
                    ),
                  ),
                ),
              )),
        ),
      );
}

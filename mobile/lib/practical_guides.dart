// Shared offline guide library: preparation advice and separately sourced country notes.
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app_language.dart';
import 'city_visuals.dart';
import 'server_settings.dart';

enum GuideTopic { local, rules, students }

class PracticalGuides extends StatefulWidget {
  const PracticalGuides({super.key, required this.topic, this.country = '',
    this.city = '', this.bundle});
  final GuideTopic topic;
  final String country;
  final String city;
  // A test can supply in-memory assets; production uses the packaged rootBundle.
  final AssetBundle? bundle;
  @override
  State<PracticalGuides> createState() => _PracticalGuidesState();
}

class _PracticalGuidesState extends State<PracticalGuides> {
  late Future<List<dynamic>> _data = _load();
  final _search = TextEditingController();
  String _category = 'All';
  bool _countryOnly = false;
  String t(String en, String bn) => AppLanguage.text(en, bn);
  String local(dynamic value) => value is Map
    ? (value[AppLanguage.code == 'bn' ? 'bn' : 'en'] ?? value['en'] ?? '').toString()
    : value.toString();

  // Load once per screen; opening a category never needs an internet connection.
  Future<List<dynamic>> _load() async {
    final result = <dynamic>[];
    for (final path in ['assets/guide_library.json', 'assets/public_rules.json',
      'assets/travel/credits.json']) {
      result.add(jsonDecode(await (widget.bundle ?? rootBundle).loadString(path)));
    }
    return result;
  }

  @override
  void dispose() { _search.dispose(); super.dispose(); }

  Future<void> _open(String url) async {
    try {
      await ServerSettings.channel.invokeMethod<void>('openExternalUrl', url);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(t('Could not open source.', 'সূত্র খোলা যায়নি।'))));
    }
  }

  IconData icon(String category) => switch (category) {
    'Documents' => Icons.badge_outlined,
    'Customs' => Icons.luggage_outlined,
    'Transport' => Icons.train_outlined,
    'Work' => Icons.work_outline,
    'Housing' => Icons.home_outlined,
    'Campus' => Icons.school_outlined,
    'Money' => Icons.account_balance_wallet_outlined,
    'Safety' => Icons.shield_outlined,
    'Food' => Icons.restaurant_outlined,
    'Connectivity' => Icons.wifi,
    'Culture' => Icons.temple_buddhist_outlined,
    _ => Icons.explore_outlined,
  };

  String categoryText(String value) => switch (value) {
    'All' => t('All', 'সব'), 'Documents' => t('Documents', 'কাগজপত্র'),
    'Customs' => t('Customs', 'কাস্টমস'), 'Public conduct' => t('Public conduct', 'আচরণ'),
    'Transport' => t('Transport', 'যাতায়াত'), 'Work' => t('Work', 'কাজ'),
    'Housing' => t('Housing', 'বাসস্থান'), 'Campus' => t('Campus', 'ক্যাম্পাস'),
    'Money' => t('Money', 'অর্থ'), 'Safety' => t('Safety', 'সুরক্ষা'),
    'Food' => t('Food', 'খাবার'), 'Connectivity' => t('Connectivity', 'সংযোগ'),
    'Culture' => t('Culture', 'সংস্কৃতি'), 'Arrival' => t('Arrival', 'পৌঁছানো'),
    'Daily life' => t('Daily life', 'দৈনন্দিন জীবন'), _ => value,
  };

  // The photo caption names its real location; an inspiration image is not presented as the selected city.
  Widget _banner(List<dynamic> photos) {
    if (widget.city.isNotEmpty) return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: ClipRRect(borderRadius: BorderRadius.circular(22), child: CityPhoto(
        city: widget.city, contextName: widget.country, height: 205,
        overlay: Positioned(left: 16, bottom: 18, right: 16, child: Text(
          '${widget.city} · ${widget.country}',
          style: const TextStyle(color: Colors.white, fontSize: 23, fontWeight: FontWeight.w800))))));
    if (photos.isEmpty) return const SizedBox.shrink();
    final index = widget.topic == GuideTopic.local ? 1 : widget.topic == GuideTopic.rules ? 0 : 2;
    final photo = photos[index % photos.length] as Map;
    return Padding(padding: const EdgeInsets.only(bottom: 16), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        ClipRRect(borderRadius: BorderRadius.circular(22), child: Stack(children: [
          Image.asset(photo['asset'] as String, height: 190, width: double.infinity,
            fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox(height: 190,
              child: Center(child: Icon(Icons.landscape_outlined, size: 60)))),
          Positioned(left: 0, right: 0, bottom: 0, child: Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter,
              end: Alignment.bottomCenter, colors: [Colors.transparent, Colors.black87])),
            child: Text('${t('Travel inspiration', 'ভ্রমণের অনুপ্রেরণা')} · ${photo['place']}, ${photo['country']}',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)))),
        ])),
        TextButton.icon(onPressed: () => _open(photo['source'] as String),
          icon: const Icon(Icons.photo_camera_outlined, size: 15),
          label: Text('${photo['author']} · ${photo['license']}', style: const TextStyle(fontSize: 11))),
      ]));
  }

  Widget _entry(Map<String, dynamic> entry) {
    final official = entry['kind'] == 'country';
    final source = (entry['source'] ?? '').toString();
    return Card(margin: const EdgeInsets.only(bottom: 10), elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: official ? const Color(0xffb78547) : const Color(0xffe8c69a))),
      child: ExpansionTile(key: ValueKey('${entry['id']}-${AppLanguage.code}'),
        tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: Icon(icon(entry['category'] as String), color: const Color(0xff985013)),
        title: Text(local(entry['title']), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        subtitle: Padding(padding: const EdgeInsets.only(top: 5), child: Text(
          '${categoryText(entry['category'] as String)} · ${official ? entry['country'] : t('General preparation', 'সাধারণ প্রস্তুতি')}',
          style: const TextStyle(fontSize: 12))),
        childrenPadding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Align(alignment: Alignment.centerLeft, child: SelectableText(local(entry['body']),
            style: const TextStyle(height: 1.65))),
          if (source.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text('${entry['publisher']} · ${t('Source checked', 'সূত্র দেখা হয়েছে')} ${entry['checked']}',
              style: const TextStyle(fontSize: 11, height: 1.5, color: Color(0xff775437))),
            TextButton.icon(onPressed: () => _open(source),
              icon: const Icon(Icons.open_in_new, size: 16),
              label: Text(t('Read official source', 'সরকারি সূত্র পড়ো'))),
          ],
        ],
      ));
  }

  // Retain older sourced country notes without mixing them with general checklist advice.
  List<Map<String, dynamic>> _entries(List<dynamic> data) {
    final catalog = data[0] as Map;
    final entries = (catalog['items'] as List).whereType<Map>()
      .map((row) => Map<String, dynamic>.from(row)).where((entry) =>
        entry['topic'] == widget.topic.name &&
        ((entry['country'] ?? '') == '' || entry['country'] == widget.country)).toList();
    final country = (data[1] as Map)[widget.country] as Map? ?? {};
    final kind = widget.topic == GuideTopic.students ? 'students' : 'rules';
    if (widget.topic != GuideTopic.local) {
      final legacy = country[kind] as List? ?? [];
      for (var i = 0; i < legacy.length; i++) {
        final row = legacy[i] as Map;
        // New, individually titled summaries replace a same-source legacy summary in this view.
        if (entries.any((entry) => entry['country'] == widget.country && entry['source'] == row['url'])) continue;
        entries.add({'id':'legacy-${widget.country}-$kind-$i', 'kind':'country',
          'country':widget.country, 'category':widget.topic == GuideTopic.students ? 'Work' : 'Culture',
          'title':{'en':'${widget.country} · country notes', 'bn':'${widget.country} · দেশের তথ্য'},
          'body':{'en':row['en'], 'bn':row['bn']}, 'source':row['url'],
          'publisher':'Official guidance', 'checked':row['checked']});
      }
    }
    return entries..sort((a,b) => (a['country'].toString().isEmpty ? 1 : 0)
      .compareTo(b['country'].toString().isEmpty ? 1 : 0));
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<dynamic>>(
    future: _data, builder: (context, snapshot) {
      if (snapshot.hasError) return Padding(padding: const EdgeInsets.all(16), child: Column(children: [
        Text(t('Guide library could not load.', 'Guide library লোড হয়নি।')),
        TextButton(onPressed: () => setState(() => _data = _load()), child: Text(t('Retry', 'আবার চেষ্টা'))),
      ]));
      if (!snapshot.hasData) return const Padding(padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()));
      final entries = _entries(snapshot.data!);
      final categories = ['All', ...entries.map((e) => e['category'] as String).toSet().toList()..sort()];
      final category = categories.contains(_category) ? _category : 'All';
      final query = _search.text.trim().toLowerCase();
      final matches = entries.where((entry) =>
        (category == 'All' || entry['category'] == category) &&
        (!_countryOnly || widget.country.isEmpty || entry['country'] == widget.country) &&
        '${local(entry['title'])} ${local(entry['body'])} ${entry['category']} ${entry['country']}'
          .toLowerCase().contains(query)).toList();
      final countryCount = entries.where((entry) => entry['kind'] == 'country').length;
      final heading = switch (widget.topic) {
        GuideTopic.local => t('Your local companion', 'স্থানীয় জীবন ও যাতায়াত'),
        GuideTopic.rules => t('Rules & local customs', 'নিয়ম ও স্থানীয় আচরণ'),
        GuideTopic.students => t('Study abroad, step by step', 'ধাপে ধাপে বিদেশে পড়াশোনা'),
      };
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const SizedBox(height: 12),
        _banner(snapshot.data![2] as List),
        Text(heading, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Text(widget.country.isEmpty
          ? t('Choose a country above for available country-specific notes.', 'দেশভিত্তিক তথ্য পেতে উপরে দেশ বেছে নাও।')
          : '${[widget.city, widget.country].where((v) => v.isNotEmpty).join(', ')} · $countryCount ${t('country notes', 'দেশভিত্তিক তথ্য')}',
          style: const TextStyle(height: 1.5, color: Color(0xff775437))),
        const SizedBox(height: 14),
        TextField(controller: _search, onChanged: (_) => setState(() {}),
          decoration: InputDecoration(prefixIcon: const Icon(Icons.search),
            hintText: t('Search this guide: tickets, work, smoking…', 'গাইডে খোঁজো: ticket, কাজ, smoking…'),
            filled: true, fillColor: const Color(0xfffff0d8),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none))),
        const SizedBox(height: 10),
        Wrap(spacing: 7, runSpacing: 4, children: [for (final item in categories)
          ChoiceChip(label: Text(categoryText(item)), selected: item == category,
            onSelected: (_) => setState(() => _category = item))]),
        if (widget.country.isNotEmpty && countryCount > 0)
          FilterChip(label: Text(t('Country notes only', 'শুধু দেশভিত্তিক তথ্য')), selected: _countryOnly,
            onSelected: (value) => setState(() => _countryOnly = value)),
        const SizedBox(height: 12),
        Text('${matches.length} ${t('guide cards · tap to read', 'গাইড card · খুলে পড়ো')}',
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
        const SizedBox(height: 10),
        if (matches.isEmpty) Padding(padding: const EdgeInsets.all(20), child: Text(
          t('No guide matches. Try another word or category.', 'মিল নেই। অন্য শব্দ বা category চেষ্টা করো।'))),
        for (final entry in matches) _entry(entry),
        if (widget.country.isNotEmpty && countryCount == 0)
          Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Text(
            t('Country-specific notes for this topic are not available here yet. These preparation cards still apply as checks.',
              'এই topic-এর দেশভিত্তিক তথ্য এখনো নেই। সাধারণ প্রস্তুতির card-গুলো checklist হিসেবে ব্যবহার করো।'))),
        const SizedBox(height: 10),
        Text(t('General preparation cards are practical checks, not a statement of every country’s law. Country notes show their source and check date. Read the current authority guidance for your situation.',
          'সাধারণ প্রস্তুতির card সব দেশের আইন নয়। দেশভিত্তিক তথ্যে source ও দেখা হওয়ার তারিখ আছে। নিজের অবস্থার জন্য বর্তমান সরকারি নির্দেশনা পড়ো।'),
          style: const TextStyle(fontSize: 12, height: 1.6, color: Color(0xff775437))),
        const SizedBox(height: 16),
      ]);
    });
}

class PracticalGuidePage extends StatelessWidget {
  const PracticalGuidePage({super.key, required this.topic, this.country = '', this.city = ''});
  final GuideTopic topic;
  final String country;
  final String city;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(AppLanguage.text('Local guide', 'স্থানীয় গাইড'))),
    body: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 760),
      child: ListView(padding: const EdgeInsets.all(20), children: [
        PracticalGuides(topic: topic, country: country, city: city),
      ]))));
}

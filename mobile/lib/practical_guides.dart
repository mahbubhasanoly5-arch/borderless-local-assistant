import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app_language.dart';
import 'server_settings.dart';

enum GuideTopic { local, rules, students }

class PracticalGuides extends StatefulWidget {
  const PracticalGuides(
      {super.key, required this.topic, this.country = '', this.city = ''});
  final GuideTopic topic;
  final String country;
  final String city;
  @override
  State<PracticalGuides> createState() => _PracticalGuidesState();
}

class _PracticalGuidesState extends State<PracticalGuides> {
  late final Future<Map<String, dynamic>> _sources = _load();

  Future<Map<String, dynamic>> _load() async =>
      jsonDecode(await rootBundle.loadString('assets/public_rules.json'))
          as Map<String, dynamic>;

  String t(String en, String bn) => AppLanguage.text(en, bn);

  Future<void> _open(String url) async {
    try {
      await ServerSettings.channel.invokeMethod<void>('openExternalUrl', url);
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(t('Could not open link.', 'লিংক খোলা যায়নি।'))));
    }
  }

  Widget _card(IconData icon, String title, String text,
          {String? url, String? label}) =>
      Card(
        margin: const EdgeInsets.only(bottom: 12),
        elevation: 0,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Color(0xffe8c69a))),
        child: Padding(
            padding: const EdgeInsets.all(18),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(icon, color: const Color(0xff985013), size: 21),
                const SizedBox(width: 10),
                Expanded(
                    child: Text(title,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 16)))
              ]),
              const SizedBox(height: 10),
              Text(text, style: const TextStyle(height: 1.6)),
              if (url != null)
                Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: TextButton.icon(
                        onPressed: () => _open(url),
                        icon: const Icon(Icons.open_in_new, size: 16),
                        label: Text(
                            label ?? t('Official source', 'সরকারি সূত্র')))),
            ])),
      );

  @override
  Widget build(BuildContext context) {
    final destination = [widget.city, widget.country]
        .where((value) => value.isNotEmpty)
        .join(', ');
    final heading = switch (widget.topic) {
      GuideTopic.local => t('Your local companion', 'স্থানীয় জীবন ও যাতায়াত'),
      GuideTopic.rules =>
        t('Travel rules & local customs', 'ভ্রমণের নিয়ম ও স্থানীয় আচরণ'),
      GuideTopic.students =>
        t('Your study-abroad guide', 'বিদেশে পড়াশোনার গাইড'),
    };
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SizedBox(height: 12),
      Text(heading,
          style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800)),
      const SizedBox(height: 8),
      Text(
          destination.isEmpty
              ? t('Start with these practical checks. Choose a country above for available country guidance.',
                  'এই প্রস্তুতিগুলো দিয়ে শুরু করো। দেশের তথ্য পেতে উপরে দেশ বেছে নাও।')
              : destination,
          style: const TextStyle(color: Color(0xff7b563b), height: 1.5)),
      const SizedBox(height: 18),
      if (widget.topic == GuideTopic.rules) ...[
        _card(
            Icons.badge_outlined,
            t('Documents before departure', 'রওনা হওয়ার আগে কাগজপত্র'),
            t('Keep copies of your passport, visa and booking details. Confirm entry conditions for your own passport with the destination embassy.',
                'Passport, visa ও booking-এর copy রাখো। নিজের passport অনুযায়ী entry conditions গন্তব্যের embassy-তে যাচাই করো।')),
        _card(
            Icons.medication_outlined,
            t('Medicines & customs', 'ওষুধ ও customs'),
            t('Check whether your medicines need a prescription or import permission. Read customs declaration instructions before packing.',
                'ওষুধের prescription বা import permission লাগবে কি না যাচাই করো। ব্যাগ গোছানোর আগে customs declaration-এর নির্দেশনা পড়ো।')),
        _card(
            Icons.temple_buddhist_outlined,
            t('Respect the place', 'স্থানীয় আচরণ ও পোশাক'),
            t('Read signs at religious sites, museums and public spaces. Ask before photographing people. Follow the venue’s dress and photography instructions.',
                'ধর্মীয় স্থান, museum ও public place-এর sign পড়ো। কারও ছবি তোলার আগে অনুমতি নাও। জায়গার পোশাক ও photography-এর নির্দেশনা মানো।')),
        _card(
            Icons.train_outlined,
            t('Transport & public spaces', 'যাতায়াত ও public space'),
            t('Check local smoking zones, waste sorting, ticket conditions and transport etiquette. Posted instructions differ by city and venue.',
                'Smoking zone, বর্জ্য আলাদা করা, ticket-এর শর্ত ও transport etiquette যাচাই করো। শহর ও জায়গাভেদে নির্দেশনা আলাদা হয়।')),
      ],
      if (widget.topic == GuideTopic.students) ...[
        _card(
            Icons.work_outline,
            t('Before accepting a job', 'কাজ নেওয়ার আগে'),
            t('Read your own visa and work-permission conditions. Ask immigration authorities and your university about permitted hours and restricted work.',
                'নিজের visa ও কাজের অনুমতির শর্ত পড়ো। কাজের সময় ও নিষিদ্ধ কাজের ধরন immigration authority ও university-তে যাচাই করো।')),
        _card(
            Icons.home_outlined,
            t('Settle into your new city', 'নতুন শহরে থাকার প্রস্তুতি'),
            t('Check address-registration deadlines, health cover, housing contracts and residence renewal dates. Keep a copy of signed documents.',
                'Address registration-এর deadline, health cover, housing contract ও residence renewal-এর তারিখ যাচাই করো। সই করা কাগজের copy রাখো।')),
        _card(
            Icons.school_outlined,
            t('Your campus support plan', 'University support'),
            t('Save your international-student office contact, enrolment dates and attendance requirements. Ask about language support and emergency assistance.',
                'International student office-এর যোগাযোগ, enrolment-এর তারিখ ও attendance-এর শর্ত লিখে রাখো। Language support ও জরুরি সহায়তা সম্পর্কে জেনে নাও।')),
      ],
      if (widget.topic == GuideTopic.local) ...[
        _card(
            Icons.flight_land,
            t('Arrive with a plan', 'পৌঁছানোর পরিকল্পনা'),
            t('Save your accommodation address offline. Check airport or station transfers and the last departure before travelling.',
                'থাকার ঠিকানা offline-এ রাখো। Airport বা station থেকে যাতায়াত ও শেষ departure-এর সময় আগে দেখে নাও।')),
        _card(
            Icons.directions_transit,
            t('Move around confidently', 'সহজে যাতায়াত'),
            t('Compare local transport passes and individual tickets. Check the operator’s current timetable, fares and platform information.',
                'Local transport pass ও আলাদা ticket তুলনা করো। Operator-এর বর্তমান timetable, ভাড়া ও platform-এর তথ্য দেখো।')),
        _card(
            Icons.local_pharmacy_outlined,
            t('Everyday essentials', 'প্রতিদিনের প্রয়োজন'),
            t('Locate a pharmacy, grocery shop and official visitor-information centre near your stay. Confirm opening hours before visiting.',
                'থাকার কাছাকাছি pharmacy, grocery ও official visitor information centre খুঁজে রাখো। যাওয়ার আগে খোলার সময় যাচাই করো।'),
            url: destination.isEmpty
                ? null
                : 'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent('visitor information centre in $destination')}',
            label: t(
                'Find visitor centres on Maps', 'Maps-এ visitor centre খোঁজো')),
      ],
      FutureBuilder<Map<String, dynamic>>(
          future: _sources,
          builder: (context, snapshot) {
            final sourceCountry = snapshot.data?[widget.country] as Map? ?? {};
            final kind =
                widget.topic == GuideTopic.students ? 'students' : 'rules';
            final entries = widget.topic == GuideTopic.local
                ? <dynamic>[]
                : sourceCountry[kind] as List? ?? [];
            return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final entry in entries)
                    _card(
                        Icons.verified_outlined,
                        '${widget.country} · ${t('Official source', 'সরকারি সূত্র')}',
                        '${entry[AppLanguage.code == 'bn' ? 'bn' : 'en']}\n\n${t('Source checked', 'সূত্র দেখা হয়েছে')} ${entry['checked']}',
                        url: entry['url'] as String),
                  if (snapshot.hasError)
                    Text(t(
                        'Country information could not load. The preparation checklist above remains available.',
                        'দেশের তথ্য লোড হয়নি। উপরের প্রস্তুতির checklist দেখতে পারবে।')),
                ]);
          }),
      Text(
          t('Preparation checklist. Read current destination rules and your own visa conditions before making decisions.',
              'প্রস্তুতির checklist। সিদ্ধান্ত নেওয়ার আগে গন্তব্যের বর্তমান নিয়ম ও নিজের visa conditions পড়ো।'),
          style: const TextStyle(
              fontSize: 12, height: 1.5, color: Color(0xff7b563b))),
      const SizedBox(height: 16),
    ]);
  }
}

class PracticalGuidePage extends StatelessWidget {
  const PracticalGuidePage(
      {super.key, required this.topic, this.country = '', this.city = ''});
  final GuideTopic topic;
  final String country;
  final String city;
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            title: Text(AppLanguage.text('Local guide', 'স্থানীয় গাইড'))),
        body: Center(
            child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: ListView(padding: const EdgeInsets.all(20), children: [
                  PracticalGuides(topic: topic, country: country, city: city)
                ]))),
      );
}

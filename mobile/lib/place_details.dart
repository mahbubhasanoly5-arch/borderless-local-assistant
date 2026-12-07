// Native detail screen for a discovered place, including article summary and explicit Maps actions.
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'app_language.dart';
import 'city_visuals.dart';
import 'server_settings.dart';
import 'account.dart';

class PlaceDetails extends StatefulWidget {
  const PlaceDetails(
      {super.key,
      required this.name,
      required this.city,
      required this.country,
      required this.bangla});
  final String name, city, country;
  final bool bangla;
  @override
  State<PlaceDetails> createState() => _PlaceDetailsState();
}

class _PlaceDetailsState extends State<PlaceDetails> {
  String? _summary;
  bool _loading = true;
  String? _error;
  HttpClient? _client;
  String t(String en, String bn) =>
      AppLanguage.text(en, bn, useBangla: widget.bangla);
  // Flutter calls this once when the screen is created; start its initial loading here.
  @override
  void initState() {
    super.initState();
    _load();
  }

  // Release controllers, timers or requests when this screen leaves the widget tree.
  @override
  void dispose() {
    _client?.close(force: true);
    super.dispose();
  }

  // Fetch the selected article summary and retain a readable error state if the network request fails.
  Future<void> _load() async {
    _client?.close(force: true);
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 12);
    _client = client;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final call = await client
          .getUrl(Uri.https(
              'en.wikipedia.org', '/api/rest_v1/page/summary/${widget.name}'))
          .timeout(const Duration(seconds: 12));
      call.headers.set(
          HttpHeaders.userAgentHeader, 'BorderlessLocal/0.9 (travel guide)');
      final response = await call.close().timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) throw const HttpException('No summary');
      final data = jsonDecode(await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 12))) as Map;
      if (!mounted) return;
      setState(() => _summary = data['extract']?.toString());
    } catch (_) {
      if (mounted)
        setState(() => _error = t(
            'Summary unavailable. Check your internet or retry.',
            'বিস্তারিত লোড হয়নি। Internet দেখো বা আবার চেষ্টা করো।'));
    } finally {
      client.close(force: true);
      if (mounted) setState(() => _loading = false);
    }
  }

  // Build a Maps search or directions URL; external navigation happens only when the user chooses it.
  Future<void> _maps(bool directions) async {
    final query = Uri.encodeComponent(
        '${widget.name}, ${widget.city}, ${widget.country}');
    final url = directions
        ? 'https://www.google.com/maps/dir/?api=1&destination=$query'
        : 'https://www.google.com/maps/search/?api=1&query=$query';
    try {
      await ServerSettings.channel.invokeMethod<void>('openExternalUrl', url);
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(t('Could not open Maps.', 'Maps খোলা যায়নি।'))));
    }
  }

  // Describe the visible widgets from the current state; Flutter can call this many times.
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            actions: [
              PlaceBookmarkButton(
                  name: widget.name, city: widget.city, country: widget.country)
            ],
            title: Text(t('Places', 'দর্শনীয় স্থান'),
                style: const TextStyle(fontSize: 17))),
        bottomNavigationBar: SafeArea(
            child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
                child: Row(children: [
                  Expanded(
                      child: OutlinedButton.icon(
                          onPressed: () => _maps(false),
                          icon: const Icon(Icons.map_outlined, size: 19),
                          label: const Text('Maps'))),
                  const SizedBox(width: 12),
                  Expanded(
                      child: FilledButton.icon(
                          onPressed: () => _maps(true),
                          icon: const Icon(Icons.near_me_outlined, size: 19),
                          label: Text(t('Directions', 'পথ দেখো')))),
                ]))),
        body: Center(
            child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
                    children: [
                      ClipRRect(
                          borderRadius: BorderRadius.circular(26),
                          child: CityPhoto(
                              city: widget.name,
                              contextName: '${widget.city}, ${widget.country}',
                              height: 300)),
                      const SizedBox(height: 24),
                      Text(widget.name,
                          style: const TextStyle(
                              fontSize: 27,
                              fontWeight: FontWeight.w800,
                              height: 1.15,
                              letterSpacing: -.5)),
                      const SizedBox(height: 10),
                      Row(children: [
                        const Icon(Icons.location_on_outlined,
                            size: 17, color: Color(0xffa8490c)),
                        const SizedBox(width: 6),
                        Expanded(
                            child: Text('${widget.city} · ${widget.country}',
                                style:
                                    const TextStyle(color: Color(0xff815a3b))))
                      ]),
                      const SizedBox(height: 24),
                      Text(t('Details', 'বিস্তারিত'),
                          style: const TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 12),
                      if (_loading) const LinearProgressIndicator(),
                      if (_summary != null)
                        Text(_summary!,
                            style: const TextStyle(
                                height: 1.75,
                                fontSize: 15,
                                color: Color(0xff654831))),
                      if (_error != null) Text(_error!),
                      if (!_loading && _summary == null)
                        TextButton.icon(
                            onPressed: _load,
                            icon: const Icon(Icons.refresh),
                            label: Text(t('Retry', 'আবার চেষ্টা'))),
                      const SizedBox(height: 24),
                      Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                              color: const Color(0xfff9e1bc),
                              borderRadius: BorderRadius.circular(18)),
                          child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(Icons.info_outline,
                                    size: 19, color: Color(0xffa8490c)),
                                const SizedBox(width: 10),
                                Expanded(
                                    child: Text(
                                        t('Summary: Wikipedia · may be in English. Check current opening hours, prices and local notices before visiting.',
                                            'তথ্য: Wikipedia · English-এ থাকতে পারে। যাওয়ার আগে সময়সূচি, খরচ ও স্থানীয় notice যাচাই করো।'),
                                        style: const TextStyle(
                                            fontSize: 12, height: 1.5)))
                              ])),
                    ]))),
      );
}

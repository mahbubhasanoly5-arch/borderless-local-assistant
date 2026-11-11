import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app_language.dart';
import 'server_settings.dart';

class TravelCover extends StatefulWidget {
  const TravelCover({super.key, required this.onExplore});
  final VoidCallback onExplore;
  @override
  State<TravelCover> createState() => _TravelCoverState();
}

class _TravelCoverState extends State<TravelCover> {
  final _pages = PageController();
  List<Map<String, dynamic>> _photos = [];
  int _index = 0;
  Timer? _timer;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final data =
        jsonDecode(await rootBundle.loadString('assets/travel/credits.json'))
            as List;
    if (!mounted) return;
    setState(() => _photos =
        data.map((row) => Map<String, dynamic>.from(row as Map)).toList());
    _timer = Timer.periodic(const Duration(seconds: 9), (_) {
      if (!mounted ||
          !_pages.hasClients ||
          MediaQuery.disableAnimationsOf(context) ||
          _photos.length < 2) return;
      _pages.animateToPage((_index + 1) % _photos.length,
          duration: const Duration(milliseconds: 650), curve: Curves.easeInOut);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pages.dispose();
    super.dispose();
  }

  Future<void> _credits(Map<String, dynamic> photo) async {
    await showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (context) => SafeArea(
            child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(photo['place'] as String,
                          style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 12),
                      Text('${photo['author']} · ${photo['license']}'),
                      const SizedBox(height: 8),
                      const Text(
                          'Photo displayed with cropping and a colour overlay.'),
                      const SizedBox(height: 12),
                      for (final entry in [
                        ('Photo source', photo['source']),
                        ('License', photo['licenseUrl'])
                      ])
                        TextButton.icon(
                            onPressed: () async {
                              try {
                                await ServerSettings.channel.invokeMethod<void>(
                                    'openExternalUrl', entry.$2);
                              } catch (_) {
                                if (context.mounted)
                                  ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                          content:
                                              Text('Could not open source.')));
                              }
                            },
                            icon: const Icon(Icons.open_in_new, size: 16),
                            label: Text(entry.$1)),
                    ]))));
  }

  @override
  Widget build(BuildContext context) {
    final tall = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    return SizedBox(
        height: tall ? 450 : 340,
        child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: _photos.isEmpty
                ? const ColoredBox(color: Color(0xffb56b31))
                : Stack(fit: StackFit.expand, children: [
                    PageView.builder(
                        controller: _pages,
                        itemCount: _photos.length,
                        onPageChanged: (value) =>
                            setState(() => _index = value),
                        itemBuilder: (_, index) => Image.asset(
                            _photos[index]['asset'] as String,
                            fit: BoxFit.cover,
                            semanticLabel:
                                '${_photos[index]['place']}, ${_photos[index]['country']}')),
                    const IgnorePointer(
                        child: DecoratedBox(
                            decoration: BoxDecoration(
                                gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                          Color(0x11752e0d),
                          Color(0x22532109),
                          Color(0xef47230f)
                        ])))),
                    Positioned(
                        top: 14,
                        left: 14,
                        child: FilledButton.tonalIcon(
                            style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xccfff0d4),
                                foregroundColor: const Color(0xff603311)),
                            onPressed: () => _credits(_photos[_index]),
                            icon: const Icon(Icons.photo_outlined, size: 15),
                            label: Text(_photos[_index]['place'] as String,
                                style: const TextStyle(fontSize: 12)))),
                    Positioned(
                        left: 22,
                        right: 22,
                        bottom: 18,
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                  AppLanguage.text('GO FAR. FEEL LOCAL.',
                                      'দূরে যাও, আপন করে নাও।'),
                                  style: const TextStyle(
                                      color: Color(0xffffd79c),
                                      fontSize: 11,
                                      letterSpacing: 1.5,
                                      fontWeight: FontWeight.w700)),
                              const SizedBox(height: 10),
                              Text(
                                  AppLanguage.text('Your next adventure',
                                      'নতুন পথের হাতছানি'),
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 32,
                                      height: 1.08,
                                      fontWeight: FontWeight.w800)),
                              const SizedBox(height: 8),
                              Text(
                                  '${_photos[_index]['place']} · ${_photos[_index]['country']}',
                                  style: const TextStyle(
                                      color: Color(0xffffe5c4))),
                              const SizedBox(height: 16),
                              Row(children: [
                                Expanded(
                                    child: FilledButton.icon(
                                        onPressed: widget.onExplore,
                                        icon:
                                            const Icon(Icons.explore_outlined),
                                        label: Text(AppLanguage.text(
                                            'Explore destinations',
                                            'গন্তব্য খুঁজো')))),
                                const SizedBox(width: 12),
                                for (var index = 0;
                                    index < _photos.length;
                                    index++)
                                  SizedBox(
                                      width: 24,
                                      height: 44,
                                      child: IconButton(
                                          padding: EdgeInsets.zero,
                                          tooltip:
                                              _photos[index]['place'] as String,
                                          onPressed: () => _pages.animateToPage(
                                              index,
                                              duration: const Duration(
                                                  milliseconds: 400),
                                              curve: Curves.easeInOut),
                                          icon: Icon(
                                              index == _index
                                                  ? Icons.circle
                                                  : Icons.circle_outlined,
                                              color: const Color(0xffffd79c),
                                              size: index == _index ? 11 : 8))),
                              ]),
                            ])),
                  ])));
  }
}

// Full-screen, offline destination photography behind the home content.
import 'dart:convert';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'server_settings.dart';
import 'city_visuals.dart';
import 'country_scenery.dart';

class TravelScenery extends StatefulWidget {
  const TravelScenery({super.key, required this.child, this.country = ''});
  final Widget child;
  final String country;
  @override
  State<TravelScenery> createState() => _TravelSceneryState();
}

class _TravelSceneryState extends State<TravelScenery> {
  List<Map<String, dynamic>> _photos = [];
  int _selected = 0;
  Timer? _rotation;

  Map<String, dynamic>? get _bundled {
    if (_photos.isEmpty) return null;
    if (widget.country.isEmpty) return _photos[_selected];
    for (final photo in _photos) {
      if (photo['country'] == widget.country) return photo;
    }
    return null;
  }

  String get _landmark => countryLandmarks[widget.country] ?? widget.country;

  @override
  void initState() {
    super.initState();
    _load();
    // Rotate only the general home background. Country guides keep their own
    // landmark, and reduced-motion/hidden routes never rotate automatically.
    _rotation = Timer.periodic(const Duration(seconds: 18), (_) {
      if (!mounted ||
          _photos.length < 2 ||
          widget.country.isNotEmpty ||
          !TickerMode.valuesOf(context).enabled ||
          MediaQuery.disableAnimationsOf(context)) return;
      setState(() => _selected = (_selected + 1) % _photos.length);
    });
  }

  @override
  void dispose() {
    _rotation?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final rows =
        jsonDecode(await rootBundle.loadString('assets/travel/credits.json'))
            as List;
    final photos =
        rows.map((row) => Map<String, dynamic>.from(row as Map)).toList();
    // Start with Paris; rotate through the other licensed travel photos.
    photos.sort((a, b) => (a['country'] == 'France' ? 0 : 1)
        .compareTo(b['country'] == 'France' ? 0 : 1));
    if (mounted) setState(() => _photos = photos);
  }

  void _showCredit() {
    final photo = _bundled ??
        {
          'place': _landmark,
          'country': widget.country,
          'author':
              'Wikipedia / Wikimedia · open the source for image credits and licensing.',
          'source':
              'https://en.wikipedia.org/wiki/${Uri.encodeComponent(_landmark)}',
        };
    showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (context) => SafeArea(
            child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${photo['place']} · ${photo['country']}',
                          style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 12),
                      Text(
                          '${photo['author']}${photo['license'] == null ? '' : ' · ${photo['license']}'}'),
                      const Text(
                          'Displayed with cropping and a colour overlay.'),
                      for (final link in [
                        ('Photo source', photo['source']),
                        if (photo['licenseUrl'] != null)
                          ('License', photo['licenseUrl'])
                      ])
                        TextButton(
                            onPressed: () async {
                              try {
                                await ServerSettings.channel.invokeMethod<void>(
                                    'openExternalUrl', link.$2);
                              } catch (_) {
                                if (context.mounted)
                                  ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                          content:
                                              Text('Could not open source.')));
                              }
                            },
                            child: Text(link.$1)),
                    ]))));
  }

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        const ColoredBox(color: Color(0xffe8efee)),
        if (_photos.isNotEmpty) ...[
          // Decorative imagery is excluded from screen-reader navigation.
          Positioned.fill(
              child: AnimatedSwitcher(
                  layoutBuilder: (current, previous) => Stack(
                      fit: StackFit.expand,
                      children: [...previous, if (current != null) current]),
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 900),
                  child: _bundled == null
                      ? IgnorePointer(
                          key: ValueKey('country-${widget.country}'),
                          child: CityPhoto(
                              key: ValueKey(widget.country),
                              city: _landmark,
                              contextName: widget.country,
                              compact: true,
                              height: MediaQuery.sizeOf(context).height))
                      : Image.asset(_bundled!['asset'] as String,
                          key: ValueKey(_bundled!['asset']),
                          fit: BoxFit.cover,
                          alignment: Alignment.center,
                          excludeFromSemantics: true,
                          errorBuilder: (_, __, ___) =>
                              const ColoredBox(color: Color(0xffe8efee))))),
          const Positioned.fill(
              child: DecoratedBox(
                  decoration: BoxDecoration(
                      gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0x220d2429), Color(0x660d2429)])))),
        ],
        widget.child,
        if (_photos.isNotEmpty)
          Positioned(
              right: 8,
              bottom: 8,
              child: Material(
                  color: const Color(0xe6fffaf1),
                  shape: const CircleBorder(),
                  child: IconButton(
                      tooltip: 'Background photo credits',
                      onPressed: _showCredit,
                      icon: const Icon(Icons.info_outline, size: 18)))),
      ]);
}

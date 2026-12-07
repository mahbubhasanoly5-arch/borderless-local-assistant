// Personal accounts use the trusted first-party server. Passwords/tokens are never written to preferences.
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'server_settings.dart';

class Account extends ChangeNotifier {
  static final instance = Account();
  String? _token;
  String? email;
  List<Map<String, dynamic>> bookmarks = [];
  bool get signedIn => _token != null;
  bool _writing = false;
  static String keyFor(Map<String, dynamic> item) =>
      jsonEncode([item['kind'], item['country'], item['city'], item['name']]);
  bool contains(Map<String, dynamic> item) =>
      bookmarks.any((b) => keyFor(b) == keyFor(item));

  Future<dynamic> _request(String path,
      {Map<String, String>? form, String? token}) async {
    // Account credentials never follow an arbitrary custom guide-server setting or HTTP redirect.
    const configured = String.fromEnvironment('ACCOUNT_API_URL',
        defaultValue: ServerSettings.defaultUrl);
    final base = Uri.parse('$configured/');
    if (base.scheme != 'https' &&
        !(kDebugMode && ['localhost', '127.0.0.1'].contains(base.host))) {
      throw const AccountError('Accounts require a secure HTTPS connection.');
    }
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 45);
    try {
      final request = await client
          .openUrl(
              form == null ? 'GET' : 'POST', base.resolve('api/account/$path'))
          .timeout(const Duration(seconds: 45));
      request.followRedirects = false;
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      if (token != null)
        request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      if (form != null) {
        request.headers.set(HttpHeaders.contentTypeHeader,
            'application/x-www-form-urlencoded; charset=utf-8');
        request.write(form.entries
            .map((e) =>
                '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}')
            .join('&'));
      }
      final response =
          await request.close().timeout(const Duration(seconds: 45));
      final bytes = <int>[];
      await for (final chunk in response.timeout(const Duration(seconds: 45))) {
        bytes.addAll(chunk);
        if (bytes.length > 6000000)
          throw const AccountError('Server response is too large.');
      }
      dynamic data;
      try {
        data = jsonDecode(utf8.decode(bytes));
      } catch (_) {}
      if (response.statusCode == 404)
        throw const AccountError(
            'Accounts are not active on the server yet. Please update the server first.');
      if (response.statusCode != 200) {
        if (response.statusCode == 401 && token != null && token == _token)
          _clear();
        throw AccountError(data is Map && data['error'] is String
            ? data['error'] as String
            : 'Account service is unavailable. Please try again.');
      }
      return data;
    } on AccountError {
      rethrow;
    } catch (_) {
      throw const AccountError(
          'Could not connect. Check your internet and try again.');
    } finally {
      client.close(force: true);
    }
  }

  Future<void> signIn(String address, String password,
      {bool register = false}) async {
    final result = await _request(register ? 'register' : 'login',
        form: {'email': address.trim(), 'password': password});
    if (result is! Map ||
        result['token'] is! String ||
        result['email'] is! String)
      throw const AccountError('Unexpected account response.');
    final token = result['token'] as String;
    final rows = await _fetch(token);
    _token = token;
    email = result['email'] as String;
    bookmarks = rows;
    notifyListeners();
  }

  Future<List<Map<String, dynamic>>> _fetch(String token) async {
    final result = await _request('bookmarks', token: token);
    if (result is! List)
      throw const AccountError('Unexpected bookmark response.');
    final rows = <Map<String, dynamic>>[];
    for (final raw in result) {
      try {
        final row = Map<String, dynamic>.from(jsonDecode(raw as String) as Map);
        if (row['kind'] == 'city') {
          final city = row['data'];
          if (city is! Map ||
              city['name'] != row['name'] ||
              city['country'] != row['country'] ||
              city['region'] is! String) continue;
          if (['sights', 'foods', 'transit'].any((field) =>
              city[field] is! List ||
              (city[field] as List).any((v) => v is! String))) continue;
          if (city['sources'] != null &&
              (city['sources'] is! List ||
                  (city['sources'] as List).any((v) =>
                      v is! Map ||
                      v['url'] is! String ||
                      v['label'] is! String))) continue;
        }
        if (['city', 'place'].contains(row['kind']) &&
            row['name'] is String &&
            row['city'] is String &&
            row['country'] is String) rows.add(row);
      } catch (_) {
        /* Ignore a malformed entry without hiding other bookmarks. */
      }
    }
    return rows;
  }

  Future<void> refresh() async {
    final token = _token;
    if (token == null) return;
    final rows = await _fetch(token);
    if (_token == token) {
      bookmarks = rows;
      notifyListeners();
    }
  }

  Future<void> toggle(Map<String, dynamic> item) async {
    final token = _token;
    if (token == null)
      throw const AccountError('Sign in to save personal bookmarks.');
    if (_writing)
      throw const AccountError(
          'Please wait for the previous bookmark to finish.');
    _writing = true;
    try {
      final remove = contains(item);
      final payload = jsonEncode(item);
      if (payload.length > 10000)
        throw const AccountError(
            'This guide is too large to save to your account.');
      await _request('bookmarks', token: token, form: {
        'key': keyFor(item),
        'payload': payload,
        'action': remove ? 'remove' : 'save'
      });
      if (_token != token) return;
      bookmarks = [
        ...bookmarks.where((b) => keyFor(b) != keyFor(item)),
        if (!remove) item
      ];
      notifyListeners();
    } finally {
      _writing = false;
    }
  }

  void _clear() {
    _token = null;
    email = null;
    bookmarks = [];
    notifyListeners();
  }

  Future<void> signOut() async {
    final token = _token;
    try {
      if (token != null) await _request('logout', token: token, form: {});
    } finally {
      _clear();
    }
  }

  Future<void> delete(String password) async {
    final token = _token;
    if (token == null) return;
    await _request('delete', token: token, form: {'password': password});
    _clear();
  }
}

class AccountError implements Exception {
  const AccountError(this.message);
  final String message;
  @override
  String toString() => message;
}

Future<void> openAccount(BuildContext context) => Navigator.of(context)
    .push(MaterialPageRoute<void>(builder: (_) => const AccountPage()));

class AccountPage extends StatefulWidget {
  const AccountPage({super.key});
  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  final _email = TextEditingController(),
      _password = TextEditingController(),
      _confirm = TextEditingController();
  bool _register = false, _busy = false;
  String? _error;
  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      _password.clear();
      _confirm.clear();
    } catch (e) {
      if (mounted)
        setState(
            () => _error = e is AccountError ? e.message : 'Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submit() async {
    if (_register && _password.text != _confirm.text) {
      setState(() => _error = 'Passwords do not match.');
      return;
    }
    if (_password.text.length < 12 ||
        _password.text.length > 128 ||
        !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(_email.text.trim())) {
      setState(() =>
          _error = 'Enter a valid email and a password of 12–128 characters.');
      return;
    }
    await _run(() => Account.instance
        .signIn(_email.text, _password.text, register: _register));
  }

  Future<void> _delete() async {
    final password = TextEditingController();
    final value = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
                title: const Text('Delete account?'),
                content: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Text(
                      'Your account and all cloud bookmarks will be permanently deleted. Device-only saved guides stay on this device.'),
                  TextField(
                      controller: password,
                      obscureText: true,
                      enableSuggestions: false,
                      autocorrect: false,
                      decoration: const InputDecoration(
                          labelText: 'Confirm your password')),
                ]),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel')),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, password.text),
                      child: const Text('Delete permanently'))
                ]));
    // Keep the dialog controller alive until its closing animation has completed.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    password.dispose();
    if (value != null && mounted)
      await _run(() => Account.instance.delete(value));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: Account.instance,
      builder: (context, _) {
        final account = Account.instance;
        return Scaffold(
            appBar: AppBar(title: const Text('My account')),
            body: Center(
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 500),
                    child:
                        ListView(padding: const EdgeInsets.all(24), children: [
                      const Icon(Icons.travel_explore, size: 48),
                      const SizedBox(height: 16),
                      Text(
                          account.signedIn
                              ? 'Your travel bookmarks'
                              : _register
                                  ? 'Create your account'
                                  : 'Welcome back',
                          style: Theme.of(context).textTheme.headlineSmall),
                      const SizedBox(height: 12),
                      if (account.signedIn) ...[
                        Text(account.email!),
                        const SizedBox(height: 12),
                        Text('${account.bookmarks.length} cloud bookmarks'),
                        const Text(
                            'Find your cities and places in Saved. Sign in on another device to retrieve them.'),
                        const SizedBox(height: 16),
                        OutlinedButton.icon(
                            onPressed:
                                _busy ? null : () => _run(account.refresh),
                            icon: const Icon(Icons.refresh),
                            label: const Text('Refresh bookmarks')),
                        OutlinedButton(
                            onPressed:
                                _busy ? null : () => _run(account.signOut),
                            child: const Text('Sign out')),
                        TextButton(
                            onPressed: _busy ? null : _delete,
                            child: const Text(
                                'Delete account and cloud bookmarks')),
                      ] else ...[
                        const Text(
                            'Save your favourite cities and tourist spots to your own account. Browsing and device-only saved guides do not require login.'),
                        const SizedBox(height: 20),
                        TextField(
                            controller: _email,
                            enabled: !_busy,
                            keyboardType: TextInputType.emailAddress,
                            autocorrect: false,
                            autofillHints: const [AutofillHints.email],
                            decoration:
                                const InputDecoration(labelText: 'Email')),
                        const SizedBox(height: 12),
                        TextField(
                            controller: _password,
                            enabled: !_busy,
                            obscureText: true,
                            enableSuggestions: false,
                            autocorrect: false,
                            maxLength: 128,
                            decoration: const InputDecoration(
                                labelText: 'Password',
                                helperText: '12–128 characters'),
                            onSubmitted: (_) => _submit()),
                        if (_register)
                          TextField(
                              controller: _confirm,
                              enabled: !_busy,
                              obscureText: true,
                              enableSuggestions: false,
                              autocorrect: false,
                              decoration: const InputDecoration(
                                  labelText: 'Confirm password')),
                        const SizedBox(height: 16),
                        FilledButton(
                            onPressed: _busy ? null : _submit,
                            child:
                                Text(_register ? 'Create account' : 'Sign in')),
                        TextButton(
                            onPressed: _busy
                                ? null
                                : () => setState(() {
                                      _register = !_register;
                                      _error = null;
                                      _password.clear();
                                      _confirm.clear();
                                    }),
                            child: Text(_register
                                ? 'Already have an account? Sign in'
                                : 'New here? Create account')),
                        const Text(
                            'Keep your password safe. Email verification and password recovery are not available in this preview. You will sign in again after restarting the app.'),
                      ],
                      if (_busy)
                        const Padding(
                            padding: EdgeInsets.all(12),
                            child: Center(child: CircularProgressIndicator())),
                      if (_error != null)
                        Padding(
                            padding: const EdgeInsets.only(top: 16),
                            child: Text(_error!,
                                style: TextStyle(
                                    color:
                                        Theme.of(context).colorScheme.error))),
                      const SizedBox(height: 16),
                      const Text(
                          'Account data: your email, a protected password hash and your chosen bookmarks are stored on our server. You can delete them from this screen.'),
                    ]))));
      });
}

// Reusable for both curated sights and discovered tourist-place detail screens.
class PlaceBookmarkButton extends StatelessWidget {
  const PlaceBookmarkButton(
      {super.key,
      required this.name,
      required this.city,
      required this.country});
  final String name, city, country;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: Account.instance,
      builder: (context, _) {
        final item = {
          'kind': 'place',
          'name': name,
          'city': city,
          'country': country
        };
        final saved = Account.instance.contains(item);
        return IconButton(
            tooltip: saved ? 'Remove bookmark' : 'Bookmark this place',
            icon: Icon(saved ? Icons.bookmark : Icons.bookmark_border),
            onPressed: () async {
              if (!Account.instance.signedIn) await openAccount(context);
              if (!context.mounted || !Account.instance.signedIn) return;
              try {
                await Account.instance.toggle(item);
              } catch (e) {
                if (context.mounted)
                  ScaffoldMessenger.of(context)
                      .showSnackBar(SnackBar(content: Text(e.toString())));
              }
            });
      });
}

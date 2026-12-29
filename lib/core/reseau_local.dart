import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;

/// Pendant le développement, le serveur tourne sur un PC dont l'adresse change
/// avec le réseau (maison, partage de connexion). Ce client cherche le PC sur
/// le réseau du téléphone. Une adresse publique ou en HTTPS n'est pas concernée.
class ClientLocal extends http.BaseClient {
  ClientLocal(
    this.serveur, {
    http.Client? transport,
    Future<bool> Function(String hote, int port, Duration delai)? joindre,
    Future<List<String>> Function()? adresses,
  }) : _transport = transport ?? http.Client(),
       _joindre = joindre ?? _ouvrir,
       _adresses = adresses ?? _adressesDuTelephone,
       _hote = serveur.host;

  /// L'adresse donnée à la compilation, essayée en premier.
  final Uri serveur;

  final http.Client _transport;
  final Future<bool> Function(String, int, Duration) _joindre;
  final Future<List<String>> Function() _adresses;
  String _hote;
  DateTime? _vu;
  DateTime? _introuvable;
  Future<void>? _recherche;

  /// Rien pour un serveur de production : le client ordinaire suffit.
  static ClientLocal? pour(String url) {
    final uri = Uri.parse(url);
    return uri.scheme == 'http' && estPrivee(uri.host)
        ? ClientLocal(uri)
        : null;
  }

  static bool estPrivee(String hote) =>
      RegExp(r'^(10\.|192\.168\.|172\.(1[6-9]|2\d|3[01])\.)\d+(\.\d+){1,2}$')
          .hasMatch(hote);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (request.url.host != serveur.host) return _transport.send(request);
    await (_recherche ??= _chercher().whenComplete(() => _recherche = null));
    final corps = await request.finalize().toBytes();
    final copie = http.Request(request.method, request.url.replace(host: _hote))
      ..headers.addAll(request.headers)
      ..followRedirects = request.followRedirects
      ..bodyBytes = corps;
    try {
      return await _transport.send(copie);
    } catch (_) {
      _vu = null;
      rethrow;
    }
  }

  Future<void> _chercher() async {
    bool recent(DateTime? moment) =>
        moment != null &&
        DateTime.now().difference(moment) < const Duration(seconds: 10);
    if (recent(_vu) || recent(_introuvable)) return;
    final trouve = await _joindre(_hote, serveur.port, _patience)
        ? _hote
        : await _balayer();
    if (trouve == null) {
      _introuvable = DateTime.now();
    } else {
      _hote = trouve;
      _vu = DateTime.now();
    }
  }

  static const _patience = Duration(seconds: 2);

  /// Toutes les adresses voisines à la fois ; la première qui répond gagne.
  Future<String?> _balayer() async {
    final voisins = {
      serveur.host,
      for (final adresse in await _adresses())
        for (var i = 1; i < 255; i++)
          '${adresse.substring(0, adresse.lastIndexOf('.'))}.$i',
    };
    final trouve = Completer<String?>();
    final essais = [
      for (final hote in voisins)
        _joindre(hote, serveur.port, const Duration(seconds: 1)).then((joint) {
          if (joint && !trouve.isCompleted) trouve.complete(hote);
        }),
    ];
    unawaited(
      Future.wait(essais).then((_) {
        if (!trouve.isCompleted) trouve.complete(null);
      }),
    );
    return trouve.future;
  }

  @override
  void close() => _transport.close();

  static Future<bool> _ouvrir(String hote, int port, Duration delai) async {
    try {
      (await Socket.connect(hote, port, timeout: delai)).destroy();
      return true;
    } on SocketException {
      return false;
    }
  }

  /// Wi-Fi et partage de connexion, jamais le réseau de l'opérateur.
  static Future<List<String>> _adressesDuTelephone() async => [
    for (final carte in await NetworkInterface.list(
      type: InternetAddressType.IPv4,
    ))
      if (!RegExp('^(rmnet|ccmni)').hasMatch(carte.name))
        for (final adresse in carte.addresses)
          if (estPrivee(adresse.address)) adresse.address,
  ];
}

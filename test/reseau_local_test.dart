import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:playland/core/reseau_local.dart';

void main() {
  test('seule une adresse locale en HTTP est cherchée', () {
    expect(ClientLocal.pour('http://192.168.1.4:8421'), isNotNull);
    expect(ClientLocal.pour('https://192.168.1.4:8421'), isNull);
    expect(ClientLocal.pour('http://127.0.0.1:8421'), isNull);
    expect(ClientLocal.pour('https://stock.exemple.com'), isNull);
  });

  test('le PC est retrouvé après un changement de réseau', () async {
    var pc = '192.168.1.4';
    final appels = <Uri>[];
    final client = ClientLocal(
      Uri.parse('http://192.168.1.4:8421'),
      transport: MockClient((requete) async {
        appels.add(requete.url);
        if (requete.url.host != pc) throw http.ClientException('injoignable');
        return http.Response(requete.body, 200);
      }),
      joindre: (hote, _, _) async => hote == pc,
      adresses: () async => ['10.42.7.1'],
    );
    final adresse = Uri.parse('http://192.168.1.4:8421/rest/v1/x?a=1');

    await client.post(adresse, body: 'avant');
    pc = '10.42.7.33';
    // La première demande échoue et déclenche la recherche à la suivante.
    await expectLater(
      client.get(adresse),
      throwsA(isA<http.ClientException>()),
    );
    final reponse = await client.post(adresse, body: 'après');

    expect(reponse.body, 'après');
    expect(appels.last.toString(), 'http://10.42.7.33:8421/rest/v1/x?a=1');
  });
}

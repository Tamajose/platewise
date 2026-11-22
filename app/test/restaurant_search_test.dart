import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:platewise/core/networking/repository.dart';
import 'package:platewise/features/nearby/restaurant_search.dart';

const origin = LatLng(23.46073, 91.18088);

Map<String, Object?> restaurant(int id, String name, double latitude) => {
  'type': 'node',
  'id': id,
  'lat': latitude,
  'lon': 91.181,
  'tags': {'amenity': 'restaurant', 'name': name},
};

http.Response overpass(List<Object?> elements) => http.Response(
  jsonEncode({'elements': elements}),
  200,
  headers: {'Content-Type': 'application/json; charset=utf-8'},
);

void main() {
  test(
    'loads nearby listings, supports area centers, and ranks matches',
    () async {
      final service = RestaurantSearch(
        MockClient((request) async {
          expect(request.method, 'POST');
          expect(request.url.path, '/api-as/interpreter');
          expect(request.url.query, isEmpty);
          expect(
            request.bodyFields['data'],
            contains('(around:1100,23.461,91.181)'),
          );
          return overpass([
            {
              'type': 'way',
              'id': 2,
              'center': {'lat': 23.467, 'lon': 91.181},
              'tags': {
                'amenity': 'restaurant',
                'name': 'River Kitchen',
                'cuisine': 'south_asian;bengali',
              },
            },
            restaurant(1, 'Corner Restaurant', 23.461),
            restaurant(3, 'Outside Radius', 23.478),
            restaurant(4, 'Malformed Point', 123.0),
            restaurant(5, ' ', 23.461),
          ]);
        }),
      );

      final results = await service.search(origin, 1);
      expect(rankRestaurants(results, '').map((place) => place.name), [
        'Corner Restaurant',
        'River Kitchen',
      ]);
      final match = rankRestaurants(results, 'BENGALI south asian').single;
      expect(match.cuisine, 'south asian, bengali');
      expect(match.directions.queryParameters['destination'], '23.467,91.181');
      expect(rankRestaurants(results, 'sushi'), isEmpty);
    },
  );

  test(
    'uses a second source after an outage and accepts a live empty result',
    () async {
      final endpoints = <String>[];
      final service = RestaurantSearch(
        MockClient((request) async {
          endpoints.add(request.url.host);
          return endpoints.length == 1 ? http.Response('', 503) : overpass([]);
        }),
      );

      expect(await service.search(origin, 3), isEmpty);
      expect(endpoints, ['ovp.dresel.systems', 'overpass-api.de']);
    },
  );

  test(
    'a failed search raises an error instead of returning sample menus',
    () async {
      final service = RestaurantSearch(
        MockClient((_) async => http.Response('Unavailable', 200)),
      );
      await expectLater(
        service.search(origin, 3),
        throwsA(
          isA<PlateError>().having(
            (error) => error.code,
            'code',
            'RESTAURANT_SEARCH_UNAVAILABLE',
          ),
        ),
      );
    },
  );
}

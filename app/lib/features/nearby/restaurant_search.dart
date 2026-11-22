import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../../core/networking/repository.dart';
import '../comparison/decision_models.dart';

const maxNearbyRadiusKm = 25.0;
const _amenities = {
  'restaurant': 'Restaurant',
  'fast_food': 'Fast food',
  'cafe': 'Café',
};
final _wordSeparator = RegExp(r'[\s,;_-]+');

final restaurantSearchProvider = Provider((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return RestaurantSearch(client);
});

class NearbyRestaurant {
  const NearbyRestaurant({
    required this.id,
    required this.name,
    required this.category,
    required this.cuisine,
    required this.point,
    required this.distanceKm,
  });

  final String id, name, category, cuisine;
  final LatLng point;
  final double distanceKm;

  Uri get directions => Uri.https('www.google.com', '/maps/dir/', {
    'api': '1',
    'destination': '${point.latitude},${point.longitude}',
  });
}

class RestaurantSearch {
  RestaurantSearch(this._client);

  final http.Client _client;

  Future<List<NearbyRestaurant>> search(LatLng point, double radiusKm) async {
    if (!_validPoint(point) ||
        !radiusKm.isFinite ||
        radiusKm < 1 ||
        radiusKm > maxNearbyRadiusKm) {
      throw const PlateError('Select a valid location and search radius.');
    }

    // Allow for rounding of the search center. The final radius uses the original pin.
    final meters = (radiusKm * 1000).round() + 100;
    final latitude = point.latitude.toStringAsFixed(3);
    final longitude = point.longitude.toStringAsFixed(3);
    final query =
        '[out:json][timeout:10];'
        'nwr["amenity"~"^(restaurant|fast_food|cafe)\$"]["name"]'
        '(around:$meters,$latitude,$longitude);out center;';

    // The public Asia mirror covers the pilot areas and their neighbors.
    final useAsia =
        point.latitude >= 5 &&
        point.latitude <= 38 &&
        point.longitude >= 60 &&
        point.longitude <= 100;
    final endpoints = [
      if (useAsia) Uri.https('ovp.dresel.systems', '/api-as/interpreter'),
      Uri.https('overpass-api.de', '/api/interpreter'),
      if (!useAsia) Uri.https('overpass.private.coffee', '/api/interpreter'),
    ];
    for (final endpoint in endpoints) {
      try {
        final response = await _query(endpoint, query);
        if (response.statusCode != 200) continue;
        return _restaurants(response.bodyBytes, point, radiusKm);
      } on Exception {
        // A second Overpass instance can serve the same public dataset.
        continue;
      }
    }

    throw const PlateError(
      'Live restaurant search is unavailable. Try again or reduce the radius.',
      code: 'RESTAURANT_SEARCH_UNAVAILABLE',
      retryable: true,
    );
  }

  Future<http.Response> _query(Uri endpoint, String query) async {
    final abort = Completer<void>();
    final request =
        http.AbortableRequest('POST', endpoint, abortTrigger: abort.future)
          ..headers['Accept'] = 'application/json'
          ..bodyFields = {'data': query};
    if (!kIsWeb) request.headers['User-Agent'] = 'PlateWise/1.0';
    return _client
        .send(request)
        .then(http.Response.fromStream)
        .timeout(
          const Duration(seconds: 12),
          onTimeout: () {
            abort.complete();
            throw TimeoutException('Restaurant search timed out.');
          },
        );
  }
}

bool _validPoint(LatLng point) =>
    point.latitude.isFinite &&
    point.longitude.isFinite &&
    point.latitude.abs() <= 90 &&
    point.longitude.abs() <= 180;

List<NearbyRestaurant> _restaurants(
  List<int> bytes,
  LatLng origin,
  double radiusKm,
) {
  final data = jsonDecode(utf8.decode(bytes));
  if (data is! Map || data['elements'] is! List || data['remark'] != null) {
    throw const FormatException('Incomplete restaurant response.');
  }
  final restaurants = <String, NearbyRestaurant>{};
  for (final item in data['elements'] as List) {
    if (item is! Map || item['tags'] is! Map) continue;
    final tags = item['tags'] as Map;
    final name = tags['name'];
    final category = _amenities[tags['amenity']];
    final type = item['type'];
    final id = item['id'];
    if (name is! String ||
        name.trim().isEmpty ||
        category == null ||
        !['node', 'way', 'relation'].contains(type) ||
        id is! int ||
        id <= 0) {
      continue;
    }
    final coordinates = item['center'] is Map ? item['center'] as Map : item;
    final lat = coordinates['lat'];
    final lon = coordinates['lon'];
    if (lat is! num || lon is! num) continue;
    final point = LatLng(lat.toDouble(), lon.toDouble());
    if (!_validPoint(point)) continue;
    final distance = distanceKm(
      origin.latitude,
      origin.longitude,
      point.latitude,
      point.longitude,
    );
    if (distance > radiusKm) continue;

    final cuisine = tags['cuisine'];
    final placeId = '$type/$id';
    restaurants[placeId] = NearbyRestaurant(
      id: placeId,
      name: name.trim(),
      category: category,
      cuisine: cuisine is String
          ? cuisine
                .split(';')
                .map((part) => part.replaceAll('_', ' ').trim())
                .where((part) => part.isNotEmpty)
                .join(', ')
          : '',
      point: point,
      distanceKm: distance,
    );
  }
  return restaurants.values.toList();
}

String _searchText(String text) =>
    text.toLowerCase().replaceAll(_wordSeparator, ' ').trim();

List<NearbyRestaurant> rankRestaurants(
  Iterable<NearbyRestaurant> restaurants,
  String query,
) {
  final term = _searchText(query);
  final words = term.split(' ');
  final matches = <({NearbyRestaurant place, int relevance})>[];
  for (final place in restaurants) {
    final name = _searchText(place.name);
    final cuisine = _searchText(place.cuisine);
    final description = '$name $cuisine ${_searchText(place.category)}';
    if (!words.every(description.contains)) continue;

    final relevance = term.isEmpty || name == term || cuisine == term
        ? 0
        : name.startsWith(term) || cuisine.startsWith(term)
        ? 1
        : 2;
    matches.add((place: place, relevance: relevance));
  }
  matches.sort((a, b) {
    final relevance = a.relevance.compareTo(b.relevance);
    if (relevance != 0) return relevance;
    final distance = a.place.distanceKm.compareTo(b.place.distanceKm);
    return distance != 0 ? distance : a.place.id.compareTo(b.place.id);
  });
  return [for (final match in matches) match.place];
}

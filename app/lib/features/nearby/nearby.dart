import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/models.dart';
import '../../core/networking/repository.dart';
import '../../core/theme/plate_theme.dart';
import '../../core/widgets/plate_widgets.dart';
import '../comparison/decide.dart';
import '../comparison/decision_models.dart';
import '../meal_logging/review.dart';
import 'restaurant_search.dart';

const _areas = {
  'Cumilla Town Hall': LatLng(23.4607, 91.1809),
  'University of Cumilla area': LatLng(23.4243, 91.1386),
  'Dhaka Dhanmondi': LatLng(23.746, 90.376),
};

class NearbyScreen extends ConsumerStatefulWidget {
  const NearbyScreen({super.key});
  @override
  ConsumerState<NearbyScreen> createState() => _NearbyScreenState();
}

class _NearbyScreenState extends ConsumerState<NearbyScreen> {
  final map = MapController();
  LatLng? point;
  String? area, locationError, searchError;
  String query = '';
  double radius = 3;
  bool showMap = false,
      loading = false,
      locating = false,
      mapReady = false,
      showSamples = false;
  List<NearbyRestaurant>? restaurants;

  @override
  void dispose() {
    map.dispose();
    super.dispose();
  }

  void select(LatLng value, {String? label, bool move = true}) {
    setState(() {
      point = value;
      area = label;
      restaurants = null;
      locationError = null;
      searchError = null;
    });
    if (showMap && mapReady && move) map.move(value, 13.5);
  }

  Future<void> locate() async {
    if (locating || loading) return;
    setState(() {
      locating = true;
      locationError = null;
      searchError = null;
    });
    final Position here;
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw const PlateError(
          'Location services are unavailable. Select an area or enter coordinates.',
        );
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.unableToDetermine) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw const PlateError(
          'Location permission was denied. Select a place or tap the map.',
        );
      }
      here = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 8),
        ),
      );
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          locationError = e is PlateError ? e.message : 'Current location could not be found. Select a place or tap the map.';
        });
      }
      return;
    } finally {
      if (mounted) setState(() => locating = false);
    }
    if (!mounted) return;
    select(LatLng(here.latitude, here.longitude), label: 'Current location');
    await search();
  }

  Future<void> search() async {
    final where = point;
    if (where == null || loading || locating) return;
    setState(() {
      loading = true;
      locationError = null;
      searchError = null;
      restaurants = null;
    });
    try {
      final rows = await ref
          .read(restaurantSearchProvider)
          .search(where, radius);
      if (mounted) setState(() => restaurants = rows);
    } on Object catch (e) {
      if (mounted) setState(() => searchError = visibleError(e));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> coordinates() async {
    final chosen = await showDialog<LatLng>(
      context: context,
      builder: (_) => _CoordinatesDialog(point ?? _areas.values.first),
    );
    if (chosen != null && mounted) select(chosen);
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(configProvider);
    final useTiles = config.protectedMapTiles;
    final busy = loading || locating;
    final pin = point;
    final matches = rankRestaurants(restaurants ?? [], query);
    final visiblePlaces = matches.take(24).toList();
    return PageScroll(
      maxWidth: 1080,
      children: [
        const PageHeading(
          'Nearby',
          detail:
              'Find live restaurant listings around your selected location.',
        ),
        const SizedBox(height: 18),
        AdaptiveColumns(
          primaryFlex: 2,
          secondaryFlex: 3,
          primary: Surface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionTitle('Search area'),
                const SizedBox(height: 12),
                PrimaryButton(
                  locating ? 'Locating…' : 'Use my location',
                  icon: Icons.my_location_rounded,
                  busy: locating,
                  onPressed: busy ? null : locate,
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  key: ValueKey(area),
                  initialValue: _areas.containsKey(area) ? area : null,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Select a location',
                    prefixIcon: Icon(Icons.place_outlined),
                  ),
                  hint: Text(
                    area ??
                        (pin == null ? 'Choose an area' : 'Custom map point'),
                  ),
                  items: [
                    for (final entry in _areas.entries)
                      DropdownMenuItem(
                        value: entry.key,
                        child: Text(entry.key, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: busy
                      ? null
                      : (a) {
                          if (a != null) select(_areas[a]!, label: a);
                        },
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Text('Radius ${radius.toStringAsFixed(0)} km'),
                    Expanded(
                      child: Slider(
                        value: radius,
                        min: 1,
                        max: maxNearbyRadiusKm,
                        divisions: maxNearbyRadiusKm.toInt() - 1,
                        label: '${radius.toStringAsFixed(0)} km',
                        onChanged: busy
                            ? null
                            : (r) => setState(() {
                                radius = r;
                                restaurants = null;
                                searchError = null;
                              }),
                      ),
                    ),
                  ],
                ),
                SecondaryButton(
                  'Search this area',
                  icon: Icons.search,
                  onPressed: busy || pin == null ? null : search,
                ),
                if (locationError != null) ...[
                  const SizedBox(height: 8),
                  ErrorState(locationError!, retry: locate),
                ],
                if (searchError != null) ...[
                  const SizedBox(height: 8),
                  ErrorState(searchError!, retry: search),
                ],

                TextButton(
                  onPressed: busy ? null : coordinates,
                  child: const Text('Enter coordinates'),
                ),
              ],
            ),
          ),
          secondary: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                decoration: const InputDecoration(
                  labelText: 'Restaurant or cuisine',
                  prefixIcon: Icon(Icons.search),
                ),
                textInputAction: TextInputAction.done,
                onChanged: (value) => setState(() => query = value),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  if (showMap)
                    Expanded(
                      child: Text(
                        'Tap the map to set your pin',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    )
                  else
                    const Spacer(),
                  TextButton.icon(
                    onPressed: () => setState(() {
                      showMap = !showMap;
                      mapReady = false;
                    }),
                    icon: Icon(
                      showMap ? Icons.view_list_outlined : Icons.map_outlined,
                    ),
                    label: Text(showMap ? 'List view' : 'Map view'),
                  ),
                ],
              ),
              if (showMap)
                ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: SizedBox(
                    height: 235,
                    child: FlutterMap(
                      mapController: map,
                      options: MapOptions(
                        initialCenter: pin ?? _areas.values.first,
                        initialZoom: 13.5,
                        minZoom: 5,
                        maxZoom: 18,
                        backgroundColor: const Color(0xFFE8EEE2),
                        interactionOptions: const InteractionOptions(
                          flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                        ),
                        onTap: busy
                            ? null
                            : (_, where) => select(where, move: false),
                        onMapReady: () => mapReady = true,
                      ),
                      children: [
                        if (useTiles)
                          TileLayer(
                            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                            userAgentPackageName: kIsWeb
                                ? 'unknown'
                                : 'com.platewise.platewise',
                            maxNativeZoom: 19,
                          ),
                        if (!useTiles) const _SchematicGrid(),
                        if (pin != null)
                          CircleLayer(
                            circles: [
                              CircleMarker(
                                point: pin,
                                radius: radius * 1000,
                                useRadiusInMeter: true,
                                color: PlateColors.forest.withValues(
                                  alpha: .12,
                                ),
                                borderColor: PlateColors.forest.withValues(
                                  alpha: .55,
                                ),
                                borderStrokeWidth: 1,
                              ),
                            ],
                          ),
                        MarkerLayer(
                          markers: [
                            for (final place in visiblePlaces)
                              Marker(
                                point: place.point,
                                width: 46,
                                height: 46,
                                child: Tooltip(
                                  message: place.name,
                                  child: const IconTile(
                                    Icons.restaurant,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            if (pin != null)
                              Marker(
                                point: pin,
                                width: 45,
                                height: 45,
                                child: const Icon(
                                  Icons.location_on,
                                  color: PlateColors.deep,
                                  size: 42,
                                  semanticLabel: 'Selected location',
                                ),
                              ),
                          ],
                        ),
                        if (useTiles)
                          RichAttributionWidget(
                            attributions: [
                              TextSourceAttribution(
                                'OpenStreetMap contributors',
                                onTap: () => launchUrl(
                                  Uri.parse(
                                    'https://www.openstreetmap.org/copyright',
                                  ),
                                ),
                              ),
                            ],
                          )
                        else
                          const Align(
                            alignment: Alignment.bottomRight,
                            child: Padding(
                              padding: EdgeInsets.all(5),
                              child: IndicatorTag(
                                'Schematic pin map',
                                background: Colors.white,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),

              if (showMap) const SizedBox(height: 12),
              if (!loading &&
                  restaurants == null &&
                  searchError == null &&
                  locationError == null)
                const EmptyState(
                  'Choose a search area',
                  'Use your current location, select an area, or set a pin on the map.',
                  icon: Icons.place_outlined,
                ),
              if (loading) const LoadingState('Finding nearby restaurants…'),
              if (restaurants != null) ...[
                const SizedBox(height: 14),
                SectionTitle(
                  'Nearby restaurants',
                  detail: matches.length > visiblePlaces.length
                      ? 'Showing ${visiblePlaces.length} of ${matches.length} matches'
                      : null,
                ),
                const SizedBox(height: 7),
                if (restaurants!.isEmpty)
                  const EmptyState(
                    'No restaurants found',
                    'Try a larger radius or a different location.',
                    icon: Icons.location_off_outlined,
                  )
                else if (matches.isEmpty)
                  const EmptyState(
                    'No matches',
                    'Try another restaurant name or cuisine.',
                    icon: Icons.search_off_outlined,
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () => launchUrl(
                      Uri.parse('https://www.openstreetmap.org/copyright'),
                    ),
                    child: const Text('© OpenStreetMap contributors'),
                  ),
                ),
                for (final place in visiblePlaces) ...[
                  _RestaurantCard(place),
                  const SizedBox(height: 9),
                ],
              ],
              if (config.demo) ...[
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => setState(() => showSamples = !showSamples),
                  child: Text(
                    showSamples ? 'Hide sample menus' : 'Sample menus',
                  ),
                ),
                if (showSamples)
                  _SampleMenus(
                    point: pin ?? _areas.values.first,
                    radius: radius,
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _RestaurantCard extends StatelessWidget {
  const _RestaurantCard(this.place);
  final NearbyRestaurant place;

  @override
  Widget build(BuildContext context) {
    final distance = place.distanceKm < 1
        ? '${(place.distanceKm * 1000).round()} m'
        : '${place.distanceKm.toStringAsFixed(1)} km';
    final description = place.cuisine.isEmpty ? place.category : place.cuisine;
    return Surface(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const IconTile(Icons.restaurant_outlined),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  place.name,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text('$description · $distance'),
                TextButton.icon(
                  onPressed: () async {
                    final opened = await launchUrl(place.directions);
                    if (!opened && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Directions could not be opened.'),
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.directions_outlined),
                  label: const Text('Directions'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

final _sampleMenusProvider = FutureProvider.autoDispose
    .family<List<NearbyMeal>, ({LatLng point, double radius})>((ref, area) {
      final budget = suggestedBudget(ref.watch(overviewProvider).value);
      return ref
          .watch(repositoryProvider)
          .nearby(
            area.point.latitude,
            area.point.longitude,
            area.radius,
            budget,
          );
    });

class _SampleMenus extends ConsumerWidget {
  const _SampleMenus({required this.point, required this.radius});
  final LatLng point;
  final double radius;

  Future<void> choose(BuildContext context, NearbyMeal meal) async {
    final saved = await context.push<bool>(
      '/review',
      extra: ReviewArgs(
        MealDraft(
          id: ids.v4(),
          source: MealSource.nearby,
          items: [meal.food],
          model: 'demo-fixtures',
          assumptions: [
            '${meal.portion} · ${meal.restaurant}',
            'Illustrative seeded menu. Availability and nutrition are unverified.',
          ],
        ),
      ),
    );
    if (saved == true && context.mounted) context.go('/today');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final request = _sampleMenusProvider((point: point, radius: radius));
    final samples = ref.watch(request);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle(
          'Sample meal suggestions',
          detail: 'Illustrative menus and portions from fictional venues.',
        ),
        const SizedBox(height: 7),
        if (samples.isLoading) const LoadingState('Loading sample meals…'),
        if (samples.hasError)
          ErrorState(
            visibleError(samples.error!),
            retry: () => ref.invalidate(request),
          ),
        if (samples.value?.isEmpty ?? false)
          const EmptyState(
            'No sample meals available',
            'Try a larger radius or choose Cumilla Town Hall.',
            icon: Icons.location_off_outlined,
          ),
        for (final meal in samples.value ?? <NearbyMeal>[]) ...[
          Surface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const IconTile(Icons.restaurant_outlined),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            meal.name,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(
                            '${meal.restaurant} · ${meal.distance.toStringAsFixed(1)} km',
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text('${meal.range.label} kcal · ${meal.portion}'),
                const SizedBox(height: 6),
                BudgetFitBadge(meal.fit),
                const SizedBox(height: 5),
                TextButton(
                  onPressed: () => choose(context, meal),
                  child: const Text('Review this meal'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 7),
        ],
        const SizedBox(height: 8),
        const DisclaimerNotice(),
      ],
    );
  }
}

class _SchematicGrid extends StatelessWidget {
  const _SchematicGrid();
  @override
  Widget build(BuildContext context) => const IgnorePointer(
    child: CustomPaint(painter: _GridPainter(), size: Size.infinite),
  );
}

class _GridPainter extends CustomPainter {
  const _GridPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final lines = Paint()
      ..color = const Color(0xFFC9D8C8)
      ..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 29) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), lines);
    }
    for (double y = 0; y < size.height; y += 29) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), lines);
    }
  }

  @override
  bool shouldRepaint(_GridPainter oldDelegate) => false;
}

class _CoordinatesDialog extends StatefulWidget {
  const _CoordinatesDialog(this.point);
  final LatLng point;
  @override
  State<_CoordinatesDialog> createState() => _CoordinatesDialogState();
}

class _CoordinatesDialogState extends State<_CoordinatesDialog> {
  final form = GlobalKey<FormState>();
  late TextEditingController latitude, longitude;
  @override
  void initState() {
    super.initState();
    latitude = TextEditingController(
      text: widget.point.latitude.toStringAsFixed(5),
    );
    longitude = TextEditingController(
      text: widget.point.longitude.toStringAsFixed(5),
    );
  }

  @override
  void dispose() {
    latitude.dispose();
    longitude.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Enter coordinates'),
    scrollable: true,
    content: Form(
      key: form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final field in [
            (latitude, 'Latitude', 85),
            (longitude, 'Longitude', 180),
          ]) ...[
            TextFormField(
              controller: field.$1,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
                signed: true,
              ),
              decoration: InputDecoration(labelText: field.$2),
              validator: (value) {
                final n = double.tryParse(value!.trim());
                return n == null || !n.isFinite || n.abs() > field.$3
                    ? 'Enter –${field.$3} to ${field.$3}.'
                    : null;
              },
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      PrimaryButton(
        'Use location',
        onPressed: () {
          if (form.currentState!.validate()) {
            Navigator.pop(
              context,
              LatLng(
                double.parse(latitude.text.trim()),
                double.parse(longitude.text.trim()),
              ),
            );
          }
        },
      ),
    ],
  );
}

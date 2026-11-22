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

const areas = {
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
  LatLng point = areas.values.first;
  String? area = areas.keys.first, error;
  double radius = 3;
  bool showMap = true,
      dirty = false,
      loading = false,
      locating = false,
      mapReady = false;
  int searchRevision = 0;
  List<NearbyMeal>? meals;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) search();
    });
  }

  @override
  void dispose() {
    map.dispose();
    super.dispose();
  }

  void select(LatLng value, {String? label, bool move = true}) {
    setState(() {
      point = value;
      area = label;
      dirty = true;
    });
    if (showMap && mapReady && move) map.move(value, 13.5);
  }

  Future<void> locate() async {
    setState(() {
      locating = true;
      error = null;
    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw const PlateError(
          'Location services are unavailable. Select a place below.',
        );
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw const PlateError(
          'Location permission was denied. Select a place or tap the map.',
        );
      }
      final here = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 8),
        ),
      );
      if (mounted) {
        select(
          LatLng(here.latitude, here.longitude),
          label: 'Current location',
        );
      }
    } on Object catch (e) {
      if (mounted) {
        setState(
          () => error = e is PlateError ? e.message : 'Current location could not be found. Select a place or tap the map.',
        );
      }
    } finally {
      if (mounted) setState(() => locating = false);
    }
  }

  Future<void> search() async {
    final revision = ++searchRevision;
    final where = point;
    final limit = radius;
    final budget = suggestedBudget(ref.read(overviewProvider).value);
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final rows = await ref
          .read(repositoryProvider)
          .nearby(where.latitude, where.longitude, limit, budget);
      if (mounted && revision == searchRevision) {
        setState(() {
          meals = rows;
          dirty = point != where || radius != limit;
        });
      }
    } on Object catch (e) {
      if (mounted && revision == searchRevision) {
        setState(() => error = visibleError(e));
      }
    } finally {
      if (mounted && revision == searchRevision) {
        setState(() => loading = false);
      }
    }
  }

  Future<void> coordinates() async {
    final chosen = await showDialog<LatLng>(
      context: context,
      builder: (_) => _CoordinatesDialog(point),
    );
    if (chosen != null && mounted) select(chosen);
  }

  Future<void> choose(NearbyMeal meal) async {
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
    if (saved == true && mounted) context.go('/today');
  }

  @override
  Widget build(BuildContext context) {
    final useTiles = ref.watch(configProvider).protectedMapTiles;
    final budget = suggestedBudget(ref.watch(overviewProvider).value);
    ref.listen(overviewProvider, (before, after) {
      if (!dirty &&
          suggestedBudget(before?.value) != suggestedBudget(after.value) &&
          after.hasValue) {
        search();
      }
    });
    final visibleMarkers = <String, NearbyMeal>{
      for (final meal in meals ?? <NearbyMeal>[]) meal.restaurantId: meal,
    };
    return PageScroll(
      children: [
        const PageHeading(
          'Nearby',
          detail: 'Pick a location and find seeded meals that fit your budget.',
        ),
        const SizedBox(height: 13),
        Wrap(
          spacing: 8,
          runSpacing: 5,
          children: [
            const IndicatorTag(
              'Seeded menus',
              icon: Icons.inventory_2_outlined,
            ),
            IndicatorTag(
              budget == null
                  ? 'No budget set'
                  : '${number(budget)} kcal remaining',
              icon: Icons.track_changes,
            ),
          ],
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          key: ValueKey(area),
          initialValue: areas.containsKey(area) ? area : null,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Select a location',
            prefixIcon: Icon(Icons.place_outlined),
          ),
          hint: Text(area ?? 'Custom map point'),
          items: [
            for (final entry in areas.entries)
              DropdownMenuItem(
                value: entry.key,
                child: Text(entry.key, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (a) {
            if (a != null) select(areas[a]!, label: a);
          },
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          runSpacing: 7,
          children: [
            SecondaryButton(
              locating ? 'Locating…' : 'Use my location',
              icon: Icons.my_location_rounded,
              onPressed: locating ? null : locate,
            ),
            TextButton(
              onPressed: coordinates,
              child: const Text('Enter coordinates'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: Text(
                showMap ? 'Tap the map to set your pin' : 'List view',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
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
                  initialCenter: point,
                  initialZoom: 13.5,
                  minZoom: 5,
                  maxZoom: 18,
                  backgroundColor: const Color(0xFFE8EEE2),
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                  ),
                  onTap: (_, where) => select(where, move: false),
                  onMapReady: () => mapReady = true,
                ),
                children: [
                  if (useTiles)
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: kIsWeb
                          ? 'unknown'
                          : 'com.platewise.platewise',
                      maxNativeZoom: 19,
                    ),
                  if (!useTiles) const _SchematicGrid(),
                  CircleLayer(
                    circles: [
                      CircleMarker(
                        point: point,
                        radius: radius * 1000,
                        useRadiusInMeter: true,
                        color: PlateColors.forest.withValues(alpha: .12),
                        borderColor: PlateColors.forest.withValues(alpha: .55),
                        borderStrokeWidth: 1,
                      ),
                    ],
                  ),
                  MarkerLayer(
                    markers: [
                      for (final venue in visibleMarkers.values)
                        Marker(
                          point: LatLng(venue.latitude, venue.longitude),
                          width: 46,
                          height: 46,
                          child: Tooltip(
                            message: venue.restaurant,
                            child: const IconTile(
                              Icons.restaurant,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      Marker(
                        point: point,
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
        const SizedBox(height: 10),
        Row(
          children: [
            Text('Radius ${radius.toStringAsFixed(0)} km'),
            Expanded(
              child: Slider(
                value: radius,
                min: 1,
                max: 25,
                divisions: 24,
                label: '${radius.toStringAsFixed(0)} km',
                onChanged: (r) => setState(() {
                  radius = r;
                  dirty = true;
                }),
              ),
            ),
          ],
        ),
        PrimaryButton(
          'Search this area',
          busy: loading,
          icon: Icons.search,
          onPressed: search,
        ),
        if (error != null) ...[
          const SizedBox(height: 8),
          ErrorState(error!, retry: search),
        ],
        const SizedBox(height: 16),
        SectionTitle(
          'Meal suggestions',
          detail: dirty
              ? 'Location or radius changed. Search again to refresh.'
              : 'Illustrative menus and portions from fictional venues.',
        ),
        const SizedBox(height: 7),
        if (loading && meals == null)
          const LoadingState('Looking for seeded meals…'),
        if (meals?.isEmpty ?? false)
          const EmptyState(
            'No seeded meals here',
            'Try a larger radius or choose Cumilla Town Hall.',
            icon: Icons.location_off_outlined,
          ),
        for (final meal in meals ?? <NearbyMeal>[]) ...[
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
                  onPressed: () => choose(meal),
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

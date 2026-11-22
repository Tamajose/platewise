import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http_parser/http_parser.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../features/comparison/decision_models.dart';
import '../../features/weekly/progress_models.dart';
import '../config/app_config.dart';
import '../models.dart';
import 'demo_foods.dart';

const ids = Uuid();

class PlateError implements Exception {
  const PlateError(
    this.message, {
    this.code = 'UNAVAILABLE',
    this.retryable = false,
    this.requestId,
  });
  final String message, code;
  final bool retryable;
  final String? requestId;
  @override
  String toString() => message;
}

String visibleError(Object error) => error is PlateError
    ? error.message
    : 'PlateWise could not finish that request. Check your connection and try again.';

typedef Capabilities = ({bool liveAi, bool banglaText, bool banglaSpeech});

abstract class PlateRepository {
  bool get demo;
  Future<void> bootstrap();
  Future<Overview> overview();
  Future<Capabilities> capabilities();
  Future<void> saveProfile(Profile profile, {required bool targetConfirmed});
  Future<void> sampleDay() async {}
  Future<String?> upload(Uint8List bytes);
  Future<MealDraft> analyzePhoto(String? path);
  Future<MealDraft> analyzeText(
    String description,
    String language, {
    MealSource source = MealSource.text,
  });
  Future<SavedMeal> saveMeal(MealDraft draft);
  Future<void> deleteMeal(String id);
  Future<void> discardPhoto(String? path);
  Future<void> retryMediaCleanup();
  Future<String?> mealImage(String id);
  Future<List<MenuOption>> extractMenu(String? path);
  Future<DecisionResult> compare(List<DecisionOption> options, int? budget);
  Future<List<NearbyMeal>> nearby(
    double latitude,
    double longitude,
    double radius,
    int? budget,
  );
  Future<String> transcribe(
    Uint8List audio,
    String filename,
    String mime,
    String language,
  );
  Future<WaterEntry> saveWater(String id, int amount, {String? revision});
  Future<void> removeWater(String id);
  Future<WeeklySummary> weeklySummary();
  Future<EnergyEstimate> estimateEnergy(
    Profile profile,
    int age,
    String coefficient,
    String activity,
  );
  Future<AccountInfo> account();
  Future<void> linkEmail(String email) async {
    throw const PlateError('Accounts are unavailable in demo mode.');
  }

  Future<void> setPassword(String password) async {
    throw const PlateError('Accounts are unavailable in demo mode.');
  }

  Future<void> signIn(String email, String password) async {
    throw const PlateError('Accounts are unavailable in demo mode.');
  }

  Future<void> signOut() async {}
  Future<void> shareConsent(bool enabled);
  Future<void> submitCorrection(String id, Correction correction);
  Future<void> eraseData({required bool account});
}

final configProvider = Provider((ref) => const AppConfig());
final repositoryProvider = Provider<PlateRepository>(
  (ref) => throw StateError('Repository initialization required'),
);
final overviewProvider = FutureProvider<Overview>((ref) async {
  final repository = ref.watch(repositoryProvider);
  await repository.bootstrap();
  return repository.overview();
});
final capabilitiesProvider = FutureProvider<Capabilities>((ref) async {
  final repository = ref.watch(repositoryProvider);
  await repository.bootstrap();
  return repository.capabilities();
});

class LiveRepository extends PlateRepository {
  LiveRepository(this.client, this.config);
  final SupabaseClient client;
  final AppConfig config;
  final http.Client _http = http.Client();
  Future<void>? _boot;
  @override
  bool get demo => false;

  @override
  Future<void> bootstrap() =>
      _boot ??= _bootstrap().whenComplete(() => _boot = null);
  Future<void> _bootstrap() async {
    try {
      if (client.auth.currentSession == null) {
        await client.auth.signInAnonymously().timeout(
          const Duration(seconds: 12),
        );
      }
    } on Object {
      throw const PlateError(
        'Could not open a private session. Check the connection or try again.',
        retryable: true,
      );
    }
  }

  Uri get endpoint => Uri.parse(
    '${config.url.replaceFirst(RegExp(r'/$'), '')}/functions/v1/platewise',
  );

  Future<Json> call(String action, [Json input = const {}]) async {
    final token = await bearer();
    try {
      final response = await _http
          .post(
            endpoint,
            headers: {
              'Authorization': 'Bearer $token',
              'apikey': config.publishableKey,
              'Content-Type': 'application/json',
            },
            body: jsonEncode({'version': 1, 'action': action, 'input': input}),
          )
          .timeout(const Duration(seconds: 24));
      return parseResponse(response);
    } on TimeoutException {
      throw const PlateError(
        'The request took longer than expected. Try again or enter the meal manually.',
        code: 'TIMEOUT',
        retryable: true,
      );
    } on http.ClientException {
      throw const PlateError(
        'You appear to be offline. Reconnect to sync or edit your draft.',
        code: 'OFFLINE',
        retryable: true,
      );
    }
  }

  Json parseResponse(http.Response response) {
    final Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw const PlateError(
        'The server returned an unreadable response.',
        retryable: true,
      );
    }
    if (decoded is! Map || decoded['version'] != 1) {
      throw const PlateError(
        'The service returned an unexpected response.',
        retryable: true,
      );
    }
    if (decoded['ok'] != true) {
      final error = decoded['error'] as Map? ?? const {};
      throw PlateError(
        error['message'] as String? ?? 'Please try again.',
        code: error['code'] as String? ?? 'UNAVAILABLE',
        retryable: error['retryable'] == true,
        requestId: decoded['request_id'] as String?,
      );
    }
    return Json.from(decoded['data'] as Map);
  }

  @override
  Future<Overview> overview() async =>
      Overview.fromJson(await call('dashboard'));
  @override
  Future<Capabilities> capabilities() async {
    final data = await call('capabilities');
    return (
      liveAi: data['live_ai'] == true,
      banglaText: data['bangla_text'] == true,
      banglaSpeech: data['bangla_speech'] == true,
    );
  }

  @override
  Future<void> saveProfile(
    Profile profile, {
    required bool targetConfirmed,
  }) async {
    await call('update_profile', profile.toJson(confirmed: targetConfirmed));
  }

  @override
  Future<String?> upload(Uint8List bytes) async {
    final user = client.auth.currentUser;
    if (user == null) {
      throw const PlateError('Your session expired. Open PlateWise again.');
    }
    final path = '${user.id}/${ids.v4()}.jpg';
    try {
      await client.storage
          .from('meal-media')
          .uploadBinary(
            path,
            bytes,
            fileOptions: const FileOptions(
              contentType: 'image/jpeg',
              upsert: false,
            ),
          )
          .timeout(const Duration(seconds: 20));
      return path;
    } on Object {
      throw const PlateError(
        'The photo could not be uploaded. Check your connection, choose a smaller photo, or enter the meal manually.',
        retryable: true,
      );
    }
  }

  @override
  Future<MealDraft> analyzePhoto(String? path) async {
    if (path == null) throw const PlateError('Choose a photo first.');
    return MealDraft.fromEstimate(
      await call('analyze_photo', {'image_storage_path': path}),
      id: ids.v4(),
      source: MealSource.photo,
      imagePath: path,
    );
  }

  @override
  Future<MealDraft> analyzeText(
    String description,
    String language, {
    MealSource source = MealSource.text,
  }) async => MealDraft.fromEstimate(
    await call('analyze_text', {
      'description': description,
      'language': language,
    }),
    id: ids.v4(),
    source: source,
  );
  @override
  Future<SavedMeal> saveMeal(MealDraft draft) async => SavedMeal.fromJson(
    await call(draft.isSaved ? 'edit_meal' : 'confirm_meal', draft.toJson()),
  );
  @override
  Future<void> deleteMeal(String id) async {
    await call('delete_meal', {'id': id});
  }

  @override
  Future<void> discardPhoto(String? path) async {
    if (path != null) await call('discard_photo', {'image_storage_path': path});
  }

  @override
  Future<void> retryMediaCleanup() async {
    await call('retry_media_cleanup');
  }

  @override
  Future<String?> mealImage(String id) async =>
      (await call('meal_image_url', {'id': id}))['signed_url'] as String?;
  @override
  Future<List<MenuOption>> extractMenu(String? path) async {
    if (path == null) throw const PlateError('Choose a menu photo first.');
    return jsonRows(
      (await call('extract_menu', {'image_storage_path': path}))['options'],
    ).map(MenuOption.fromJson).toList();
  }

  @override
  Future<DecisionResult> compare(
    List<DecisionOption> options,
    int? budget,
  ) async {
    final result = await call('compare', {
      'options': options.map((value) => value.toJson()).toList(),
      'budget': budget,
    });
    return DecisionResult(
      jsonRows(result['results'])
          .map(
            (row) => RankedMeal(
              row['key'] as String,
              MealDraft.fromEstimate(
                Json.from(row['estimate'] as Map),
                id: ids.v4(),
                source: options.first.menu != null
                    ? MealSource.menu
                    : MealSource.comparison,
                imagePath: row['image_storage_path'] as String?,
              ),
              row['rank'] as int,
              BudgetFit.fromWire(row['fit'] as String),
              row['reason'] as String,
            ),
          )
          .toList(),
      jsonRows(result['failures'])
          .map(
            (row) => (
              key: row['key'] as String,
              message: row['message'] as String,
              retryable: row['retryable'] as bool,
            ),
          )
          .toList(),
    );
  }

  @override
  Future<List<NearbyMeal>> nearby(
    double latitude,
    double longitude,
    double radius,
    int? budget,
  ) async => jsonRows(
    (await call('nearby', {
      'latitude': latitude,
      'longitude': longitude,
      'radius_km': radius,
      'budget': budget,
    }))['options'],
  ).map(NearbyMeal.fromJson).toList();

  @override
  Future<String> transcribe(
    Uint8List audio,
    String filename,
    String mime,
    String language,
  ) async {
    final token = await bearer();
    final request = http.MultipartRequest('POST', endpoint)
      ..headers.addAll({
        'Authorization': 'Bearer $token',
        'apikey': config.publishableKey,
      })
      ..fields.addAll({
        'version': '1',
        'action': 'transcribe_voice',
        'language': language,
      })
      ..files.add(
        http.MultipartFile.fromBytes(
          'audio',
          audio,
          filename: filename,
          contentType: MediaType.parse(mime),
        ),
      );
    try {
      final response = await _http
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 24));
      return parseResponse(response)['transcript'] as String;
    } on TimeoutException {
      throw const PlateError(
        'Transcription took too long. Try again or type the meal.',
      );
    } on http.ClientException {
      throw const PlateError(
        'Speech service is offline. Type the meal to continue.',
      );
    }
  }

  @override
  Future<WaterEntry> saveWater(
    String id,
    int amount, {
    String? revision,
  }) async => WaterEntry.fromJson(
    await call(revision == null ? 'log_water' : 'edit_water', {
      'id': id,
      'amount_ml': amount,
      'expected_updated_at': ?revision,
    }),
  );
  @override
  Future<void> removeWater(String id) async {
    await call('delete_water', {'id': id});
  }

  @override
  Future<WeeklySummary> weeklySummary() async {
    final data = await call('weekly_summary');
    return (
      state: data['state'] as String,
      sentences: (data['sentences'] as List).cast<String>(),
    );
  }

  @override
  Future<EnergyEstimate> estimateEnergy(
    Profile profile,
    int age,
    String coefficient,
    String activity,
  ) async {
    final result = await call('estimate_energy', {
      'age': age,
      'coefficient': coefficient,
      'activity': activity,
      'eligible': true,
    });
    return (
      resting: result['resting_kcal'] as int,
      total: result['total_kcal'] as int,
      multiplier: (result['activity_factor'] as num).toDouble(),
      canApply: result['can_apply'] == true,
    );
  }

  Future<String> bearer() async {
    final session = client.auth.currentSession;
    if (session != null && !session.isExpired) return session.accessToken;
    if (session != null) {
      try {
        final result = await client.auth.refreshSession().timeout(
          const Duration(seconds: 10),
        );
        if (result.session != null) return result.session!.accessToken;
      } on Object {
        throw const PlateError(
          'Your private session could not be renewed. Check the connection and try again.',
          code: 'SESSION_REQUIRED',
          retryable: true,
        );
      }
    }
    throw const PlateError(
      'Your private session expired. Open PlateWise to continue.',
      code: 'SESSION_REQUIRED',
      retryable: true,
    );
  }

  PlateError authError(Object e) {
    final code = e is AuthException ? e.code : null;
    return switch (code) {
      'email_exists' ||
      'user_already_exists' ||
      'identity_already_exists' => const PlateError(
        'That email already belongs to an account. Your guest log is still here. Use a different email to keep it, or sign in to the existing account separately.',
        code: 'ACCOUNT_EXISTS',
      ),
      'invalid_credentials' => const PlateError(
        'The email or password did not match. Check both and try again.',
      ),
      'email_not_confirmed' => const PlateError(
        'Verify your email before signing in.',
      ),
      'weak_password' => const PlateError(
        'Choose a stronger password for this account.',
      ),
      'over_email_send_rate_limit' ||
      'over_request_rate_limit' => const PlateError(
        'Please wait before requesting another email.',
        retryable: true,
      ),
      _ => const PlateError(
        'Could not complete the account request. Check your connection and try again.',
        retryable: true,
      ),
    };
  }

  @override
  Future<AccountInfo> account() async {
    try {
      final user =
          (await client.auth
                  .getUser(await bearer())
                  .timeout(const Duration(seconds: 10)))
              .user!;
      return (
        guest: user.isAnonymous,
        email: user.email?.isEmpty == true ? null : user.email,
        emailConfirmed: user.emailConfirmedAt != null,
        pendingEmail: user.newEmail?.isEmpty == true ? null : user.newEmail,
      );
    } on Object catch (e) {
      throw authError(e);
    }
  }

  @override
  Future<void> linkEmail(String email) async {
    try {
      await client.auth
          .updateUser(UserAttributes(email: email))
          .timeout(const Duration(seconds: 12));
    } on Object catch (e) {
      throw authError(e);
    }
  }

  @override
  Future<void> setPassword(String password) async {
    try {
      final user = (await client.auth.getUser(await bearer())).user;
      if (user?.emailConfirmedAt == null || user?.email?.isEmpty != false) {
        throw const PlateError('Verify your email first.');
      }
      await client.auth
          .updateUser(UserAttributes(password: password))
          .timeout(const Duration(seconds: 12));
    } on PlateError {
      rethrow;
    } on Object catch (e) {
      throw authError(e);
    }
  }

  @override
  Future<void> signIn(String email, String password) async {
    try {
      await client.auth
          .signInWithPassword(email: email, password: password)
          .timeout(const Duration(seconds: 15));
    } on Object catch (e) {
      throw authError(e);
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await client.auth
          .signOut(scope: SignOutScope.local)
          .timeout(const Duration(seconds: 10));
    } on Object catch (e) {
      throw authError(e);
    }
  }

  @override
  Future<void> shareConsent(bool enabled) async {
    await call('correction_consent', {'enabled': enabled});
  }

  @override
  Future<void> submitCorrection(String id, Correction correction) async {
    await call('share_correction', {
      'id': id,
      'food_key': correction.food,
      'grams': correction.grams,
      'calorie_low': correction.range.low,
      'calorie_high': correction.range.high,
    });
  }

  @override
  Future<void> eraseData({required bool account}) async {
    await call(account ? 'delete_account' : 'delete_data');
    if (account) {
      try {
        await client.auth.signOut(scope: SignOutScope.local);
      } on AuthException {
        /* A deleted account cannot authenticate on the next request. */
      }
    }
  }
}

class DemoRepository extends PlateRepository {
  DemoRepository(this.preferences);
  final SharedPreferencesAsync preferences;
  static const key = 'platewise.demo.v1';
  Overview _state = const Overview();
  Future<void>? _load;
  Future<void> _pending = Future.value();
  @override
  bool get demo => true;
  @override
  Future<void> bootstrap() => _load ??= _read();
  Future<void> _read() async {
    final raw = await preferences.getString(key);
    if (raw != null) {
      try {
        _state = Overview.fromJson(Json.from(jsonDecode(raw) as Map));
      } on FormatException {
        _state = const Overview();
      } on TypeError {
        _state = const Overview();
      }
    }
  }

  @override
  Future<Overview> overview() async => _state;
  @override
  Future<Capabilities> capabilities() async =>
      (liveAi: false, banglaText: false, banglaSpeech: false);

  Future<void> _write(Overview Function(Overview) transform) {
    final future = _pending.then((_) async {
      final state = transform(_state);
      await preferences.setString(
        key,
        jsonEncode({
          'profile': state.profile?.toJson(stored: true),
          'meals': state.meals.map((m) => m.toJson()).toList(),
          'water': state.water.map((w) => w.toJson()).toList(),
          'targets': state.targets.map((t) => t.toJson()).toList(),
          'sample_history': state.sampleHistory,
        }),
      );
      _state = state;
    });
    _pending = future.catchError((Object _) {});
    return future;
  }

  @override
  Future<void> saveProfile(
    Profile profile, {
    required bool targetConfirmed,
  }) async {
    if (targetError(profile.target) case final String error) {
      throw PlateError(error, code: 'TARGET_RANGE');
    }
    if (profile.target != null && !targetConfirmed) {
      throw const PlateError('Confirm the adult target guidance to continue.');
    }
    final day = dayKey(localTime(DateTime.now(), profile.zone));
    await _write(
      (state) => Overview(
        profile: profile,
        meals: state.meals,
        water: state.water,
        targets:
            state.profile == null || state.profile?.target != profile.target
            ? ([
                ...state.targets.where((t) => t.day != day),
                TargetSnapshot(day, profile.target),
              ]..sort((a, b) => a.day.compareTo(b.day)))
            : state.targets,
        sampleHistory: state.sampleHistory,
      ),
    );
  }

  @override
  Future<void> sampleDay() async {
    final now = DateTime.now().toUtc();
    final local = localTime(now, 'Asia/Dhaka');
    final foods = [DemoFoods.eggs, DemoFoods.khichuri, DemoFoods.chicken];
    final meals = <SavedMeal>[];
    final water = <WaterEntry>[];
    for (final offset in [0, -1, -3, -4, -6]) {
      final moment = local.subtract(Duration(hours: 24 * -offset));
      for (var i = 0; i < (offset == 0 ? 3 : 2 + (-offset % 2)); i++) {
        final timestamp = moment.subtract(Duration(minutes: i * 27)).toUtc();
        final food = foods[(i - offset) % foods.length];
        final draft = MealDraft(
          id: ids.v4(),
          source: MealSource.manual,
          items: [food],
          confidence: Confidence.low,
          assumptions: const ['Illustrative sample day.'],
          model: 'demo-fixtures',
        );
        meals.add(
          SavedMeal(
            draft,
            timestamp,
            timestamp.toIso8601String(),
            draft.range.midpoint,
          ),
        );
      }
      water.add(
        WaterEntry(
          ids.v4(),
          moment.toUtc(),
          offset == 0 ? 750 : 1250,
          now.toIso8601String(),
        ),
      );
    }
    await _write(
      (_) => Overview(
        profile: const Profile(height: 170, weight: 69, target: 2050),
        meals: meals,
        water: water,
        targets: [
          TargetSnapshot(dayKey(dayAt(local, -6)), 1950),
          TargetSnapshot(dayKey(dayAt(local, -3)), 2050),
        ],
        sampleHistory: true,
      ),
    );
  }

  @override
  Future<String?> upload(Uint8List bytes) async => null;
  @override
  Future<MealDraft> analyzePhoto(String? path) async {
    throw const PlateError(
      'Live photo analysis needs a configured backend. Try a labeled sample or enter the photo’s foods manually.',
      code: 'DEMO_ONLY',
    );
  }

  @override
  Future<MealDraft> analyzeText(
    String description,
    String language, {
    MealSource source = MealSource.text,
  }) async {
    if (language == 'bn') {
      throw const PlateError(
        'Bangla analysis is unavailable in this demo. You can still add Bangla item names manually.',
        code: 'LANGUAGE_UNAVAILABLE',
      );
    }
    final lower = description.toLowerCase();
    final matches = DemoFoods.foods
        .where((item) => item.keys.any(lower.contains))
        .map((entry) => entry.food)
        .toList();
    if (matches.isEmpty) {
      throw const PlateError(
        'This demo recognizes a small set of foods. Try “rice and dal” or enter your meal manually.',
        code: 'DEMO_NO_MATCH',
      );
    }
    return MealDraft(
      id: ids.v4(),
      source: source,
      items: matches,
      model: 'demo-fixtures',
      assumptions: const [
        'Illustrative reference portions from the demo catalog. Review quantities before saving.',
      ],
    );
  }

  @override
  Future<SavedMeal> saveMeal(MealDraft draft) async {
    SavedMeal? saved;
    await _write((state) {
      final existing = state.meals.where((m) => m.id == draft.id).firstOrNull;
      if (existing != null && !draft.isSaved) {
        saved = existing;
        return state;
      }
      if (draft.isSaved &&
          (existing == null || existing.updatedAt != draft.expectedUpdatedAt)) {
        throw const PlateError('This meal changed. Open it again to edit.');
      }
      final now = DateTime.now().toUtc();
      saved = SavedMeal(
        draft,
        existing?.at ?? now,
        now.toIso8601String(),
        draft.range.midpoint,
      );
      return Overview(
        profile: state.profile,
        meals: [...state.meals.where((m) => m.id != draft.id), saved!],
        water: state.water,
        targets: state.targets,
        sampleHistory: state.sampleHistory,
      );
    });
    return saved!;
  }

  @override
  Future<void> deleteMeal(String id) => _write(
    (state) => Overview(
      profile: state.profile,
      meals: state.meals.where((m) => m.id != id).toList(),
      water: state.water,
      targets: state.targets,
      sampleHistory: state.sampleHistory,
    ),
  );
  @override
  Future<void> discardPhoto(String? path) async {}
  @override
  Future<void> retryMediaCleanup() async {}
  @override
  Future<String?> mealImage(String id) async => null;
  @override
  Future<List<MenuOption>> extractMenu(String? path) async {
    throw const PlateError(
      'Scanning your own menu needs a configured backend. Try the labeled sample or type dishes.',
      code: 'DEMO_ONLY',
    );
  }

  @override
  Future<DecisionResult> compare(
    List<DecisionOption> options,
    int? budget,
  ) async {
    final successes = <({String key, MealDraft draft, int index})>[];
    final failures = <DecisionFailure>[];
    for (var index = 0; index < options.length; index++) {
      final option = options[index];
      try {
        final dish = option.menu;
        if (dish == null) {
          throw const PlateError(
            'Live photo estimation is unavailable in demo mode.',
          );
        }
        final MealDraft draft;
        if (dish.kcal case final int kcal) {
          draft = MealDraft(
            id: ids.v4(),
            source: MealSource.menu,
            items: [
              FoodItem(
                name: dish.name,
                quantity: 1,
                unit: 'serving',
                range: CalorieRange(kcal, kcal),
                provenance: 'menu_text',
              ),
            ],
            assumptions: [
              dish.portion ?? 'One menu serving',
              'Calories supplied during menu review.',
            ],
            confidence: Confidence.medium,
            model: 'demo-fixtures',
          );
        } else {
          final result = await analyzeText(
            dish.name,
            option.language,
            source: MealSource.menu,
          );
          draft = MealDraft(
            id: result.id,
            source: result.source,
            items: result.items,
            model: result.model,
            assumptions: [
              dish.portion ?? 'One typical serving',
              'Illustrative nutrition inferred from the name.',
            ],
          );
        }
        successes.add((key: option.key, draft: draft, index: index));
      } on Object catch (error) {
        failures.add((
          key: option.key,
          message: visibleError(error),
          retryable: false,
        ));
      }
    }
    successes.sort((a, b) {
      final order = compareFit(
        a.draft.range,
        a.draft.confidence,
        b.draft.range,
        b.draft.confidence,
        budget,
      );
      return order != 0 ? order : a.index.compareTo(b.index);
    });
    return DecisionResult([
      for (var i = 0; i < successes.length; i++)
        RankedMeal(
          successes[i].key,
          successes[i].draft,
          i + 1,
          budgetFit(successes[i].draft.range, budget),
          fitReason(budgetFit(successes[i].draft.range, budget)),
        ),
    ], failures);
  }

  @override
  Future<List<NearbyMeal>> nearby(
    double latitude,
    double longitude,
    double radius,
    int? budget,
  ) async {
    final rows = jsonRows(
      jsonDecode(await rootBundle.loadString('assets/data/seeded_menus.json')),
    );
    final items = <NearbyMeal>[];
    for (final venue in rows) {
      final lat = (venue['latitude'] as num).toDouble(),
          lon = (venue['longitude'] as num).toDouble();
      final distance = distanceKm(latitude, longitude, lat, lon);
      if (distance > radius) continue;
      for (final food in jsonRows(venue['menu'])) {
        final range = CalorieRange(
          food['calorie_low'] as int,
          food['calorie_high'] as int,
        );
        items.add(
          NearbyMeal(
            id: food['id'] as String,
            restaurantId: venue['id'] as String,
            restaurant: venue['name'] as String,
            latitude: lat,
            longitude: lon,
            name: food['name'] as String,
            portion: food['portion'] as String,
            range: range,
            nutrients: {
              for (final n in Nutrient.values)
                n: (food[n.key] as num?)?.toDouble(),
            },
            distance: distance,
            fit: budgetFit(range, budget),
          ),
        );
      }
    }
    return items..sort((a, b) {
      final fits = compareFit(
        a.range,
        Confidence.low,
        b.range,
        Confidence.low,
        budget,
      );
      if (fits != 0) return fits;
      final distance = a.distance.compareTo(b.distance);
      return distance != 0 ? distance : a.id.compareTo(b.id);
    });
  }

  @override
  Future<String> transcribe(
    Uint8List audio,
    String filename,
    String mime,
    String language,
  ) async {
    throw const PlateError(
      'Live transcription is unavailable in demo mode. Type your meal or review the labeled sample transcript.',
    );
  }

  final Set<String> _removedWater = {};

  @override
  Future<WaterEntry> saveWater(
    String id,
    int amount, {
    String? revision,
  }) async {
    if (amount < 1 || amount > 2000) {
      throw const PlateError('Use a water amount between 1 and 2,000 ml.');
    }
    WaterEntry? stored;
    await _write((state) {
      final entry = state.water.where((w) => w.id == id).firstOrNull;
      if (revision == null && entry != null) {
        stored = entry;
        return state;
      }
      if (_removedWater.contains(id) ||
          (revision != null && entry?.revision != revision)) {
        throw const PlateError('That water entry changed. Open it again.');
      }
      final now = DateTime.now().toUtc();
      stored = WaterEntry(id, entry?.at ?? now, amount, now.toIso8601String());
      return Overview(
        profile: state.profile,
        meals: state.meals,
        targets: state.targets,
        water: [...state.water.where((w) => w.id != id), stored!],
        sampleHistory: state.sampleHistory,
      );
    });
    return stored!;
  }

  @override
  Future<void> removeWater(String id) => _write((state) {
    if (state.water.any((w) => w.id == id)) _removedWater.add(id);
    return Overview(
      profile: state.profile,
      meals: state.meals,
      targets: state.targets,
      water: state.water.where((w) => w.id != id).toList(),
      sampleHistory: state.sampleHistory,
    );
  });
  @override
  Future<WeeklySummary> weeklySummary() async {
    final facts = WeeklyReport(_state.week).facts;
    return (state: facts.isEmpty ? 'insufficient' : 'local', sentences: facts);
  }

  @override
  Future<EnergyEstimate> estimateEnergy(
    Profile profile,
    int age,
    String coefficient,
    String activity,
  ) async {
    if (age < 19 || age > 78) {
      throw const PlateError('The pilot formula supports ages 19 to 78.');
    }
    return calculateEnergy(profile, age, coefficient, activity);
  }

  @override
  Future<AccountInfo> account() async =>
      (guest: true, email: null, emailConfirmed: false, pendingEmail: null);
  @override
  Future<void> shareConsent(bool enabled) => _write((state) {
    final p = state.profile;
    if (p == null) throw const PlateError('Set up a profile first.');
    return Overview(
      profile: Profile(
        height: p.height,
        weight: p.weight,
        target: p.target,
        waterGoal: p.waterGoal,
        zone: p.zone,
        units: p.units,
        language: p.language,
        correctionConsent: enabled,
      ),
      meals: state.meals,
      targets: state.targets,
      water: state.water,
      sampleHistory: state.sampleHistory,
    );
  });
  @override
  Future<void> submitCorrection(String id, Correction correction) async {
    throw const PlateError(
      'This demo keeps data on your device. Shared corrections require a live account session.',
    );
  }

  @override
  Future<void> eraseData({required bool account}) => _write((_) {
    _removedWater.clear();
    return const Overview();
  });
}

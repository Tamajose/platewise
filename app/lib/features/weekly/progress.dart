import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/networking/repository.dart';
import '../../core/theme/plate_theme.dart';
import '../../core/widgets/plate_widgets.dart';
import '../meal_logging/review.dart';
import 'progress_models.dart';

class ProgressScreen extends ConsumerWidget {
  const ProgressScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(overviewProvider)
      .when(
        loading: () => const PageScroll(
          children: [LoadingState('Loading weekly progress…')],
        ),
        error: (e, _) => PageScroll(
          children: [
            ErrorState(
              visibleError(e),
              retry: () => ref.invalidate(overviewProvider),
            ),
          ],
        ),
        data: (overview) {
          final report = WeeklyReport(overview.week);
          final date = DateFormat('MMM d');
          final average = report.average;
          final target = report.targetAverage;
          return PageScroll(
            children: [
              PageHeading(
                'Progress',
                eyebrow:
                    '${date.format(report.days.first.day)}–${date.format(report.days.last.day)}',
                detail: 'Your last seven local dates, including today.',
              ),
              const SizedBox(height: 12),
              if (overview.sampleHistory) ...[
                const Align(
                  alignment: Alignment.centerLeft,
                  child: IndicatorTag(
                    'Sample history',
                    icon: Icons.history_rounded,
                  ),
                ),
                const SizedBox(height: 8),
              ],
              _WeekChart(report),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, size) {
                  final logged = MetricCard(
                    label: 'Meal coverage',
                    value: '${report.logged.length} / 7 days',
                    detail: 'Days with a confirmed meal',
                  );
                  final overlap = MetricCard(
                    label: 'Ranges on target',
                    value: report.paired.isEmpty
                        ? 'Unavailable'
                        : '${report.overlap} / ${report.paired.length} days',
                    detail: 'At least part of the range overlaps',
                  );
                  return size.maxWidth < 315 ||
                          MediaQuery.textScalerOf(context).scale(14) > 19
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            logged,
                            const SizedBox(height: 8),
                            overlap,
                          ],
                        )
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: logged),
                            const SizedBox(width: 8),
                            Expanded(child: overlap),
                          ],
                        );
                },
              ),
              const SizedBox(height: 10),
              Surface(
                child: Text(
                  [
                    if (average != null)
                      'Mean logged intake: ${number(average)} kcal on ${report.logged.length} days.',
                    if (target != null)
                      'Mean target: ${number(target)} kcal across ${report.paired.length} logged days with a target.',
                    'A partial log cannot establish what you ate for the whole day.',
                  ].join(' '),
                ),
              ),
              const SizedBox(height: 15),
              const SectionTitle(
                'Nutrients',
                detail:
                    'Estimated totals show how many items supplied each value.',
              ),
              const SizedBox(height: 7),
              NutrientBreakdown(report.items),
              const SizedBox(height: 15),
              _WeeklySummary(
                key: ValueKey(report.facts.join('|')),
                report: report,
              ),
              const SizedBox(height: 14),
              const DisclaimerNotice(),
            ],
          );
        },
      );
}

class _WeekChart extends StatelessWidget {
  const _WeekChart(this.report);
  final WeeklyReport report;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final days = report.days;
    final maximum = days.fold<int>(
      1000,
      (v, d) => math.max(v, math.max(d.representative, d.target ?? 0)),
    );
    final maxY = (maximum / 500).ceil() * 500.0 + 500;
    final date = DateFormat('EEE');
    final chartLabel =
        'Seven-day calorie chart. ${days.map((d) => '${date.format(d.day)} ${d.logged ? '${d.representative} kcal logged' : 'no meals logged'}, ${d.target == null ? 'no target' : '${d.target} kcal target'}').join('. ')}';
    return Surface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle('Intake and target'),
          const SizedBox(height: 6),
          const Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              _Legend(PlateColors.forest, 'Logged estimate'),
              _Legend(Color(0xFF9BAE98), 'Historical target'),
            ],
          ),
          if (report.logged.isEmpty) ...[
            const SizedBox(height: 10),
            const Text('No meals logged in this window.'),
          ],
          if (MediaQuery.textScalerOf(context).scale(13) <= 19) ...[
            const SizedBox(height: 14),
            Semantics(
              image: true,
              label: chartLabel,
              child: ExcludeSemantics(
                child: SizedBox(
                  height: 165,
                  child: BarChart(
                    BarChartData(
                      maxY: maxY,
                      minY: 0,
                      alignment: BarChartAlignment.spaceAround,
                      borderData: FlBorderData(show: false),
                      gridData: FlGridData(
                        drawVerticalLine: false,
                        horizontalInterval: 500,
                        getDrawingHorizontalLine: (_) => const FlLine(
                          color: PlateColors.line,
                          strokeWidth: 1,
                        ),
                      ),
                      titlesData: FlTitlesData(
                        topTitles: const AxisTitles(),
                        rightTitles: const AxisTitles(),
                        leftTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 36,
                            interval: maxY > 3500 ? 2000 : 1000,
                            getTitlesWidget: (value, _) => Text(
                              value == 0
                                  ? '0'
                                  : '${(value / 1000).toStringAsFixed(0)}k',
                              style: theme.bodySmall,
                            ),
                          ),
                        ),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 23,
                            getTitlesWidget: (value, _) {
                              final i = value.toInt();
                              if (i < 0 || i >= days.length) {
                                return const SizedBox.shrink();
                              }
                              return Padding(
                                padding: const EdgeInsets.only(top: 5),
                                child: Text(
                                  date.format(days[i].day).substring(0, 1),
                                  style: theme.bodySmall,
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      barTouchData: BarTouchData(enabled: false),
                      barGroups: [
                        for (var i = 0; i < days.length; i++)
                          BarChartGroupData(
                            x: i,
                            barsSpace: 3,
                            barRods: [
                              BarChartRodData(
                                toY: days[i].logged
                                    ? days[i].representative.toDouble()
                                    : 0,
                                color: PlateColors.forest,
                                width: 9,
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(4),
                                ),
                              ),
                              BarChartRodData(
                                toY: days[i].target?.toDouble() ?? 0,
                                color: const Color(0xFF9BAE98),
                                width: 5,
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(3),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                    duration: Duration.zero,
                  ),
                ),
              ),
            ),
          ],
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: const Text('Day-by-day details'),
            initiallyExpanded: MediaQuery.textScalerOf(context).scale(13) > 19,
            children: [
              for (final day in days)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(DateFormat('EEE, MMM d').format(day.day)),
                  subtitle: Text(
                    '${day.logged ? '${day.intake.label} kcal logged' : 'No meals logged'} · ${day.target == null ? 'No target' : '${number(day.target!)} kcal target'}'
                    '${day.targetRelation == null ? '' : ' · ${day.targetRelation}'}${day.waterMl == 0 ? '' : ' · ${number(day.waterMl)} ml water'}',
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend(this.color, this.label);
  final Color color;
  final String label;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 9,
        height: 9,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(3),
        ),
      ),
      const SizedBox(width: 5),
      Flexible(
        child: Text(label, style: Theme.of(context).textTheme.bodySmall),
      ),
    ],
  );
}

class _WeeklySummary extends ConsumerStatefulWidget {
  const _WeeklySummary({super.key, required this.report});
  final WeeklyReport report;
  @override
  ConsumerState<_WeeklySummary> createState() => _WeeklySummaryState();
}

class _WeeklySummaryState extends ConsumerState<_WeeklySummary> {
  WeeklySummary? summary;
  String? error;
  bool loading = false;
  Future<void> generate() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final result = await ref.read(repositoryProvider).weeklySummary();
      if (mounted) setState(() => summary = result);
    } on Object catch (e) {
      if (mounted) setState(() => error = visibleError(e));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final demo = ref.watch(repositoryProvider).demo;
    if (widget.report.facts.isEmpty) {
      return const EmptyState(
        'More logs needed',
        'A weekly summary becomes available when meals are logged on at least two days.',
        icon: Icons.insights_rounded,
      );
    }
    return Surface(
      color: PlateColors.sage,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(
            demo ? 'Weekly recap' : 'AI weekly summary',
            detail: demo
                ? 'Calculated from the displayed demo aggregates.'
                : 'Uses the counts and totals shown here.',
          ),
          const SizedBox(height: 8),
          for (final sentence
              in (demo
                  ? widget.report.facts
                  : summary?.sentences ?? const <String>[]))
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Text(sentence),
            ),
          if (!demo && summary == null)
            SecondaryButton(
              'Generate weekly summary',
              icon: Icons.auto_awesome_outlined,
              onPressed: loading ? null : generate,
            ),
          if (loading) const LoadingState('Preparing a short summary…'),
          if (error != null) ...[const SizedBox(height: 6), ErrorState(error!)],
        ],
      ),
    );
  }
}

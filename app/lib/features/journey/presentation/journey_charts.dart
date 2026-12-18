import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/domain/domain.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/plate_theme.dart';
import '../../../core/widgets/widgets.dart';
import '../domain/journey.dart';

bool _largeText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(13) > 19;

/// Calories burned on each of the last seven days, with the daily goal as a
/// dashed line. At large text sizes a day-by-day list replaces the bars.
class BurnChart extends StatelessWidget {
  const BurnChart({
    super.key,
    required this.journey,
    required this.today,
    required this.zone,
  });
  final Journey journey;
  final DateTime today;
  final String zone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final days = [for (var i = 6; i >= 0; i--) dayAt(today, -i)];
    final burned = [for (final d in days) journey.burnedOn(d, zone)];
    final goal = journey.goal.dailyBurn;
    final top = math.max(math.max(300, goal ?? 0), burned.reduce(math.max));
    final maxY = (top * 1.2 / 100).ceil() * 100.0;
    final date = context.dateFormat('EEE');
    final label = context.tr('Seven-day calories burned chart. {p0}', {
      'p0': [
        for (var i = 0; i < 7; i++)
          '${date.format(days[i])} ${context.tr('{p0} kcal', {'p0': context.number(burned[i])})}',
      ].join('. '),
    });
    final empty = burned.every((b) => b == 0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (empty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(context.tr('Nothing logged in the last seven days.')),
          ),
        if (!_largeText(context))
          Semantics(
            image: true,
            label: label,
            child: ExcludeSemantics(
              child: SizedBox(
                height: 160,
                child: BarChart(
                  BarChartData(
                    maxY: maxY,
                    minY: 0,
                    alignment: BarChartAlignment.spaceAround,
                    borderData: FlBorderData(show: false),
                    barTouchData: BarTouchData(enabled: false),
                    gridData: FlGridData(
                      drawVerticalLine: false,
                      getDrawingHorizontalLine: (_) =>
                          FlLine(color: context.palette.line, strokeWidth: 1),
                    ),
                    extraLinesData: ExtraLinesData(
                      horizontalLines: [
                        if (goal != null)
                          HorizontalLine(
                            y: goal.toDouble(),
                            color: context.palette.muted,
                            strokeWidth: 1.5,
                            dashArray: [5, 4],
                          ),
                      ],
                    ),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(),
                      rightTitles: const AxisTitles(),
                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 38,
                          getTitlesWidget: (v, meta) => v == meta.max
                              ? const SizedBox.shrink()
                              : Text(
                                  context.number(v.round()),
                                  style: theme.bodySmall,
                                ),
                        ),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 23,
                          getTitlesWidget: (v, _) {
                            final i = v.toInt();
                            if (i < 0 || i >= days.length) {
                              return const SizedBox.shrink();
                            }
                            return Padding(
                              padding: const EdgeInsets.only(top: 5),
                              child: Text(
                                date.format(days[i]).characters.first,
                                style: theme.bodySmall,
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    barGroups: [
                      for (var i = 0; i < 7; i++)
                        BarChartGroupData(
                          x: i,
                          barRods: [
                            BarChartRodData(
                              toY: burned[i].toDouble(),
                              color: context.palette.forest,
                              width: 14,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(4),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                  duration: reducedMotion(context)
                      ? Duration.zero
                      : motionMedium,
                  curve: motionCurve,
                ),
              ),
            ),
          ),
        if (goal != null && !_largeText(context))
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              context.tr('Dashed line: your goal of {p0} kcal a day.', {
                'p0': context.number(goal),
              }),
              style: theme.bodySmall,
            ),
          ),
        Material(
          type: MaterialType.transparency,
          child: ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: Text(context.tr('Day-by-day details')),
            initiallyExpanded: _largeText(context),
            children: [
              for (var i = 6; i >= 0; i--)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(context.dateFormat('EEE, MMM d').format(days[i])),
                  trailing: Text(
                    context.tr('{p0} kcal', {'p0': context.number(burned[i])}),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Weight check-ins over the last 90 days as a line, with the goal weight as
/// a dashed line when one is set.
class WeightChart extends StatelessWidget {
  const WeightChart({
    super.key,
    required this.weights,
    required this.goalKg,
    required this.us,
  });
  final List<WeightEntry> weights;
  final double? goalKg;
  final bool us;

  @override
  Widget build(BuildContext context) {
    if (_largeText(context) || weights.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context).textTheme;
    final first = weights.first.at;
    double x(DateTime at) => at.difference(first).inHours / 24;
    double y(double kg) => displayWeight(kg, us: us);
    final spots = [for (final w in weights) FlSpot(x(w.at), y(w.kg))];
    final goal = goalKg == null ? null : y(goalKg!);
    final values = [...spots.map((s) => s.y), ?goal];
    final minY = (values.reduce(math.min) - 1).floorToDouble();
    final maxY = (values.reduce(math.max) + 1).ceilToDouble();
    final span = math.max(spots.last.x, 1.0);
    final date = context.dateFormat('MMM d');
    final label = context.tr('Weight chart. {p0}', {
      'p0': [
        for (final w in weights.reversed.take(6).toList().reversed)
          '${date.format(w.at.toLocal())} ${context.number(double.parse(y(w.kg).toStringAsFixed(1)))}',
      ].join('. '),
    });
    return Semantics(
      image: true,
      label: label,
      child: ExcludeSemantics(
        child: SizedBox(
          height: 160,
          child: LineChart(
            LineChartData(
              minX: 0,
              maxX: span,
              minY: minY,
              maxY: maxY,
              borderData: FlBorderData(show: false),
              lineTouchData: const LineTouchData(enabled: false),
              gridData: FlGridData(
                drawVerticalLine: false,
                getDrawingHorizontalLine: (_) =>
                    FlLine(color: context.palette.line, strokeWidth: 1),
              ),
              extraLinesData: ExtraLinesData(
                horizontalLines: [
                  if (goal != null)
                    HorizontalLine(
                      y: goal,
                      color: context.palette.muted,
                      strokeWidth: 1.5,
                      dashArray: [5, 4],
                    ),
                ],
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 38,
                    getTitlesWidget: (v, meta) => v == meta.max || v == meta.min
                        ? const SizedBox.shrink()
                        : Text(
                            context.number(v.round()),
                            style: theme.bodySmall,
                          ),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 24,
                    interval: span,
                    getTitlesWidget: (v, meta) => SideTitleWidget(
                      meta: meta,
                      space: 5,
                      // Keep the first and last dates inside the chart.
                      fitInside: SideTitleFitInsideData.fromTitleMeta(meta),
                      child: Text(
                        date.format(
                          first.toLocal().add(
                            Duration(hours: (v * 24).round()),
                          ),
                        ),
                        style: theme.bodySmall,
                      ),
                    ),
                  ),
                ),
              ),
              lineBarsData: [
                LineChartBarData(
                  spots: spots,
                  color: context.palette.forest,
                  barWidth: 3,
                  isStrokeCapRound: true,
                  dotData: FlDotData(
                    show: spots.length < 25,
                    getDotPainter: (_, _, _, _) => FlDotCirclePainter(
                      radius: 3.5,
                      color: context.palette.forest,
                      strokeWidth: 0,
                    ),
                  ),
                ),
              ],
            ),
            duration: reducedMotion(context) ? Duration.zero : motionMedium,
            curve: motionCurve,
          ),
        ),
      ),
    );
  }
}

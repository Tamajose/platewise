import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../models.dart';
import '../theme/plate_theme.dart';

String number(num value) => NumberFormat.decimalPattern('en').format(value);

class PlateMark extends StatelessWidget {
  const PlateMark({super.key, this.size = 34});
  final double size;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: PlateColors.deep,
      borderRadius: BorderRadius.circular(size * .29),
    ),
    child: Icon(Icons.eco_outlined, color: PlateColors.lime, size: size * .65),
  );
}

class Wordmark extends StatelessWidget {
  const Wordmark({super.key});
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      if (constraints.maxWidth < 80) {
        final size = constraints.maxWidth.clamp(0.0, 34.0);
        return Semantics(
          label: 'PlateWise',
          child: Align(
            alignment: Alignment.centerLeft,
            child: PlateMark(size: size),
          ),
        );
      }
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const PlateMark(),
          const SizedBox(width: 9),
          Flexible(
            child: Text(
              'PlateWise',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(letterSpacing: -.7, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      );
    },
  );
}

class PageScroll extends StatelessWidget {
  const PageScroll({
    super.key,
    required this.children,
    this.onRefresh,
    this.padding,
    this.maxWidth = 610,
  });
  final List<Widget> children;
  final Future<void> Function()? onRefresh;
  final EdgeInsets? padding;
  final double maxWidth;
  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    bottom: false,
    child: LayoutBuilder(
      builder: (context, constraints) {
        final insets = constraints.maxWidth >= 720
            ? const EdgeInsets.fromLTRB(32, 30, 32, 36)
            : const EdgeInsets.fromLTRB(18, 18, 18, 26);
        final list = ListView(
          padding: padding ?? insets,
          physics: onRefresh == null
              ? null
              : const AlwaysScrollableScrollPhysics(),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          children: [
            Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxWidth),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children,
                ),
              ),
            ),
          ],
        );
        return onRefresh == null
            ? list
            : RefreshIndicator(onRefresh: onRefresh!, child: list);
      },
    ),
  );
}

class AdaptiveColumns extends StatelessWidget {
  const AdaptiveColumns({
    super.key,
    required this.primary,
    required this.secondary,
    this.primaryFlex = 3,
    this.secondaryFlex = 2,
    this.breakpoint = 720,
  });
  final Widget primary, secondary;
  final int primaryFlex, secondaryFlex;
  final double breakpoint;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, size) {
      final wide =
          size.maxWidth >= breakpoint &&
          MediaQuery.textScalerOf(context).scale(14) <= 20;
      return Flex(
        direction: wide ? Axis.horizontal : Axis.vertical,
        crossAxisAlignment: wide
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.stretch,
        children: [
          Expanded(flex: wide ? primaryFlex : 0, child: primary),
          SizedBox(width: wide ? 20 : 0, height: wide ? 0 : 14),
          Expanded(flex: wide ? secondaryFlex : 0, child: secondary),
        ],
      );
    },
  );
}

class Standalone extends StatelessWidget {
  const Standalone({
    super.key,
    required this.title,
    required this.body,
    this.bottom,
    this.actions,
  });
  final String title;
  final Widget body;
  final Widget? bottom;
  final List<Widget>? actions;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title), actions: actions),
    body: body,
    bottomNavigationBar: bottom == null ? null : BottomAction(child: bottom!),
  );
}

class BottomAction extends StatelessWidget {
  const BottomAction({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Material(
    color: PlateColors.canvas,
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 9, 20, 12),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 610),
            child: SizedBox(width: double.infinity, child: child),
          ),
        ),
      ),
    ),
  );
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton(
    this.label, {
    super.key,
    this.onPressed,
    this.icon,
    this.busy = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool busy;
  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: busy ? null : onPressed,
    child: _ButtonContent(label, icon: icon, busy: busy),
  );
}

class SecondaryButton extends StatelessWidget {
  const SecondaryButton(this.label, {super.key, this.onPressed, this.icon});
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => OutlinedButton(
    onPressed: onPressed,
    child: _ButtonContent(label, icon: icon),
  );
}

class _ButtonContent extends StatelessWidget {
  const _ButtonContent(this.label, {this.icon, this.busy = false});
  final String label;
  final IconData? icon;
  final bool busy;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      if (busy)
        const Padding(
          padding: EdgeInsets.only(right: 8),
          child: SizedBox.square(
            dimension: 17,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        )
      else if (icon != null)
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Icon(icon, size: 19),
        ),
      Flexible(child: Text(label, textAlign: TextAlign.center)),
    ],
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.detail, this.trailing});
  final String title;
  final String? detail;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
      if (detail != null)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            detail!,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: PlateColors.muted),
          ),
        ),
    ],
  );
}

class PageHeading extends StatelessWidget {
  const PageHeading(
    this.title, {
    super.key,
    this.detail,
    this.eyebrow,
    this.prominent = false,
  });
  final String title;
  final String? detail, eyebrow;
  final bool prominent;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (eyebrow != null) ...[
          Text(
            eyebrow!,
            style: t.labelLarge?.copyWith(color: PlateColors.forest),
          ),
          const SizedBox(height: 6),
        ],
        Semantics(
          container: true,
          header: true,
          child: Text(
            title,
            style: prominent ? t.displayMedium : t.headlineLarge,
          ),
        ),
        if (detail != null) ...[
          const SizedBox(height: 7),
          Text(
            detail!,
            style: (prominent ? t.bodyLarge : t.bodyMedium)?.copyWith(
              color: PlateColors.muted,
            ),
          ),
        ],
      ],
    );
  }
}

class Surface extends StatelessWidget {
  const Surface({
    super.key,
    required this.child,
    this.color = PlateColors.surface,
    this.padding = const EdgeInsets.all(16),
    this.border = PlateColors.line,
  });
  final Widget child;
  final Color color, border;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: border),
    ),
    child: child,
  );
}

class MetricCard extends StatelessWidget {
  const MetricCard({
    super.key,
    required this.label,
    required this.value,
    this.detail,
  });
  final String label, value;
  final String? detail;
  @override
  Widget build(BuildContext context) => Surface(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.labelLarge
              ?.copyWith(color: PlateColors.muted),
        ),
        const SizedBox(height: 5),
        Text(value, style: Theme.of(context).textTheme.headlineSmall),
        if (detail != null)
          Text(detail!, style: Theme.of(context).textTheme.bodySmall),
      ],
    ),
  );
}

class IndicatorTag extends StatelessWidget {
  const IndicatorTag(
    this.label, {
    super.key,
    this.icon,
    this.foreground = PlateColors.forest,
    this.background = PlateColors.sage,
  });
  final String label;
  final IconData? icon;
  final Color foreground, background;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(30),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 15, color: foreground),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: foreground, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    ),
  );
}

class ConfidenceBadge extends StatelessWidget {
  const ConfidenceBadge(this.confidence, {super.key});
  final Confidence confidence;
  @override
  Widget build(BuildContext context) => IndicatorTag(
    '${confidence.name[0].toUpperCase()}${confidence.name.substring(1)} confidence',
    icon: Icons.signal_cellular_alt_2_bar_rounded,
    foreground: confidence == Confidence.low
        ? PlateColors.amberInk
        : PlateColors.forest,
    background: confidence == Confidence.low
        ? PlateColors.amber
        : PlateColors.sage,
  );
}

class DisclaimerNotice extends StatelessWidget {
  const DisclaimerNotice({
    super.key,
    this.text = 'PlateWise provides general nutrition estimates and is not medical advice.',
  });
  final String text;
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Icon(
        Icons.info_outline_rounded,
        size: 17,
        color: PlateColors.muted,
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          text,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: PlateColors.muted),
        ),
      ),
    ],
  );
}

class LoadingState extends StatelessWidget {
  const LoadingState(this.message, {super.key});
  final String message;
  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          const SizedBox.square(
            dimension: 22,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 14),
          Expanded(child: Text(message)),
        ],
      ),
    ),
  );
}

class ErrorState extends StatelessWidget {
  const ErrorState(this.message, {super.key, this.retry});
  final String message;
  final VoidCallback? retry;
  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Surface(
      color: PlateColors.amber,
      border: const Color(0xFFE9D7AC),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.info_outline_rounded,
                color: PlateColors.amberInk,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(color: PlateColors.amberInk),
                ),
              ),
            ],
          ),
          if (retry != null)
            TextButton(onPressed: retry, child: const Text('Try again')),
        ],
      ),
    ),
  );
}

class EmptyState extends StatelessWidget {
  const EmptyState(
    this.title,
    this.message, {
    super.key,
    this.icon = Icons.ramen_dining_outlined,
  });
  final String title, message;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Surface(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconTile(icon),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                container: true,
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                message,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: PlateColors.muted),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class IconTile extends StatelessWidget {
  const IconTile(
    this.icon, {
    super.key,
    this.color = PlateColors.sage,
    this.ink = PlateColors.forest,
  });
  final IconData icon;
  final Color color, ink;
  @override
  Widget build(BuildContext context) => Container(
    width: 42,
    height: 42,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Icon(icon, size: 22, color: ink),
  );
}

class FoodPicture extends StatelessWidget {
  const FoodPicture({
    super.key,
    this.bytes,
    this.url,
    this.editorial = false,
    this.height = 155,
  });
  final Uint8List? bytes;
  final String? url;
  final bool editorial;
  final double height;
  @override
  Widget build(BuildContext context) {
    final placeholder = ColoredBox(
      color: PlateColors.sage,
      child: Center(
        child: Icon(
          Icons.ramen_dining_outlined,
          size: 42,
          color: PlateColors.forest.withValues(alpha: .72),
        ),
      ),
    );
    Widget error(BuildContext _, Object _, StackTrace? _) => placeholder;
    final w = bytes != null
        ? Image.memory(bytes!, fit: BoxFit.cover, errorBuilder: error)
        : url != null
        ? Image.network(
            url!,
            fit: BoxFit.cover,
            errorBuilder: error,
            loadingBuilder: (context, child, progress) =>
                progress == null ? child : placeholder,
          )
        : editorial
        ? Image.asset(
            'assets/images/platewise-hero.webp',
            fit: BoxFit.cover,
            alignment: const Alignment(.28, 0),
            excludeFromSemantics: true,
            errorBuilder: error,
          )
        : placeholder;
    return ClipRRect(
      borderRadius: BorderRadius.circular(17),
      child: SizedBox(height: height, width: double.infinity, child: w),
    );
  }
}

class ConfirmationSheet extends StatelessWidget {
  const ConfirmationSheet({
    super.key,
    required this.title,
    required this.message,
    required this.action,
    this.danger = false,
  });
  final String title, message, action;
  final bool danger;
  static Future<bool> ask(
    BuildContext context, {
    required String title,
    required String message,
    required String action,
    bool danger = false,
  }) async =>
      await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => ConfirmationSheet(
          title: title,
          message: message,
          action: action,
          danger: danger,
        ),
      ) ??
      false;
  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 0, 22, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(title, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 9),
          Text(message),
          const SizedBox(height: 18),
          FilledButton(
            style: danger
                ? FilledButton.styleFrom(backgroundColor: PlateColors.red)
                : null,
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
        ],
      ),
    ),
  );
}

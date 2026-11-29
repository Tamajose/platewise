import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/plate_theme.dart';

/// Two or three square slots, one for each meal photo being compared. An empty
/// slot invites a photo, a full one shows it and can be replaced or removed,
/// and a dashed slot at the end adds a third option.
class PhotoSlots extends StatelessWidget {
  const PhotoSlots({
    super.key,
    required this.photos,
    required this.canAdd,
    required this.busy,
    required this.onPick,
    required this.onRemove,
    required this.onAdd,
  });

  final List<Uint8List?> photos;
  final bool canAdd, busy;
  final void Function(int index) onPick, onRemove;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, size) {
      const gap = 10.0;
      final slots = photos.length + (canAdd ? 1 : 0);
      final side = ((size.maxWidth - gap * (slots - 1)) / slots).clamp(
        72.0,
        180.0,
      );
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (var i = 0; i < photos.length; i++)
            SizedBox.square(
              dimension: side,
              child: _Slot(
                index: i,
                photo: photos[i],
                busy: busy,
                onPick: () => onPick(i),
                onRemove: photos[i] != null || i == 2
                    ? () => onRemove(i)
                    : null,
              ),
            ),
          if (canAdd)
            SizedBox.square(
              dimension: side,
              child: _AddSlot(onTap: busy ? null : onAdd),
            ),
        ],
      );
    },
  );
}

class _Slot extends StatelessWidget {
  const _Slot({
    required this.index,
    required this.photo,
    required this.busy,
    required this.onPick,
    required this.onRemove,
  });

  final int index;
  final Uint8List? photo;
  final bool busy;
  final VoidCallback onPick;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final number = index + 1;
    return Stack(
      fit: StackFit.expand,
      children: [
        Tooltip(
          message: photo == null
              ? context.tr('Add photo {p0}', {'p0': number})
              : context.tr('Replace photo {p0}', {'p0': number}),
          child: Material(
            color: context.palette.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: context.palette.line),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: busy ? null : onPick,
              child: photo != null
                  ? Image.memory(
                      photo!,
                      fit: BoxFit.cover,
                      semanticLabel: context.tr('Photo {p0} added', {
                        'p0': number,
                      }),
                    )
                  : Padding(
                      padding: const EdgeInsets.all(6),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.add_a_photo_outlined,
                              color: context.palette.forest,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              context.tr('Meal option {p0}', {'p0': number}),
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ),
            ),
          ),
        ),
        if (onRemove != null)
          Positioned(
            top: 2,
            right: 2,
            child: IconButton.filledTonal(
              onPressed: busy ? null : onRemove,
              icon: const Icon(Icons.close_rounded, size: 18),
              tooltip: context.tr('Remove option {p0}', {'p0': number}),
            ),
          ),
      ],
    );
  }
}

class _AddSlot extends StatelessWidget {
  const _AddSlot({required this.onTap});
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: BorderSide(color: context.palette.line, width: 1.5),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.add_rounded, color: context.palette.forest),
              const SizedBox(height: 6),
              Text(
                context.tr('Add a third option'),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

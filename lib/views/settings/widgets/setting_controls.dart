import 'package:flumael/shared/widgets/flumael/flumael_loading.dart';
import 'package:flumael/shared/widgets/flumael/flumael_slider.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// A slider under its name and its value. It keeps its own value while it
/// is dragged and hands over the final one: settings persist on release.
class SliderRow extends StatefulWidget {
  final String title;
  final String? description;
  final Widget? leading;
  final double value;
  final double min;
  final double max;
  final int? divisions;
  final String Function(double) format;
  final ValueChanged<double> onChangeEnd;

  const SliderRow({
    super.key,
    required this.title,
    this.description,
    this.leading,
    required this.value,
    required this.min,
    required this.max,
    this.divisions,
    required this.format,
    required this.onChangeEnd,
  });

  @override
  State<SliderRow> createState() => _SliderRowState();
}

class _SliderRowState extends State<SliderRow> {
  double? _drag;

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final v = _drag ?? widget.value;
    return Padding(
      padding: EdgeInsets.symmetric(
        vertical: widget.leading == null ? 12 : FlumaelTokens.itemGap,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: SettingWords(
                  title: widget.title,
                  // Beside the mark it is one thing with the title.
                  description: widget.leading == null
                      ? null
                      : widget.description,
                  leading: widget.leading,
                ),
              ),
              const SizedBox(width: FlumaelTokens.controlGap),
              Text(
                widget.format(v),
                style: FlumaelTokens.figures(color: t.inkMuted),
              ),
            ],
          ),
          if (widget.leading == null && widget.description != null) ...[
            const SizedBox(height: 2),
            Text(
              widget.description!,
              style: FlumaelTokens.meta(color: t.inkMuted, height: 1.35),
            ),
          ],
          const SizedBox(height: FlumaelTokens.inlineGap),
          FlumaelSlider(
            value: v,
            min: widget.min,
            max: widget.max,
            // A value with a rest between its ends fills from there.
            origin: widget.min < 0 && widget.max > 0 ? 0 : null,
            divisions: widget.divisions,
            semanticLabel: widget.title,
            semanticFormat: widget.format,
            onChanged: (x) => setState(() => _drag = x),
            onChangeEnd: (x) {
              setState(() => _drag = null);
              widget.onChangeEnd(x);
            },
          ),
        ],
      ),
    );
  }
}

/// A list on its way whose length nobody knows yet: a computer's shares,
/// the audio devices.
class ShortWait extends StatelessWidget {
  const ShortWait({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox(
    height: 72,
    child: Center(child: FlumaelLoading(size: 40)),
  );
}

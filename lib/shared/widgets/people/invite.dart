import 'dart:async';

import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/services/share_text.dart';
import 'package:flumael/shared/widgets/flumael/copy_button.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/height_follow.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/icons/custom_icons.dart';
import 'package:flumael/shared/widgets/people/qr_square.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// An invite: a link another device opens, into a room or to be friends. It
/// is sent the same way wherever it is: a code for a camera, the system's
/// sheet on phones, and the clipboard, which is the first way elsewhere.
@immutable
class Invite {
  /// What the code holds; null while it is not known yet.
  final String? link;

  /// Read when it is sent, an answer of null if there is none. Null where it
  /// cannot be sent.
  final FutureOr<String?> Function()? read;

  /// What the code is, to a screen reader.
  final String qrLabel;

  /// Under the code: what to do with it, or why there is none.
  final String hint;
  final String shareLabel;

  /// Beside [shareLabel], and where it is the first way.
  final String copyLabel;
  final String copyAloneLabel;

  const Invite({
    required this.link,
    required this.read,
    required this.qrLabel,
    required this.hint,
    required this.shareLabel,
    required this.copyLabel,
    String? copyAloneLabel,
  }) : copyAloneLabel = copyAloneLabel ?? copyLabel;
}

/// The first way to send [invite]: the system's sheet where there is one,
/// else a copy.
class InviteButton extends StatelessWidget {
  final Invite invite;
  final FlumaelButtonStyle style;
  final bool expand;

  const InviteButton(
    this.invite, {
    super.key,
    this.style = FlumaelButtonStyle.primary,
    this.expand = false,
  });

  Future<void> _share(BuildContext context) async {
    final box = context.findRenderObject()! as RenderBox;
    final from = box.localToGlobal(Offset.zero) & box.size;
    final link = await invite.read!();
    if (link != null) await ShareText.send(link, from: from);
  }

  @override
  Widget build(BuildContext context) => ShareText.available
      ? FlumaelButton(
          icon: AppIcons.share,
          label: invite.shareLabel,
          style: style,
          expand: expand,
          shrinks: true,
          onTap: invite.read == null ? null : () => unawaited(_share(context)),
        )
      : CopyButton(
          label: invite.copyAloneLabel,
          style: style,
          expand: expand,
          text: invite.read,
        );
}

/// [invite] whole: the code, [words] such as a room's own code, and the ways
/// to send it. The code stands beside the rest where there is room.
class InviteCard extends StatelessWidget {
  final Invite invite;
  final Widget? words;
  final FlumaelButtonStyle style;

  /// Without its first way, which stands elsewhere: see [InviteFold].
  final bool _rest;

  const InviteCard(
    this.invite, {
    super.key,
    this.words,
    this.style = FlumaelButtonStyle.primary,
  }) : _rest = false;

  const InviteCard._rest(this.invite)
    : words = null,
      style = FlumaelButtonStyle.primary,
      _rest = true;

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final qr = QrSquare(text: invite.link, label: invite.qrLabel);
    Widget hint(TextAlign align) => Semantics(
      liveRegion: true,
      child: Text(
        invite.hint,
        textAlign: align,
        style: FlumaelTokens.body(color: t.inkMuted),
      ),
    );
    Widget copy({bool expand = false}) => CopyButton(
      icon: null,
      label: invite.copyLabel,
      style: FlumaelButtonStyle.soft,
      expand: expand,
      text: invite.read,
    );

    /// What is under the hint, in a column [width] wide.
    List<Widget> under(double width) {
      if (_rest) return [if (ShareText.available) copy(expand: true)];
      final first = InviteButton(invite, style: style, expand: true);
      final oneLine =
          FlumaelButton.widthOf(context, invite.shareLabel, icon: true) +
              FlumaelButton.widthOf(context, invite.copyLabel) +
              FlumaelTokens.inlineGap <=
          width;
      return [
        ?words,
        if (!ShareText.available)
          first
        else if (oneLine)
          Row(
            spacing: FlumaelTokens.inlineGap,
            children: [
              Expanded(child: first),
              copy(),
            ],
          )
        else ...[
          first,
          copy(expand: true),
        ],
      ];
    }

    return LayoutBuilder(
      builder: (context, box) {
        final beside = box.maxWidth - QrSquare.side - FlumaelTokens.itemGap;
        return beside < MediaQuery.textScalerOf(context).scale(244)
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: FlumaelTokens.controlGap,
                children: [
                  Center(child: qr),
                  hint(TextAlign.center),
                  ...under(box.maxWidth),
                ],
              )
            : Row(
                spacing: FlumaelTokens.itemGap,
                children: [
                  qr,
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: FlumaelTokens.controlGap,
                      children: [hint(TextAlign.start), ...under(beside)],
                    ),
                  ),
                ],
              );
      },
    );
  }
}

/// [invite] in one line, where it is not what the page is for: its first way
/// and a round button that unfolds the code under them.
class InviteFold extends StatefulWidget {
  final Invite invite;

  /// Lays out the line, given the button of the code.
  final Widget Function(BuildContext context, Widget qr) builder;

  const InviteFold({super.key, required this.invite, required this.builder});

  @override
  State<InviteFold> createState() => _InviteFoldState();
}

class _InviteFoldState extends State<InviteFold> {
  final _code = GlobalKey();
  bool _open = false;

  /// Runs while the code unfolds, which then comes into sight whole.
  Timer? _unfolding;

  @override
  void dispose() {
    _unfolding?.cancel();
    super.dispose();
  }

  void _toggle() {
    setState(() => _open = !_open);
    _unfolding?.cancel();
    if (!_open) return;
    _unfolding = Timer(HeightFollow.time(context, open: true), () {
      if (_code.currentContext case final code?) revealFocused(code);
    });
  }

  @override
  Widget build(BuildContext context) {
    final can = widget.invite.read != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        widget.builder(
          context,
          FlumaelIconButton(
            icon: CustomIcons.qrCode,
            tooltip: AppLocalizations.of(context).inviteShowQr,
            style: FlumaelButtonStyle.soft,
            toggled: can && _open,
            onTap: can ? _toggle : null,
          ),
        ),
        HeightFollow(
          child: can && _open
              ? Padding(
                  key: _code,
                  padding: const EdgeInsets.only(top: FlumaelTokens.titleGap),
                  child: InviteCard._rest(widget.invite),
                )
              : null,
        ),
      ],
    );
  }
}


import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../app/theme.dart';
import 'icon_medallion.dart';
import 'primary_button.dart';

/// What the composer hands back.
class WallDraft {
  final String content;

  /// A newly picked file. Null means "no new picture" — which on an EDIT means
  /// leave the existing one alone, not remove it.
  final XFile? image;

  /// Explicitly take the existing picture off. Distinct from `image == null`,
  /// because otherwise every text-only edit would strip the photo.
  final bool removeImage;

  /// Whether this post invites an answer. Off by default — see [WallPost].
  final bool asksRsvp;

  const WallDraft({
    required this.content,
    this.image,
    this.removeImage = false,
    this.asksRsvp = false,
  });
}

/// Compose a new wall post, or rewrite an existing one.
///
/// One sheet for both, because they are the same form with different starting
/// values and a different verb — and two sheets would be two places to forget
/// the image handling.
Future<WallDraft?> showWallComposer({
  required BuildContext context,
  String? initialContent,
  String? initialImageUrl,
  bool initialAsksRsvp = false,
  String? audience,
}) =>
    showModalBottomSheet<WallDraft>(
      context: context,
      // Above the floating nav capsule — see rootnav note in CHANGELOG.
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (_) => _WallComposer(
        initialContent: initialContent,
        initialImageUrl: initialImageUrl,
        initialAsksRsvp: initialAsksRsvp,
        audience: audience,
      ),
    );

class _WallComposer extends StatefulWidget {
  final String? initialContent;
  final String? initialImageUrl;
  final bool initialAsksRsvp;

  /// Who this reaches, in words — SUGGESTIONS S5.1.
  ///
  /// ⚠️ PASSED IN RATHER THAN WATCHED HERE. The count depends on the scope
  /// being posted to, which only the caller knows, and this sheet is a plain
  /// StatefulWidget shared by five screens. Making it a Consumer to look up
  /// something its callers already hold would put scope logic in the one place
  /// that is deliberately scope-agnostic.
  ///
  /// Null on an edit: rewriting a post does not re-notify anyone, so a
  /// reach figure there would be answering a question nobody asked.
  final String? audience;

  const _WallComposer({
    this.initialContent,
    this.initialImageUrl,
    this.initialAsksRsvp = false,
    this.audience,
  });

  @override
  State<_WallComposer> createState() => _WallComposerState();
}

class _WallComposerState extends State<_WallComposer> {
  late final _controller =
      TextEditingController(text: widget.initialContent ?? '');

  XFile? _picked;
  late bool _keepExisting = widget.initialImageUrl != null;
  late bool _asksRsvp = widget.initialAsksRsvp;

  bool get _isEdit => widget.initialContent != null;

  /// Enabled only when there is something to save. A post with no words and no
  /// picture is not a post.
  bool get _canSave =>
      _controller.text.trim().isNotEmpty || _picked != null || _keepExisting;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      // A wall image is shown at roughly screen width. 1600 covers a retina
      // phone with room to spare and keeps the upload survivable on the mobile
      // connection this org actually runs on.
      maxWidth: 1600,
      imageQuality: 85,
    );
    if (file == null) return;
    setState(() {
      _picked = file;
      _keepExisting = false;
    });
  }

  void _clearImage() => setState(() {
        _picked = null;
        _keepExisting = false;
      });

  @override
  Widget build(BuildContext context) {
    final hasImage = _picked != null || _keepExisting;

    return Padding(
      // viewInsets, so the sheet rides above the keyboard instead of the text
      // field hiding under it — this form is mostly typing.
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(spaceScreen),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _isEdit ? 'Edit post' : 'New post',
                style: AppTextStyles.headlineMedium
                    .copyWith(color: context.textPrimary),
              ),
              if (_isEdit) ...[
                const SizedBox(height: spaceMicro),
                Text(
                  // Said up front, because it changes whether someone edits or
                  // reposts — and reposting is what they would do if they
                  // assumed everyone would be pinged again.
                  'Editing will not notify anyone again.',
                  style: AppTextStyles.labelSmall
                      .copyWith(color: context.textSecondary),
                ),
              ],
              // Inline, above the field, not a confirmation step — S5.1. The
              // number that matters is known before you start typing, and a
              // dialog after the fact asks you to re-read what you just wrote.
              if (widget.audience != null) ...[
                const SizedBox(height: spaceMicro),
                Row(
                  children: [
                    Icon(Icons.groups_outlined,
                        size: 14, color: context.textSecondary),
                    const SizedBox(width: spaceMicro),
                    Expanded(
                      child: Text(
                        widget.audience!,
                        style: AppTextStyles.labelSmall
                            .copyWith(color: context.textSecondary),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: spaceStandard),

              TextField(
                controller: _controller,
                autofocus: !_isEdit,
                maxLines: 6,
                minLines: 3,
                maxLength: 2000,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  hintText: 'Share news, a reminder, or encouragement',
                ),
              ),

              if (hasImage) ...[
                const SizedBox(height: spaceSmall),
                ClipRRect(
                  borderRadius: BorderRadius.circular(radiusCard),
                  child: Stack(
                    alignment: Alignment.topRight,
                    children: [
                      _picked != null
                          // network, not file: on web an XFile's path is a
                          // blob URL, which Image.network reads and
                          // Image.file cannot.
                          ? Image.network(_picked!.path,
                              height: 180,
                              width: double.infinity,
                              fit: BoxFit.cover)
                          : Image.network(widget.initialImageUrl!,
                              height: 180,
                              width: double.infinity,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => const SizedBox(
                                    height: 180,
                                  )),
                      Padding(
                        padding: const EdgeInsets.all(spaceSmall),
                        child: Material(
                          color: colorScrim,
                          shape: const CircleBorder(),
                          child: IconButton(
                            icon: Icon(Icons.close_rounded,
                                size: 18, color: context.onHeader),
                            tooltip: 'Remove image',
                            onPressed: _clearImage,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: spaceMedium),
              Row(
                children: [
                  TextButton.icon(
                    onPressed: _pick,
                    icon: const Icon(Icons.image_outlined, size: 18),
                    label: Text(hasImage ? 'Change image' : 'Add image'),
                  ),
                  const Spacer(),
                  if (!hasImage)
                    const IconMedallion(
                      icon: Icons.campaign_rounded,
                      tone: MedallionTone.ghost,
                      size: MedallionSize.small,
                    ),
                ],
              ),

              // ── Ask for an answer ──────────────────────────────────────
              // Off by default and it stays that way unless this post is
              // genuinely an invitation: a reminder about subscriptions with
              // an "I'll attend" button under it teaches people the control is
              // decoration, and then the one post that needed an answer gets
              // ignored too.
              SwitchListTile.adaptive(
                value: _asksRsvp,
                onChanged: (v) => setState(() => _asksRsvp = v),
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Ask who is coming',
                  style: AppTextStyles.labelLarge
                      .copyWith(color: context.textPrimary),
                ),
                subtitle: Text(
                  _isEdit && !widget.initialAsksRsvp
                      // The notify trigger is AFTER INSERT only, so switching
                      // this on later reaches nobody's notifications. Say so
                      // rather than let an In-Charge wait on answers that were
                      // never asked for.
                      ? 'Nobody is notified again — only people who come back '
                          'to the wall will see the buttons.'
                      : 'Adds "I\'ll be there", "Can\'t make it" and "Maybe" '
                          'to this post.',
                  style: AppTextStyles.labelSmall
                      .copyWith(color: context.textSecondary),
                ),
              ),

              if (!_isEdit)
                Padding(
                  padding: const EdgeInsets.only(bottom: spaceSmall),
                  child: Text(
                    'Everyone on this wall gets a notification.',
                    style: AppTextStyles.labelSmall
                        .copyWith(color: context.textSecondary),
                  ),
                ),

              const SizedBox(height: spaceSmall),
              PrimaryButton(
                label: _isEdit ? 'Save changes' : 'Post',
                onPressed: _canSave
                    ? () => Navigator.of(context).pop(WallDraft(
                          content: _controller.text.trim(),
                          image: _picked,
                          // Only a real removal: an untouched existing image
                          // leaves both flags alone.
                          removeImage: widget.initialImageUrl != null &&
                              !_keepExisting &&
                              _picked == null,
                          asksRsvp: _asksRsvp,
                        ))
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

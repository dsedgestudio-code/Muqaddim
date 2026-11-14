
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../app/theme.dart';
import 'icon_medallion.dart';
import 'primary_button.dart';

/// What the composer hands back.
class WallDraft {
  final String content;
  final XFile? image;
  final bool removeImage;
  final bool asksRsvp;
  final bool isPinned;
  final DateTime? eventDate;
  final String? eventLocation;
  final String? pollQuestion;
  final List<String>? pollOptions;

  const WallDraft({
    required this.content,
    this.image,
    this.removeImage = false,
    this.asksRsvp = false,
    this.isPinned = false,
    this.eventDate,
    this.eventLocation,
    this.pollQuestion,
    this.pollOptions,
  });
}

/// Compose a new wall post, or rewrite an existing one.
Future<WallDraft?> showWallComposer({
  required BuildContext context,
  String? initialContent,
  String? initialImageUrl,
  bool initialAsksRsvp = false,
  bool initialIsPinned = false,
  DateTime? initialEventDate,
  String? initialEventLocation,
  bool canPin = false,
  String? audience,
}) =>
    showModalBottomSheet<WallDraft>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (_) => _WallComposer(
        initialContent: initialContent,
        initialImageUrl: initialImageUrl,
        initialAsksRsvp: initialAsksRsvp,
        initialIsPinned: initialIsPinned,
        initialEventDate: initialEventDate,
        initialEventLocation: initialEventLocation,
        canPin: canPin,
        audience: audience,
      ),
    );

class _WallComposer extends StatefulWidget {
  final String? initialContent;
  final String? initialImageUrl;
  final bool initialAsksRsvp;
  final bool initialIsPinned;
  final DateTime? initialEventDate;
  final String? initialEventLocation;
  final bool canPin;
  final String? audience;

  const _WallComposer({
    this.initialContent,
    this.initialImageUrl,
    this.initialAsksRsvp = false,
    this.initialIsPinned = false,
    this.initialEventDate,
    this.initialEventLocation,
    this.canPin = false,
    this.audience,
  });

  @override
  State<_WallComposer> createState() => _WallComposerState();
}

class _WallComposerState extends State<_WallComposer> {
  late final _controller =
      TextEditingController(text: widget.initialContent ?? '');
  late final _locationController =
      TextEditingController(text: widget.initialEventLocation ?? '');
  final _pollQuestionController = TextEditingController();
  final List<TextEditingController> _pollOptionControllers = [
    TextEditingController(),
    TextEditingController(),
  ];

  XFile? _picked;
  late bool _keepExisting = widget.initialImageUrl != null;
  late bool _asksRsvp = widget.initialAsksRsvp;
  late bool _isPinned = widget.initialIsPinned;
  late bool _isEvent = widget.initialEventDate != null ||
      (widget.initialEventLocation != null &&
          widget.initialEventLocation!.isNotEmpty);
  DateTime? _eventDate;
  bool _isPoll = false;

  bool get _isEdit => widget.initialContent != null;

  bool get _canSave {
    final hasText = _controller.text.trim().isNotEmpty;
    final hasImg = _picked != null || _keepExisting;
    if (!hasText && !hasImg) return false;
    if (_isPoll) {
      if (_pollQuestionController.text.trim().isEmpty) return false;
      final filledOptions = _pollOptionControllers
          .where((c) => c.text.trim().isNotEmpty)
          .length;
      if (filledOptions < 2) return false;
    }
    return true;
  }

  @override
  void initState() {
    super.initState();
    _eventDate = widget.initialEventDate;
  }

  @override
  void dispose() {
    _controller.dispose();
    _locationController.dispose();
    _pollQuestionController.dispose();
    for (final c in _pollOptionControllers) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickEventDateTime() async {
    final now = DateTime.now();
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _eventDate ?? now,
      firstDate: now.subtract(const Duration(days: 1)),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (pickedDate == null || !mounted) return;

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: _eventDate != null
          ? TimeOfDay.fromDateTime(_eventDate!)
          : const TimeOfDay(hour: 17, minute: 0),
    );
    if (pickedTime == null || !mounted) return;

    setState(() {
      _eventDate = DateTime(
        pickedDate.year,
        pickedDate.month,
        pickedDate.day,
        pickedTime.hour,
        pickedTime.minute,
      );
    });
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

              // ── Pin as Urgent Notice ───────────────────────────────────
              if (widget.canPin)
                SwitchListTile.adaptive(
                  value: _isPinned,
                  onChanged: (v) => setState(() => _isPinned = v),
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    'Pin as Urgent Notice',
                    style: AppTextStyles.labelLarge
                        .copyWith(color: context.textPrimary),
                  ),
                  subtitle: Text(
                    'Keeps this notice anchored at the top of the wall.',
                    style: AppTextStyles.labelSmall
                        .copyWith(color: context.textSecondary),
                  ),
                ),

              // ── Meeting / Event Gathering ──────────────────────────────
              SwitchListTile.adaptive(
                value: _isEvent,
                onChanged: (v) => setState(() => _isEvent = v),
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Meeting / Event Gathering',
                  style: AppTextStyles.labelLarge
                      .copyWith(color: context.textPrimary),
                ),
                subtitle: Text(
                  'Add date, time, and venue with navigation.',
                  style: AppTextStyles.labelSmall
                      .copyWith(color: context.textSecondary),
                ),
              ),
              if (_isEvent) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: spaceSmall),
                  child: OutlinedButton.icon(
                    onPressed: _pickEventDateTime,
                    icon: const Icon(Icons.calendar_today_rounded, size: 16),
                    label: Text(_eventDate == null
                        ? 'Pick Gathering Date & Time'
                        : '${_eventDate!.day}/${_eventDate!.month}/${_eventDate!.year} at ${_eventDate!.hour}:${_eventDate!.minute.toString().padLeft(2, '0')}'),
                  ),
                ),
                TextField(
                  controller: _locationController,
                  decoration: const InputDecoration(
                    labelText: 'Venue / Location',
                    hintText: 'e.g. Markaz Hall 2, Ground Floor',
                    prefixIcon: Icon(Icons.place_outlined, size: 18),
                  ),
                ),
                const SizedBox(height: spaceSmall),
              ],

              // ── Micro-Poll ─────────────────────────────────────────────
              if (!_isEdit) ...[
                SwitchListTile.adaptive(
                  value: _isPoll,
                  onChanged: (v) => setState(() => _isPoll = v),
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    'Attach a Micro-Poll',
                    style: AppTextStyles.labelLarge
                        .copyWith(color: context.textPrimary),
                  ),
                  subtitle: Text(
                    'Ask a question with locked member voting.',
                    style: AppTextStyles.labelSmall
                        .copyWith(color: context.textSecondary),
                  ),
                ),
                if (_isPoll) ...[
                  TextField(
                    controller: _pollQuestionController,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Poll Question',
                      hintText: 'e.g. Which date works best for Ijtema?',
                    ),
                  ),
                  const SizedBox(height: spaceSmall),
                  for (int i = 0; i < _pollOptionControllers.length; i++) ...[
                    Padding(
                      padding: const EdgeInsets.only(bottom: spaceSmall),
                      child: TextField(
                        controller: _pollOptionControllers[i],
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          labelText: 'Option ${i + 1}',
                          hintText: 'Enter choice',
                          prefixIcon: const Icon(
                              Icons.radio_button_unchecked_rounded,
                              size: 16),
                        ),
                      ),
                    ),
                  ],
                  if (_pollOptionControllers.length < 4)
                    TextButton.icon(
                      onPressed: () {
                        setState(() {
                          _pollOptionControllers.add(TextEditingController());
                        });
                      },
                      icon: const Icon(Icons.add_rounded, size: 16),
                      label: const Text('Add option'),
                    ),
                  const SizedBox(height: spaceSmall),
                ],
              ],

              // ── Ask for an answer ──────────────────────────────────────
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
                          removeImage: widget.initialImageUrl != null &&
                              !_keepExisting &&
                              _picked == null,
                          asksRsvp: _asksRsvp,
                          isPinned: _isPinned,
                          eventDate: _isEvent ? _eventDate : null,
                          eventLocation:
                              _isEvent ? _locationController.text.trim() : null,
                          pollQuestion: _isPoll
                              ? _pollQuestionController.text.trim()
                              : null,
                          pollOptions: _isPoll
                              ? _pollOptionControllers
                                  .map((c) => c.text.trim())
                                  .where((t) => t.isNotEmpty)
                                  .toList()
                              : null,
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

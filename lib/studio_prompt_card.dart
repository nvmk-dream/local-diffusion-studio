import 'package:flutter/material.dart';
import 'studio_presets.dart';
import 'studio_theme.dart';

class StudioPromptCard extends StatefulWidget {
  final TextEditingController promptController;
  final TextEditingController negativeController;
  final bool isDistilledModel;
  final bool isSdxlModel;
  final List<String> availableLoraNames;
  final List<PromptChip> customPromptChips;
  final List<PromptChip> customNegativeChips;
  final VoidCallback onPromptChanged;
  final ValueChanged<String> onNegativeChanged;
  final ValueChanged<PromptChip> onAddCustomPromptChip;
  final ValueChanged<PromptChip> onDeleteCustomPromptChip;
  final ValueChanged<PromptChip> onAddCustomNegativeChip;
  final ValueChanged<PromptChip> onDeleteCustomNegativeChip;
  final ValueChanged<String> onToggleLora;

  const StudioPromptCard({
    super.key,
    required this.promptController,
    required this.negativeController,
    required this.isDistilledModel,
    required this.isSdxlModel,
    required this.availableLoraNames,
    required this.customPromptChips,
    required this.customNegativeChips,
    required this.onPromptChanged,
    required this.onNegativeChanged,
    required this.onAddCustomPromptChip,
    required this.onDeleteCustomPromptChip,
    required this.onAddCustomNegativeChip,
    required this.onDeleteCustomNegativeChip,
    required this.onToggleLora,
  });

  @override
  State<StudioPromptCard> createState() => _StudioPromptCardState();
}

class _StudioPromptCardState extends State<StudioPromptCard> {
  String _selectedCategory = 'All';

  Future<void> _showAddChipDialog({required bool isNegative}) async {
    final labelCtrl = TextEditingController();
    final tagCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: StudioColors.obsidianSurface,
        title: Text(
          isNegative ? 'Add Negative Chip' : 'Add Quick Prompt Chip',
          style: const TextStyle(color: Colors.white, fontSize: 16),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: labelCtrl,
              style: const TextStyle(color: Colors.white),
              decoration: glassInputDecoration(
                label: 'Button Label (Tamil / English)',
                hint: isNegative ? 'e.g. No Glasses' : 'e.g. கோவில் பின்னணி',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: tagCtrl,
              style: const TextStyle(color: Colors.white),
              decoration: glassInputDecoration(
                label: 'Prompt Tag (English)',
                hint: isNegative
                    ? 'e.g. glasses, sunglasses'
                    : 'e.g. ancient stone temple courtyard',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: StudioColors.violetAccent,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              final label = labelCtrl.text.trim();
              final tag = tagCtrl.text.trim();
              if (label.isNotEmpty && tag.isNotEmpty) {
                final chip = PromptChip(label, tag);
                if (isNegative) {
                  widget.onAddCustomNegativeChip(chip);
                } else {
                  widget.onAddCustomPromptChip(chip);
                }
                Navigator.pop(ctx);
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _toggleExclusiveShotSize(String tag) {
    final updated = StudioPresets.toggleExclusiveGroupTag(
      widget.promptController.text,
      StudioPresets.shotSizeTags,
      tag,
    );
    widget.promptController.text = updated;
    widget.onPromptChanged();
  }

  void _toggleTag(String tag) {
    final updated = StudioPresets.toggleTag(
      widget.promptController.text,
      tag,
    );
    widget.promptController.text = updated;
    widget.onPromptChanged();
  }

  void _toggleNegativeTag(String tag) {
    if (widget.isDistilledModel) return;
    var updated = StudioPresets.toggleTag(
      widget.negativeController.text,
      tag,
    );
    if (widget.isSdxlModel) {
      updated = StudioPresets.limitSdxlNegativeTags(updated, maxTags: 6);
    }
    widget.negativeController.text = updated;
    widget.onNegativeChanged(updated);
  }

  @override
  Widget build(BuildContext context) {
    final promptText = widget.promptController.text;
    final wideActive = StudioPresets.hasWideFraming(promptText);
    final posTokens = StudioPresets.estimateClipTokens(promptText);
    final posLimit =
        posTokens <= 75 ? 75 : (((posTokens - 1) ~/ 75) + 1) * 75;
    final negTagsCount =
        StudioPresets.splitTags(widget.negativeController.text).length;

    final categories = <String>[
      'All',
      ...StudioPresets.quickCategories.keys,
      'Custom',
    ];

    final List<PromptChip> rawChips = switch (_selectedCategory) {
      'All' => [
          ...widget.customPromptChips,
          ...StudioPresets.quickCategories.values.expand((e) => e),
        ],
      'Custom' => widget.customPromptChips,
      _ => StudioPresets.quickCategories[_selectedCategory] ?? const [],
    };
    final seenTags = <String>{};
    final activeCategoryChips = rawChips
        .where((c) => seenTags.add(c.tag.toLowerCase()))
        .toList();

    final negSeen = <String>{};
    final allNegChips = [
      ...widget.customNegativeChips,
      ...StudioPresets.defaultNegativeChips,
    ].where((c) => negSeen.add(c.tag.toLowerCase())).toList();

    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Shot Size Header + Wide Guard
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Shot Size (Framing)',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                  color: StudioColors.cyanAccent,
                ),
              ),
              if (wideActive)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: StudioColors.emeraldOk.withOpacity(0.16),
                    borderRadius: BorderRadius.circular(50),
                    border: Border.all(
                        color: StudioColors.emeraldOk.withOpacity(0.5)),
                  ),
                  child: const Text(
                    'Wide Guard ON',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: StudioColors.emeraldOk,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: StudioPresets.shotSizes.map((chip) {
                final on = StudioPresets.isChipActive(promptText, chip.tag);
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: GlassPill(
                    label: chip.label,
                    selected: on,
                    accent: StudioColors.cyanAccent,
                    onTap: () => _toggleExclusiveShotSize(chip.tag),
                  ),
                );
              }).toList(),
            ),
          ),

          const SizedBox(height: 12),
          const Text(
            'Camera Angle & Lens',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.bold,
              color: StudioColors.cyanAccent,
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: StudioPresets.cameraAngles.map((chip) {
                final on = StudioPresets.isChipActive(promptText, chip.tag);
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: GlassPill(
                    label: chip.label,
                    selected: on,
                    accent: StudioColors.violetAccent,
                    onTap: () => _toggleTag(chip.tag),
                  ),
                );
              }).toList(),
            ),
          ),

          if (widget.availableLoraNames.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Text(
              'Indian Portrait LoRAs (1-Tap Auto Wire)',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.bold,
                color: StudioColors.emeraldOk,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: widget.availableLoraNames.map((name) {
                final active = StudioPresets.hasLoraTag(promptText, name);
                return GlassPill(
                  label: '$name (0.65)',
                  selected: active,
                  accent: StudioColors.emeraldOk,
                  icon: active ? Icons.check_circle : Icons.add_circle_outline,
                  onTap: () => widget.onToggleLora(name),
                );
              }).toList(),
            ),
          ],

          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Quick Chips (தமிழ் / EN)',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                  color: StudioColors.cyanAccent,
                ),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: StudioColors.cyanAccent,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () => _showAddChipDialog(isNegative: false),
                icon: const Icon(Icons.add, size: 15),
                label: const Text('Add Chip', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: categories.map((cat) {
                final sel = _selectedCategory == cat;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: GlassPill(
                    label: cat,
                    selected: sel,
                    accent: StudioColors.amberWarn,
                    onTap: () => setState(() => _selectedCategory = cat),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 8),
          if (activeCategoryChips.isEmpty)
            const Text(
              'Custom chips இல்லை — "+ Add Chip" மூலம் சேர்க்கலாம்.',
              style: TextStyle(fontSize: 11.5, color: StudioColors.textMuted),
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: activeCategoryChips.map((chip) {
                  final on = StudioPresets.isChipActive(promptText, chip.tag);
                  final isCustom =
                      widget.customPromptChips.any((c) => c.tag == chip.tag);
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: GlassPill(
                      label: chip.label,
                      selected: on,
                      accent: StudioColors.cyanAccent,
                      onTap: () => _toggleTag(chip.tag),
                      onLongPress: isCustom
                          ? () => widget.onDeleteCustomPromptChip(chip)
                          : null,
                    ),
                  );
                }).toList(),
              ),
            ),

          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Positive Prompt',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              Text(
                '$posTokens / $posLimit CLIP tokens',
                style: const TextStyle(
                  fontSize: 11,
                  color: StudioColors.cyanAccent,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          TextField(
            controller: widget.promptController,
            maxLines: 4,
            minLines: 2,
            onChanged: (_) => widget.onPromptChanged(),
            style: const TextStyle(color: Colors.white, fontSize: 13),
            decoration: glassInputDecoration(
              label: 'Describe portrait, outfit, lighting...',
              hint: 'Select preset or tap chips above',
              suffixIcon: widget.promptController.text.isNotEmpty
                  ? IconButton(
                      onPressed: () {
                        widget.promptController.clear();
                        widget.onPromptChanged();
                      },
                      icon: const Icon(Icons.close,
                          size: 16, color: StudioColors.textMuted),
                    )
                  : null,
            ),
          ),

          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  widget.isDistilledModel
                      ? 'Negative Prompt (Disabled in Lightning/Distilled)'
                      : widget.isSdxlModel
                          ? 'Negative Prompt (SDXL Short ≤6 tags: $negTagsCount/6)'
                          : 'Negative Prompt',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: widget.isDistilledModel
                        ? StudioColors.amberWarn
                        : const Color(0xFFE2B4C6),
                  ),
                ),
              ),
              if (!widget.isDistilledModel)
                TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFFE2B4C6),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: () => _showAddChipDialog(isNegative: true),
                  icon: const Icon(Icons.add, size: 14),
                  label: const Text('Neg Chip',
                      style: TextStyle(fontSize: 11.5)),
                ),
            ],
          ),
          const SizedBox(height: 6),
          if (widget.isDistilledModel)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: StudioColors.amberWarn.withOpacity(0.12),
                borderRadius: BorderRadius.circular(12),
                border:
                    Border.all(color: StudioColors.amberWarn.withOpacity(0.45)),
              ),
              child: const Text(
                'Lightning / Turbo / Distilled model active: CFG 1.0 locked & Negative Prompt disabled so burnt/negative-color artifacts will not happen.',
                style: TextStyle(
                  fontSize: 11.5,
                  color: StudioColors.textSecondary,
                ),
              ),
            )
          else ...[
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: allNegChips.map((chip) {
                  final on = StudioPresets.isChipActive(
                      widget.negativeController.text, chip.tag);
                  final isCustom =
                      widget.customNegativeChips.any((c) => c.tag == chip.tag);
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: GlassPill(
                      label: chip.label,
                      selected: on,
                      accent: StudioColors.roseError,
                      onTap: () => _toggleNegativeTag(chip.tag),
                      onLongPress: isCustom
                          ? () => widget.onDeleteCustomNegativeChip(chip)
                          : null,
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: widget.negativeController,
              maxLines: 2,
              minLines: 1,
              onChanged: (v) {
                if (widget.isSdxlModel) {
                  final limited =
                      StudioPresets.limitSdxlNegativeTags(v, maxTags: 6);
                  if (limited != v) {
                    widget.negativeController.value = TextEditingValue(
                      text: limited,
                      selection: TextSelection.collapsed(offset: limited.length),
                    );
                  }
                  widget.onNegativeChanged(limited);
                } else {
                  widget.onNegativeChanged(v);
                }
              },
              style: const TextStyle(color: Colors.white, fontSize: 12.5),
              decoration: glassInputDecoration(
                label: widget.isSdxlModel
                    ? 'Short SDXL Negative (max 6 tags)'
                    : 'Negative Prompt',
                focusColor: StudioColors.roseError,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

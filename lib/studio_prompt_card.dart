import 'package:flutter/material.dart';
import 'studio_presets.dart';
import 'studio_theme.dart';

class StudioPromptCard extends StatefulWidget {
  final TextEditingController promptController;
  final TextEditingController negativeController;
  final List<PromptChip> customPromptChips;
  final List<PromptChip> customNegativeChips;
  final bool isEditMode;
  final VoidCallback onPromptChanged;
  final ValueChanged<String> onNegativeChanged;
  final ValueChanged<PromptChip> onAddCustomPromptChip;
  final ValueChanged<PromptChip> onDeleteCustomPromptChip;
  final ValueChanged<PromptChip> onAddCustomNegativeChip;
  final ValueChanged<PromptChip> onDeleteCustomNegativeChip;

  const StudioPromptCard({
    super.key,
    required this.promptController,
    required this.negativeController,
    required this.customPromptChips,
    required this.customNegativeChips,
    required this.isEditMode,
    required this.onPromptChanged,
    required this.onNegativeChanged,
    required this.onAddCustomPromptChip,
    required this.onDeleteCustomPromptChip,
    required this.onAddCustomNegativeChip,
    required this.onDeleteCustomNegativeChip,
  });

  @override
  State<StudioPromptCard> createState() => _StudioPromptCardState();
}

class _StudioPromptCardState extends State<StudioPromptCard> {
  String _selectedCategory = 'உடை மடிப்பு';
  bool _showCameraOptions = false;
  bool _showNegativeSection = true;

  void _toggleTag(String tag) {
    final next = StudioPresets.toggleTag(widget.promptController.text, tag);
    widget.promptController.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
    widget.onPromptChanged();
  }

  void _toggleExclusive(List<String> group, String tag) {
    final next = StudioPresets.toggleExclusiveGroupTag(
      widget.promptController.text,
      group,
      tag,
    );
    widget.promptController.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
    widget.onPromptChanged();
  }

  void _toggleNegativeTag(String tag) {
    final next =
        StudioPresets.toggleTag(widget.negativeController.text, tag);
    widget.negativeController.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
    widget.onNegativeChanged(next);
  }

  Future<void> _showAddChipDialog({required bool isNegative}) async {
    final labelCtrl = TextEditingController();
    final tagCtrl = TextEditingController();
    final res = await showDialog<PromptChip>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: StudioColors.obsidianSurface,
        title: Text(
          isNegative ? 'Add Negative Chip' : 'Add Custom Quick Chip',
          style: const TextStyle(color: Colors.white, fontSize: 16),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: labelCtrl,
              style: const TextStyle(color: Colors.white),
              decoration: glassInputDecoration(
                label: 'Chip பெயர் (உதா: பட்டுப் புடவை)',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: tagCtrl,
              maxLines: 2,
              style: const TextStyle(color: Colors.white),
              decoration: glassInputDecoration(
                label: 'Prompt Text (English / Tamil)',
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
              backgroundColor: isNegative
                  ? StudioColors.roseError
                  : StudioColors.cyanAccent,
              foregroundColor: Colors.black,
            ),
            onPressed: () {
              final l = labelCtrl.text.trim();
              final t = tagCtrl.text.trim();
              if (l.isNotEmpty && t.isNotEmpty) {
                Navigator.pop(ctx, PromptChip(l, t));
              }
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
    if (res != null) {
      if (isNegative) {
        widget.onAddCustomNegativeChip(res);
      } else {
        setState(() => _selectedCategory = 'Custom');
        widget.onAddCustomPromptChip(res);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final promptText = widget.promptController.text;
    final categories = [...StudioPresets.quickCategories.keys, 'Custom'];
    final activeCategoryChips = _selectedCategory == 'Custom'
        ? widget.customPromptChips
        : (StudioPresets.quickCategories[_selectedCategory] ?? const []);
    final allNegChips = [
      ...StudioPresets.defaultNegativeChips,
      ...widget.customNegativeChips,
    ];

    final hasTuckCue = promptText.contains('முட்டி') ||
        promptText.contains('சொருகி') ||
        promptText.toLowerCase().contains('tucked') ||
        promptText.toLowerCase().contains('unpleated');

    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.auto_awesome,
                size: 17,
                color: StudioColors.cyanAccent,
              ),
              const SizedBox(width: 7),
              const Expanded(
                child: Text(
                  '2. Prompt & Quick Chips',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: StudioColors.cyanAccent,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () => _showAddChipDialog(isNegative: false),
                icon: const Icon(Icons.add, size: 15),
                label: const Text('Add Chip', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Positive Prompt Box
          TextField(
            controller: widget.promptController,
            maxLines: 4,
            minLines: 2,
            onChanged: (_) => widget.onPromptChanged(),
            style: const TextStyle(color: Colors.white, fontSize: 13.5),
            decoration: glassInputDecoration(
              label: widget.isEditMode
                  ? 'Photo-ல் என்ன மாற்ற வேண்டும்? (Edit Instruction)'
                  : 'Positive Prompt (என்ன Photo வேண்டும்? Tamil / English)',
              hint:
                  'உதா: புடவை முட்டி வரை ஏற்றி இடுப்பில் சொருகி நிற்கும் பெண்...',
              suffixIcon: promptText.isNotEmpty
                  ? IconButton(
                      onPressed: () {
                        widget.promptController.clear();
                        widget.onPromptChanged();
                      },
                      icon: const Icon(
                        Icons.close,
                        size: 16,
                        color: StudioColors.textMuted,
                      ),
                    )
                  : null,
            ),
          ),

          if (hasTuckCue) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: StudioColors.emeraldOk.withOpacity(0.14),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: StudioColors.emeraldOk.withOpacity(0.45),
                ),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.check_circle_outline,
                    size: 14,
                    color: StudioColors.emeraldOk,
                  ),
                  SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Natural Fold Physics ON: இடுப்பில் சொருகிய இயல்பான மடிப்புகளுடன் (cut செய்தது போல் இல்லாமல்) உருவாகும்.',
                      style: TextStyle(
                        fontSize: 11,
                        color: Color(0xFFA7F3D0),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 10),

          // Category Tabs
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

          // Active Category Quick Chips
          if (activeCategoryChips.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 4),
              child: Text(
                'Custom chips இல்லை — மேலே "+ Add Chip" மூலம் சேர்க்கலாம்.',
                style: TextStyle(fontSize: 11.5, color: StudioColors.textMuted),
              ),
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

          const SizedBox(height: 8),

          // Compact Shot & Camera toggle (FaceFusion-style collapsed extras)
          InkWell(
            onTap: () => setState(() => _showCameraOptions = !_showCameraOptions),
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Icon(
                    _showCameraOptions
                        ? Icons.expand_less
                        : Icons.expand_more,
                    size: 17,
                    color: StudioColors.textSecondary,
                  ),
                  const SizedBox(width: 4),
                  const Text(
                    'Shot & Camera Angles (Close-up / Full Body / 35mm)',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: StudioColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),

          if (_showCameraOptions) ...[
            const SizedBox(height: 6),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ...StudioPresets.shotSizes.map((chip) {
                    final on = StudioPresets.isChipActive(promptText, chip.tag);
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: GlassPill(
                        label: chip.label,
                        selected: on,
                        accent: StudioColors.emeraldOk,
                        onTap: () => _toggleExclusive(
                          StudioPresets.shotSizeTags,
                          chip.tag,
                        ),
                      ),
                    );
                  }),
                  ...StudioPresets.cameraAngles.map((chip) {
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
                  }),
                ],
              ),
            ),
          ],

          const Divider(height: 18, color: Colors.white12),

          // Negative Prompt Header
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () =>
                      setState(() => _showNegativeSection = !_showNegativeSection),
                  child: Row(
                    children: [
                      Icon(
                        _showNegativeSection
                            ? Icons.expand_less
                            : Icons.expand_more,
                        size: 16,
                        color: const Color(0xFFE2B4C6),
                      ),
                      const SizedBox(width: 4),
                      const Text(
                        'Negative Prompt (தவிர்க்க வேண்டியவை)',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFFE2B4C6),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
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
                label: const Text('Neg Chip', style: TextStyle(fontSize: 11.5)),
              ),
            ],
          ),

          if (_showNegativeSection) ...[
            const SizedBox(height: 6),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: allNegChips.map((chip) {
                  final on = StudioPresets.isChipActive(
                    widget.negativeController.text,
                    chip.tag,
                  );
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
              onChanged: widget.onNegativeChanged,
              style: const TextStyle(color: Colors.white, fontSize: 12.5),
              decoration: glassInputDecoration(
                label: 'Negative Prompt',
                focusColor: StudioColors.roseError,
                suffixIcon: widget.negativeController.text.isNotEmpty
                    ? IconButton(
                        onPressed: () {
                          widget.negativeController.clear();
                          widget.onNegativeChanged('');
                        },
                        icon: const Icon(
                          Icons.close,
                          size: 15,
                          color: StudioColors.textMuted,
                        ),
                      )
                    : null,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../data/vesper_store.dart';
import '../models/todo_models.dart';
import '../services/notification_service.dart';
import '../services/update_service.dart';
import '../theme/vesper_theme.dart';
import '../widgets/about_update_sheet.dart';
import '../widgets/event_color_picker.dart';
import '../widgets/notification_settings_sheet.dart';
import '../widgets/vesper_checkbox.dart';
import '../widgets/vesper_menus.dart';

Future<void> showChecklistEditorSheet({
  required BuildContext context,
  required VesperStore store,
  Checklist? existing,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _ChecklistEditorSheet(store: store, existing: existing),
  );
}

class ChecklistsScreen extends StatelessWidget {
  const ChecklistsScreen({
    super.key,
    required this.store,
    this.updateService,
    this.notificationService,
  });

  final VesperStore store;
  final UpdateService? updateService;
  final NotificationService? notificationService;

  void _openChecklist(BuildContext context, Checklist checklist) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _ChecklistDetailPage(
          store: store,
          checklistId: checklist.id,
          notificationService: notificationService,
        ),
      ),
    );
  }

  Future<void> _shareChecklist(
    BuildContext context,
    Checklist checklist,
  ) async {
    final text = checklist.toShareText();
    final service = notificationService ?? NotificationService();
    final shared = await service.shareText(text, subject: checklist.name);
    if (!shared) {
      await Clipboard.setData(ClipboardData(text: text));
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          duration: Duration(milliseconds: 2200),
          content: Text('Checklist copied to clipboard.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final lists = store.checklists;

    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 16, 18),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'EVERYDAY',
                          style: VesperText.label(
                            size: 11,
                            letterSpacing: 1.8,
                            color: VesperColors.amber,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Checklists',
                          style: VesperText.serif(size: 36, height: 1.02),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Notification settings',
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      showNotificationSettingsSheet(
                        context: context,
                        store: store,
                        notificationService: notificationService,
                      );
                    },
                    icon: const Icon(
                      Icons.notifications_none_rounded,
                      size: 19,
                      color: VesperColors.textSecondary,
                    ),
                  ),
                  IconButton(
                    tooltip: 'About & Updates',
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      showAboutAndUpdatesSheet(
                        context: context,
                        service: updateService ?? UpdateService(),
                      );
                    },
                    icon: const Icon(
                      Icons.system_update_alt_rounded,
                      size: 19,
                      color: VesperColors.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 2),
                  FilledButton.tonalIcon(
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      showChecklistEditorSheet(context: context, store: store);
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: VesperColors.surfaceElevated,
                      foregroundColor: VesperColors.amberLight,
                      side: const BorderSide(color: VesperColors.hairlineStrong),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.add_rounded, size: 17),
                    label: Text(
                      'New',
                      style: VesperText.sans(
                        size: 12.5,
                        weight: FontWeight.w600,
                        color: VesperColors.amberLight,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          if (lists.isEmpty)
            SliverToBoxAdapter(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 34),
                decoration: BoxDecoration(
                  color: VesperColors.surfaceBase,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: VesperColors.hairline),
                ),
                child: Column(
                  children: [
                    const Icon(
                      Icons.checklist_rounded,
                      size: 32,
                      color: VesperColors.amberMuted,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'No checklists yet',
                      style: VesperText.serif(size: 24),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Create reusable checklists for shopping, travel packing, or college essentials.',
                      textAlign: TextAlign.center,
                      style: VesperText.sans(
                        size: 13,
                        color: VesperColors.textTertiary,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      height: 42,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          showChecklistEditorSheet(
                            context: context,
                            store: store,
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: VesperColors.amber,
                          foregroundColor: const Color(0xFF171B10),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13),
                          ),
                        ),
                        icon: const Icon(Icons.add_rounded, size: 17),
                        label: Text(
                          'Create Checklist',
                          style: VesperText.sans(
                            size: 13,
                            weight: FontWeight.w700,
                            color: const Color(0xFF171B10),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              sliver: SliverGrid.builder(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.08,
                ),
                itemCount: lists.length,
                itemBuilder: (context, index) {
                  final list = lists[index];
                  return _ChecklistCard(
                    checklist: list,
                    onTap: () => _openChecklist(context, list),
                    onTogglePin: () => store.toggleChecklistPinned(list.id),
                    onEdit: () => showChecklistEditorSheet(
                      context: context,
                      store: store,
                      existing: list,
                    ),
                    onDuplicate: () async {
                      await store.duplicateChecklist(list.id);
                    },
                    onReset: () => store.resetChecklistItems(list.id),
                    onShare: () => _shareChecklist(context, list),
                    onDelete: () async {
                      final removed = await store.deleteChecklist(list.id);
                      if (!context.mounted || removed == null) return;
                      ScaffoldMessenger.of(context).clearSnackBars();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Deleted "${removed.name}"'),
                          action: SnackBarAction(
                            label: 'Undo',
                            onPressed: () => store.restoreChecklist(removed),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),

          const SliverToBoxAdapter(child: SizedBox(height: 112)),
        ],
      ),
    );
  }
}

class _ChecklistCard extends StatelessWidget {
  const _ChecklistCard({
    required this.checklist,
    required this.onTap,
    required this.onTogglePin,
    required this.onEdit,
    required this.onDuplicate,
    required this.onReset,
    required this.onShare,
    required this.onDelete,
  });

  final Checklist checklist;
  final VoidCallback onTap;
  final VoidCallback onTogglePin;
  final VoidCallback onEdit;
  final VoidCallback onDuplicate;
  final VoidCallback onReset;
  final VoidCallback onShare;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final accent = checklist.color;
    return Material(
      color: VesperColors.surfaceElevated,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: checklist.isPinned
                  ? accent.withValues(alpha: 0.45)
                  : VesperColors.hairline,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(checklist.icon, size: 17, color: accent),
                  ),
                  const Spacer(),
                  if (checklist.isPinned)
                    Padding(
                      padding: const EdgeInsets.only(right: 2),
                      child: Icon(
                        Icons.push_pin_rounded,
                        size: 13.5,
                        color: accent,
                      ),
                    ),
                  VesperPopupMenuButton<String>(
                    tooltip: 'Checklist options',
                    icon: Icons.more_vert_rounded,
                    iconSize: 18,
                    iconColor: VesperColors.textTertiary,
                    minWidth: 212,
                    buttonSize: 30,
                    onSelected: (value) {
                      switch (value) {
                        case 'pin':
                          onTogglePin();
                        case 'edit':
                          onEdit();
                        case 'duplicate':
                          onDuplicate();
                        case 'reset':
                          onReset();
                        case 'share':
                          onShare();
                        case 'delete':
                          onDelete();
                      }
                    },
                    items: [
                      VesperPopupMenuItem(
                        value: 'pin',
                        label: checklist.isPinned ? 'Unpin' : 'Pin',
                        icon: checklist.isPinned
                            ? Icons.push_pin_rounded
                            : Icons.push_pin_outlined,
                        accentColor: checklist.isPinned ? accent : null,
                      ),
                      const VesperPopupMenuItem(
                        value: 'edit',
                        label: 'Edit',
                        icon: Icons.edit_outlined,
                      ),
                      const VesperPopupMenuItem(
                        value: 'duplicate',
                        label: 'Duplicate',
                        icon: Icons.copy_outlined,
                      ),
                      const VesperPopupMenuItem(
                        value: 'reset',
                        label: 'Reset checkboxes',
                        icon: Icons.restart_alt_rounded,
                      ),
                      const VesperPopupMenuItem(
                        value: 'share',
                        label: 'Share',
                        icon: Icons.share_outlined,
                      ),
                      const VesperPopupMenuItem(
                        value: 'delete',
                        label: 'Delete',
                        icon: Icons.delete_outline_rounded,
                        isDestructive: true,
                        dividerBefore: true,
                      ),
                    ],
                  ),
                ],
              ),
              const Spacer(),
              Text(
                checklist.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: VesperText.sans(
                  size: 15,
                  weight: FontWeight.w600,
                  color: VesperColors.textPrimary,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Text(
                    '${checklist.completedCount}/${checklist.totalCount}',
                    style: VesperText.mono(
                      size: 11,
                      color: VesperColors.textSecondary,
                    ),
                  ),
                  const Spacer(),
                  if (checklist.totalCount > 0)
                    Text(
                      '${(checklist.progress * 100).round()}%',
                      style: VesperText.mono(size: 10.5, color: accent),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: checklist.progress,
                  minHeight: 3,
                  backgroundColor: VesperColors.hairlineStrong,
                  valueColor: AlwaysStoppedAnimation<Color>(accent),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChecklistDetailPage extends StatefulWidget {
  const _ChecklistDetailPage({
    required this.store,
    required this.checklistId,
    this.notificationService,
  });

  final VesperStore store;
  final String checklistId;
  final NotificationService? notificationService;

  @override
  State<_ChecklistDetailPage> createState() => _ChecklistDetailPageState();
}

class _ChecklistDetailPageState extends State<_ChecklistDetailPage> {
  final TextEditingController _itemCtrl = TextEditingController();
  final TextEditingController _qtyCtrl = TextEditingController();
  final FocusNode _itemFocus = FocusNode();

  @override
  void dispose() {
    _itemCtrl.dispose();
    _qtyCtrl.dispose();
    _itemFocus.dispose();
    super.dispose();
  }

  Future<void> _submitItem() async {
    final text = _itemCtrl.text.trim();
    if (text.isEmpty) return;
    HapticFeedback.selectionClick();
    final qty = _qtyCtrl.text.trim();
    _itemCtrl.clear();
    _qtyCtrl.clear();
    await widget.store.addChecklistItem(
      checklistId: widget.checklistId,
      title: text,
      quantity: qty.isEmpty ? null : qty,
    );
    if (mounted) _itemFocus.requestFocus();
  }

  Future<void> _share(Checklist list) async {
    final text = list.toShareText();
    final service = widget.notificationService ?? NotificationService();
    final shared = await service.shareText(text, subject: list.name);
    if (!shared) {
      await Clipboard.setData(ClipboardData(text: text));
      if (!mounted) return;
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          duration: Duration(milliseconds: 2200),
          content: Text('Checklist copied to clipboard.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final list = widget.store.checklistById(widget.checklistId);
        if (list == null) {
          return Scaffold(
            backgroundColor: VesperColors.oled,
            appBar: AppBar(backgroundColor: VesperColors.oled),
            body: const Center(child: Text('Checklist removed.')),
          );
        }

        final accent = list.color;
        final items = list.sortedItems;

        return Scaffold(
          backgroundColor: VesperColors.oled,
          appBar: AppBar(
            backgroundColor: VesperColors.oled,
            elevation: 0,
            title: Text(
              list.name,
              style: VesperText.sans(
                size: 17,
                weight: FontWeight.w600,
                color: VesperColors.textPrimary,
              ),
            ),
            actions: [
              IconButton(
                tooltip: list.isPinned ? 'Unpin' : 'Pin',
                onPressed: () {
                  HapticFeedback.selectionClick();
                  widget.store.toggleChecklistPinned(list.id);
                },
                icon: Icon(
                  list.isPinned
                      ? Icons.push_pin_rounded
                      : Icons.push_pin_outlined,
                  size: 19,
                  color: list.isPinned ? accent : VesperColors.textSecondary,
                ),
              ),
              IconButton(
                tooltip: 'Reset checkboxes',
                onPressed: () {
                  HapticFeedback.lightImpact();
                  widget.store.resetChecklistItems(list.id);
                },
                icon: const Icon(
                  Icons.restart_alt_rounded,
                  size: 20,
                  color: VesperColors.textSecondary,
                ),
              ),
              IconButton(
                tooltip: 'Share checklist',
                onPressed: () => _share(list),
                icon: const Icon(
                  Icons.share_outlined,
                  size: 19,
                  color: VesperColors.textSecondary,
                ),
              ),
              IconButton(
                tooltip: 'Edit checklist',
                onPressed: () => showChecklistEditorSheet(
                  context: context,
                  store: widget.store,
                  existing: list,
                ),
                icon: const Icon(
                  Icons.edit_outlined,
                  size: 19,
                  color: VesperColors.textSecondary,
                ),
              ),
            ],
          ),
          body: Column(
            children: [
              // Progress strip
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Text(
                          '${list.completedCount}/${list.totalCount} items',
                          style: VesperText.mono(
                            size: 11.5,
                            color: VesperColors.textSecondary,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '${(list.progress * 100).round()}%',
                          style: VesperText.mono(
                            size: 11.5,
                            weight: FontWeight.w600,
                            color: accent,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: list.progress,
                        minHeight: 3.5,
                        backgroundColor: VesperColors.hairlineStrong,
                        valueColor: AlwaysStoppedAnimation<Color>(accent),
                      ),
                    ),
                  ],
                ),
              ),

              // Quick-add input row (Enter key adds multiple items rapidly)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Row(
                  children: [
                    Expanded(
                      flex: 7,
                      child: TextField(
                        controller: _itemCtrl,
                        focusNode: _itemFocus,
                        textInputAction: TextInputAction.done,
                        textCapitalization: TextCapitalization.sentences,
                        onSubmitted: (_) => _submitItem(),
                        style: VesperText.sans(
                          size: 14,
                          color: VesperColors.textPrimary,
                        ),
                        decoration: const InputDecoration(
                          hintText: 'Add item (Enter to add)…',
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 68,
                      child: TextField(
                        controller: _qtyCtrl,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _submitItem(),
                        style: VesperText.mono(
                          size: 12.5,
                          color: VesperColors.textPrimary,
                        ),
                        decoration: const InputDecoration(
                          hintText: 'Qty',
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 14,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Material(
                      color: VesperColors.amber,
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        onTap: _submitItem,
                        borderRadius: BorderRadius.circular(14),
                        child: const SizedBox(
                          width: 46,
                          height: 46,
                          child: Icon(
                            Icons.add_rounded,
                            color: Color(0xFF171B10),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const Divider(color: VesperColors.divider, height: 1),

              // Reorderable items list (completed auto-sort to bottom)
              Expanded(
                child: items.isEmpty
                    ? Center(
                        child: Text(
                          'Add your first item above.',
                          style: VesperText.sans(
                            size: 13.5,
                            color: VesperColors.textTertiary,
                          ),
                        ),
                      )
                    : ReorderableListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 96),
                        itemCount: items.length,
                        onReorderItem: (oldIndex, newIndex) {
                          HapticFeedback.selectionClick();
                          final adjusted =
                              newIndex >= oldIndex ? newIndex + 1 : newIndex;
                          widget.store.reorderChecklistItems(
                            list.id,
                            oldIndex,
                            adjusted,
                          );
                        },
                        itemBuilder: (context, index) {
                          final item = items[index];
                          return Dismissible(
                            key: ValueKey(item.id),
                            direction: DismissDirection.endToStart,
                            background: Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.only(right: 18),
                              alignment: Alignment.centerRight,
                              decoration: BoxDecoration(
                                color: VesperColors.terracottaSoft,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Icon(
                                Icons.delete_outline_rounded,
                                color: VesperColors.terracotta,
                              ),
                            ),
                            onDismissed: (_) => widget.store
                                .deleteChecklistItem(list.id, item.id),
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: item.isCompleted
                                    ? VesperColors.surfaceBase
                                    : VesperColors.surfaceElevated,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: VesperColors.hairline,
                                ),
                              ),
                              child: Row(
                                children: [
                                  VesperCheckbox(
                                    checked: item.isCompleted,
                                    size: 21,
                                    ringColor: accent,
                                    onChanged: () => widget.store
                                        .toggleChecklistItem(list.id, item.id),
                                  ),
                                  Expanded(
                                    child: Text(
                                      item.title,
                                      style: VesperText.sans(
                                        size: 14,
                                        weight: FontWeight.w500,
                                        color: item.isCompleted
                                            ? VesperColors.textTertiary
                                            : VesperColors.textPrimary,
                                        decoration: item.isCompleted
                                            ? TextDecoration.lineThrough
                                            : null,
                                        decorationColor:
                                            VesperColors.textTertiary,
                                      ),
                                    ),
                                  ),
                                  if (item.hasQuantity)
                                    Container(
                                      margin: const EdgeInsets.only(right: 8),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: accent.withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        item.quantity!,
                                        style: VesperText.mono(
                                          size: 11,
                                          color: item.isCompleted
                                              ? VesperColors.textTertiary
                                              : accent,
                                        ),
                                      ),
                                    ),
                                  ReorderableDragStartListener(
                                    index: index,
                                    child: const Padding(
                                      padding: EdgeInsets.all(6),
                                      child: Icon(
                                        Icons.drag_indicator_rounded,
                                        size: 18,
                                        color: VesperColors.textTertiary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ChecklistEditorSheet extends StatefulWidget {
  const _ChecklistEditorSheet({required this.store, this.existing});

  final VesperStore store;
  final Checklist? existing;

  @override
  State<_ChecklistEditorSheet> createState() => _ChecklistEditorSheetState();
}

class _ChecklistEditorSheetState extends State<_ChecklistEditorSheet> {
  late final TextEditingController _nameCtrl;
  late String _iconKey;
  late String _colorHex;
  late bool _isPinned;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final c = widget.existing;
    _nameCtrl = TextEditingController(text: c?.name ?? '');
    _iconKey = c?.iconKey ?? 'shopping';
    _colorHex = c?.colorHex ?? VesperColors.colorToHex(VesperColors.amber);
    _isPinned = c?.isPinned ?? false;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      HapticFeedback.vibrate();
      return;
    }
    HapticFeedback.mediumImpact();
    if (_isEditing) {
      await widget.store.updateChecklist(
        widget.existing!.copyWith(
          name: name,
          iconKey: _iconKey,
          colorHex: _colorHex,
          isPinned: _isPinned,
        ),
      );
    } else {
      await widget.store.addChecklist(
        name: name,
        iconKey: _iconKey,
        colorHex: _colorHex,
        isPinned: _isPinned,
      );
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Container(
      margin: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 48),
      decoration: const BoxDecoration(
        color: VesperColors.surfaceBase,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(
          top: BorderSide(color: VesperColors.hairlineStrong),
          left: BorderSide(color: VesperColors.hairline),
          right: BorderSide(color: VesperColors.hairline),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 26),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: VesperColors.hairlineStrong,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                _isEditing ? 'EDIT CHECKLIST' : 'NEW CHECKLIST',
                style: VesperText.label(
                  size: 11,
                  letterSpacing: 1.5,
                  color: VesperColors.amber,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _nameCtrl,
                autofocus: !_isEditing,
                textCapitalization: TextCapitalization.sentences,
                style: VesperText.sans(
                  size: 18,
                  weight: FontWeight.w600,
                  color: VesperColors.textPrimary,
                ),
                decoration: const InputDecoration(
                  hintText: 'Shopping, Travel packing, Essentials…',
                ),
              ),
              const SizedBox(height: 18),
              Text('COLOUR', style: VesperText.label(size: 10.5)),
              const SizedBox(height: 10),
              EventColorPicker(
                selectedColorHex: _colorHex,
                onChanged: (hex) {
                  if (hex != null) setState(() => _colorHex = hex);
                },
              ),
              const SizedBox(height: 18),
              Text('ICON', style: VesperText.label(size: 10.5)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: VesperIcons.byKey.entries.map((entry) {
                  final selected = _iconKey == entry.key;
                  final color = VesperColors.hexToColor(_colorHex);
                  return GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _iconKey = entry.key);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: selected
                            ? color.withValues(alpha: 0.2)
                            : VesperColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: selected
                              ? color.withValues(alpha: 0.65)
                              : VesperColors.hairline,
                        ),
                      ),
                      child: Icon(
                        entry.value,
                        size: 18,
                        color: selected ? color : VesperColors.textSecondary,
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  const Icon(
                    Icons.push_pin_outlined,
                    size: 18,
                    color: VesperColors.textSecondary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Pin checklist to top',
                      style: VesperText.sans(
                        size: 13.5,
                        color: VesperColors.textPrimary,
                      ),
                    ),
                  ),
                  Switch(
                    value: _isPinned,
                    activeThumbColor: VesperColors.oled,
                    activeTrackColor: VesperColors.amber,
                    inactiveTrackColor: VesperColors.surfaceRaised,
                    onChanged: (v) => setState(() => _isPinned = v),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: VesperColors.amber,
                    foregroundColor: const Color(0xFF171B10),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                  ),
                  child: Text(
                    _isEditing ? 'Save Checklist' : 'Create Checklist',
                    style: VesperText.sans(
                      size: 14.5,
                      weight: FontWeight.w700,
                      color: const Color(0xFF171B10),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

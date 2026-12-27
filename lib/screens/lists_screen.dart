import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../data/vesper_store.dart';
import '../models/todo_models.dart';
import '../theme/vesper_theme.dart';
import '../widgets/task_card.dart';
import '../widgets/task_editor_sheet.dart';
import '../services/notification_service.dart';
import '../services/update_service.dart';
import '../widgets/about_update_sheet.dart';
import '../widgets/notification_settings_sheet.dart';

class ListsScreen extends StatelessWidget {
  const ListsScreen({
    super.key,
    required this.store,
    required this.onStartFocus,
    this.updateService,
    this.notificationService,
  });

  final VesperStore store;
  final ValueChanged<TodoTask> onStartFocus;
  final UpdateService? updateService;
  final NotificationService? notificationService;

  void _openSmartView(
    BuildContext context, {
    required String title,
    required String subtitle,
    required Color accent,
    required List<TodoTask> Function() loader,
    String? defaultCategoryId,
    bool showClearCompleted = false,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _CollectionDetailPage(
          store: store,
          title: title,
          subtitle: subtitle,
          accent: accent,
          loader: loader,
          defaultCategoryId: defaultCategoryId,
          showClearCompleted: showClearCompleted,
          onStartFocus: onStartFocus,
        ),
      ),
    );
  }

  Future<void> _showCategoryEditor(
    BuildContext context, {
    TaskCategory? existing,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _CategoryEditorSheet(store: store, existing: existing),
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeCount = store.activeCount;
    final highCount = store.highPriorityActiveCount;
    final completedCount = store.completedCount;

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
                          'ORGANIZE',
                          style: VesperText.label(
                            size: 11,
                            letterSpacing: 1.8,
                            color: VesperColors.amber,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Lists',
                          style: VesperText.serif(size: 38, height: 1.02),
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
                  const SizedBox(width: 4),
                  FilledButton.tonalIcon(
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      _showCategoryEditor(context);
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: VesperColors.surfaceElevated,
                      foregroundColor: VesperColors.amberLight,
                      side: const BorderSide(color: VesperColors.hairlineStrong),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 13, vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.add_rounded, size: 17),
                    label: Text(
                      'New list',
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

          // Smart Views Strip
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Expanded(
                    child: _SmartTile(
                      label: 'All Active',
                      count: activeCount,
                      icon: Icons.layers_outlined,
                      accent: VesperColors.amber,
                      onTap: () => _openSmartView(
                        context,
                        title: 'All Active',
                        subtitle: 'Everything on your horizon',
                        accent: VesperColors.amber,
                        loader: () => store.queryTasks(
                          isCompleted: false,
                          sort: TaskSort.dueDate,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _SmartTile(
                      label: 'High',
                      count: highCount,
                      icon: Icons.flag_outlined,
                      accent: VesperColors.terracotta,
                      onTap: () => _openSmartView(
                        context,
                        title: 'High Priority',
                        subtitle: 'Focus on what moves the needle',
                        accent: VesperColors.terracotta,
                        loader: () => store.queryTasks(
                          isCompleted: false,
                          priority: TaskPriority.high,
                          sort: TaskSort.dueDate,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _SmartTile(
                      label: 'Done',
                      count: completedCount,
                      icon: Icons.check_circle_outline_rounded,
                      accent: VesperColors.sage,
                      onTap: () => _openSmartView(
                        context,
                        title: 'Completed',
                        subtitle: 'Finished tasks archive',
                        accent: VesperColors.sage,
                        showClearCompleted: true,
                        loader: () => store.queryTasks(
                          isCompleted: true,
                          sort: TaskSort.createdAt,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 26, 20, 12),
              child: Text(
                'MY LISTS',
                style: VesperText.label(
                  size: 11,
                  letterSpacing: 1.5,
                  color: VesperColors.textSecondary,
                ),
              ),
            ),
          ),

          // Category Grid or Empty State
          if (store.categories.isEmpty)
            SliverToBoxAdapter(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 30),
                decoration: BoxDecoration(
                  color: VesperColors.surfaceBase,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: VesperColors.hairline),
                ),
                child: Column(
                  children: [
                    const Icon(
                      Icons.grid_view_outlined,
                      size: 28,
                      color: VesperColors.amberMuted,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'No lists yet',
                      style: VesperText.serif(size: 24),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Tap New list above to organize tasks by project or area.',
                      textAlign: TextAlign.center,
                      style: VesperText.sans(
                        size: 13,
                        color: VesperColors.textTertiary,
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
                  childAspectRatio: 1.24,
                ),
                itemCount: store.categories.length,
                itemBuilder: (context, index) {
                  final cat = store.categories[index];
                  final active = store.activeCountForCategory(cat.id);
                  final total = store.totalCountForCategory(cat.id);
                  final done = store.completedCountForCategory(cat.id);
                  final ratio = total == 0 ? 0.0 : done / total;
                  return _CategoryCard(
                    category: cat,
                    activeCount: active,
                    totalCount: total,
                    progress: ratio,
                    onTap: () => _openSmartView(
                      context,
                      title: cat.name,
                      subtitle: '$active active · $done done',
                      accent: cat.color,
                      defaultCategoryId: cat.id,
                      loader: () => store.queryTasks(
                        categoryId: cat.id,
                        sort: TaskSort.manual,
                      ),
                    ),
                    onLongPress: () =>
                        _showCategoryEditor(context, existing: cat),
                  );
                },
              ),
            ),

          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 16, 22, 112),
              child: Text(
                store.categories.isEmpty
                    ? ''
                    : 'Long-press any list or open it to edit or delete.',
                style: VesperText.sans(
                  size: 12,
                  color: VesperColors.textDisabled,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SmartTile extends StatelessWidget {
  const _SmartTile({
    required this.label,
    required this.count,
    required this.icon,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final int count;
  final IconData icon;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: VesperColors.surfaceElevated,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.fromLTRB(13, 14, 13, 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: VesperColors.hairline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 17, color: accent),
                  const Spacer(),
                  Text(
                    '$count',
                    style: VesperText.mono(
                      size: 18,
                      weight: FontWeight.w500,
                      color: VesperColors.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: VesperText.sans(
                  size: 12.5,
                  weight: FontWeight.w500,
                  color: VesperColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({
    required this.category,
    required this.activeCount,
    required this.totalCount,
    required this.progress,
    required this.onTap,
    required this.onLongPress,
  });

  final TaskCategory category;
  final int activeCount;
  final int totalCount;
  final double progress;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: VesperColors.surfaceElevated,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        onLongPress: () {
          HapticFeedback.mediumImpact();
          onLongPress();
        },
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: VesperColors.hairline),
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
                      color: category.color.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(category.icon, size: 17, color: category.color),
                  ),
                  const Spacer(),
                  Text(
                    '$activeCount',
                    style: VesperText.mono(
                      size: 20,
                      weight: FontWeight.w500,
                      color: VesperColors.textPrimary,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Text(
                category.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: VesperText.sans(
                  size: 15,
                  weight: FontWeight.w600,
                  color: VesperColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 3,
                  backgroundColor: VesperColors.hairlineStrong,
                  valueColor: AlwaysStoppedAnimation<Color>(category.color),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CollectionDetailPage extends StatelessWidget {
  const _CollectionDetailPage({
    required this.store,
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.loader,
    required this.onStartFocus,
    this.defaultCategoryId,
    this.showClearCompleted = false,
  });

  final VesperStore store;
  final String title;
  final String subtitle;
  final Color accent;
  final List<TodoTask> Function() loader;
  final ValueChanged<TodoTask> onStartFocus;
  final String? defaultCategoryId;
  final bool showClearCompleted;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final items = loader();
        return Scaffold(
          backgroundColor: VesperColors.oled,
          appBar: AppBar(
            leading: IconButton(
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(
                Icons.arrow_back_ios_new_rounded,
                size: 18,
                color: VesperColors.textSecondary,
              ),
            ),
            actions: [
              if (defaultCategoryId != null) ...[
                IconButton(
                  tooltip: 'Edit list',
                  onPressed: () {
                    final cat = store.categories.firstWhere(
                      (c) => c.id == defaultCategoryId,
                      orElse: () => store.categoryById(defaultCategoryId!),
                    );
                    showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      backgroundColor: Colors.transparent,
                      builder: (_) => _CategoryEditorSheet(
                        store: store,
                        existing: cat,
                        onDeleted: () {
                          if (context.mounted) Navigator.of(context).pop();
                        },
                      ),
                    );
                  },
                  icon: const Icon(
                    Icons.edit_outlined,
                    size: 19,
                    color: VesperColors.textSecondary,
                  ),
                ),
                IconButton(
                  tooltip: 'Delete list',
                  onPressed: () async {
                    final cat = store.categories.firstWhere(
                      (c) => c.id == defaultCategoryId,
                      orElse: () => store.categoryById(defaultCategoryId!),
                    );
                    final confirmed =
                        await _confirmDeleteCategory(context, cat);
                    if (!confirmed) return;
                    await store.deleteCategory(cat.id);
                    if (context.mounted) Navigator.of(context).pop();
                  },
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    size: 20,
                    color: VesperColors.terracotta,
                  ),
                ),
              ],
              if (showClearCompleted && items.isNotEmpty)
                TextButton(
                  onPressed: () async {
                    HapticFeedback.mediumImpact();
                    await store.clearCompletedTasks();
                  },
                  child: Text(
                    'Clear all',
                    style: VesperText.sans(
                      size: 13,
                      weight: FontWeight.w600,
                      color: VesperColors.terracotta,
                    ),
                  ),
                ),
            ],
          ),
          floatingActionButton: showClearCompleted
              ? null
              : FloatingActionButton(
                  onPressed: () => showTaskEditorSheet(
                    context: context,
                    store: store,
                    initialCategoryId: defaultCategoryId,
                    onStartFocus: (task) {
                      Navigator.of(context).pop();
                      onStartFocus(task);
                    },
                  ),
                  backgroundColor: VesperColors.amber,
                  foregroundColor: VesperColors.oled,
                  elevation: 0,
                  shape: const CircleBorder(),
                  child: const Icon(Icons.add_rounded, size: 26),
                ),
          body: CustomScrollView(
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: accent,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            subtitle.toUpperCase(),
                            style: VesperText.label(
                              size: 10.5,
                              letterSpacing: 1.4,
                              color: VesperColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        title,
                        style: VesperText.serif(size: 38, height: 1.05),
                      ),
                    ],
                  ),
                ),
              ),
              if (items.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 30),
                    child: Text(
                      'No tasks here yet.',
                      style: VesperText.sans(
                        size: 14,
                        color: VesperColors.textTertiary,
                      ),
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
                  sliver: SliverList.builder(
                    itemCount: items.length,
                    itemBuilder: (context, idx) {
                      final task = items[idx];
                      return TaskCard(
                        task: task,
                        category: store.categoryById(task.categoryId),
                        showCategory: defaultCategoryId == null,
                        onToggle: () => store.toggleTaskCompleted(task.id),
                        onDelete: () async {
                          final removed = await store.deleteTask(task.id);
                          if (!context.mounted || removed == null) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Deleted "${removed.title}"'),
                              action: SnackBarAction(
                                label: 'Undo',
                                onPressed: () => store.restoreTask(removed),
                              ),
                            ),
                          );
                        },
                        onToggleSubtask: (subId) =>
                            store.toggleSubtask(task.id, subId),
                        onStartFocus: () {
                          Navigator.of(context).pop();
                          onStartFocus(task);
                        },
                        onTap: () => showTaskEditorSheet(
                          context: context,
                          store: store,
                          existingTask: task,
                          onStartFocus: (t) {
                            Navigator.of(context).pop();
                            onStartFocus(t);
                          },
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

Future<bool> _confirmDeleteCategory(
  BuildContext context,
  TaskCategory category,
) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: VesperColors.surfaceElevated,
      title: Text(
        'Delete "${category.name}"?',
        style: VesperText.sans(
          size: 17,
          weight: FontWeight.w600,
          color: VesperColors.textPrimary,
        ),
      ),
      content: Text(
        'Tasks, timeline events, and habits in this list will be kept and reassigned safely.',
        style: VesperText.sans(
          size: 13.5,
          color: VesperColors.textSecondary,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(
            'Cancel',
            style: VesperText.sans(
              size: 13.5,
              weight: FontWeight.w500,
              color: VesperColors.textSecondary,
            ),
          ),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(
            'Delete',
            style: VesperText.sans(
              size: 13.5,
              weight: FontWeight.w700,
              color: VesperColors.terracotta,
            ),
          ),
        ),
      ],
    ),
  );
  return result == true;
}

class _CategoryEditorSheet extends StatefulWidget {
  const _CategoryEditorSheet({
    required this.store,
    this.existing,
    this.onDeleted,
  });

  final VesperStore store;
  final TaskCategory? existing;
  final VoidCallback? onDeleted;

  @override
  State<_CategoryEditorSheet> createState() => _CategoryEditorSheetState();
}

class _CategoryEditorSheetState extends State<_CategoryEditorSheet> {
  late final TextEditingController _nameCtrl;
  late String _selectedHex;
  late String _selectedIcon;
  String? _errorText;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.existing?.name ?? '');
    _selectedHex = widget.existing?.colorHex ??
        VesperColors.colorToHex(VesperColors.amber);
    _selectedIcon = widget.existing?.iconKey ?? 'sparkles';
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
      setState(() => _errorText = 'Please enter a list name');
      return;
    }
    HapticFeedback.mediumImpact();
    if (_isEditing) {
      await widget.store.updateCategory(
        widget.existing!.copyWith(
          name: name,
          colorHex: _selectedHex,
          iconKey: _selectedIcon,
        ),
      );
    } else {
      await widget.store.addCategory(
        name: name,
        colorHex: _selectedHex,
        iconKey: _selectedIcon,
      );
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    if (!_isEditing) return;
    final confirmed = await _confirmDeleteCategory(context, widget.existing!);
    if (!confirmed || !mounted) return;
    HapticFeedback.heavyImpact();
    await widget.store.deleteCategory(widget.existing!.id);
    if (!mounted) return;
    Navigator.of(context).pop();
    widget.onDeleted?.call();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Container(
      margin: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 32),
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
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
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
              Row(
                children: [
                  Text(
                    _isEditing ? 'EDIT LIST' : 'NEW LIST',
                    style: VesperText.label(
                      size: 11,
                      letterSpacing: 1.5,
                      color: VesperColors.amber,
                    ),
                  ),
                  const Spacer(),
                  if (_isEditing)
                    IconButton(
                      tooltip: 'Delete list',
                      onPressed: _delete,
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        color: VesperColors.terracotta,
                        size: 20,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _nameCtrl,
                autofocus: !_isEditing,
                textCapitalization: TextCapitalization.words,
                onChanged: (_) {
                  if (_errorText != null) setState(() => _errorText = null);
                },
                onSubmitted: (_) => _save(),
                style: VesperText.sans(
                  size: 17,
                  weight: FontWeight.w600,
                ),
                decoration: InputDecoration(
                  hintText: 'List name',
                  errorText: _errorText,
                ),
              ),
              const SizedBox(height: 18),
              Text('TONE', style: VesperText.label(size: 10.5)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: VesperColors.categoryPalette.map((c) {
                  final hex = VesperColors.colorToHex(c);
                  final selected = _selectedHex == hex;
                  return GestureDetector(
                    onTap: () => setState(() => _selectedHex = hex),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: c,
                        border: selected
                            ? Border.all(
                                color: VesperColors.textPrimary,
                                width: 2.5,
                              )
                            : null,
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 18),
              Text('ICON', style: VesperText.label(size: 10.5)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: VesperIcons.byKey.entries.map((e) {
                  final selected = _selectedIcon == e.key;
                  final color = VesperColors.hexToColor(_selectedHex);
                  return GestureDetector(
                    onTap: () => setState(() => _selectedIcon = e.key),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: selected
                            ? color.withValues(alpha: 0.18)
                            : VesperColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: selected
                              ? color.withValues(alpha: 0.55)
                              : VesperColors.hairline,
                        ),
                      ),
                      child: Icon(
                        e.value,
                        size: 19,
                        color: selected ? color : VesperColors.textSecondary,
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 22),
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
                    _isEditing ? 'Save List' : 'Create List',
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

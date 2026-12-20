import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/app_exception.dart';
import '../../domain/entities.dart';
import '../../shared/category_icons.dart';
import '../../shared/widgets.dart';

class CategoryAdminScreen extends ConsumerWidget {
  const CategoryAdminScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(categoriesProvider(true));
    return Scaffold(
      appBar: AppBar(title: const Text('فئات الصرف')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.navy,
        foregroundColor: Colors.white,
        onPressed: () => _showEditor(context, ref, null),
        icon: const Icon(Icons.add_rounded),
        label: const Text('فئة جديدة'),
      ),
      body: categories.when(
        loading: () => const LoadingBlock(),
        error: (e, _) => ErrorState(error: e),
        data: (list) => ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
          itemCount: list.length,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (context, i) {
            final c = list[i];
            return Card(
              child: ListTile(
                onTap: () => _showEditor(context, ref, c),
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: c.isActive
                        ? AppColors.goldSoft
                        : const Color(0xFFEDEEF2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    CategoryIcons.iconFor(c.iconKey),
                    color: c.isActive ? AppColors.navy : AppColors.muted,
                  ),
                ),
                title: Text(
                  c.name,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: c.isActive ? AppColors.navy : AppColors.muted,
                  ),
                ),
                subtitle: Text(
                  c.isActive ? 'فعالة' : 'معطلة (السجل التاريخي محفوظ)',
                ),
                trailing: Switch(
                  value: c.isActive,
                  onChanged: (v) async {
                    await ref
                        .read(categoryRepositoryProvider)
                        .setActive(id: c.id, active: v);
                    ref.read(dataVersionProvider.notifier).bump();
                  },
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _showEditor(
    BuildContext context,
    WidgetRef ref,
    ExpenseCategory? existing,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _CategoryEditor(existing: existing),
    );
  }
}

class _CategoryEditor extends ConsumerStatefulWidget {
  const _CategoryEditor({this.existing});
  final ExpenseCategory? existing;

  @override
  ConsumerState<_CategoryEditor> createState() => _CategoryEditorState();
}

class _CategoryEditorState extends ConsumerState<_CategoryEditor> {
  late final TextEditingController _name = TextEditingController(
    text: widget.existing?.name ?? '',
  );
  late String _icon = widget.existing?.iconKey ?? 'other';
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final repo = ref.read(categoryRepositoryProvider);
    try {
      if (widget.existing == null) {
        await repo.create(name: _name.text, iconKey: _icon);
      } else {
        await repo.rename(id: widget.existing!.id, name: _name.text);
        await repo.setIcon(id: widget.existing!.id, iconKey: _icon);
      }
      ref.read(dataVersionProvider.notifier).bump();
      if (mounted) Navigator.of(context).pop();
    } on AppException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.existing == null ? 'فئة جديدة' : 'تعديل الفئة',
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.navy,
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _name,
            decoration: const InputDecoration(labelText: 'اسم الفئة'),
          ),
          const SizedBox(height: 16),
          const Text('الأيقونة', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: CategoryIcons.options.entries.map((entry) {
              final selected = entry.key == _icon;
              return ChoiceChip(
                avatar: Icon(
                  entry.value.$1,
                  size: 18,
                  color: selected ? Colors.white : AppColors.navy,
                ),
                label: Text(entry.value.$2),
                selected: selected,
                selectedColor: AppColors.navy,
                labelStyle: TextStyle(
                  color: selected ? Colors.white : AppColors.navy,
                ),
                onSelected: (_) => setState(() => _icon = entry.key),
              );
            }).toList(),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }
}

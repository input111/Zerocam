import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../models/app_template.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/template_preview.dart';
import '../widgets/watermark_overlay.dart';

const List<String> _categories = ['全部', '官方', '工程', '考勤', '巡检', '验收', '生活'];

class TemplatesScreen extends StatefulWidget {
  const TemplatesScreen({super.key});

  @override
  State<TemplatesScreen> createState() => _TemplatesScreenState();
}

class _TemplatesScreenState extends State<TemplatesScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _category = 'all';
  List<TemplateDefinition> _visible = [];
  bool _loading = true;
  int _loadToken = 0;

  @override
  void initState() {
    super.initState();
    // 先让这一帧把分类栏和加载动画画出来，再在后台筛选/渲染选中的分类。
    _scheduleLoad();
  }

  @override
  void dispose() {
    _loadToken++;
    _searchController.dispose();
    super.dispose();
  }

  void _openEditor(String templateId) {
    Navigator.of(context).pushNamed('/editor', arguments: templateId);
  }

  List<TemplateDefinition> _filterTemplates() {
    final query = _searchController.text.trim().toLowerCase();
    return kTemplates.where((template) {
      final categoryOk =
          _category == 'all' || template.categories.contains(_category);
      final haystack =
          '${template.search} ${template.name} ${template.metaLabel} · ${fieldCount(template.defaultFields)} 个字段'
              .toLowerCase();
      return categoryOk && (query.isEmpty || haystack.contains(query));
    }).toList();
  }

  void _scheduleLoad() {
    final token = ++_loadToken;
    final templates = _filterTemplates();
    Future<void>.delayed(const Duration(milliseconds: 260), () {
      if (!mounted || token != _loadToken) return;
      setState(() {
        _visible = templates;
        _loading = false;
      });
    });
  }

  void _selectCategory(String value) {
    if (_category == value) return;
    setState(() {
      _category = value;
      _loading = true;
      _visible = [];
    });
    _scheduleLoad();
  }

  void _onSearchChanged() {
    _loadToken++;
    setState(() {
      _loading = false;
      _visible = _filterTemplates();
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final heading = _category == 'all' ? '全部模板' : '$_category模板';

    return AppScaffold(
      child: Column(
        children: [
          AppPageTitle(
            title: '水印模板',
            subtitle: '${kTemplates.length} 套纯文字模板 · 全部免费使用',
            trailing: _CustomLink(
              onTap: () => _openEditor('engineering'),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: AppSearchField(
              controller: _searchController,
              hintText: '搜索场景或字段',
              onChanged: (_) => _onSearchChanged(),
            ),
          ),
          const SizedBox(height: 8),
          _CategoryBar(
            selected: _category,
            onSelected: _selectCategory,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        heading,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          letterSpacing: 0.1,
                        ),
                      ),
                      Text(
                        _loading ? '加载中…' : '${_visible.length} 套',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: _loading
                      ? const _TemplatesLoading()
                      : _visible.isEmpty
                          ? const Center(
                              child: Text(
                                '没有匹配的模板，换个关键词试试。',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: AppColors.muted,
                                ),
                              ),
                            )
                          : ListView.separated(
                              padding:
                                  const EdgeInsets.fromLTRB(20, 0, 20, 28),
                              itemCount: (_visible.length + 1) ~/ 2,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 22),
                              itemBuilder: (context, rowIndex) {
                                final first = _visible[rowIndex * 2];
                                final secondIndex = rowIndex * 2 + 1;
                                final second = secondIndex < _visible.length
                                    ? _visible[secondIndex]
                                    : null;
                                return Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: _TemplateCard(
                                        template: first,
                                        current: controller.active.templateId ==
                                            first.id,
                                        onTap: () => _openEditor(first.id),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: second == null
                                          ? const SizedBox.shrink()
                                          : _TemplateCard(
                                              template: second,
                                              current: controller.active
                                                      .templateId ==
                                                  second.id,
                                              onTap: () =>
                                                  _openEditor(second.id),
                                            ),
                                    ),
                                  ],
                                );
                              },
                            ),
                ),
              ],
            ),
          ),
          const AppTabBar(activeIndex: 1),
        ],
      ),
    );
  }
}

class _TemplatesLoading extends StatelessWidget {
  const _TemplatesLoading();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: AppColors.accent,
            ),
          ),
          SizedBox(height: 12),
          Text(
            '正在加载模板…',
            style: TextStyle(fontSize: 12, color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}

class _CustomLink extends StatelessWidget {
  const _CustomLink({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '自定义水印',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: 44,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: const [
                Icon(Icons.add, size: 16, color: AppColors.accent),
                SizedBox(width: 2),
                Text(
                  '自定义',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.accent,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CategoryBar extends StatelessWidget {
  const _CategoryBar({required this.selected, required this.onSelected});

  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          children: [
            for (final label in _categories) ...[
              _CategoryButton(
                label: label,
                active: selected == (label == '全部' ? 'all' : label),
                onTap: () => onSelected(label == '全部' ? 'all' : label),
              ),
              if (label != _categories.last) const SizedBox(width: 14),
            ],
          ],
        ),
      ),
    );
  }
}

class _CategoryButton extends StatelessWidget {
  const _CategoryButton({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: active,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: 44,
          constraints: const BoxConstraints(minWidth: 44),
          padding: const EdgeInsets.symmetric(horizontal: 4),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: active ? AppColors.accent : Colors.transparent,
                width: 2,
              ),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              color: active ? AppColors.accent : AppColors.muted,
              fontWeight: active ? FontWeight.w500 : FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }
}

class _TemplateCard extends StatelessWidget {
  const _TemplateCard({
    required this.template,
    required this.current,
    required this.onTap,
  });

  final TemplateDefinition template;
  final bool current;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '编辑模板 ${template.name}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadii.md),
                border: Border.all(
                  color: current ? AppColors.accent : AppColors.line,
                  width: current ? 1.5 : 0.6,
                ),
                boxShadow: AppShadows.photo,
              ),
              clipBehavior: Clip.antiAlias,
              child: AspectRatio(
                aspectRatio: 1 / 1.1,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset(
                      template.photoAsset,
                      fit: BoxFit.cover,
                      cacheWidth: 640,
                      errorBuilder: (_, _, _) =>
                          const ColoredBox(color: AppColors.photoBackdrop),
                    ),
                    const PhotoScrim(),
                    TemplatePreview(templateId: template.id),
                    if (current)
                      Positioned(
                        top: 10,
                        right: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0x6B18181B),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: const Color(0x57FFFFFF)),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.check,
                                size: 11,
                                color: Color(0xFFBFDBFE),
                              ),
                              SizedBox(width: 4),
                              Text(
                                '使用中',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFFBFDBFE),
                                  height: 1.2,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 9),
            Text(
              template.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.1,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${template.metaLabel} · ${fieldCount(template.defaultFields)} 个字段',
              style: const TextStyle(fontSize: 12, color: AppColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}

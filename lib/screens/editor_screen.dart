import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../models/app_template.dart';
import '../models/watermark_data.dart';
import '../services/haptic_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_toast.dart';
import '../widgets/common.dart';
import '../widgets/text_edit_sheet.dart';
import '../widgets/watermark_overlay.dart';

class EditorScreen extends StatefulWidget {
  const EditorScreen({super.key, required this.templateId});

  final String templateId;

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  late final TemplateDefinition _template;
  late final TextEditingController _nameController;
  late Map<FieldKey, bool> _fields;
  late String _project;
  late String _remark;
  late String _weather;
  bool _saving = false;
  String? _nameError;

  @override
  void initState() {
    super.initState();
    final controller = AppScope.read(context);
    _template = templateById(widget.templateId);
    final isActive = controller.active.templateId == _template.id;
    _nameController = TextEditingController(
      text: isActive ? controller.active.name : _template.name,
    );
    _fields = isActive
        ? Map<FieldKey, bool>.from(controller.active.fields)
        : Map<FieldKey, bool>.from(_template.defaultFields);
    final content = controller.contentFor(_template.id);
    _project = content.project;
    _remark = content.remark;
    _weather = content.weather;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  bool _hasEditableContent(FieldKey key) {
    return key == FieldKey.project ||
        key == FieldKey.remark ||
        key == FieldKey.weather;
  }

  String? _editableContent(FieldKey key) {
    return switch (key) {
      FieldKey.project => _project,
      FieldKey.remark => _remark,
      FieldKey.weather => _weather,
      _ => null,
    };
  }

  Future<void> _editContent(FieldKey key) async {
    final isYuanDao = _template.isYuanDao;
    final label = fieldLabel(key, isYuanDao: isYuanDao);
    final current = switch (key) {
      FieldKey.project => _project,
      FieldKey.remark => _remark,
      FieldKey.weather => _weather,
      _ => null,
    };
    if (current == null) return;
    final edited = await showTextEditSheet(
      context,
      title: '编辑$label',
      initialValue: current,
      hint: switch (key) {
        FieldKey.project => isYuanDao ? '填写现场标签' : '填写项目名称',
        FieldKey.remark => '填写现场备注',
        FieldKey.weather => '例如：晴 / 多云',
        _ => '',
      },
      description: '这段文字会随模板保存，并写入照片和录像的水印。',
      maxLines: key == FieldKey.remark ? 3 : 1,
      maxLength: key == FieldKey.remark ? 60 : 30,
    );
    if (edited == null || !mounted) return;
    setState(() {
      switch (key) {
        case FieldKey.project:
          _project = edited;
          break;
        case FieldKey.remark:
          _remark = edited;
          break;
        case FieldKey.weather:
          _weather = edited;
          break;
        default:
          break;
      }
    });
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = '请输入模板名称');
      showAppToast('请输入模板名称');
      return;
    }
    setState(() {
      _nameError = null;
      _saving = true;
    });
    try {
      await AppScope.read(context).applyTemplate(
        templateId: _template.id,
        name: name,
        fields: _fields,
        content: TemplateContent(
          project: _project.trim(),
          remark: _remark.trim(),
          weather: _weather.trim(),
        ),
      );
      if (!mounted) return;
      Navigator.of(
        context,
      ).pushNamedAndRemoveUntil('/camera', (route) => false);
      showAppToast('已应用「$name」');
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        showAppToast('保存失败，请稍后重试');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final name = _nameController.text.trim().isEmpty
        ? _template.name
        : _nameController.text.trim();
    final previewData = controller.buildWatermarkData(
      templateId: _template.id,
      name: name,
      fields: _fields,
      content: TemplateContent(
        project: _project,
        remark: _remark,
        weather: _weather,
      ),
    );

    return AppScaffold(
      child: Column(
        children: [
          AppTopBar(
            title: '编辑水印',
            onBack: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 2, 20, 26),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _PreviewPhoto(template: _template, data: previewData),
                  const SizedBox(height: 18),
                  Row(
                    children: const [
                      Expanded(
                        child: Text(
                          '模板名称',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.muted,
                          ),
                        ),
                      ),
                      Text(
                        '最多 12 个字',
                        style: TextStyle(fontSize: 12, color: AppColors.muted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _nameController,
                    maxLength: 12,
                    autofocus: false,
                    textInputAction: TextInputAction.done,
                    onChanged: (_) {
                      if (_nameError != null) setState(() => _nameError = null);
                      setState(() {});
                    },
                    decoration: const InputDecoration(
                      hintText: '填写模板名称',
                      counterText: '',
                    ),
                    style: const TextStyle(fontSize: 14, color: AppColors.text),
                  ),
                  if (_nameError != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6, left: 2),
                      child: Text(
                        _nameError!,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.danger,
                        ),
                      ),
                    ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          '显示字段',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.muted,
                          ),
                        ),
                      ),
                      Text(
                        '已选 ${fieldCount(_fields)} / ${FieldKey.values.length}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${fieldLabel(FieldKey.project, isYuanDao: _template.isYuanDao)}、天气和备注可点击文字内容编辑。',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.faint,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  AppCard(
                    child: Column(
                      children: [
                        for (
                          var index = 0;
                          index < kFieldOrder.length;
                          index++
                        ) ...[
                          _FieldRow(
                            label: fieldLabel(
                              kFieldOrder[index],
                              isYuanDao: _template.isYuanDao,
                            ),
                            value: _fields[kFieldOrder[index]] ?? false,
                            onChanged: (value) {
                              setState(() {
                                _fields[kFieldOrder[index]] = value;
                              });
                            },
                            subtitle: _hasEditableContent(kFieldOrder[index])
                                ? _editableContent(kFieldOrder[index])
                                : null,
                            onEdit: _hasEditableContent(kFieldOrder[index])
                                ? () => _editContent(kFieldOrder[index])
                                : null,
                          ),
                          if (index != kFieldOrder.length - 1)
                            const AppDivider(),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.fromLTRB(14, 13, 14, 14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadii.md),
                      border: Border.all(color: AppColors.line),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Padding(
                          padding: EdgeInsets.only(top: 1),
                          child: Icon(
                            Icons.lock_outline,
                            size: 18,
                            color: AppColors.text,
                          ),
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '拍照时锁定',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.text,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                '时间、坐标、精度与地址会按这个模板一次性写入成片，之后返回的数据不会改动它。',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.muted,
                                  height: 1.65,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          DecoratedBox(
            decoration: const BoxDecoration(
              color: AppColors.bg,
              border: Border(top: BorderSide(color: AppColors.line)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: AppButton(
                label: '保存并应用',
                icon: Icons.check,
                block: true,
                loading: _saving,
                onPressed: _save,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PreviewPhoto extends StatelessWidget {
  const _PreviewPhoto({required this.template, required this.data});

  final TemplateDefinition template;
  final WatermarkData data;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.photoBackdrop,
        borderRadius: BorderRadius.circular(AppRadii.md),
        boxShadow: AppShadows.photo,
      ),
      clipBehavior: Clip.antiAlias,
      child: AspectRatio(
        aspectRatio: 350 / 230,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              template.photoAsset,
              fit: BoxFit.cover,
              cacheWidth: 1080,
              errorBuilder: (_, _, _) =>
                  const ColoredBox(color: AppColors.photoBackdrop),
            ),
            const PhotoScrim(),
            Positioned.fill(child: WatermarkOverlay(data: data)),
            Positioned(
              top: 12,
              left: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xE6FFFFFF),
                  borderRadius: BorderRadius.circular(999),
                  boxShadow: AppShadows.card,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 5,
                      height: 5,
                      decoration: const BoxDecoration(
                        color: AppColors.accent,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    const Text(
                      '实时预览',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                        color: AppColors.text,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FieldRow extends StatelessWidget {
  const _FieldRow({
    required this.label,
    required this.value,
    required this.onChanged,
    this.subtitle,
    this.onEdit,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  final String? subtitle;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final editable = onEdit != null;
    final left = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 14, color: AppColors.text),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 2),
          Text(
            subtitle!.isEmpty ? '未填写' : subtitle!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, color: AppColors.faint),
          ),
        ],
      ],
    );

    return SizedBox(
      height: editable ? 64 : 54,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(
          children: [
            Expanded(
              child: editable
                  ? Semantics(
                      button: true,
                      label:
                          '编辑$label${subtitle == null || subtitle!.isEmpty ? '' : '，当前$subtitle'}',
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: HapticService.wrap(onEdit),
                        child: Row(
                          children: [
                            Expanded(child: left),
                            const SizedBox(width: 8),
                            const Icon(
                              Icons.edit_outlined,
                              size: 14,
                              color: AppColors.muted,
                            ),
                          ],
                        ),
                      ),
                    )
                  : left,
            ),
            AppSwitch(
              value: value,
              onChanged: onChanged,
              semanticLabel: '显示$label',
            ),
          ],
        ),
      ),
    );
  }
}

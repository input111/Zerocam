import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'common.dart';

/// 弹出底部文字输入框，返回用户保存后的文字；取消返回 null。
Future<String?> showTextEditSheet(
  BuildContext context, {
  required String title,
  required String initialValue,
  String? hint,
  String? description,
  int maxLines = 1,
  int? maxLength,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    elevation: 0,
    barrierColor: const Color(0x7018181B),
    builder: (sheetContext) {
      final keyboard = MediaQuery.of(sheetContext).viewInsets.bottom;
      return Padding(
        padding: EdgeInsets.only(bottom: keyboard),
        child: _TextEditSheet(
          title: title,
          initialValue: initialValue,
          hint: hint,
          description: description,
          maxLines: maxLines,
          maxLength: maxLength,
        ),
      );
    },
  );
}

class _TextEditSheet extends StatefulWidget {
  const _TextEditSheet({
    required this.title,
    required this.initialValue,
    required this.hint,
    required this.description,
    required this.maxLines,
    required this.maxLength,
  });

  final String title;
  final String initialValue;
  final String? hint;
  final String? description;
  final int maxLines;
  final int? maxLength;

  @override
  State<_TextEditSheet> createState() => _TextEditSheetState();
}

class _TextEditSheetState extends State<_TextEditSheet> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
    _controller.selection = TextSelection.collapsed(
      offset: _controller.text.length,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    Navigator.of(context).pop(_controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      namesRoute: true,
      label: widget.title,
      child: Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadii.md),
          ),
          boxShadow: [
            BoxShadow(
              color: Color(0x2418181B),
              blurRadius: 28,
              offset: Offset(0, -8),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.title,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.4,
                        ),
                      ),
                    ),
                    AppIconButton(
                      icon: Icons.close,
                      tooltip: '关闭',
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                  ],
                ),
                if (widget.description != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    widget.description!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.muted,
                      height: 1.55,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                TextField(
                  controller: _controller,
                  autofocus: true,
                  maxLines: widget.maxLines,
                  maxLength: widget.maxLength,
                  textInputAction: widget.maxLines > 1
                      ? TextInputAction.newline
                      : TextInputAction.done,
                  onSubmitted: widget.maxLines > 1 ? null : (_) => _save(),
                  decoration: InputDecoration(
                    hintText: widget.hint,
                    counterText: '',
                  ),
                  style: const TextStyle(fontSize: 14, color: AppColors.text),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: AppButton(
                        label: '取消',
                        ghost: true,
                        block: true,
                        onPressed: () => Navigator.of(context).maybePop(),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: AppButton(
                        label: '保存',
                        block: true,
                        onPressed: _save,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

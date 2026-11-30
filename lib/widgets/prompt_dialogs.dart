import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Cancel / confirm dialog. [destructive] paints the confirm button red (delete, sign out).
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  String? message,
  String confirmLabel = '確定',
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: message == null ? null : Text(message),
      actions: [
        const CancelButton(),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          style: destructive ? TextButton.styleFrom(foregroundColor: AppColors.danger) : null,
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result == true;
}

/// Grey 取消 button used by every dialog.
class CancelButton extends StatelessWidget {
  const CancelButton({super.key});

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: () => Navigator.pop(context),
      style: TextButton.styleFrom(foregroundColor: AppColors.sub),
      child: const Text('取消'),
    );
  }
}

/// Single text field dialog. The dialog owns its controller, so it is disposed only after
/// the closing animation has finished. Returns the trimmed text, or null when cancelled.
Future<String?> showTextPrompt(
  BuildContext context, {
  required String title,
  String initialText = '',
  String hint = '',
  int maxLength = 100,
  String confirmLabel = '儲存',
}) {
  return showDialog<String>(
    context: context,
    builder: (context) => _TextPromptDialog(
      title: title,
      initialText: initialText,
      hint: hint,
      maxLength: maxLength,
      confirmLabel: confirmLabel,
    ),
  );
}

class _TextPromptDialog extends StatefulWidget {
  final String title;
  final String initialText;
  final String hint;
  final int maxLength;
  final String confirmLabel;

  const _TextPromptDialog({
    required this.title,
    required this.initialText,
    required this.hint,
    required this.maxLength,
    required this.confirmLabel,
  });

  @override
  State<_TextPromptDialog> createState() => _TextPromptDialogState();
}

class _TextPromptDialogState extends State<_TextPromptDialog> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initialText);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: widget.maxLength,
        decoration: InputDecoration(hintText: widget.hint),
      ),
      actions: [
        const CancelButton(),
        TextButton(
          onPressed: () => Navigator.pop(context, _controller.text.trim()),
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}

/// Name + description for a new group. Returns null when cancelled.
Future<({String name, String description})?> showCreateGroupDialog(BuildContext context) {
  return showDialog<({String name, String description})>(
    context: context,
    builder: (context) => const _CreateGroupDialog(),
  );
}

class _CreateGroupDialog extends StatefulWidget {
  const _CreateGroupDialog();

  @override
  State<_CreateGroupDialog> createState() => _CreateGroupDialogState();
}

class _CreateGroupDialogState extends State<_CreateGroupDialog> {
  final _name = TextEditingController();
  final _description = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('建立群組'),
      scrollable: true,
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
          TextField(
            controller: _name,
            autofocus: true,
            maxLength: 30,
            decoration: const InputDecoration(labelText: '群組名稱'),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _description,
            maxLines: 3,
            maxLength: 200,
            decoration: const InputDecoration(labelText: '簡介（選填）', alignLabelWithHint: true),
          ),
          ],
        ),
      ),
      actions: [
        const CancelButton(),
        TextButton(
          onPressed: () => Navigator.pop(
            context,
            (name: _name.text.trim(), description: _description.text.trim()),
          ),
          child: const Text('建立'),
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';

class ConfirmDialog extends StatefulWidget {
  final String title;
  final String content;
  final String confirmText;
  final String cancelText;
  final Color confirmColor;
  final String? requireMatchText; // e.g. "DELETE" for extra safety

  const ConfirmDialog({
    super.key,
    required this.title,
    required this.content,
    this.confirmText = 'Confirm',
    this.cancelText = 'Cancel',
    this.confirmColor = Colors.red,
    this.requireMatchText,
  });

  /// Helper static method to show the dialog easily from anywhere
  static Future<bool> show(
    BuildContext context, {
    required String title,
    required String content,
    String confirmText = 'Confirm',
    String cancelText = 'Cancel',
    Color confirmColor = Colors.red,
    String? requireMatchText,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => ConfirmDialog(
        title: title,
        content: content,
        confirmText: confirmText,
        cancelText: cancelText,
        confirmColor: confirmColor,
        requireMatchText: requireMatchText,
      ),
    );
    return result ?? false;
  }

  @override
  State<ConfirmDialog> createState() => _ConfirmDialogState();
}

class _ConfirmDialogState extends State<ConfirmDialog> {
  final TextEditingController _inputController = TextEditingController();
  bool _isConfirmEnabled = false;

  @override
  void initState() {
    super.initState();
    // If no text match is required, enable the confirm button immediately
    if (widget.requireMatchText == null || widget.requireMatchText!.isEmpty) {
      _isConfirmEnabled = true;
    }
  }

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title, style: const TextStyle(fontWeight: FontWeight.bold)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.content),
            if (widget.requireMatchText != null) ...[
              const SizedBox(height: 16),
              Text(
                'Type "${widget.requireMatchText}" to confirm:',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey.shade700),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _inputController,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: widget.requireMatchText,
                  isDense: true,
                  border: const OutlineInputBorder(),
                ),
                onChanged: (val) {
                  setState(() {
                    _isConfirmEnabled = val.trim() == widget.requireMatchText;
                  });
                },
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(widget.cancelText),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: widget.confirmColor,
            foregroundColor: Colors.white,
          ),
          onPressed: _isConfirmEnabled ? () => Navigator.of(context).pop(true) : null,
          child: Text(widget.confirmText),
        ),
      ],
    );
  }
}
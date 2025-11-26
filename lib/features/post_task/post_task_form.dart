import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import '../../theme/brand.dart';

/// Lightweight result model returned by the Post Task form.
class PostTaskResult {
  final String title;
  final String category;
  final String from;
  final String to;
  final String fee; // e.g., "RM6"
  final String timeWindow; // e.g., "12:30–1:00 PM" or "By 3:00 PM"

  const PostTaskResult({
    required this.title,
    required this.category,
    required this.from,
    required this.to,
    required this.fee,
    required this.timeWindow,
  });
}

/// A Cupertino-styled form that lets users post a task.
///
/// On successful submission, it pops with a [PostTaskResult].
class PostTaskFormPage extends StatefulWidget {
  final String? initialTitle;
  final String? initialCategory;
  final String? initialFrom;
  final String? initialTo;
  final String? initialFee; // numeric or with RM prefix
  final DateTime? initialDue;
  final bool isEditing;

  const PostTaskFormPage({
    super.key,
    this.initialTitle,
    this.initialCategory,
    this.initialFrom,
    this.initialTo,
    this.initialFee,
    this.initialDue,
    this.isEditing = false,
  });

  @override
  State<PostTaskFormPage> createState() => _PostTaskFormPageState();
}

class _PostTaskFormPageState extends State<PostTaskFormPage> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _fromController = TextEditingController();
  final TextEditingController _toController = TextEditingController();
  final TextEditingController _feeController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();

  String _category = 'Food';
  DateTime _dueDateTime = DateTime.now().add(const Duration(hours: 1));
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialTitle != null) _titleController.text = widget.initialTitle!;
    if (widget.initialFrom != null) _fromController.text = widget.initialFrom!;
    if (widget.initialTo != null) _toController.text = widget.initialTo!;
    if (widget.initialFee != null) {
      final digits = widget.initialFee!.replaceAll(RegExp(r'[^0-9]'), '');
      _feeController.text = digits;
    }
    if (widget.initialCategory != null) _category = widget.initialCategory!;
    if (widget.initialDue != null) _dueDateTime = widget.initialDue!;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _fromController.dispose();
    _toController.dispose();
    _feeController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  bool get _isValid {
    final fee = int.tryParse(_feeController.text.replaceAll(RegExp(r'[^0-9]'), ''));
    return _titleController.text.trim().isNotEmpty &&
        _fromController.text.trim().isNotEmpty &&
        _toController.text.trim().isNotEmpty &&
        _category.trim().isNotEmpty &&
        (fee != null && fee >= 1);
  }

  String _formatFee() {
    final digits = _feeController.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return 'RM0';
    return 'RM$digits';
  }

  String _formatDueText() {
    final now = DateTime.now();
    final date = _dueDateTime;
    final isToday = date.year == now.year && date.month == now.month && date.day == now.day;

    String dayLabel;
    if (isToday) {
      dayLabel = 'Today';
    } else {
      final tomorrow = now.add(const Duration(days: 1));
      if (date.year == tomorrow.year && date.month == tomorrow.month && date.day == tomorrow.day) {
        dayLabel = 'Tomorrow';
      } else {
        dayLabel = '${date.day}/${date.month}';
      }
    }

    String two(int n) => n.toString().padLeft(2, '0');

    int hour = date.hour;
    final minute = two(date.minute);
    final suffix = hour >= 12 ? 'PM' : 'AM';
    hour = hour % 12;
    if (hour == 0) hour = 12;

    return '$dayLabel $hour:$minute $suffix';
  }

  void _pickDueDateTime() {
    showCupertinoModalPopup(
      context: context,
      builder: (ctx) {
        return Container(
          height: 280,
          color: CupertinoColors.systemBackground.resolveFrom(context),
          child: Column(
            children: [
              SizedBox(
                height: 44,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    CupertinoButton(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: const Text('Cancel'),
                    ),
                    CupertinoButton(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: const Text('Done', style: TextStyle(fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: CupertinoDatePicker(
                  use24hFormat: false,
                  initialDateTime: _dueDateTime,
                  minimumDate: DateTime.now(),
                  mode: CupertinoDatePickerMode.dateAndTime,
                  onDateTimeChanged: (value) {
                    setState(() => _dueDateTime = value);
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _submit() async {
    if (!_isValid || _submitting) return;
    setState(() => _submitting = true);

    final result = PostTaskResult(
      title: _titleController.text.trim(),
      category: _category,
      from: _fromController.text.trim(),
      to: _toController.text.trim(),
      fee: _formatFee(),
      timeWindow: 'By ${_formatDueText()}',
    );

    await Future<void>.delayed(const Duration(milliseconds: 250)); // tiny delay for UX

    if (!mounted) return;
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final bg = CupertinoColors.systemBackground.resolveFrom(context);

    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
        middle: Text(widget.isEditing ? 'Edit Task' : 'Post a Task'),
        backgroundColor: BrandColors.navBarBackground,
        trailing: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: () => Navigator.of(context).maybePop(),
          child: const Text('Close'),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: ListView(
          children: [
            const SizedBox(height: 8),
            CupertinoFormSection.insetGrouped(
              backgroundColor: bg,
              header: const Text('Details'),
              children: [
                CupertinoTextFormFieldRow(
                  controller: _titleController,
                  placeholder: 'What do you need?',
                  prefix: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: const [
                      Icon(CupertinoIcons.pencil, size: 18, color: CupertinoColors.inactiveGray),
                      SizedBox(width: 6),
                      Text('Title'),
                    ],
                  ),
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => setState(() {}),
                ),
                _CategoryPicker(
                  value: _category,
                  onChanged: (v) => setState(() => _category = v),
                ),
                CupertinoTextFormFieldRow(
                  controller: _fromController,
                  placeholder: 'Pickup from (e.g., FKAAB Lobby)',
                  prefix: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: const [
                      Icon(CupertinoIcons.location_solid, size: 18, color: CupertinoColors.inactiveGray),
                      SizedBox(width: 6),
                      Text('From'),
                    ],
                  ),
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => setState(() {}),
                ),
                CupertinoTextFormFieldRow(
                  controller: _toController,
                  placeholder: 'Deliver to (e.g., Tunku Tun Aminah Library)',
                  prefix: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: const [
                      Icon(CupertinoIcons.location, size: 18, color: CupertinoColors.inactiveGray),
                      SizedBox(width: 6),
                      Text('To'),
                    ],
                  ),
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => setState(() {}),
                ),
                CupertinoTextFormFieldRow(
                  controller: _feeController,
                  placeholder: 'e.g., 5',
                  prefix: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: const [
                      Icon(CupertinoIcons.money_dollar, size: 18, color: CupertinoColors.inactiveGray),
                      SizedBox(width: 6),
                      Text('Fee (RM)'),
                    ],
                  ),
                  keyboardType: const TextInputType.numberWithOptions(signed: false, decimal: false),
                  onChanged: (_) => setState(() {}),
                ),
                _InlineButtonRow(
                  label: 'Due',
                  value: _formatDueText(),
                  onTap: _pickDueDateTime,
                ),
                CupertinoTextFormFieldRow(
                  controller: _notesController,
                  placeholder: 'Notes (optional)',
                  prefix: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: const [
                      Icon(CupertinoIcons.text_bubble, size: 18, color: CupertinoColors.inactiveGray),
                      SizedBox(width: 6),
                      Text('Notes'),
                    ],
                  ),
                  maxLines: 2,
                  onChanged: (_) => setState(() {}),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: SizedBox(
                width: double.infinity,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    boxShadow: [
                      BoxShadow(
                        color: CupertinoColors.black.withOpacity(0.10),
                        blurRadius: 12,
                        offset: const Offset(0, 6),
                      ),
                    ],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: CupertinoButton(
                    color: _isValid ? BrandColors.primary : CupertinoColors.inactiveGray,
                    borderRadius: BorderRadius.circular(12),
                    onPressed: _isValid ? _submit : null,
                    child: _submitting
                        ? const CupertinoActivityIndicator(color: CupertinoColors.white)
                        : const Text('Post Task'),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}

class _InlineButtonRow extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback onTap;

  const _InlineButtonRow({
    required this.label,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fg = CupertinoColors.label.resolveFrom(context);
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);

    return SizedBox(
      height: 44,
      child: Row(
        children: [
          SizedBox(
            width: 96,
            child: Text(label, style: TextStyle(color: fg)),
          ),
          Expanded(
            child: CupertinoButton(
              padding: EdgeInsets.zero,
              alignment: Alignment.centerLeft,
              onPressed: onTap,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(value, style: TextStyle(color: secondary)),
                  const Icon(CupertinoIcons.chevron_right, size: 18, color: CupertinoColors.inactiveGray),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryPicker extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;

  const _CategoryPicker({
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final Map<String, Widget> children = {
      'Food': _buildLabel(const Icon(CupertinoIcons.cart, size: 16), 'Food'),
      'Documents': _buildLabel(const Icon(CupertinoIcons.doc_plaintext, size: 16), 'Documents'),
      'Parcel': _buildLabel(const Icon(CupertinoIcons.cube_box, size: 16), 'Parcel'),
      'Store': _buildLabel(const Icon(CupertinoIcons.bag, size: 16), 'Store'),
      'Other': _buildLabel(const Icon(CupertinoIcons.ellipsis_circle, size: 16), 'Other'),
    };

    return Padding(
      padding: const EdgeInsets.only(left: 16, right: 16, top: 6, bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(bottom: 6),
            child: Text('Category', style: TextStyle(color: CupertinoColors.label)),
          ),
          CupertinoSlidingSegmentedControl<String>(
            groupValue: value,
            children: children,
            onValueChanged: (v) {
              if (v != null) onChanged(v);
            },
            backgroundColor: CupertinoColors.systemGrey5,
            thumbColor: BrandColors.primary,
          ),
        ],
      ),
    );
  }

  Widget _buildLabel(Widget icon, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          icon,
          const SizedBox(width: 6),
          Text(text),
        ],
      ),
    );
  }
}

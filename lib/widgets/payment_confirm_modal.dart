import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../utils/format.dart';

class PaymentConfirmModal extends StatefulWidget {
  final String boarderName;
  final List<Map<String, dynamic>> payments;
  final String title;
  final String confirmLabel;
  final double? availableAmount;
  final String? availableLabel;
  const PaymentConfirmModal({
    super.key,
    required this.boarderName,
    required this.payments,
    this.title = 'Record Payment',
    this.confirmLabel = 'Record Payment',
    this.availableAmount,
    this.availableLabel,
  });

  @override
  State<PaymentConfirmModal> createState() => _PaymentConfirmModalState();
}

class _PaymentConfirmModalState extends State<PaymentConfirmModal> {
  final Set<int> _selectedIds = {};

  @override
  void initState() {
    super.initState();
  }

  bool get _anySelected => _selectedIds.isNotEmpty;

  void _togglePayment(int id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final maxHeight = screenHeight * 0.8;
    final visibleCount = widget.payments.length;
    final maxListHeight = screenHeight > 700 ? 320.0 : screenHeight * 0.36;
    final listHeight = (visibleCount * 72.0).clamp(60.0, maxListHeight);
    final isAdvance = widget.title == 'Use Advance';
    final totalAmount = widget.payments.fold<double>(
      0, (sum, p) => sum + (p['amount'] as num).toDouble(),
    );

    return AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
      ),
      insetPadding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 24,
      ),
      titlePadding: EdgeInsets.zero,
      contentPadding: const EdgeInsets.fromLTRB(28, 28, 28, 24),
      actionsPadding: const EdgeInsets.fromLTRB(28, 0, 28, 28),
      title: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(28, 32, 28, 28),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isAdvance
                ? [const Color(0xFF0057B8), const Color(0xFF003D82)]
                : [const Color(0xFF166534), const Color(0xFF0D4A26)],
          ),
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(24),
            topRight: Radius.circular(24),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.boarderName.toUpperCase(),
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: Color(0xFFB8D4FF),
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              formatCurrency(totalAmount),
              style: const TextStyle(
                fontSize: 44,
                fontWeight: FontWeight.w800,
                height: 1,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 6,
              ),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                isAdvance ? 'ADVANCE' : 'DEPOSIT',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.availableAmount != null &&
                  widget.availableLabel != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Row(
                    children: [
                      Text(
                        '${widget.availableLabel}: ',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF5F6877),
                        ),
                      ),
                      Text(
                        formatCurrency(widget.availableAmount!),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF12304A),
                        ),
                      ),
                    ],
                  ),
                ),
              Text(
                '${_selectedIds.length} of ${widget.payments.length} months selected',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF5F6877),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: listHeight,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(vertical: 1),
                  child: Column(
                    children: widget.payments.map((p) {
                      final pid = p['id'] as int;
                      final amount = (p['amount'] as num).toDouble();
                      final monthLabel = DateFormat(
                        'MMMM yyyy',
                      ).format(DateTime.parse(p['due_date'] as String));
                      final isSelected = _selectedIds.contains(pid);

                      return Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? const Color(0xFFEFF6FF)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSelected
                                ? const Color(0xFF007DFF)
                                : const Color(0xFFE6EEF8),
                            width: isSelected ? 1.5 : 1,
                          ),
                        ),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => _togglePayment(pid),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              child: Row(
                                children: [
                                  Checkbox(
                                    value: isSelected,
                                    onChanged: (_) => _togglePayment(pid),
                                    activeColor: const Color(0xFF007DFF),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    visualDensity: const VisualDensity(
                                      horizontal: -4,
                                      vertical: -4,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      monthLabel,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF12304A),
                                      ),
                                    ),
                                  ),
                                  Text(
                                    formatCurrency(amount),
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF12304A),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, null),
          style: TextButton.styleFrom(
            foregroundColor: const Color(0xFF6A7E92),
            padding: const EdgeInsets.symmetric(
              horizontal: 24,
              vertical: 14,
            ),
          ),
          child: const Text(
            'Cancel',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        FilledButton(
          onPressed: _anySelected
              ? () => Navigator.pop(context, _selectedIds.toList())
              : null,
          style: FilledButton.styleFrom(
            backgroundColor: isAdvance
                ? const Color(0xFF0057B8)
                : const Color(0xFF166534),
            foregroundColor: Colors.white,
            disabledBackgroundColor: const Color(0xFFE0E6ED),
            disabledForegroundColor: const Color(0xFF9AABBC),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: 28,
              vertical: 16,
            ),
            elevation: 0,
          ),
          child: Text(
            '${widget.confirmLabel} ${_selectedIds.length} month${_selectedIds.length != 1 ? 's' : ''}',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

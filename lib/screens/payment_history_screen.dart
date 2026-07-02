import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../database/database_helper.dart';
import '../utils/format.dart';
import '../widgets/app_cards.dart';
import '../widgets/app_feedback.dart';
import '../widgets/classic_ui.dart';
import '../widgets/shimmer_loading.dart';
import 'receipt_screen.dart';

class PaymentHistoryScreen extends StatefulWidget {
  final int boarderId;
  final String boarderName;
  const PaymentHistoryScreen({
    super.key,
    required this.boarderId,
    required this.boarderName,
  });

  @override
  State<PaymentHistoryScreen> createState() => _PaymentHistoryScreenState();
}

class _PaymentHistoryScreenState extends State<PaymentHistoryScreen> {
  List<Map<String, dynamic>> _payments = [];
  String _filter = 'Paid';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadPayments();
  }

  Future<void> _loadPayments() async {
    final db = DatabaseHelper.instance;
    await db.ensureMonthlyPayments(await db.database, widget.boarderId);
    final payments = await db.getPaymentsForBoarder(widget.boarderId);
    if (mounted) {
      setState(() {
        _payments = payments;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Color(0xFFF5F8FC),
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
      child: Scaffold(
        appBar: AppBar(
          systemOverlayStyle: const SystemUiOverlayStyle(
            statusBarColor: Color(0xFFF5F8FC),
            statusBarIconBrightness: Brightness.dark,
            statusBarBrightness: Brightness.light,
          ),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.pop(context),
          ),
          title: const Text(
            'Payment History',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        body: SafeArea(
          bottom: false,
          child: _loading ? _buildShimmer() : _buildBody(cs),
        ),
      ),
    );
  }

  Widget _buildBody(ColorScheme cs) {
    final filteredPayments = _filteredPayments;
    final grouped = <String, List<Map<String, dynamic>>>{};
    for (final p in filteredPayments) {
      final key = DateFormat('MMMM yyyy').format(DateTime.parse(p['due_date']));
      grouped.putIfAbsent(key, () => []).add(p);
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
      children: [
        const ClassicSectionTitle(
          title: 'Filter',
          subtitle: 'View all payment records or narrow the list by status.',
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: ['All', 'Paid', 'Unpaid'].map((label) {
            final active = _filter == label;
            return ChoiceChip(
              label: Text(
                label,
                style: TextStyle(
                  fontSize: 15,
                  color: active ? Colors.white : const Color(0xFF444444),
                ),
              ),
              selected: active,
              selectedColor: const Color(0xFF007DFF),
              backgroundColor: Colors.white,
              side: BorderSide(
                color: active
                    ? const Color(0xFF007DFF)
                    : const Color(0x00000000),
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
              onSelected: (_) => setState(() => _filter = label),
            );
          }).toList(),
        ),
        const SizedBox(height: 8),
        Text(
          'Showing ${filteredPayments.length} record${filteredPayments.length == 1 ? '' : 's'}',
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Color(0xFF5C7087),
          ),
        ),
        const SizedBox(height: 18),
        if (filteredPayments.isEmpty)
          _buildEmptyState()
        else
          ...(() {
            final widgets = <Widget>[];
            for (final entry in grouped.entries) {
              widgets.add(
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    entry.key,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              );
              for (final p in entry.value) {
                widgets.add(_buildPaymentCard(cs, p));
                widgets.add(const SizedBox(height: 12));
              }
            }
            return widgets;
          })(),
      ],
    );
  }

  List<Map<String, dynamic>> get _filteredPayments {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    if (_filter == 'Paid') {
      return _payments.where((p) => p['paid_date'] != null).toList();
    }
    if (_filter == 'Unpaid') {
      return _payments.where((p) {
        if (p['paid_date'] != null) return false;
        final dueDate = DateTime.parse((p['due_date'] as String).split('T')[0]);
        return dueDate.isBefore(today);
      }).toList();
    }
    if (_filter == 'Upcoming') {
      return _payments.where((p) {
        if (p['paid_date'] != null) return false;
        final dueDate = DateTime.parse((p['due_date'] as String).split('T')[0]);
        return !dueDate.isBefore(today);
      }).toList();
    }
    return _payments;
  }

  Widget _buildEmptyState() {
    return const AppEmptyState(
      icon: Icons.receipt_long_outlined,
      iconColor: Color(0xFF007DFF),
      iconBackgroundColor: Color(0xFFE5F1FF),
      title: 'No payment records',
      message: 'Payments will appear here once recorded.',
    );
  }

  Widget _buildPaymentCard(ColorScheme cs, Map<String, dynamic> p) {
    final isPaid = p['paid_date'] != null;
    final dueDate = DateTime.parse((p['due_date'] as String).split('T')[0]);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final isOverdue = !isPaid && dueDate.isBefore(today);
    final isUpcoming = !isPaid && !dueDate.isBefore(today);
    final isLate =
        isPaid && DateTime.parse(p['paid_date'] as String).isAfter(dueDate);

    final monthsLate = isLate
        ? _calcMonths(dueDate, DateTime.parse(p['paid_date'] as String))
        : 0;
    final monthsOverdue = isOverdue ? _calcMonths(dueDate, today) : 0;
    final daysUntil = isUpcoming ? dueDate.difference(today).inDays : 0;
    void openReceipt() {
      Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute(
          builder: (_) =>
              ReceiptScreen(payments: [p], boarderName: widget.boarderName),
        ),
      );
    }

    final _StatusStyle style;
    if (isLate) {
      final m = monthsLate > 0 ? monthsLate : 1;
      style = _StatusStyle(
        icon: Icons.warning_amber_rounded,
        accent: const Color(0xFF7B5A2E),
        iconBg: const Color(0xFFF0E3CF),
        badgeText: '$m month${m != 1 ? 's' : ''} late',
        badgeColor: const Color(0xFF7B5A2E),
      );
    } else if (isUpcoming) {
      style = _StatusStyle(
        icon: Icons.schedule_rounded,
        accent: const Color(0xFF007DFF),
        iconBg: const Color(0xFFE5F1FF),
        badgeText: daysUntil == 0
            ? 'Due today'
            : '$daysUntil day${daysUntil != 1 ? 's' : ''} left',
        badgeColor: const Color(0xFF007DFF),
      );
    } else if (isOverdue) {
      final m = monthsOverdue > 0 ? monthsOverdue : 1;
      style = _StatusStyle(
        icon: Icons.event_busy_outlined,
        accent: const Color(0xFFBA1A1A),
        iconBg: const Color(0xFFFFECE8),
        badgeText: '$m month${m != 1 ? 's' : ''} overdue',
        badgeColor: const Color(0xFF93000A),
      );
    } else {
      style = const _StatusStyle(
        icon: Icons.check_circle_outline_rounded,
        accent: Color(0xFF166534),
        iconBg: Color(0xFFEEF9F0),
        badgeText: 'Paid',
        badgeColor: Color(0xFF166534),
      );
    }

    final baseDateText = isPaid
        ? DateFormat(
            'MMMM d, yyyy',
          ).format(DateTime.parse(p['paid_date'] as String))
        : 'Due ${DateFormat('MMMM d, yyyy').format(dueDate)}';
    final trailing = isPaid
        ? IconButton(
            onPressed: openReceipt,
            icon: const Icon(Icons.receipt_long_outlined, size: 16),
            color: const Color(0xFF007DFF),
            tooltip: 'Open receipt',
            padding: const EdgeInsets.all(4),
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            splashRadius: 18,
          )
        : Text(
            style.badgeText,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: style.badgeColor,
            ),
          );
    return AppTransactionCard(
      borderColor: const Color(0xFFE6EEF8),
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: style.iconBg,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(style.icon, color: style.accent, size: 19),
      ),
      title: formatCurrency((p['amount'] as num).toDouble()),
      subtitle: baseDateText,
      trailing: trailing,
      onTap: isPaid ? openReceipt : null,
    );
  }

  int _calcMonths(DateTime from, DateTime to) {
    return (to.year - from.year) * 12 + to.month - from.month;
  }

  Widget _buildShimmer() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        shimmerCard(height: 110),
        const SizedBox(height: 24),
        ...List.generate(
          5,
          (_) => Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: shimmerCard(height: 96),
          ),
        ),
      ],
    );
  }
}

class _StatusStyle {
  final IconData icon;
  final Color accent;
  final Color iconBg;
  final String badgeText;
  final Color badgeColor;

  const _StatusStyle({
    required this.icon,
    required this.accent,
    required this.iconBg,
    required this.badgeText,
    required this.badgeColor,
  });
}

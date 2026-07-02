import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../database/database_helper.dart';
import '../utils/format.dart';

class MonthlyReportScreen extends StatefulWidget {
  final DateTime? initialMonth;

  const MonthlyReportScreen({super.key, this.initialMonth});

  @override
  State<MonthlyReportScreen> createState() => _MonthlyReportScreenState();
}

class _MonthlyReportScreenState extends State<MonthlyReportScreen> {
  DateTime _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  Map<String, dynamic>? _summary;
  List<Map<String, dynamic>> _collected = [];
  List<Map<String, dynamic>> _expenses = [];
  List<Map<String, dynamic>> _unpaid = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    if (widget.initialMonth != null) {
      _selectedMonth = DateTime(
        widget.initialMonth!.year,
        widget.initialMonth!.month,
      );
    }
    _loadReport();
  }

  Future<void> _loadReport() async {
    final db = DatabaseHelper.instance;
    final summary = await db.getMonthlyReportSummary(_selectedMonth);
    final collected = await db.getMonthlyCollectedPayments(_selectedMonth);
    final expenses = await db.getMonthlyExpenses(_selectedMonth);
    final unpaid = await db.getMonthlyUnpaidPayments(_selectedMonth);

    if (!mounted) return;
    setState(() {
      _summary = summary;
      _collected = collected;
      _expenses = expenses;
      _unpaid = unpaid;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        statusBarColor: Color(0xFFF5F8FC),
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
            'Monthly Report',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        body: SafeArea(
          bottom: false,
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _loadReport,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                    children: [
                      _buildHeader(),
                      const SizedBox(height: 22),
                      _buildProfitHighlightCard(),
                      const SizedBox(height: 22),
                      _buildSummarySection(),
                      const SizedBox(height: 22),
                      _buildProfitSection(),
                      const SizedBox(height: 22),
                      _buildExpenseSection(),
                      const SizedBox(height: 22),
                      _buildPaymentSection(
                        title: 'Unpaid for This Month',
                        subtitle:
                            '${_summary!['unpaid_count']} payment${_summary!['unpaid_count'] == 1 ? '' : 's'} still pending for ${DateFormat('MMMM yyyy').format(_selectedMonth)}.',
                        items: _unpaid,
                        emptyMessage:
                            'All payments due in this month have already been settled.',
                        paidList: false,
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          DateFormat('MMMM yyyy').format(_selectedMonth),
          style: const TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w800,
            color: Color(0xFF12304A),
            height: 1.05,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Monthly performance for rent collection, expenses, and profit.',
          style: TextStyle(
            fontSize: 15,
            height: 1.45,
            color: Color(0xFF5C7087),
          ),
        ),
      ],
    );
  }

  Widget _buildSummarySection() {
    final summary = _summary!;
    final collectionRate = ((summary['collection_rate'] as double) * 100)
        .toStringAsFixed(0);

    return _section(
      title: 'Collection Summary',
      subtitle: 'What was due, collected, and still unpaid for this month.',
      child: Column(
        children: [
          _summaryRow(
            'Expected rent',
            formatCurrency((summary['expected_rent'] as num).toDouble()),
          ),
          _line(),
          _summaryRow(
            'Collected rent',
            formatCurrency((summary['collected_rent'] as num).toDouble()),
            valueColor: const Color(0xFF166534),
          ),
          _line(),
          _summaryRow(
            'Unpaid rent',
            formatCurrency((summary['unpaid_rent'] as num).toDouble()),
            valueColor: const Color(0xFFBA1A1A),
          ),
          _line(),
          _summaryRow('Collection rate', '$collectionRate%'),
        ],
      ),
    );
  }

  Widget _buildProfitHighlightCard() {
    final summary = _summary!;
    final netProfit = (summary['net_profit'] as num).toDouble();
    final positive = netProfit >= 0;
    final accent = positive ? const Color(0xFF166534) : const Color(0xFFBA1A1A);
    final background = positive
        ? const Color(0xFFEFF9F1)
        : const Color(0xFFFFEFEC);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A001D3D),
            blurRadius: 14,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Net Profit',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: accent,
              letterSpacing: 0.2,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            formatCurrency(netProfit),
            style: TextStyle(
              fontSize: 40,
              fontWeight: FontWeight.w900,
              height: 1,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfitSection() {
    final summary = _summary!;
    return _section(
      title: 'Profit Snapshot',
      subtitle: 'A simple view of this month\'s costs and profit breakdown.',
      child: Column(
        children: [
          _summaryRow(
            'Total expenses',
            formatCurrency((summary['total_expenses'] as num).toDouble()),
            valueColor: const Color(0xFFBA1A1A),
          ),
          _line(),
          _summaryRow(
            'Projected profit',
            formatCurrency((summary['projected_profit'] as num).toDouble()),
          ),
        ],
      ),
    );
  }

  Widget _buildExpenseSection() {
    return _section(
      title: 'Expenses',
      subtitle:
          '${_summary!['expense_count']} expense${_summary!['expense_count'] == 1 ? '' : 's'} recorded in ${DateFormat('MMMM yyyy').format(_selectedMonth)}.',
      child: _expenses.isEmpty
          ? Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'No expenses were recorded for this month yet.',
                style: const TextStyle(
                  fontSize: 15,
                  height: 1.45,
                  color: Color(0xFF5C7087),
                ),
              ),
            )
          : Column(
              children: [
                for (var i = 0; i < _expenses.length; i++) ...[
                  _expenseRow(_expenses[i]),
                  if (i != _expenses.length - 1) _line(),
                ],
              ],
            ),
    );
  }

  Widget _buildPaymentSection({
    required String title,
    required String subtitle,
    required List<Map<String, dynamic>> items,
    required String emptyMessage,
    required bool paidList,
  }) {
    return _section(
      title: title,
      subtitle: subtitle,
      child: items.isEmpty
          ? Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                emptyMessage,
                style: const TextStyle(
                  fontSize: 15,
                  height: 1.45,
                  color: Color(0xFF5C7087),
                ),
              ),
            )
          : Column(
              children: [
                for (var i = 0; i < items.length; i++) ...[
                  _paymentRow(items[i], paidList: paidList),
                  if (i != items.length - 1) _line(),
                ],
              ],
            ),
    );
  }

  Widget _section({
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 21,
            fontWeight: FontWeight.w800,
            color: Color(0xFF12304A),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: const TextStyle(
            fontSize: 14,
            height: 1.4,
            color: Color(0xFF6A7E92),
          ),
        ),
        const SizedBox(height: 12),
        child,
      ],
    );
  }

  Widget _summaryRow(
    String label,
    String value, {
    Color valueColor = const Color(0xFF12304A),
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: Color(0xFF5C7087),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: valueColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _paymentRow(Map<String, dynamic> item, {required bool paidList}) {
    final boarderName = item['boarder_name'] as String;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: paidList
          ? InkWell(
              onTap: () => _showPaymentDetails(item, paidList: true),
              borderRadius: BorderRadius.circular(14),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        boarderName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF12304A),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          formatCurrency((item['amount'] as num).toDouble()),
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF12304A),
                          ),
                        ),
                        const SizedBox(height: 3),
                        const Text(
                          'View details',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF7A8EA5),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        boarderName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF12304A),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        item['room_name'] as String,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF6A7E92),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  formatCurrency((item['amount'] as num).toDouble()),
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF12304A),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _expenseRow(Map<String, dynamic> item) {
    final date = DateTime.parse(item['date'] as String);
    final note = item['note'] as String?;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item['title'] as String,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF12304A),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${item['category']} - ${DateFormat('MMMM d, yyyy').format(date)}',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF6A7E92),
                  ),
                ),
                if (note != null && note.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    note,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.4,
                      color: Color(0xFF7A8EA5),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            formatCurrency((item['amount'] as num).toDouble()),
            textAlign: TextAlign.right,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: Color(0xFFBA1A1A),
            ),
          ),
        ],
      ),
    );
  }

  void _showPaymentDetails(
    Map<String, dynamic> item, {
    required bool paidList,
  }) {
    final dateValue = DateTime.parse(
      (paidList ? item['paid_date'] : item['due_date']) as String,
    );
    final note = item['landlady_notes'] as String?;
    final paymentSource =
        note == 'Advance applied' || note == 'Advance applied on move-out'
        ? 'Paid using advance'
        : note == 'Deposit applied' || note == 'Deposit applied on move-out'
        ? 'Paid using deposit'
        : null;

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
        contentPadding: const EdgeInsets.fromLTRB(24, 18, 24, 14),
        actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
        actionsOverflowDirection: VerticalDirection.down,
        actionsOverflowButtonSpacing: 8,
        title: Text(
          item['boarder_name'] as String,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: Color(0xFF12304A),
          ),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF7FAFD),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    _detailRow('Room', item['room_name'] as String),
                    const SizedBox(height: 12),
                    _detailRow(
                      paidList ? 'Paid date' : 'Due date',
                      DateFormat('MMMM d, yyyy').format(dateValue),
                    ),
                    const SizedBox(height: 12),
                    _detailRow(
                      'Amount',
                      formatCurrency((item['amount'] as num).toDouble()),
                    ),
                  ],
                ),
              ),
              if (paymentSource != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF3FF),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    paymentSource,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0057B8),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFF4D7DFF),
            ),
            child: const Text(
              'Close',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Color(0xFF5C7087),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: Color(0xFF12304A),
            ),
          ),
        ),
      ],
    );
  }

  Widget _line() {
    return Container(height: 1, color: const Color(0xFFE6EEF8));
  }
}

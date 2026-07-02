import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../database/database_helper.dart';
import '../utils/format.dart';

class ReceiptScreen extends StatefulWidget {
  final List<Map<String, dynamic>> payments;
  final String boarderName;
  final String? roomName;
  final double? amountGiven;
  final double? change;

  const ReceiptScreen({
    super.key,
    required this.payments,
    required this.boarderName,
    this.roomName,
    this.amountGiven,
    this.change,
  });

  @override
  State<ReceiptScreen> createState() => _ReceiptScreenState();
}

class _ReceiptScreenState extends State<ReceiptScreen> {
  Map<String, dynamic>? _roomData;

  @override
  void initState() {
    super.initState();
    _loadRoom();
  }

  Future<void> _loadRoom() async {
    if (widget.roomName != null) return;
    if (widget.payments.isEmpty) return;
    final db = DatabaseHelper.instance;
    final boarder = await db.getBoarder(widget.payments.first['boarder_id']);
    if (boarder != null && mounted) {
      final rooms = await DatabaseHelper.instance.getRooms();
      final room = rooms
          .where((r) => r['id'] == boarder['room_id'])
          .firstOrNull;
      if (room != null && mounted) {
        setState(() => _roomData = room);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final paidDate = DateTime.parse(
      widget.payments.first['paid_date'] as String,
    );
    final total = widget.payments.fold<double>(
      0,
      (sum, p) => sum + (p['amount'] as num).toDouble(),
    );
    final receiptId =
        'RCP-${widget.payments.first['id']}-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
    final roomName = widget.roomName ?? _roomData?['name'] ?? 'N/A';

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Color(0xFFF5F8FC),
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Colors.white,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFF0077E6),
        body: SafeArea(
          bottom: false,
          child: Stack(
            children: [
              Column(
                children: [
                  Expanded(
                    child: Container(
                      width: double.infinity,
                      color: const Color(0xFFF7FAFE),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildHero(total, paidDate),
                          const SizedBox(height: 20),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: _buildSectionTitle('Transaction details'),
                          ),
                          const SizedBox(height: 12),
                          _buildDetailsBlock(receiptId, roomName),
                          const SizedBox(height: 18),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: _buildSectionTitle('Payment breakdown'),
                          ),
                          const SizedBox(height: 12),
                          Expanded(child: _buildBreakdownList()),
                          _buildFooterNote(),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              Positioned(top: 8, left: 12, child: _buildTopBar(context)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => Navigator.pop(context),
      child: Container(
        width: 44,
        height: 44,
        alignment: Alignment.center,
        child: const Icon(Icons.arrow_back_rounded, color: Colors.white),
      ),
    );
  }

  Widget _buildHero(double total, DateTime paidDate) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 68, 20, 20),
      color: const Color(0xFF0077E6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Icon(
              Icons.check_circle_rounded,
              color: Colors.white,
              size: 32,
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Payment received',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Transaction completed successfully',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(0xFFD7E8FF),
            ),
          ),
          const SizedBox(height: 22),
          Text(
            formatCurrency(total),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 36,
              height: 1,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.schedule_rounded,
                size: 14,
                color: Color(0xFFD7E8FF),
              ),
              const SizedBox(width: 6),
              Text(
                DateFormat('MMMM d, yyyy').format(paidDate),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFFDDEBFF),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w800,
        color: Color(0xFF12304A),
      ),
    );
  }

  Widget _buildDetailsBlock(String receiptId, String roomName) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      color: Colors.white,
      child: Column(
        children: [
          _detailRow('Receipt no.', receiptId),
          _detailDivider(),
          _detailRow('Boarder', widget.boarderName),
          _detailDivider(),
          _detailRow('Room', roomName),
          if (widget.amountGiven != null) ...[
            _detailDivider(),
            _detailRow('Amount Given', formatCurrency(widget.amountGiven!)),
          ],
          if (widget.change != null && widget.change! > 0) ...[
            _detailDivider(),
            _detailRow('Change', formatCurrency(widget.change!)),
          ],
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 78,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(0xFF7A8EA5),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              SizedBox(
                width: 150,
                child: Text(
                  value,
                  textAlign: TextAlign.left,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF12304A),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _detailDivider() {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 10),
      child: Divider(height: 1, thickness: 1, color: Color(0xFFE7EEF6)),
    );
  }

  Widget _buildBreakdownList() {
    return Container(
      width: double.infinity,
      color: Colors.white,
      child: Align(
        alignment: Alignment.topCenter,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < widget.payments.length; i++) ...[
              _breakdownRow(widget.payments[i]),
              if (i != widget.payments.length - 1)
                const Divider(
                  height: 1,
                  thickness: 1,
                  color: Color(0xFFE7EEF6),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _breakdownRow(Map<String, dynamic> payment) {
    final dueDate = DateTime.parse(payment['due_date'] as String);
    final amount = (payment['amount'] as num).toDouble();
    final baseAmount = ((payment['base_rent_amount'] ?? amount) as num)
        .toDouble();
    final submeterShare = ((payment['submeter_share_amount'] ?? 0) as num)
        .toDouble();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: const Color(0xFFE8F1FF),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.receipt_long_rounded,
              color: Color(0xFF0077E6),
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  DateFormat('MMMM yyyy').format(dueDate),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF12304A),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Due ${DateFormat('MMMM d, yyyy').format(dueDate)}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF7A8EA5),
                  ),
                ),
                if (submeterShare > 0) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Base ${formatCurrency(baseAmount)} + Submeter ${formatCurrency(submeterShare)}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0077E6),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            formatCurrency(amount),
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w900,
              color: Color(0xFF12304A),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFooterNote() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      color: const Color(0xFF12304A),
      child: const Text(
        'This receipt confirms that the payment was recorded successfully.',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 12, height: 1.35, color: Color(0xFFD7E1EC)),
      ),
    );
  }
}

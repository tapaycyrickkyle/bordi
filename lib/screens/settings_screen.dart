import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'expenses_screen.dart';
import 'monthly_report_screen.dart';
import 'profit_history_screen.dart';
import '../widgets/classic_ui.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        statusBarColor: Color(0xFFF5F8FC),
      ),
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const ClassicPageTitle(
                title: 'Settings',
                subtitle: 'View reports and basic app information.',
              ),
              const SizedBox(height: 18),
              const ClassicSectionTitle(
                title: 'Tools',
                subtitle:
                    'Important actions for report viewing and management.',
              ),
              const SizedBox(height: 12),
              _buildToolsSection(context, cs),
              const SizedBox(height: 20),
              const ClassicSectionTitle(
                title: 'About',
                subtitle: 'What this app does and the current version.',
              ),
              const SizedBox(height: 12),
              _buildInfoSection(cs),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildToolsSection(BuildContext context, ColorScheme cs) {
    return Column(
      children: [
        _buildToolCard(
          context,
          cs,
          icon: Icons.receipt_long_outlined,
          title: 'Expenses',
          subtitle:
              'Track monthly operating costs to support profit reporting.',
          onTap: () {
            HapticFeedback.mediumImpact();
            Navigator.of(
              context,
              rootNavigator: true,
            ).push(MaterialPageRoute(builder: (_) => const ExpensesScreen()));
          },
        ),
        const SizedBox(height: 12),
        _buildToolCard(
          context,
          cs,
          icon: Icons.trending_up_rounded,
          title: 'Profit History',
          subtitle:
              'Browse every month with its profit and open a full report for any month.',
          onTap: () {
            HapticFeedback.mediumImpact();
            Navigator.of(context, rootNavigator: true).push(
              MaterialPageRoute(builder: (_) => const ProfitHistoryScreen()),
            );
          },
        ),
        const SizedBox(height: 12),
        _buildToolCard(
          context,
          cs,
          icon: Icons.bar_chart_rounded,
          title: 'Monthly Report',
          subtitle:
              'Review expected rent, collections, unpaid balances, and occupancy by month.',
          onTap: () {
            HapticFeedback.mediumImpact();
            Navigator.of(context, rootNavigator: true).push(
              MaterialPageRoute(builder: (_) => const MonthlyReportScreen()),
            );
          },
        ),
      ],
    );
  }

  Widget _buildToolCard(
    BuildContext context,
    ColorScheme cs, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 360;
        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            boxShadow: const [
              BoxShadow(
                color: Color(0x10007DFF),
                blurRadius: 16,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(22),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
              child: compact
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _toolIcon(icon),
                            const SizedBox(width: 14),
                            Expanded(
                              child: _toolText(
                                cs,
                                title: title,
                                subtitle: subtitle,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        const Align(
                          alignment: Alignment.centerRight,
                          child: Icon(
                            Icons.chevron_right_rounded,
                            color: Color(0xFF888888),
                          ),
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        _toolIcon(icon),
                        const SizedBox(width: 14),
                        Expanded(
                          child: _toolText(
                            cs,
                            title: title,
                            subtitle: subtitle,
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: Color(0xFF888888),
                        ),
                      ],
                    ),
            ),
          ),
        );
      },
    );
  }

  Widget _toolIcon(IconData icon) {
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: const Color(0xFFE5F1FF),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(icon, color: const Color(0xFF007DFF)),
    );
  }

  Widget _toolText(
    ColorScheme cs, {
    required String title,
    required String subtitle,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: TextStyle(
            fontSize: 15,
            height: 1.45,
            color: cs.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  Widget _buildInfoSection(ColorScheme cs) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(
            color: Color(0x10007DFF),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Bordi keeps occupancy, boarder, and payment records in a simple offline workspace.',
            style: TextStyle(
              fontSize: 15,
              height: 1.5,
              color: cs.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          Container(height: 1, color: const Color(0xFFF0F5FA)),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 320;
              return compact
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Version',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF5C7087),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Bordi v1.0.0',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: cs.onSurface,
                          ),
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Version',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF5C7087),
                            ),
                          ),
                        ),
                        Text(
                          'Bordi v1.0.0',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: cs.onSurface,
                          ),
                        ),
                      ],
                    );
            },
          ),
        ],
      ),
    );
  }
}

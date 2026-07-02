import 'package:flutter/material.dart';

class AppSummaryCard extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final Color iconBackgroundColor;
  final Color iconColor;
  final Color valueColor;
  final Color labelColor;

  const AppSummaryCard({
    super.key,
    required this.icon,
    required this.value,
    required this.label,
    required this.iconBackgroundColor,
    required this.iconColor,
    required this.valueColor,
    required this.labelColor,
  });

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 148),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFDDE8F4)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x08001D3D),
              blurRadius: 10,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: iconBackgroundColor,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, size: 20, color: iconColor),
            ),
            const SizedBox(height: 20),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 30,
                height: 1,
                fontWeight: FontWeight.w800,
                color: valueColor,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: labelColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AppEntityCard extends StatelessWidget {
  final Widget leading;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final Widget? details;
  final Widget? primaryAction;
  final Widget? footer;
  final VoidCallback? onTap;

  const AppEntityCard({
    super.key,
    required this.leading,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.details,
    this.primaryAction,
    this.footer,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final body = LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 360;
        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFDDE8F4)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x08001D3D),
                blurRadius: 10,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    compact
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  leading,
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: _EntityText(
                                      title: title,
                                      subtitle: subtitle,
                                    ),
                                  ),
                                ],
                              ),
                              if (trailing != null) ...[
                                const SizedBox(height: 12),
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: trailing!,
                                ),
                              ],
                            ],
                          )
                        : Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              leading,
                              const SizedBox(width: 14),
                              Expanded(
                                child: _EntityText(
                                  title: title,
                                  subtitle: subtitle,
                                ),
                              ),
                              if (trailing != null) ...[
                                const SizedBox(width: 12),
                                Flexible(child: trailing!),
                              ],
                            ],
                          ),
                    if (details != null) ...[
                      const SizedBox(height: 16),
                      details!,
                    ],
                  ],
                ),
              ),
              if (primaryAction != null) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  child: primaryAction!,
                ),
              ],
              if (footer != null) ...[
                Container(height: 1, color: const Color(0xFFF0F5FA)),
                Padding(padding: const EdgeInsets.all(10), child: footer!),
              ],
            ],
          ),
        );
      },
    );

    if (onTap == null) return body;

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: body,
      ),
    );
  }
}

class AppTransactionCard extends StatelessWidget {
  final Widget leading;
  final String title;
  final String subtitle;
  final Widget trailing;
  final Widget? details;
  final Widget? footer;
  final Color borderColor;
  final VoidCallback? onTap;

  const AppTransactionCard({
    super.key,
    required this.leading,
    required this.title,
    required this.subtitle,
    required this.trailing,
    this.details,
    this.footer,
    this.borderColor = const Color(0xFFE6EEF8),
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 380;
        final body = Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
            boxShadow: const [
              BoxShadow(
                color: Color(0x08001D3D),
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: compact
                    ? CrossAxisAlignment.start
                    : CrossAxisAlignment.center,
                children: [
                  leading,
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF12304A),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          subtitle,
                          style: const TextStyle(
                            fontSize: 14,
                            color: Color(0xFF5C7087),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Align(
                      alignment: compact
                          ? Alignment.topRight
                          : Alignment.centerRight,
                      child: trailing,
                    ),
                  ),
                ],
              ),
              if (details != null) ...[const SizedBox(height: 10), details!],
              if (footer != null) ...[
                const SizedBox(height: 10),
                Container(height: 1, color: const Color(0xFFF0F5FA)),
                const SizedBox(height: 10),
                footer!,
              ],
            ],
          ),
        );
        if (onTap == null) return body;
        return Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: body,
          ),
        );
      },
    );
  }
}

class _EntityText extends StatelessWidget {
  final String title;
  final String subtitle;

  const _EntityText({required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: Color(0xFF12304A),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          subtitle,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 15, color: Color(0xFF5C7087)),
        ),
      ],
    );
  }
}

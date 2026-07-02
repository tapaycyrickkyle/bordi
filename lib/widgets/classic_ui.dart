import 'package:flutter/material.dart';

class ClassicPageTitle extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget? trailing;

  const ClassicPageTitle({
    super.key,
    required this.title,
    required this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 360;
        return Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: const Color(0xFF007DFF),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Stack(
            children: [
              Positioned(
                top: -28,
                right: -16,
                child: Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.10),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
                child: compact
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _titleBlock(),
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
                          Expanded(child: _titleBlock()),
                          if (trailing != null) ...[
                            const SizedBox(width: 12),
                            Flexible(child: trailing!),
                          ],
                        ],
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _titleBlock() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w800,
            color: Colors.white,
            height: 1.1,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          subtitle,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 15,
            height: 1.45,
            color: Color(0xFFDDEBFF),
          ),
        ),
      ],
    );
  }
}

class ClassicSectionTitle extends StatelessWidget {
  final String title;
  final String subtitle;

  const ClassicSectionTitle({
    super.key,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: Color(0xFF12304A),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: const TextStyle(fontSize: 15, color: Color(0xFF5C7087)),
        ),
      ],
    );
  }
}

class ClassicStatStrip extends StatelessWidget {
  final List<ClassicStatItem> items;

  const ClassicStatStrip({super.key, required this.items});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 360;
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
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
          child: compact
              ? Wrap(
                  runSpacing: 12,
                  children: items
                      .map(
                        (item) => SizedBox(
                          width: constraints.maxWidth / 2 - 12,
                          child: _StatCell(item: item),
                        ),
                      )
                      .toList(),
                )
              : Row(
                  children: [
                    for (var i = 0; i < items.length; i++) ...[
                      Expanded(child: _StatCell(item: items[i])),
                      if (i != items.length - 1)
                        Container(
                          width: 1,
                          height: 34,
                          color: const Color(0xFFE3EBF4),
                        ),
                    ],
                  ],
                ),
        );
      },
    );
  }
}

class ClassicStatItem {
  final String label;
  final String value;
  final Color? valueColor;

  const ClassicStatItem({
    required this.label,
    required this.value,
    this.valueColor,
  });
}

class _StatCell extends StatelessWidget {
  final ClassicStatItem item;

  const _StatCell({required this.item});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            item.value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: item.valueColor ?? const Color(0xFF12304A),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            item.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Color(0xFF6A7E92),
            ),
          ),
        ],
      ),
    );
  }
}

class ClassicInfoTable extends StatelessWidget {
  final List<ClassicInfoRowData> rows;

  const ClassicInfoTable({super.key, required this.rows});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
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
              for (var i = 0; i < rows.length; i++) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  child: compact
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              rows[i].label,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF6A7E92),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              rows[i].value,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: rows[i].emphasis
                                    ? FontWeight.w800
                                    : FontWeight.w700,
                                color:
                                    rows[i].valueColor ??
                                    const Color(0xFF12304A),
                              ),
                            ),
                          ],
                        )
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 110,
                              child: Text(
                                rows[i].label,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF6A7E92),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                rows[i].value,
                                textAlign: TextAlign.right,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: rows[i].emphasis
                                      ? FontWeight.w800
                                      : FontWeight.w700,
                                  color:
                                      rows[i].valueColor ??
                                      const Color(0xFF12304A),
                                ),
                              ),
                            ),
                          ],
                        ),
                ),
                if (i != rows.length - 1)
                  const Divider(
                    height: 1,
                    thickness: 1,
                    color: Color(0xFFF0F5FA),
                  ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class ClassicInfoRowData {
  final String label;
  final String value;
  final bool emphasis;
  final Color? valueColor;

  const ClassicInfoRowData({
    required this.label,
    required this.value,
    this.emphasis = false,
    this.valueColor,
  });
}

class ClassicBadge extends StatelessWidget {
  final String label;
  final Color foreground;
  final Color background;

  const ClassicBadge({
    super.key,
    required this.label,
    required this.foreground,
    required this.background,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: background),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w800,
          color: foreground,
        ),
      ),
    );
  }
}

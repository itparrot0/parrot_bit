// 하트·아이템 배지 같은 메타 게임 위젯. 크기는 논리 좌표(1080×2340) 기준.
import 'dart:async';

import 'package:flutter/material.dart';

import '../economy/lives.dart';
import 'theme.dart';
import 'widgets.dart';

/// 1초마다 다시 그린다 (남은 시간 표시)
class EverySecond extends StatefulWidget {
  const EverySecond({super.key, required this.builder});
  final WidgetBuilder builder;

  @override
  State<EverySecond> createState() => _EverySecondState();
}

class _EverySecondState extends State<EverySecond> {
  late final Timer _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _t.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}

/// 하트 아이콘 (빈 하트는 회색)
class HeartIcon extends StatelessWidget {
  const HeartIcon({super.key, this.size = 64, this.on = true});
  final double size;
  final bool on;

  @override
  Widget build(BuildContext context) => Icon(
    Icons.favorite_rounded,
    size: size,
    color: on ? C.heart : C.heartOff,
  );
}

/// 하트 + 개수, 아래에 다음 회복까지 남은 시간(가득이면 "가득")
class LivesBadge extends StatelessWidget {
  const LivesBadge({
    super.key,
    required this.lives,
    required this.now,
    required this.fullText,
    this.size = 46,
    this.onTap,
  });
  final Lives lives;
  final DateTime Function() now;
  final String fullText;
  final double size;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: EverySecond(
      builder: (context) {
        final left = lives.untilNext(now());
        return Container(
          padding: EdgeInsets.fromLTRB(
            size * 0.3,
            size * 0.2,
            size * 0.6,
            size * 0.2,
          ),
          decoration: BoxDecoration(
            color: C.panel,
            borderRadius: BorderRadius.circular(size),
            boxShadow: const [
              BoxShadow(color: Color(0x14000000), offset: Offset(0, 6)),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              HeartIcon(size: size * 1.4),
              SizedBox(width: size * 0.25),
              Text(
                '${lives.count}',
                key: const ValueKey('lives-count'),
                style: textStyle(size),
              ),
              SizedBox(width: size * 0.4),
              Text(
                left == null ? fullText : formatLeft(left),
                key: const ValueKey('lives-timer'),
                style: textStyle(size * 0.7, color: C.inkSoft),
              ),
            ],
          ),
        );
      },
    ),
  );
}

/// 게임 화면 아래 아이템 단추: 동그란 아이콘 + 남은 개수 (0개면 "+")
class ItemButton extends StatelessWidget {
  const ItemButton({
    super.key,
    required this.icon,
    required this.label,
    required this.count,
    required this.onTap,
    this.enabled = true,
    this.size = 170,
    this.labelColor = C.inkSoft,
  });
  final IconData icon;
  final String label;
  final Color labelColor;
  final int count;
  final VoidCallback onTap;
  final bool enabled;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: enabled,
    label: label,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: enabled ? onTap : null,
      child: Opacity(
        opacity: enabled ? 1 : 0.45,
        child: SizedBox(
          width: size + 40,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: size,
                    height: size,
                    decoration: const BoxDecoration(
                      color: C.panel,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(color: Color(0x1F000000), offset: Offset(0, 8)),
                      ],
                    ),
                    child: Icon(icon, size: size * 0.5, color: C.accentDark),
                  ),
                  Positioned(
                    right: -6,
                    top: -6,
                    child: Container(
                      constraints: BoxConstraints(minWidth: size * 0.38),
                      height: size * 0.38,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: count > 0 ? C.accent : C.gold,
                        borderRadius: BorderRadius.circular(size),
                      ),
                      child: count > 0
                          ? Text(
                              '$count',
                              style: textStyle(size * 0.22, color: Colors.white),
                            )
                          : Icon(Icons.add_rounded, size: size * 0.28, color: C.ink),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textStyle(34, color: labelColor, weight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

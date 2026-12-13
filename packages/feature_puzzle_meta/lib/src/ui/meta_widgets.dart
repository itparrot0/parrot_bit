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
        return CurrencyPill(
          size: size,
          onPlus: onTap,
          icon: SizedBox(
            width: size * 1.9,
            height: size * 1.9,
            child: Stack(
              alignment: Alignment.center,
              children: [
                HeartIcon(size: size * 1.9),
                Text(
                  '${lives.count}',
                  key: const ValueKey('lives-count'),
                  style: textStyle(size * .8, color: Colors.white, weight: FontWeight.w900),
                ),
              ],
            ),
          ),
          child: Text(
            left == null ? fullText : formatLeft(left),
            key: const ValueKey('lives-timer'),
            style: textStyle(size * 0.8, color: Colors.white, weight: FontWeight.w800),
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
                  // 입체 타일: 아래 짙은 턱 + 위 밝은 면
                  Container(
                    width: size,
                    height: size,
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E6FC4),
                      borderRadius: BorderRadius.circular(size * .28),
                      boxShadow: const [
                        BoxShadow(color: Color(0x40000000), offset: Offset(0, 8), blurRadius: 12),
                      ],
                    ),
                    alignment: Alignment.topCenter,
                    child: Container(
                      width: size,
                      height: size - 12,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0xFF6CC6FF), Color(0xFF3A97F0)],
                        ),
                        borderRadius: BorderRadius.circular(size * .28),
                        border: Border.all(color: const Color(0x66FFFFFF), width: 4),
                      ),
                      child: Icon(
                        icon,
                        size: size * 0.56,
                        color: Colors.white,
                        shadows: const [Shadow(color: Color(0x55000000), offset: Offset(0, 4))],
                      ),
                    ),
                  ),
                  Positioned(
                    right: -14,
                    bottom: -4,
                    child: Container(
                      constraints: BoxConstraints(minWidth: size * 0.4),
                      height: size * 0.4,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: count > 0 ? Colors.white : C.accent,
                        borderRadius: BorderRadius.circular(size),
                        border: Border.all(
                          color: count > 0 ? const Color(0xFF1E6FC4) : Colors.white,
                          width: 4,
                        ),
                      ),
                      child: count > 0
                          ? Text(
                              '$count',
                              style: textStyle(size * 0.22, color: const Color(0xFF1B4F8F), weight: FontWeight.w900),
                            )
                          : Icon(Icons.add_rounded, size: size * 0.3, color: Colors.white),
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

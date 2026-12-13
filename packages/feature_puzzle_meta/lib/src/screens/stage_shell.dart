// 스테이지 화면의 바깥 틀 (2026-12-12): 위 줄(일시정지 · 스테이지 · 골드), 가운데 판(게임이 그림),
// 아래 아이템 줄, 맨 아래 배너 광고, 그리고 일시정지·설정·완성·실패·하트·아이템 사기 패널.
// bloom_wave game_screen 의 흐름을 옮겨 왔다:
//  - 화면이 열리면 하트 1개를 쓰고, 완성하면 돌려받는다 (실패·그만두기는 1개를 잃는다). 디버그 판은 하트·진행·골드 없음.
//  - 완성: 골드 보상 → 완성 패널 [홈] [다음 스테이지] → 전면 광고(광고 제거 구매자는 없음) → 이동.
//  - 실패: [다시 하기](하트 1개) [홈], 게임이 허락하면 "아이템으로 이어 하기".
//    게임은 실패 패널이 뜨기 전에 끝 연출을 할 시간을 [StageShellState.fail] 의 delayMs 로 정한다.
//  - 모양 (2026-12-13): 위 줄 가운데에 스테이지 캡슐, 아래에 아이템 받침, 입체 버튼.
//  - 테마: 게임이 [StageShell.background] (화면 전체 뒤) 와 글자색을 넘길 수 있다.
//  - 아이템: 남아 있으면 바로 쓰고 1개 줄인다. 다 썼으면 골드로 사는 패널.
// 게임은 [StageShellState.clear] / [StageShellState.fail] 로 끝을 알린다.
import 'package:flutter/material.dart';

import '../economy/gold.dart';
import '../meta_app.dart';
import '../ui/meta_widgets.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'home_screen.dart' show StageBuilder;
import 'item_buy_panel.dart';
import 'lives_panel.dart';
import 'settings_panel.dart';
import 'shop_screen.dart';

/// 게임 화면 아래 아이템 하나: 지금 쓸 수 있나 + 쓰면 할 일 (개수는 틀이 줄인다)
class StageItem {
  const StageItem(this.id, {required this.canUse, required this.use, this.highlight});
  final String id;
  final bool Function() canUse;
  final void Function() use;

  /// 지금 이 아이템에 눈길을 끌까 (막혔을 때 등 — 단추가 커졌다 작아진다)
  final bool Function()? highlight;
}

enum _Panel { none, pause, settings, clear, fail, lives, itemBuy }

class StageShell extends StatefulWidget {
  const StageShell({
    super.key,
    required this.stage,
    required this.board,
    required this.items,
    required this.onRestart,
    required this.next,
    this.debug = false,
    this.status = '',
    this.rescueItems = const {},
    this.background,
    this.textColor = C.ink,
    this.softTextColor = C.inkSoft,
  });
  final int stage;
  final bool debug;

  /// 판 (논리 좌표 크기를 받는다)
  final Widget Function(BuildContext context, Size size) board;
  final List<StageItem> items;

  /// 다시 하기: 게임을 처음 상태로
  final VoidCallback onRestart;

  /// 다음 스테이지 화면
  final StageBuilder next;

  /// 스테이지 번호 아래 한 줄 (예: "바구니 3/7")
  final String status;

  /// 실패 뒤 "아이템으로 이어 하기"를 보여 줄 아이템
  final Set<String> rescueItems;

  /// 화면 전체 뒤 그림 (테마). 없으면 기본 배경색
  final Widget? background;

  /// 위 줄 스테이지·상태, 아이템 이름 글자색 (어두운 테마는 밝게)
  final Color textColor, softTextColor;

  @override
  State<StageShell> createState() => StageShellState();
}

class StageShellState extends State<StageShell> {
  late final MetaServices app = MetaServices.of(context);
  _Panel _panel = _Panel.none;
  _Panel _livesBack = _Panel.none;
  String _itemBuy = '';

  /// 이번 도전에 하트를 냈나 (완성하면 돌려받는다)
  bool _paid = false;
  bool _ended = false;
  bool _leaving = false;
  bool _started = false;

  /// 화면을 열 때 하트가 없어 시작하지 못했다
  bool _noStart = false;
  int _earned = 0;
  String _failTitle = '', _failSub = '';

  /// 끝났나 (완성·실패 패널이 떴거나 뜰 참)
  bool get ended => _ended;

  /// 패널이 떠 있나 (판 입력을 막을 때)
  bool get blocked => _panel != _Panel.none || _ended;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (widget.debug) return;
    _paid = app.save.spendLife(app.clock());
    if (!_paid) {
      _noStart = true;
      _panel = _Panel.lives;
      _ended = true;
    }
  }

  // ───── 게임이 부르는 것 ─────

  /// 완성. [delayMs] 뒤에 완성 패널 (게임의 마무리 연출 시간)
  Future<void> clear({int delayMs = 900}) async {
    if (_ended) return;
    _ended = true;
    if (_paid) {
      _paid = false;
      app.save.refundLife(app.clock());
    }
    app.sfx.clear();
    app.haptics.success();
    final reward = goldReward.roll(app.rng);
    _earned = widget.debug
        ? 0
        : await app.save.recordClear(widget.stage, gold: reward);
    app.changed();
    await Future<void>.delayed(Duration(milliseconds: delayMs));
    if (!mounted) return;
    setState(() => _panel = _Panel.clear);
    if (_earned > 0) app.sfx.coin();
  }

  /// 실패. 제목·설명 문구 키. [delayMs] 뒤에 실패 패널 (게임의 끝 연출 시간)
  void fail(String titleKey, String subKey, {int delayMs = 500}) {
    if (_ended) return;
    _ended = true;
    _failTitle = app.t(titleKey);
    _failSub = app.t(subKey);
    app.sfx.fail();
    app.haptics.fail();
    Future<void>.delayed(Duration(milliseconds: delayMs), () {
      if (mounted && _ended) setState(() => _panel = _Panel.fail);
    });
  }

  // ───── 흐름 ─────

  /// 다시 하기 = 새 도전: 하트 1개를 낸다. 없으면 하트 패널
  void _retry() {
    if (!widget.debug) {
      if (!app.save.spendLife(app.clock())) {
        setState(() {
          _livesBack = _panel;
          _panel = _Panel.lives;
        });
        return;
      }
      _paid = true;
    }
    app.changed();
    widget.onRestart();
    setState(() {
      _ended = false;
      _panel = _Panel.none;
    });
  }

  /// 실패 뒤 아이템으로 이어 하기: 패널을 닫고 아이템을 쓰게 한다
  void _continue() {
    setState(() {
      _ended = false;
      _panel = _Panel.none;
    });
  }

  void _toHome() => Navigator.of(context).pop();

  /// 완성 화면에서 나갈 때: 광고(광고 제거 구매 시 건너뜀)가 끝난 뒤 이동
  Future<void> _leaveClear(VoidCallback go) async {
    if (_leaving) return;
    _leaving = true;
    if (!widget.debug) {
      await app.ads.afterClear(
        noAds: app.save.data.noAds,
        show: app.info.clearAd?.call(widget.stage),
      );
    }
    _leaving = false;
    if (mounted) go();
  }

  void _goNext() {
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        pageBuilder: (_, _, _) =>
            widget.next(widget.stage + 1, debug: widget.debug),
        transitionDuration: const Duration(milliseconds: 180),
        transitionsBuilder: (_, a, _, child) =>
            FadeTransition(opacity: a, child: child),
      ),
    );
  }

  void _useItem(StageItem it) {
    if (blocked) return;
    final n = app.save.data.itemCount(it.id);
    if (n <= 0) {
      app.sfx.click();
      setState(() {
        _itemBuy = it.id;
        _panel = _Panel.itemBuy;
      });
      return;
    }
    if (!it.canUse()) {
      app.sfx.deny();
      return;
    }
    app.sfx.click();
    it.use();
    app.save.useItem(it.id).then((_) => app.changed());
  }

  void _back() {
    switch (_panel) {
      case _Panel.none:
        if (!_ended) setState(() => _panel = _Panel.pause);
      case _Panel.pause:
        setState(() => _panel = _Panel.none);
      case _Panel.settings:
        setState(() => _panel = _Panel.pause);
      case _Panel.clear:
        _leaveClear(_toHome);
      case _Panel.fail:
        _toHome();
      case _Panel.lives:
        _closeLives();
      case _Panel.itemBuy:
        setState(() => _panel = _Panel.none);
    }
  }

  void _closeLives() {
    // 화면을 열 때 하트가 없었으면: 그새 채웠으면 시작, 아니면 홈으로
    if (_noStart) {
      if (!app.save.spendLife(app.clock())) {
        _toHome();
        return;
      }
      app.changed();
      setState(() {
        _noStart = false;
        _paid = true;
        _ended = false;
        _panel = _Panel.none;
      });
      return;
    }
    setState(() => _panel = _livesBack);
  }

  // ───── 화면 ─────

  Widget _withBanner(Widget canvas) {
    final banner = widget.debug
        ? null
        : app.ads.banner(noAds: app.save.data.noAds);
    if (banner == null) return canvas;
    return ColoredBox(
      color: C.bg,
      child: Column(
        children: [
          Expanded(
            // 아래 시스템 여백은 배너가 맡는다 (캔버스가 한 번 더 비키지 않게)
            child: MediaQuery.removePadding(
              context: context,
              removeBottom: true,
              child: canvas,
            ),
          ),
          // 버튼과 배너 사이를 조금 띄운다 (잘못 누르기 방지)
          const SizedBox(height: 8),
          SafeArea(top: false, child: banner),
        ],
      ),
    );
  }

  Widget _panelBox({
    required String key,
    required double h,
    required List<Widget> children,
  }) => OverlayPanel(
    key: ValueKey(key),
    w: 900,
    h: h,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(50, 70, 50, 60),
      child: Column(children: children),
    ),
  );

  Widget _button(
    String text,
    String key,
    VoidCallback onTap, {
    Color color = C.accent,
    Color textColor = Colors.white,
    double w = 720,
  }) => Padding(
    padding: const EdgeInsets.only(top: 26),
    child: PillButton(
      text,
      key: ValueKey(key),
      w: w,
      h: 140,
      radius: 50,
      color: color,
      textColor: textColor,
      onClick: app.sfx.click,
      onTap: onTap,
    ),
  );

  Widget? _panelWidget() {
    switch (_panel) {
      case _Panel.none:
        return null;
      case _Panel.pause:
        return _panelBox(
          key: 'overlay-pause',
          h: 1180,
          children: [
            Label(app.t('pause'), size: 64),
            const Spacer(),
            _button(
              app.t('resume'),
              'btn-resume',
              () => setState(() => _panel = _Panel.none),
            ),
            _button(
              app.t('retry'),
              'btn-pause-retry',
              _retry,
              color: C.bgDeep,
              textColor: C.ink,
            ),
            _button(
              app.t('settings'),
              'btn-pause-settings',
              () => setState(() => _panel = _Panel.settings),
              color: C.bgDeep,
              textColor: C.ink,
            ),
            _button(
              app.t('home'),
              'btn-pause-home',
              _toHome,
              color: C.bgDeep,
              textColor: C.ink,
            ),
          ],
        );
      case _Panel.settings:
        return SettingsPanel(
          onClose: () => setState(() => _panel = _Panel.pause),
        );
      case _Panel.clear:
        return _panelBox(
          key: 'overlay-clear',
          h: 1180,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final sz in const [130.0, 180.0, 130.0])
                  Icon(
                    Icons.star_rounded,
                    size: sz,
                    color: C.gold,
                    shadows: const [Shadow(color: C.goldDark, offset: Offset(0, 6))],
                  ),
              ],
            ),
            Label(app.t('cleared'), size: 84, color: C.accentDark, weight: FontWeight.w900),
            const SizedBox(height: 20),
            Label(app.t('stage', {'n': widget.stage}), size: 44, color: C.inkSoft),
            const Spacer(),
            if (_earned > 0)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const CoinIcon(size: 84),
                  const SizedBox(width: 24),
                  Text(
                    app.t('goldGot', {'n': _earned}),
                    key: const ValueKey('gold-earned'),
                    style: textStyle(68, color: C.goldDark),
                  ),
                ],
              ),
            const Spacer(),
            _button(
              app.t('next'),
              'btn-next',
              () => _leaveClear(_goNext),
            ),
            _button(
              app.t('home'),
              'btn-clear-home',
              () => _leaveClear(_toHome),
              color: C.bgDeep,
              textColor: C.ink,
            ),
          ],
        );
      case _Panel.fail:
        final canRescue = widget.rescueItems.isNotEmpty;
        return _panelBox(
          key: 'overlay-fail',
          h: canRescue ? 1230 : 1040,
          children: [
            Label(_failTitle, size: 64, color: C.warn),
            const SizedBox(height: 24),
            Label(
              _failSub,
              size: 38,
              color: C.inkSoft,
              weight: FontWeight.w500,
              height: 1.4,
            ),
            const Spacer(),
            if (canRescue)
              _button(
                app.t('continueWithItem'),
                'btn-continue',
                _continue,
                color: C.gold,
                textColor: C.ink,
              ),
            _button(app.t('retry'), 'btn-retry', _retry),
            _button(
              app.t('home'),
              'btn-fail-home',
              _toHome,
              color: C.bgDeep,
              textColor: C.ink,
            ),
          ],
        );
      case _Panel.lives:
        return LivesPanel(app: app, empty: true, onClose: _closeLives);
      case _Panel.itemBuy:
        return ItemBuyPanel(
          app: app,
          def: app.item(_itemBuy),
          onClose: () => setState(() => _panel = _Panel.none),
          onShop: () => Navigator.of(context)
              .push(MaterialPageRoute<void>(builder: (_) => const ShopScreen()))
              .then((_) {
                if (mounted) setState(() {});
              }),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = MetaServices.of(context);
    final d = app.save.data;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        body: _withBanner(
          _withBackground(LogicalCanvas(
            background: widget.background == null
                ? C.bg
                : const Color(0x00000000),
            builder: (context, top, bottom) {
              final board = Rect.fromLTRB(
                24,
                top + 240,
                kW - 24,
                kH - bottom - 350,
              );
              final panel = _panelWidget();
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fromRect(
                    rect: board,
                    child: widget.board(context, board.size),
                  ),
                  At(
                    x: 110,
                    y: top + 120,
                    w: 150,
                    h: 150,
                    child: CircleButton(
                      key: const ValueKey('btn-pause'),
                      icon: Icons.pause_rounded,
                      tooltip: app.t('pause'),
                      onClick: app.sfx.click,
                      onTap: () {
                        if (!_ended) setState(() => _panel = _Panel.pause);
                      },
                    ),
                  ),
                  // 가운데 스테이지 캡슐 (번호 + 진행)
                  At(
                    x: kW / 2,
                    y: top + 125,
                    w: 460,
                    h: 170,
                    child: Container(
                      width: 420,
                      height: 160,
                      decoration: BoxDecoration(
                        color: const Color(0xB3162433),
                        borderRadius: BorderRadius.circular(50),
                        border: Border.all(color: const Color(0x55FFFFFF), width: 3),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Label(
                              app.t('stage', {'n': widget.stage}),
                              key: const ValueKey('stage-label'),
                              size: 52,
                              color: Colors.white,
                              weight: FontWeight.w900,
                            ),
                          ),
                          if (widget.status.isNotEmpty)
                            Label(
                              widget.status,
                              key: const ValueKey('stage-status'),
                              size: 34,
                              color: const Color(0xFFFFE08A),
                              weight: FontWeight.w700,
                            ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    right: 36,
                    top: top + 82,
                    child: GoldBadge(gold: d.gold, size: 40),
                  ),
                  // 아래 아이템 받침
                  Positioned(
                    left: 0,
                    right: 0,
                    top: kH - bottom - 320,
                    height: 300,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(36, 30, 36, 20),
                        decoration: BoxDecoration(
                          color: const Color(0x66162433),
                          borderRadius: BorderRadius.circular(70),
                          border: Border.all(color: const Color(0x44FFFFFF), width: 3),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final it in widget.items)
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 22),
                                child: Pulse(
                                  key: ValueKey('item-pulse-${it.id}'),
                                  enabled: !blocked && (it.highlight?.call() ?? false),
                                  scale: 1.14,
                                  ms: 450,
                                  child: ItemButton(
                                  key: ValueKey('item-${it.id}'),
                                  icon: app.item(it.id).icon,
                                  label: app.t('item_${it.id}'),
                                  count: d.itemCount(it.id),
                                  enabled: !blocked,
                                  labelColor: Colors.white,
                                  onTap: () => _useItem(it),
                                )),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  ?panel,
                ],
              );
            },
          )),
        ),
      ),
    );
  }

  Widget _withBackground(Widget canvas) {
    final bg = widget.background;
    if (bg == null) return canvas;
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(child: bg),
        canvas,
      ],
    );
  }
}

// 아이템 사기 패널: 다 쓴 아이템을 누르면 뜬다. 아이템 설명 + 골드로 묶음 사기.
import 'package:flutter/material.dart';

import '../economy/items.dart';
import '../meta_app.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

class ItemBuyPanel extends StatefulWidget {
  const ItemBuyPanel({
    super.key,
    required this.app,
    required this.def,
    required this.onClose,
    this.onShop,
  });
  final MetaServices app;
  final ItemDef def;
  final VoidCallback onClose;

  /// 골드가 모자랄 때 상점으로 (없으면 버튼 없음)
  final VoidCallback? onShop;

  @override
  State<ItemBuyPanel> createState() => _ItemBuyPanelState();
}

class _ItemBuyPanelState extends State<ItemBuyPanel> {
  String _msg = '';
  Color _msgColor = C.inkSoft;

  MetaServices get app => widget.app;
  ItemDef get def => widget.def;

  Future<void> _buy() async {
    if (!await app.save.buyItem(def)) {
      app.sfx.deny();
      setState(() {
        _msg = app.t('itemNoGold');
        _msgColor = C.warn;
      });
      return;
    }
    app.sfx.coin();
    app.changed();
    setState(() {
      _msg = app.t('itemBought', {
        'name': app.t('item_${def.id}'),
        'n': def.pack,
      });
      _msgColor = C.accentDark;
    });
  }

  @override
  Widget build(BuildContext context) => OverlayPanel(
    key: const ValueKey('overlay-item-buy'),
    w: 900,
    h: 1080,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(50, 60, 50, 50),
      child: Column(
        children: [
          Container(
            width: 200,
            height: 200,
            decoration: const BoxDecoration(
              color: C.bg,
              shape: BoxShape.circle,
            ),
            child: Icon(def.icon, size: 110, color: C.accentDark),
          ),
          const SizedBox(height: 30),
          Label(
            app.t('itemBuyTitle', {
              'name': app.t('item_${def.id}'),
              'n': def.pack,
            }),
            size: 56,
          ),
          const SizedBox(height: 24),
          Label(
            app.t('itemInfo_${def.id}'),
            size: 36,
            color: C.inkSoft,
            weight: FontWeight.w500,
            height: 1.4,
          ),
          const Spacer(),
          SizedBox(
            height: 60,
            child: Label(
              _msg,
              key: const ValueKey('item-buy-msg'),
              size: 38,
              color: _msgColor,
            ),
          ),
          const SizedBox(height: 16),
          PillButton(
            app.t('itemBuy', {'price': def.price}),
            key: const ValueKey('btn-item-buy'),
            w: 720,
            color: C.gold,
            textColor: C.ink,
            leading: const CoinIcon(size: 56),
            onClick: app.sfx.click,
            onTap: _buy,
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (widget.onShop != null) ...[
                PillButton(
                  app.t('shop'),
                  key: const ValueKey('btn-item-shop'),
                  w: 340,
                  color: C.bgDeep,
                  textColor: C.ink,
                  onClick: app.sfx.click,
                  onTap: widget.onShop!,
                ),
                const SizedBox(width: 30),
              ],
              PillButton(
                app.t('close'),
                key: const ValueKey('btn-item-buy-close'),
                w: 340,
                color: C.bgDeep,
                textColor: C.ink,
                onClick: app.sfx.click,
                onTap: widget.onClose,
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

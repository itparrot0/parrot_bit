import 'package:flutter/material.dart';

/// 생각 돌아보기 권유 창에서 고른 것.
typedef CheckInPromptChoice = ({bool enable, bool dontAskAgain});

/// 생각 돌아보기를 켤지 묻는 창 (앱을 열 때, 기능이 꺼져 있으면).
///
/// "다시 보지 않기"를 체크하면 어느 버튼을 누르든 다음부터 묻지 않는다. 창 밖을
/// 눌러 닫으면 null — 이번에만 넘어간 것으로 본다.
Future<CheckInPromptChoice?> showCheckInPrompt(BuildContext context) {
  return showDialog<CheckInPromptChoice>(
    context: context,
    builder: (_) => const _CheckInPromptDialog(),
  );
}

class _CheckInPromptDialog extends StatefulWidget {
  const _CheckInPromptDialog();

  @override
  State<_CheckInPromptDialog> createState() => _CheckInPromptDialogState();
}

class _CheckInPromptDialogState extends State<_CheckInPromptDialog> {
  var _dontAskAgain = false;

  void _close({required bool enable}) {
    Navigator.of(context).pop((enable: enable, dontAskAgain: _dontAskAgain));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      icon: const Icon(Icons.self_improvement),
      title: const Text('생각 돌아보기를 켤까요?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '오전·오후에 잠깐 머릿속 속도와 마음을 살펴보자고 알려 드려요. '
              '설정에서 언제든 켜고 끌 수 있어요.',
            ),
            const SizedBox(height: 8),
            CheckboxListTile(
              key: const Key('checkInPrompt.dontAskAgain'),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: const Text('다시 보지 않기'),
              value: _dontAskAgain,
              onChanged: (checked) =>
                  setState(() => _dontAskAgain = checked ?? false),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => _close(enable: false),
          child: const Text('나중에'),
        ),
        FilledButton(
          onPressed: () => _close(enable: true),
          child: const Text('켜기'),
        ),
      ],
    );
  }
}

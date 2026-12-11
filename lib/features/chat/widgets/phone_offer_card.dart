import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/aurix_colors.dart';
import '../../../core/design/aurix_tokens.dart';
import '../../../core/phone/phone_actions.dart';

/// "Call 98765 43210 [Open]" above the chat box.
class PhoneOfferCard extends ConsumerWidget {
  const PhoneOfferCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final action = ref.watch(phoneOfferProvider);
    if (action == null) return const SizedBox.shrink();
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      child: Material(
        key: const Key('phone-offer'),
        color: AurixColors.surfaceHigh,
        borderRadius: BorderRadius.circular(AurixRadius.md),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
          child: Row(
            children: [
              Icon(
                switch (action.kind) {
                  PhoneKind.call => Icons.call,
                  PhoneKind.sms => Icons.sms_outlined,
                  PhoneKind.whatsapp => Icons.chat_outlined,
                  PhoneKind.email => Icons.email_outlined,
                  PhoneKind.maps => Icons.map_outlined,
                },
                color: AurixColors.cyan,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  action.label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodyMedium,
                ),
              ),
              TextButton(
                key: const Key('phone-offer-no'),
                onPressed: ref.read(phoneOfferProvider.notifier).dismiss,
                child: const Text('No'),
              ),
              TextButton(
                key: const Key('phone-offer-open'),
                onPressed: () async {
                  ref.read(phoneOfferProvider.notifier).dismiss();
                  await runPhoneAction(context, ref, action);
                },
                child: const Text(
                  'Open',
                  style: TextStyle(
                    color: AurixColors.cyan,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../global_widget/rich_html_text.dart';
import '../../controllers/home_service_controller.dart';

const _teal = Color(0xFF0E9F8E);
const _darkTeal = Color(0xFF0E7C6B);

/// Shown when the citizen taps "Review booking" and at least one item in
/// the cart has an admin-set [HsServiceItem.importantNotes] (e.g. extra
/// charges that may apply) — one last check before they move on to the
/// address/schedule/payment screen. No-op when [items] is empty, so a cart
/// with no notes proceeds straight through, unchanged.
Future<void> showImportantNotesDialog(List<HsServiceItem> items) async {
  if (items.isEmpty) return;
  await Get.dialog(
    _ImportantNotesDialog(items: items),
    barrierDismissible: false,
  );
}

class _ImportantNotesDialog extends StatelessWidget {
  const _ImportantNotesDialog({required this.items});
  final List<HsServiceItem> items;

  @override
  Widget build(BuildContext context) {
    final single = items.length == 1;
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 26, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 560),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 24, 22, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: _teal.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.sticky_note_2_outlined,
                    color: _teal, size: 30),
              ),
              const SizedBox(height: 14),
              Text(
                'Important Notes'.tr,
                style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A)),
              ),
              const SizedBox(height: 4),
              Text(
                single
                    ? '${'Note for'.tr} ${items.first.displayName}'
                    : 'Please review before you continue'.tr,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 14),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      for (int i = 0; i < items.length; i++)
                        Padding(
                          padding: EdgeInsets.only(
                              bottom: i == items.length - 1 ? 0 : 10),
                          child: _NoteCard(item: items[i], showTitle: !single),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: () => Get.back(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _darkTeal,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  child: Text('I Understand'.tr,
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NoteCard extends StatelessWidget {
  const _NoteCard({required this.item, required this.showTitle});
  final HsServiceItem item;
  final bool showTitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F8FA),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFEDEFF2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showTitle) ...[
            Text(item.displayName,
                style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A))),
            const SizedBox(height: 6),
          ],
          RichHtmlText(item.importantNotes),
        ],
      ),
    );
  }
}

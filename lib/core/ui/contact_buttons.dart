import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Numarayı backend'deki `PhoneNumber::normalize` gibi ülke kodlu biçime çevirir; geçersizse null.
/// Ülke kodu yazılmamış yerel numaralar Türkiye (+90) kabul edilir.
String? normalizePhone(String? input) {
  final text = input?.trim() ?? '';
  if (!RegExp(r'^\+?[0-9\s().\-]{7,25}$').hasMatch(text)) return null;

  var digits = text.replaceAll(RegExp(r'\D'), '');
  if (!text.startsWith('+')) {
    if (digits.startsWith('00')) {
      digits = digits.substring(2);
    } else if (digits.startsWith('0') && digits.length == 11) {
      digits = '90${digits.substring(1)}';
    } else if (digits.startsWith('5') && digits.length == 10) {
      digits = '90$digits';
    }
  }

  return digits.length >= 8 && digits.length <= 15 && !digits.startsWith('0') ? '+$digits' : null;
}

/// Ara ve WhatsApp düğmeleri; numara geçersizse hiçbir şey çizmez.
class ContactButtons extends StatelessWidget {
  const ContactButtons(this.phone, {super.key, required this.name});

  final String? phone;

  /// Ekran okuyucuda kimin aranacağı anlaşılsın diye.
  final String name;

  Future<void> _open(BuildContext context, Uri uri) async {
    final messenger = ScaffoldMessenger.of(context);
    var opened = false;
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      // Uygulama bulunamazsa platform hata fırlatabilir; aynı mesaj gösterilir.
    }
    if (!opened && messenger.mounted) {
      messenger.showSnackBar(const SnackBar(content: Text('Bu cihazda açılamadı.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final number = normalizePhone(phone);
    if (number == null) return const SizedBox.shrink();

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton.filledTonal(
          tooltip: '$name: ara',
          icon: const Icon(Icons.call_outlined),
          onPressed: () => _open(context, Uri(scheme: 'tel', path: number)),
        ),
        const SizedBox(width: 4),
        IconButton.filledTonal(
          tooltip: '$name: WhatsApp',
          icon: const Icon(Icons.chat_outlined),
          onPressed: () => _open(context, Uri.https('wa.me', '/${number.substring(1)}')),
        ),
      ],
    );
  }
}

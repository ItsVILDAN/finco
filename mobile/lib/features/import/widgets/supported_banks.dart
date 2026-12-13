import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/app_exception.dart';
import '../../../data/remote/dto.dart';
import '../import_notifier.dart';

/// "Supported banks" section: data from `GET /banks`, logos loaded over the
/// network. Shows distinct loading / error (with retry) / empty / data states.
class SupportedBanksSection extends ConsumerWidget {
  const SupportedBanksSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final banks = ref.watch(supportedBanksProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Supported banks', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        banks.when(
          loading: () => const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: LinearProgressIndicator(),
          ),
          error: (e, _) => Card(
            child: ListTile(
              leading: Icon(Icons.cloud_off_outlined, color: theme.colorScheme.error),
              title: const Text('Could not load supported banks'),
              subtitle: Text(
                AppException.from(e).message,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: TextButton(
                key: const Key('banks_retry'),
                onPressed: () => ref.invalidate(supportedBanksProvider),
                child: const Text('Retry'),
              ),
            ),
          ),
          data: (list) => list.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text('No banks available', style: theme.textTheme.bodyMedium),
                )
              : Column(children: [for (final b in list) _BankTile(bank: b)]),
        ),
      ],
    );
  }
}

class _BankTile extends StatelessWidget {
  const _BankTile({required this.bank});
  final BankDto bank;

  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          leading: BankLogo(url: bank.logoUrl, name: bank.name),
          title: Text(bank.name),
          subtitle: Text(
            '${bank.formats.map((f) => f.toUpperCase()).join(', ')} · ${bank.country}',
          ),
        ),
      );
}

/// Bank logo through [CachedNetworkImage]: downloaded once, then served from
/// the on-device cache (so it also shows offline). A placeholder is shown while
/// loading and a bank icon if the image cannot be loaded.
class BankLogo extends StatelessWidget {
  const BankLogo({super.key, required this.url, required this.name, this.size = 40});

  final String url;
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(size * 0.3);

    Widget box(Widget child) => Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: scheme.surfaceContainerHighest, borderRadius: radius),
          child: child,
        );

    return Semantics(
      image: true,
      label: '$name logo',
      excludeSemantics: true,
      child: ClipRRect(
        borderRadius: radius,
        child: CachedNetworkImage(
          imageUrl: url,
          width: size,
          height: size,
          fit: BoxFit.cover,
          fadeInDuration: const Duration(milliseconds: 250),
          placeholder: (_, _) => box(
            SizedBox.square(
              dimension: size * 0.4,
              child: const CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
          errorWidget: (_, _, _) =>
              box(Icon(Icons.account_balance, size: size * 0.5, color: scheme.onSurfaceVariant)),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/constants/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../l10n/l10n_context.dart';
import '../../../shared/widgets/language_switcher.dart';
import '../providers/auth_providers.dart';

/// First screen after the splash. One door for everyone: students, parents,
/// teachers and the admin all start with "Login"; the account decides which
/// dashboard they land on.
class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final blocked = ref.watch(accessBlockedProvider);

    return Scaffold(
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [AppColors.maroon, AppColors.brown],
            ),
          ),
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: IntrinsicHeight(
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: Semantics(
                              container: true,
                              label: l10n.language,
                              child: const LanguageSwitcher(onDark: true),
                            ),
                          ),
                        ),
                        const Spacer(flex: 2),
                        const _LogoBadge(),
                        const SizedBox(height: 20),
                        Text(
                          AppConstants.appName,
                          textAlign: TextAlign.center,
                          style: AppTypography.cinzel(
                            fontSize: 26,
                            fontWeight: FontWeight.w700,
                            color: AppColors.parchment,
                            letterSpacing: 1.4,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          AppConstants.appTaglineSanskrit,
                          style: AppTypography.mukta(
                            fontSize: 16,
                            color: AppColors.goldLight,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          l10n.welcomeTagline,
                          textAlign: TextAlign.center,
                          style: AppTypography.poppins(
                            fontSize: 13,
                            color: AppColors.parchment.withValues(alpha: 0.75),
                          ),
                        ),
                        const Spacer(flex: 3),
                        if (blocked)
                          Container(
                            width: double.infinity,
                            margin: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              l10n.accessBlocked,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: AppColors.parchment),
                            ),
                          ),
                        _ActionSheet(l10n: l10n),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The full badge, large and unclipped (it has its own border and ribbon).
class _LogoBadge extends StatelessWidget {
  const _LogoBadge();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Vidyavardhini Classes logo',
      image: true,
      child: Image.asset('images/logo.png', width: 220, height: 220),
    );
  }
}

class _ActionSheet extends StatelessWidget {
  const _ActionSheet({required this.l10n});

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
      decoration: const BoxDecoration(
        color: AppColors.parchment,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: double.infinity,
            height: 54,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.maroon,
                foregroundColor: AppColors.parchment,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: () => context.go(Routes.login),
              icon: const Icon(Icons.login_rounded),
              label: Text(
                l10n.welcomeLogin,
                style: AppTypography.poppins(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: AppColors.parchment,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            l10n.welcomeHint,
            textAlign: TextAlign.center,
            style: AppTypography.poppins(
              fontSize: 12,
              color: AppColors.brown.withValues(alpha: 0.75),
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

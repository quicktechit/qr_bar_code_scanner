import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/quick_tech_app_theme.dart';
import '../../providers/quick_tech_auth_provider.dart';
import '../../providers/quick_tech_core_providers.dart';
import '../../providers/quick_tech_premium_provider.dart';
import '../../providers/quick_tech_sync_provider.dart';
import '../auth/quick_tech_auth_screen.dart';
import '../../providers/quick_tech_settings_provider.dart';
import '../../widgets/quick_tech_common.dart';
import '../premium/quick_tech_premium_sheet.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final st = ref.watch(settingsProvider);
    final n = ref.read(settingsProvider.notifier);
    final auth = ref.watch(authProvider);
    final sync = ref.watch(syncProvider);
    final prem = ref.watch(premiumProvider).info;

    Widget group(List<Widget> rows) => Container(
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: context.borderColor),
      ),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            rows[i],
            if (i != rows.length - 1)
              Divider(height: 1, color: context.borderColor),
          ],
        ],
      ),
    );

    Widget row(
      IconData? icon,
      Color color,
      String title,
      Widget trailing, {
      VoidCallback? onTap,
    }) => InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            if (icon != null) ...[
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            trailing,
          ],
        ),
      ),
    );

    Widget pill(String text) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: context.chipColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
      ),
    );

    Widget toggle(bool value, ValueChanged<bool> onChanged) => Switch.adaptive(
      value: value,
      activeThumbColor: AppColors.emerald,
      onChanged: onChanged,
    );

    Widget nav(String title, VoidCallback onTap, {String? trailing}) => row(
      null,
      Colors.transparent,
      title,
      trailing != null
          ? Text(trailing, style: TextStyle(fontSize: 11, color: context.muted))
          : Icon(Icons.chevron_right, size: 18, color: context.muted),
      onTap: onTap,
    );

    void info(String title, String body) => showAppSheet(
      context,
      (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          Text(
            body,
            style: TextStyle(fontSize: 12.5, height: 1.5, color: ctx.muted),
          ),
          const SizedBox(height: 16),
          SoftButton(label: 'Close', onPressed: () => Navigator.pop(ctx)),
        ],
      ),
    );

    Future<void> confirmDelete() async {
      final ctrl = TextEditingController();
      final pw = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(s.t('delete_account')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                s.t('delete_account_msg'),
                style: const TextStyle(fontSize: 12.5),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ctrl,
                obscureText: true,
                decoration: InputDecoration(labelText: s.t('password')),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(s.t('cancel')),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text),
              child: Text(
                s.t('delete'),
                style: const TextStyle(color: AppColors.rose),
              ),
            ),
          ],
        ),
      );
      ctrl.dispose();
      if (pw == null || pw.isEmpty) return;
      final ok = await ref.read(authProvider.notifier).deleteAccount(pw);
      if (!context.mounted) return;
      showToast(
        context,
        ok ? s.t('account_deleted') : (ref.read(authProvider).error ?? ''),
        type: ok ? ToastType.success : ToastType.error,
      );
    }

    Future<void> syncNow() async {
      final ok = await ref.read(syncProvider.notifier).syncNow();
      if (!context.mounted) return;
      showToast(
        context,
        ok ? s.t('synced') : (ref.read(syncProvider).error ?? ''),
        type: ok ? ToastType.success : ToastType.error,
      );
    }

    Future<void> editName() async {
      final ctrl = TextEditingController(text: auth.user?.name ?? '');
      final v = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(s.t('edit_name')),
          content: TextField(
            controller: ctrl,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(labelText: s.t('full_name')),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(s.t('cancel')),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text),
              child: Text(s.t('save')),
            ),
          ],
        ),
      );
      ctrl.dispose();
      if (v == null) return;
      final ok = await ref.read(authProvider.notifier).updateName(v);
      if (!context.mounted) return;
      showToast(
        context,
        ok ? s.t('name_updated') : (ref.read(authProvider).error ?? ''),
        type: ok ? ToastType.success : ToastType.error,
      );
    }

    Future<void> changePassword() async {
      final cur = TextEditingController();
      final nw = TextEditingController();
      final go = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(s.t('change_password')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: cur,
                obscureText: true,
                decoration: InputDecoration(labelText: s.t('current_password')),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: nw,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: s.t('new_password'),
                  helperText: s.t('pw_hint'),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(s.t('cancel')),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(s.t('save')),
            ),
          ],
        ),
      );
      final c = cur.text, n2 = nw.text;
      cur.dispose();
      nw.dispose();
      if (go != true) return;
      final ok = await ref.read(authProvider.notifier).changePassword(c, n2);
      if (!context.mounted) return;
      showToast(
        context,
        ok ? s.t('password_changed') : (ref.read(authProvider).error ?? ''),
        type: ok ? ToastType.success : ToastType.error,
      );
    }

    String premiumLabel() {
      if (!prem.isPremium) return s.t('plan_free');
      if (prem.plan == 'lifetime') return s.t('plan_lifetime');
      final d = prem.expiresAt;
      final until = d == null
          ? ''
          : ' ${s.t('renews_on')} ${d.day}/${d.month}/${d.year}';
      return '${s.t('plan_monthly')}$until';
    }

    String syncedLabel() {
      final t = sync.lastSyncedAt;
      return t == null ? s.t('never') : s.timeAgo(t);
    }

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 130),
        children: [
          Text(
            s.t('settings_title'),
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 16),

          // Pro banner
          GestureDetector(
            onTap: () => showPremiumSheet(context, ref),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                gradient: AppColors.scanGradient,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.indigo.withValues(alpha: 0.25),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.workspace_premium,
                              color: Color(0xFFFCD34D),
                              size: 18,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                st.isPro
                                    ? 'Quick QR Pro Active'
                                    : s.t('go_pro_title'),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          s.t('go_pro_sub'),
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.88),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right, color: Colors.white),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: SectionLabel(s.t('account_section')),
          ),
          if (!auth.signedIn)
            group([
              nav(
                s.t('sign_in'),
                () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const AuthScreen()),
                ),
              ),
              nav(
                s.t('sign_up'),
                () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const AuthScreen(startAsRegister: true),
                  ),
                ),
              ),
            ])
          else
            group([
              row(
                Icons.account_circle,
                AppColors.indigo,
                auth.user!.displayName,
                Flexible(
                  child: Text(
                    auth.user!.email,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: context.muted),
                  ),
                ),
                onTap: editName,
              ),
              row(
                Icons.workspace_premium,
                AppColors.amber,
                s.t('premium_status'),
                pill(premiumLabel()),
                onTap: () => showPremiumSheet(context, ref),
              ),
              row(
                Icons.cloud_sync,
                AppColors.teal,
                s.t('auto_sync'),
                toggle(st.autoSync, n.setAutoSync),
              ),
              row(
                Icons.sync,
                AppColors.emerald,
                s.t('sync_now'),
                sync.busy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(
                        '${s.t('last_synced')}: ${syncedLabel()}',
                        style: TextStyle(fontSize: 10.5, color: context.muted),
                      ),
                onTap: sync.busy ? null : syncNow,
              ),
              nav(s.t('change_password'), changePassword),
              nav(
                s.t('sign_out'),
                () => ref.read(authProvider.notifier).logout(),
              ),
              nav(
                s.t('sign_out_all'),
                () => ref.read(authProvider.notifier).logoutAll(),
              ),
              row(
                Icons.delete_forever,
                AppColors.rose,
                s.t('delete_account'),
                const SizedBox.shrink(),
                onTap: auth.busy ? null : confirmDelete,
              ),
            ]),
          if (auth.signedIn)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
              child: Text(
                sync.error ?? s.t('wifi_not_synced'),
                style: TextStyle(fontSize: 10.5, color: context.muted),
              ),
            ),
          const SizedBox(height: 18),

          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: SectionLabel(s.t('pref_section')),
          ),
          group([
            row(
              Icons.brightness_6,
              AppColors.emerald,
              s.t('pref_theme'),
              pill(st.darkMode ? 'Dark' : 'Light'),
              onTap: n.toggleTheme,
            ),
            row(
              Icons.translate,
              AppColors.indigo,
              s.t('pref_lang'),
              pill(st.lang == 'en' ? 'English' : 'বাংলা'),
              onTap: n.toggleLanguage,
            ),
            row(
              Icons.vibration,
              AppColors.teal,
              s.t('pref_vibrate'),
              toggle(st.vibrate, n.setVibrate),
            ),
            row(
              Icons.volume_up,
              const Color(0xFF0EA5E9),
              s.t('pref_beep'),
              toggle(st.beep, n.setBeep),
            ),
            row(
              Icons.insights,
              AppColors.amber,
              s.t('pref_analytics'),
              toggle(st.analyticsEnabled, n.setAnalytics),
            ),
          ]),
          const SizedBox(height: 18),

          // Local-first privacy badge
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.emerald.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: AppColors.emerald.withValues(alpha: 0.25),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppColors.emerald.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.verified_user,
                    color: AppColors.emerald,
                    size: 19,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.t('local_first_badge'),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: AppColors.emerald,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        s.t('local_first_desc'),
                        style: TextStyle(
                          fontSize: 11,
                          height: 1.35,
                          color: context.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: SectionLabel(s.t('privacy_section')),
          ),
          group([
            nav(
              s.t('privacy_policy'),
              () => info(
                'Privacy Policy',
                'Quick QR Scanner operates local-first. Camera access is used strictly for live scanning. WiFi passwords and scan history remain stored locally on your device. No account or login is required. Anonymous usage analytics (event names only, never scanned content) can be disabled in Settings.',
              ),
            ),
            nav(
              s.t('terms_use'),
              () => info(
                'Terms of Use',
                'By using Quick QR Scanner by QuickTech IT, you agree to verify scanned URLs before opening them. Premium purchases are processed securely via Google Play Billing or Apple StoreKit.',
              ),
            ),
            nav(
              s.t('support'),
              () => launchUrl(Uri.parse('mailto:support@quicktechit.com')),
              trailing: 'support@quicktechit.com',
            ),
            row(
              null,
              Colors.transparent,
              s.t('version'),
              Text(
                '1.0.0 (QuickTech IT)',
                style: TextStyle(
                  fontSize: 11,
                  fontFamily: 'monospace',
                  color: context.muted,
                ),
              ),
            ),
          ]),
        ],
      ),
    );
  }
}

// lib/core/widgets/action_text_button.dart
import 'package:flutter/material.dart';
import 'package:taam_warehouse/core/l10n/app_localizations.dart';

class ActionTextButton extends StatelessWidget {
  const ActionTextButton({
    super.key,
    required this.onPressed,
    required this.icon,
    required this.label,
    this.color,
    this.l10nKey,
    this.filled = false,
    this.backgroundColor,
    this.iconSize,
    this.fontSize,
    this.padding,
  });

  final VoidCallback? onPressed;
  final IconData icon;

  /// نص احتياطي (يُستخدم إذا لم يُحدد [l10nKey]).
  final String label;

  /// مفتاح ترجمة اختياري، إذا موجود رح يترجم حسب اللغة الحالية.
  final String? l10nKey;

  /// لون النص/الأيقونة (في حالة زر نصي)، أو لون النص (في حالة زر ملوّن).
  final Color? color;

  /// إذا كان true سيتم استخدام FilledButton بدل TextButton.
  final bool filled;

  /// لون خلفية الزر (عند [filled] = true).
  final Color? backgroundColor;

  /// تخصيص حجم الأيقونة.
  final double? iconSize;

  /// تخصيص حجم الخط.
  final double? fontSize;

  /// تخصيص Padding.
  final EdgeInsetsGeometry? padding;

  factory ActionTextButton.edit({VoidCallback? onPressed}) {
    return ActionTextButton(
      onPressed: onPressed,
      icon: Icons.edit,
      label: 'تعديل',
      l10nKey: 'action_edit',
    );
  }

  factory ActionTextButton.delete({VoidCallback? onPressed}) {
    return ActionTextButton(
      onPressed: onPressed,
      icon: Icons.delete,
      label: 'حذف',
      l10nKey: 'action_delete',
      color: Colors.red,
    );
  }

  factory ActionTextButton.view({VoidCallback? onPressed}) {
    return ActionTextButton(
      onPressed: onPressed,
      icon: Icons.visibility,
      label: 'عرض',
      l10nKey: 'action_view',
    );
  }

  factory ActionTextButton.print({VoidCallback? onPressed}) {
    return ActionTextButton(
      onPressed: onPressed,
      icon: Icons.print,
      label: 'طباعة',
      l10nKey: 'action_print',
    );
  }

  factory ActionTextButton.save({VoidCallback? onPressed}) {
    return ActionTextButton(
      onPressed: onPressed,
      icon: Icons.save,
      label: 'حفظ',
      l10nKey: 'action_save',
    );
  }

  factory ActionTextButton.close({VoidCallback? onPressed}) {
    return ActionTextButton(
      onPressed: onPressed,
      icon: Icons.close,
      label: 'إغلاق',
      l10nKey: 'action_close',
    );
  }

  factory ActionTextButton.back({VoidCallback? onPressed}) {
    return ActionTextButton(
      onPressed: onPressed,
      icon: Icons.arrow_back,
      label: 'رجوع',
      l10nKey: 'action_back',
    );
  }

  factory ActionTextButton.finish({VoidCallback? onPressed}) {
    return ActionTextButton(
      onPressed: onPressed,
      icon: Icons.check_circle_outline_rounded,
      label: 'إنهاء',
      l10nKey: 'action_finish',
      filled: true,
      backgroundColor: Colors.green,
      color: Colors.white,
      iconSize: 20,
      fontSize: 15,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    );
  }

  factory ActionTextButton.pdf({VoidCallback? onPressed}) {
    return ActionTextButton(
      onPressed: onPressed,
      icon: Icons.picture_as_pdf,
      label: 'PDF',
      l10nKey: 'action_pdf',
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final text = (l10nKey != null) ? l10n.t(l10nKey!) : label;

    final effectiveIconSize = iconSize ?? 18;
    final effectiveTextStyle = TextStyle(
      fontWeight: FontWeight.w800,
      fontSize: fontSize,
    );

    if (filled) {
      return FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: backgroundColor ?? scheme.primary,
          foregroundColor: color ?? scheme.onPrimary,
          textStyle: effectiveTextStyle,
          padding: padding ?? const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          visualDensity: VisualDensity.standard,
        ),
        onPressed: onPressed,
        icon: Icon(icon, size: effectiveIconSize),
        label: Text(text),
      );
    }

    return TextButton.icon(
      style: TextButton.styleFrom(
        foregroundColor: color ?? scheme.primary,
        textStyle: effectiveTextStyle,
        visualDensity: VisualDensity.compact,
        padding: padding,
      ),
      onPressed: onPressed,
      icon: Icon(icon, size: effectiveIconSize),
      label: Text(text),
    );
  }
}

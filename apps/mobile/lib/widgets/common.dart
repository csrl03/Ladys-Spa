import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/models.dart';
import '../core/theme.dart';
import '../data/format.dart' as fmt;
import '../data/site.dart';

// ---------------------------------------------------------------------------
// Brand
// ---------------------------------------------------------------------------
class LogoMedallion extends StatelessWidget {
  const LogoMedallion({super.key, this.size = 44, this.glow = true, this.onDark = false});

  final double size;
  final bool glow;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: glow
            ? [
                BoxShadow(
                  color: (onDark ? AppColors.neonPink : AppColors.primary).withValues(alpha: onDark ? 0.45 : 0.28),
                  blurRadius: size * 0.45,
                  spreadRadius: size * 0.02,
                ),
              ]
            : null,
      ),
      child: ClipOval(
        child: Image.asset(
          'assets/images/logo-circle.png',
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Container(
            color: AppColors.primary,
            alignment: Alignment.center,
            child: Icon(Icons.spa_outlined, color: Colors.white, size: size * 0.5),
          ),
        ),
      ),
    );
  }
}

class BrandLockup extends StatelessWidget {
  const BrandLockup({super.key, this.compact = false, this.onDark = false, this.logoSize = 46});

  final bool compact;
  final bool onDark;
  final double logoSize;

  @override
  Widget build(BuildContext context) {
    final ink = onDark ? Colors.white : AppColors.ink;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        LogoMedallion(size: logoSize, onDark: onDark),
        SizedBox(width: compact ? 10 : 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              "Lady's Spa",
              style: AppType.display(
                size: compact ? 23 : 26,
                weight: FontWeight.w600,
                height: 1.0,
                color: ink,
              ),
            ),
            if (!compact)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  "NAIL ATELIER",
                  style: AppType.manrope(
                    size: 9,
                    weight: FontWeight.w700,
                    letterSpacing: 2.2,
                    color: onDark ? Colors.white70 : AppColors.primary,
                    height: 1.2,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Buttons
// ---------------------------------------------------------------------------
enum SpaButtonVariant { primary, outline, neon, ghostLight, ghostDark, dangerSoft, soft, dark }

enum SpaButtonSize { sm, md, lg }

class SpaButton extends StatelessWidget {
  const SpaButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.trailingIcon,
    this.variant = SpaButtonVariant.primary,
    this.size = SpaButtonSize.md,
    this.expanded = false,
    this.loading = false,
    this.enabled = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final IconData? trailingIcon;
  final SpaButtonVariant variant;
  final SpaButtonSize size;
  final bool expanded;
  final bool loading;
  final bool enabled;

  double get _height => switch (size) { SpaButtonSize.sm => 42, SpaButtonSize.md => 50, SpaButtonSize.lg => 56 };
  double get _fontSize => switch (size) { SpaButtonSize.sm => 13, SpaButtonSize.md => 14.5, SpaButtonSize.lg => 15.5 };
  double get _iconSize => switch (size) { SpaButtonSize.sm => 16, SpaButtonSize.md => 18, SpaButtonSize.lg => 19 };
  double get _padH => switch (size) { SpaButtonSize.sm => 16, SpaButtonSize.md => 22, SpaButtonSize.lg => 26 };

  @override
  Widget build(BuildContext context) {
    final interactive = enabled && !loading && onPressed != null;
    Color? bg;
    Color fg = Colors.white;
    Gradient? gradient;
    Border? border;
    List<BoxShadow>? shadow;
    switch (variant) {
      case SpaButtonVariant.primary:
        bg = AppColors.primary;
        shadow = [
          BoxShadow(color: AppColors.primary.withValues(alpha: 0.32), blurRadius: 22, offset: const Offset(0, 10)),
        ];
      case SpaButtonVariant.outline:
        bg = Colors.transparent;
        fg = AppColors.ink;
        border = Border.all(color: AppColors.ink.withValues(alpha: 0.16), width: 1.4);
      case SpaButtonVariant.neon:
        gradient = const LinearGradient(colors: [AppColors.neonPink, AppColors.neonViolet]);
        shadow = [
          BoxShadow(color: AppColors.neonPink.withValues(alpha: 0.42), blurRadius: 28, offset: const Offset(0, 12)),
        ];
      case SpaButtonVariant.ghostLight:
        bg = Colors.white.withValues(alpha: 0.06);
        fg = Colors.white;
        border = Border.all(color: Colors.white.withValues(alpha: 0.24), width: 1.2);
      case SpaButtonVariant.ghostDark:
        bg = Colors.transparent;
        fg = AppColors.ink;
      case SpaButtonVariant.dangerSoft:
        bg = const Color(0xFFFBE4E6);
        fg = const Color(0xFFB23A48);
      case SpaButtonVariant.soft:
        bg = AppColors.blush;
        fg = AppColors.ink;
        border = Border.all(color: AppColors.rose, width: 1.2);
      case SpaButtonVariant.dark:
        bg = AppColors.ink;
        fg = AppColors.cream;
    }
    final radius = BorderRadius.circular(999);
    final content = Row(
      mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (loading)
          SizedBox(
            width: _iconSize,
            height: _iconSize,
            child: CircularProgressIndicator(strokeWidth: 2.2, color: fg),
          )
        else if (icon != null)
          Icon(icon, size: _iconSize, color: fg),
        if (loading || icon != null) SizedBox(width: size == SpaButtonSize.sm ? 7 : 9),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppType.manrope(
              size: _fontSize,
              weight: FontWeight.w700,
              color: fg,
              height: 1.2,
              letterSpacing: 0.1,
            ),
          ),
        ),
        if (trailingIcon != null) ...[
          SizedBox(width: size == SpaButtonSize.sm ? 6 : 8),
          Icon(trailingIcon, size: _iconSize - 2, color: fg),
        ],
      ],
    );

    final button = Opacity(
      opacity: interactive ? 1 : 0.5,
      child: Container(
        height: _height,
        decoration: BoxDecoration(borderRadius: radius, boxShadow: interactive ? shadow : null),
        child: Material(
          color: bg ?? Colors.transparent,
          shape: StadiumBorder(side: border?.top ?? BorderSide.none),
          clipBehavior: Clip.antiAlias,
          child: Ink(
            decoration: BoxDecoration(
              gradient: gradient,
              borderRadius: radius,
            ),
            child: InkWell(
              onTap: interactive ? onPressed : null,
              customBorder: const StadiumBorder(),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: _padH),
                child: content,
              ),
            ),
          ),
        ),
      ),
    );

    if (expanded) return SizedBox(width: double.infinity, child: button);
    return button;
  }
}

// ---------------------------------------------------------------------------
// Pills, alerts, eyebrows
// ---------------------------------------------------------------------------
class Pill extends StatelessWidget {
  const Pill({
    super.key,
    required this.label,
    this.color,
    this.background,
    this.icon,
    this.fontSize = 12,
    this.padding = const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
  });

  final String label;
  final Color? color;
  final Color? background;
  final IconData? icon;
  final double fontSize;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final fg = color ?? AppColors.primaryDark;
    return Container(
      padding: padding,
      decoration: BoxDecoration(color: background ?? AppColors.primarySoft, borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: fontSize + 2, color: fg), const SizedBox(width: 5)],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.manrope(size: fontSize, weight: FontWeight.w700, color: fg, height: 1.25),
            ),
          ),
        ],
      ),
    );
  }
}

class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.status, this.fontSize = 12});
  final AppointmentStatus status;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final meta = fmt.kStatusMeta[status]!;
    return Pill(
      label: meta.label,
      color: Color(meta.fg),
      background: Color(meta.bg),
      fontSize: fontSize,
    );
  }
}

enum AlertKind { error, success, info, warning }

class AlertBox extends StatelessWidget {
  const AlertBox({super.key, required this.message, this.kind = AlertKind.info, this.action, this.actionLabel});

  final String message;
  final AlertKind kind;
  final VoidCallback? action;
  final String? actionLabel;

  @override
  Widget build(BuildContext context) {
    late final Color bg;
    late final Color fg;
    late final IconData icon;
    switch (kind) {
      case AlertKind.error:
        bg = const Color(0xFFFBE4E6);
        fg = const Color(0xFF9E2A39);
        icon = Icons.error_outline_rounded;
      case AlertKind.success:
        bg = const Color(0xFFDFF5EC);
        fg = const Color(0xFF1F7A5C);
        icon = Icons.check_circle_outline_rounded;
      case AlertKind.info:
        bg = AppColors.blush;
        fg = AppColors.inkSoft;
        icon = Icons.info_outline_rounded;
      case AlertKind.warning:
        bg = const Color(0xFFFFF4DD);
        fg = const Color(0xFF8A5A12);
        icon = Icons.warning_amber_rounded;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 18, color: fg),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              message,
              style: AppType.manrope(size: 13.5, color: fg, height: 1.45, weight: FontWeight.w600),
            ),
          ),
          if (action != null && actionLabel != null)
            TextButton(
              onPressed: action,
              style: TextButton.styleFrom(
                foregroundColor: fg,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(0, 32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(actionLabel!, style: AppType.manrope(size: 13, weight: FontWeight.w800, color: fg)),
            ),
        ],
      ),
    );
  }
}

class Eyebrow extends StatelessWidget {
  const Eyebrow(this.text, {super.key, this.color, this.line = true, this.center = false});

  final String text;
  final Color? color;
  final bool line;
  final bool center;

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppColors.primary;
    final label = Text(
      text.toUpperCase(),
      style: AppType.eyebrow(color: c),
    );
    if (center) {
      return Center(child: label);
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (line) ...[
          Container(width: 22, height: 1.5, color: c.withValues(alpha: 0.55)),
          const SizedBox(width: 10),
        ],
        Flexible(child: label),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Cards & containers
// ---------------------------------------------------------------------------
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.color = Colors.white,
    this.borderColor = AppColors.rose,
    this.radius = 24,
    this.shadow = true,
    this.onTap,
    this.gradient,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;
  final Color borderColor;
  final double radius;
  final bool shadow;
  final VoidCallback? onTap;
  final Gradient? gradient;

  @override
  Widget build(BuildContext context) {
    final br = BorderRadius.circular(radius);
    final box = DecoratedBox(
      decoration: BoxDecoration(
        color: gradient == null ? color : null,
        gradient: gradient,
        borderRadius: br,
        border: Border.all(color: borderColor, width: 1),
        boxShadow: shadow ? kCardShadow : null,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: br,
        clipBehavior: Clip.antiAlias,
        child: onTap == null
            ? Padding(padding: padding, child: child)
            : InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
      ),
    );
    return box;
  }
}

class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.radius = 26,
    this.glowColor,
    this.borderColor,
    this.color,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? glowColor;
  final Color? borderColor;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: color ?? Colors.white.withValues(alpha: 0.055),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor ?? Colors.white.withValues(alpha: 0.12), width: 1),
        boxShadow: glowColor == null
            ? null
            : [BoxShadow(color: glowColor!.withValues(alpha: 0.28), blurRadius: 44, spreadRadius: -6)],
      ),
      padding: padding,
      child: child,
    );
  }
}

// ---------------------------------------------------------------------------
// Inputs
// ---------------------------------------------------------------------------
class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.label,
    this.controller,
    this.hint,
    this.errorText,
    this.helperText,
    this.keyboardType,
    this.maxLines = 1,
    this.maxLength,
    this.prefixText,
    this.suffixText,
    this.obscureText = false,
    this.onChanged,
    this.textCapitalization = TextCapitalization.none,
    this.inputFormatters,
    this.enabled = true,
    this.autofillHints,
    this.onFieldSubmitted,
    this.focusNode,
    this.required = false,
    this.optional = false,
    this.textInputAction,
    this.maxLengthEnforcement,
  });

  final String label;
  final TextEditingController? controller;
  final String? hint;
  final String? errorText;
  final String? helperText;
  final TextInputType? keyboardType;
  final int maxLines;
  final int? maxLength;
  final String? prefixText;
  final String? suffixText;
  final bool obscureText;
  final ValueChanged<String>? onChanged;
  final TextCapitalization textCapitalization;
  final List<TextInputFormatter>? inputFormatters;
  final bool enabled;
  final Iterable<String>? autofillHints;
  final ValueChanged<String>? onFieldSubmitted;
  final FocusNode? focusNode;
  final bool required;
  final bool optional;
  final TextInputAction? textInputAction;
  final MaxLengthEnforcement? maxLengthEnforcement;

  @override
  Widget build(BuildContext context) {
    final hasError = errorText != null && errorText!.isNotEmpty;
    final dangerBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AppColors.danger, width: 1.6),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(
              child: Text(
                label,
                style: AppType.manrope(size: 13, weight: FontWeight.w700, color: AppColors.ink, height: 1.3),
              ),
            ),
            if (required)
              Text(' *', style: AppType.manrope(size: 13, weight: FontWeight.w700, color: AppColors.primary, height: 1.3)),
            if (optional)
              Text(
                '  (opcional)',
                style: AppType.manrope(size: 12.5, weight: FontWeight.w500, color: AppColors.muted, height: 1.3),
              ),
          ],
        ),
        const SizedBox(height: 7),
        TextField(
          controller: controller,
          enabled: enabled,
          focusNode: focusNode,
          obscureText: obscureText,
          keyboardType: keyboardType,
          maxLines: obscureText ? 1 : maxLines,
          maxLength: maxLength,
          maxLengthEnforcement: maxLengthEnforcement,
          onChanged: onChanged,
          onSubmitted: onFieldSubmitted,
          textCapitalization: textCapitalization,
          inputFormatters: inputFormatters,
          autofillHints: autofillHints,
          textInputAction: textInputAction,
          style: AppType.manrope(size: 15, color: AppColors.ink, height: 1.4, weight: FontWeight.w500),
          decoration: InputDecoration(
            hintText: hint,
            prefixText: prefixText,
            suffixText: suffixText,
            prefixStyle: AppType.manrope(size: 15, color: AppColors.inkSoft, weight: FontWeight.w600),
            suffixStyle: AppType.manrope(size: 15, color: AppColors.muted, weight: FontWeight.w600),
            enabledBorder: hasError ? dangerBorder : null,
            focusedBorder: hasError
                ? OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: AppColors.danger, width: 1.9),
                  )
                : null,
          ),
        ),
        if (hasError)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 2),
            child: Text(
              errorText!,
              style: AppType.manrope(size: 12.5, color: AppColors.danger, height: 1.4, weight: FontWeight.w600),
            ),
          )
        else if (helperText != null)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 2),
            child: Text(
              helperText!,
              style: AppType.manrope(size: 12, color: AppColors.muted, height: 1.4),
            ),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Reference images
// ---------------------------------------------------------------------------
class ReferenceThumb extends StatelessWidget {
  const ReferenceThumb({super.key, required this.reference, this.size = 58, this.radius = 12, this.onTap});

  final AppointmentReference reference;
  final double size;
  final double radius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    Widget fallback() => Container(
          width: size,
          height: size,
          color: AppColors.blush,
          alignment: Alignment.center,
          child: Icon(Icons.image_outlined, size: size * 0.4, color: AppColors.muted),
        );

    Widget? image;
    final url = reference.url;
    final path = reference.path;
    if (url != null && url.startsWith('http')) {
      image = Image.network(
        url,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => fallback(),
        loadingBuilder: (context, child, progress) => progress == null
            ? child
            : Container(
                width: size,
                height: size,
                color: AppColors.blush,
                alignment: Alignment.center,
                child: const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
                ),
              ),
      );
    } else if (path != null && path.isNotEmpty && !path.startsWith('http')) {
      final file = File(path);
      if (file.existsSync()) {
        image = Image.file(
          file,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => fallback(),
        );
      }
    }

    final child = ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(width: size, height: size, child: image ?? fallback()),
    );
    if (onTap == null) return child;
    return InkWell(onTap: onTap, borderRadius: BorderRadius.circular(radius), child: child);
  }
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------
void showAppSnack(BuildContext context, String message) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message), duration: const Duration(milliseconds: 2600)));
}

/// WhatsApp placeholder: no extra packages are bundled, so the wa.me link with
/// the prefilled Spanish message is copied to the clipboard and shown to the user.
Future<void> openWhatsAppPlaceholder(BuildContext context, String message) async {
  final url = whatsappUrl(message);
  try {
    await Clipboard.setData(ClipboardData(text: url));
  } catch (_) {
    // Clipboard unavailable (e.g. tests): still show the link to the user.
  }
  if (!context.mounted) return;
  showAppSnack(context, 'WhatsApp ${Site.whatsappDisplay} · Enlace copiado: $url');
}

/// Press feedback scale wrapper for tappable cards.
class PressableScale extends StatefulWidget {
  const PressableScale({super.key, required this.child, this.onTap, this.scale = 0.97});
  final Widget child;
  final VoidCallback? onTap;
  final double scale;

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onTapDown: widget.onTap == null ? null : (_) => setState(() => _down = true),
      onTapUp: widget.onTap == null ? null : (_) => setState(() => _down = false),
      onTapCancel: widget.onTap == null ? null : () => setState(() => _down = false),
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        duration: const Duration(milliseconds: 130),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

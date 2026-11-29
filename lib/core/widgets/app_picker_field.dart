import 'package:flutter/material.dart';
import 'package:tutoring/core/theme/app_colors.dart';
import 'package:tutoring/core/theme/app_tokens.dart';

/// A row that looks like an input but opens a picker: icon, label, and the
/// chosen value at the end. Without a value it shows [placeholder]; with
/// [onClear] a chosen value gets a × button.
class AppPickerField extends StatelessWidget {
  const AppPickerField({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
    this.placeholder = '없음',
    this.onClear,
    this.clearTooltip,
  });

  final IconData icon;
  final String label;

  /// The chosen value as text, or null when nothing is chosen.
  final String? value;
  final String placeholder;
  final VoidCallback? onTap;
  final VoidCallback? onClear;
  final String? clearTooltip;

  @override
  Widget build(BuildContext context) {
    final chosen = value;
    final canClear = chosen != null && onClear != null;
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: AppColors.border),
        borderRadius: BorderRadius.circular(AppRadius.field),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        hoverColor: AppColors.softGray,
        mouseCursor:
            onTap == null ? SystemMouseCursors.basic : SystemMouseCursors.click,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.only(left: 16, right: 4),
            child: Row(
              children: [
                Icon(icon, size: 20, color: AppColors.textSecondary),
                const SizedBox(width: 12),
                Text(
                  label,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    chosen ?? placeholder,
                    textAlign: TextAlign.end,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color:
                          chosen == null
                              ? AppColors.textFaint
                              : AppColors.homeInk,
                      fontSize: 15,
                      fontWeight:
                          chosen == null ? FontWeight.w400 : FontWeight.w600,
                    ),
                  ),
                ),
                if (canClear)
                  IconButton(
                    tooltip: clearTooltip,
                    onPressed: onClear,
                    icon: const Icon(Icons.close, size: 18),
                    color: AppColors.textSecondary,
                  )
                else
                  const SizedBox(
                    width: 48,
                    child: Icon(
                      Icons.chevron_right,
                      size: 20,
                      color: AppColors.textFaint,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

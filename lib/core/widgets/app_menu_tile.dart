import 'package:flutter/material.dart';
import 'package:tutoring/core/theme/app_colors.dart';
import 'package:tutoring/core/theme/app_tokens.dart';

/// Navigation entry for class menus (drawer and sidebar). Shows a hover
/// tint and a pointer cursor on mouse devices and is at least 48 tall.
class AppMenuTile extends StatelessWidget {
  const AppMenuTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.subtitle,
    this.trailing,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool selected;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.homeBrown : AppColors.homeInk;
    return ListTile(
      leading: Icon(
        icon,
        color: selected ? AppColors.homeBrown : AppColors.textSecondary,
      ),
      title: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
      subtitle:
          subtitle == null
              ? null
              : Text(
                subtitle!,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
              ),
      trailing: trailing,
      selected: selected,
      selectedColor: AppColors.homeBrown,
      selectedTileColor: AppColors.coralSoft,
      hoverColor: AppColors.softGray,
      mouseCursor: SystemMouseCursors.click,
      minTileHeight: AppLayout.minTouchHeight,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      onTap: onTap,
    );
  }
}

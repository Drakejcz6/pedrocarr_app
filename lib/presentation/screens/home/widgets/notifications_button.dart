import 'package:flutter/material.dart';

import '../../../../core/config/app_theme.dart';

/// Botón de campana con badge de notificaciones no leídas.
///
/// El badge es circular, mínimo 20×20, con `99+` cuando excede 99.
/// No muestra nada cuando [unreadCount] es 0.
class NotificationsButton extends StatelessWidget {
  const NotificationsButton({
    super.key,
    required this.unreadCount,
    required this.onTap,
  });

  final int unreadCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Material(
          color: AppColors.surfaceInput,
          shape: const CircleBorder(
            side: BorderSide(color: AppColors.outline),
          ),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: const SizedBox(
              width: 40,
              height: 40,
              child: Icon(
                Icons.notifications_outlined,
                size: 20,
                color: AppColors.onSurface,
              ),
            ),
          ),
        ),
        if (unreadCount > 0)
          Positioned(
            top: -4,
            right: -4,
            child: Container(
              constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
              padding: const EdgeInsets.symmetric(horizontal: 5),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.primary,
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppColors.surfaceHeader,
                  width: 2,
                ),
              ),
              child: Text(
                unreadCount > 99 ? '99+' : '$unreadCount',
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  height: 1,
                  color: AppColors.onSurface,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

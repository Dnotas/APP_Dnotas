import 'dart:io';
import 'package:flutter/material.dart';
import '../services/update_service.dart';

class UpdateDialog extends StatelessWidget {
  final UpdateInfo updateInfo;
  final VoidCallback? onSkip;

  const UpdateDialog({
    Key? key,
    required this.updateInfo,
    this.onSkip,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      title: Row(
        children: [
          Icon(
            Icons.system_update,
            color: Theme.of(context).primaryColor,
            size: 28,
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Nova Atualização',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Uma nova versão do DNOTAS está disponível!',
            style: TextStyle(
              fontSize: 16,
              color: Colors.grey[700],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).primaryColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Nova versão:',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(
                  updateInfo.versionName,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).primaryColor,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
          ),
          if (updateInfo.releaseNotes != null && updateInfo.releaseNotes!.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Text(
              'Novidades:',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey[300]!),
              ),
              child: Text(
                updateInfo.releaseNotes!,
                style: const TextStyle(fontSize: 14),
              ),
            ),
          ],
          if (updateInfo.isRequired) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.orange[50],
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.orange[300]!),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.warning,
                    color: Colors.orange[700],
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Esta atualização é obrigatória',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: Colors.deepOrange,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
      actions: [
        if (!updateInfo.isRequired && onSkip != null)
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              onSkip!();
            },
            child: Text(
              'Mais tarde',
              style: TextStyle(
                color: Colors.grey[600],
              ),
            ),
          ),
        ElevatedButton.icon(
          onPressed: () async {
            Navigator.of(context).pop();
            await _handleUpdate(context);
          },
          icon: Icon(
            Platform.isIOS ? Icons.store : Icons.shop,
            size: 20,
          ),
          label: Text(
            Platform.isIOS ? 'Abrir App Store' : 'Abrir Play Store',
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: Theme.of(context).primaryColor,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _handleUpdate(BuildContext context) async {
    final updateService = UpdateService();
    final success = await updateService.openStore(updateInfo.storeUrl);
    
    if (!success) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Erro ao abrir a loja. Tente novamente.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  /// Método estático para mostrar o dialog facilmente
  static Future<void> show(
    BuildContext context,
    UpdateInfo updateInfo, {
    VoidCallback? onSkip,
  }) async {
    return showDialog<void>(
      context: context,
      barrierDismissible: !updateInfo.isRequired,
      builder: (BuildContext context) {
        return UpdateDialog(
          updateInfo: updateInfo,
          onSkip: onSkip,
        );
      },
    );
  }
}
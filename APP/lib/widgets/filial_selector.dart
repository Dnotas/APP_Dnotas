import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/theme/tokens.dart';
import '../providers/auth_provider.dart';

class FilialSelector extends StatelessWidget {
  const FilialSelector({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthProvider>(
      builder: (context, authProvider, child) {
        final user = authProvider.currentUser;
        
        // Sempre mostra o seletor (mesmo sem filiais para teste)
        if (user == null) {
          return const SizedBox.shrink();
        }
        
        // Se não tem filiais, mostra apenas como indicativo visual
        final hasFiliais = user.filiais != null && user.filiais!.isNotEmpty;

        return PopupMenuButton<String>(
          icon: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: DnColors.surfaceRaised,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  authProvider.selectedFilial != null
                      ? CupertinoIcons.bag_fill
                      : CupertinoIcons.building_2_fill,
                  color: DnColors.textPrimary,
                  size: 15,
                ),
                const SizedBox(width: 6),
                Text(
                  authProvider.selectedFilial != null ? 'Filial' : 'Matriz',
                  style: const TextStyle(
                    color: DnColors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 2),
                Icon(
                  hasFiliais ? CupertinoIcons.chevron_down : CupertinoIcons.info,
                  color: DnColors.textSecondary,
                  size: 13,
                ),
              ],
            ),
          ),
          enabled: true, // Sempre habilitado para debug
          tooltip: 'Trocar entre Matriz e Filiais',
          offset: const Offset(0, 40),
          onSelected: (value) {
            if (value == 'debug') {
              // Mostrar debug das filiais
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Debug: ${user.filiais?.length ?? 0} filiais carregadas\nFiliais: ${user.filiais?.toString() ?? "null"}',
                    style: const TextStyle(color: DnColors.onAction),
                  ),
                  backgroundColor: DnColors.action,
                  duration: const Duration(seconds: 4),
                ),
              );
              return;
            }
            
            if (value == 'matriz') {
              authProvider.selectFilial(null);
            } else {
              // Encontrar a filial pelo CNPJ
              final filial = user.filiais!.firstWhere(
                (f) => f['cnpj'] == value,
              );
              authProvider.selectFilial(filial);
            }
            
            // Mostrar feedback visual
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  value == 'matriz'
                    ? 'Trocado para Matriz'
                    : 'Trocado para ${user.filiais!.firstWhere((f) => f['cnpj'] == value)['nome']}',
                  style: const TextStyle(color: DnColors.onAction),
                ),
                duration: const Duration(seconds: 2),
                backgroundColor: DnColors.success,
              ),
            );
          },
          itemBuilder: (context) => [
            // Opção Matriz
            PopupMenuItem(
              value: 'matriz',
              child: Container(
                decoration: BoxDecoration(
                  color: authProvider.selectedFilial == null ? DnColors.surfaceRaised : null,
                  borderRadius: BorderRadius.circular(8),
                ),
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                child: Row(
                  children: [
                    Icon(
                      CupertinoIcons.building_2_fill,
                      color: authProvider.selectedFilial == null ? DnColors.textPrimary : DnColors.textSecondary,
                      size: 20,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Matriz',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: authProvider.selectedFilial == null ? DnColors.textPrimary : DnColors.textSecondary,
                            ),
                          ),
                          Text(
                            user.nomeEmpresa ?? 'Empresa',
                            style: const TextStyle(fontSize: 12, color: DnColors.textSecondary),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    if (authProvider.selectedFilial == null)
                      const Icon(CupertinoIcons.checkmark_alt, color: DnColors.textPrimary, size: 18),
                  ],
                ),
              ),
            ),
            
            // Se tem filiais, mostra divisor e filiais
            if (hasFiliais) ...[
              const PopupMenuDivider(),
              
              // Opções de Filiais
              ...user.filiais!.map<PopupMenuEntry<String>>((filial) {
              final isSelected = authProvider.selectedFilial != null && 
                                authProvider.selectedFilial!['cnpj'] == filial['cnpj'];
              
              return PopupMenuItem<String>(
                value: filial['cnpj'],
                child: Container(
                  decoration: BoxDecoration(
                    color: isSelected ? DnColors.surfaceRaised : null,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                  child: Row(
                    children: [
                      Icon(
                        CupertinoIcons.bag_fill,
                        color: isSelected ? DnColors.textPrimary : DnColors.textSecondary,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              filial['nome'] ?? 'Filial',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: isSelected ? DnColors.textPrimary : DnColors.textSecondary,
                              ),
                            ),
                            Text(
                              _formatCnpj(filial['cnpj'] ?? ''),
                              style: const TextStyle(fontSize: 12, color: DnColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      if (isSelected)
                        const Icon(CupertinoIcons.checkmark_alt, color: DnColors.textPrimary, size: 18),
                    ],
                  ),
                ),
              );
            }).toList(),
            ],

            // Se não tem filiais, mostra opção informativa
            if (!hasFiliais)
              PopupMenuItem(
                value: 'debug',
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                  child: Row(
                    children: [
                      const Icon(CupertinoIcons.info, color: DnColors.textSecondary, size: 20),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Nenhuma filial cadastrada',
                          style: const TextStyle(fontSize: 12, color: DnColors.textSecondary),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  String _formatCnpj(String cnpj) {
    if (cnpj.length != 14) return cnpj;
    return '${cnpj.substring(0, 2)}.${cnpj.substring(2, 5)}.${cnpj.substring(5, 8)}/${cnpj.substring(8, 12)}-${cnpj.substring(12)}';
  }
}
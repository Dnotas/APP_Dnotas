import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:async';
import '../core/theme/tokens.dart';
import '../features/marketplace/data/marketplace_repository.dart';
import '../features/marketplace/ui/widgets/resumo_vendas_marketplace.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import '../widgets/resumo_vendas_loja.dart';
import 'calendar_report_screen.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  bool _verMarketplace = true;

  List<Map<String, dynamic>> _solicitacoesRelatorios = [];
  bool _isLoadingSolicitacoes = false;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _loadSolicitacoes();

    // Timer para atualizar solicitações a cada 30 segundos
    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (timer) {
      _loadSolicitacoes();
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadSolicitacoes() async {
    setState(() {
      _isLoadingSolicitacoes = true;
    });

    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final cnpj = authProvider.currentUser?.cnpj;
      final token = authProvider.token;
      
      print('DEBUG: Carregando solicitações para CNPJ: $cnpj');
      
      if (cnpj != null) {
        final solicitacoes = await ApiService.getSolicitacoesRelatorios(cnpj, token);
        print('DEBUG: Solicitações recebidas: ${solicitacoes.length}');
        print('DEBUG: Dados: $solicitacoes');
        setState(() {
          _solicitacoesRelatorios = solicitacoes;
        });
      }
    } catch (e) {
      print('Erro ao carregar solicitações: $e');
    } finally {
      setState(() {
        _isLoadingSolicitacoes = false;
      });
    }
  }

  Future<void> _openCalendar() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const CalendarReportScreen(),
      ),
    );
    
    // Se retornou true, significa que foi feita uma solicitação
    if (result == true) {
      print('DEBUG: Solicitação criada, recarregando lista...');
      _loadSolicitacoes(); // Recarrega as solicitações
    }
  }

  Widget _seletorLojaMarketplace() {
    Widget segmento(String texto, bool ativo, VoidCallback onToque) => Expanded(
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onToque,
              borderRadius: BorderRadius.circular(9),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: ativo ? DnColors.surfaceRaised : Colors.transparent,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  texto,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: ativo ? FontWeight.w600 : FontWeight.w500,
                    color: ativo ? DnColors.textPrimary : DnColors.textSecondary,
                  ),
                ),
              ),
            ),
          ),
        );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(color: DnColors.surface, borderRadius: BorderRadius.circular(11)),
        child: Row(
          children: [
            segmento('Marketplace', _verMarketplace, () => setState(() => _verMarketplace = true)),
            segmento('Loja', !_verMarketplace, () => setState(() => _verMarketplace = false)),
          ],
        ),
      ),
    );
  }

  Widget _corpoMarketplace() {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final cnpj = (authProvider.currentCnpj ?? '').replaceAll(RegExp(r'\D'), '');
    if (cnpj.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text(
            'Nenhuma empresa selecionada.',
            textAlign: TextAlign.center,
            style: TextStyle(color: DnColors.textSecondary),
          ),
        ),
      );
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: ResumoVendasMarketplace(cnpj: cnpj, repo: context.read<MarketplaceRepository>()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.currentUser;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Image.asset(
              'assets/images/logo_dnotas.png',
              height: 20,
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) {
                return const Icon(Icons.business, color: DnColors.textPrimary, size: 16);
              },
            ),
            const SizedBox(width: 12),
            Text(
              user?.nomeEmpresa ?? 'DNOTAS',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 16),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.analytics, size: 16),
                const SizedBox(width: 4),
                Text(
                  'Relatórios',
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        ],
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: Column(
        children: [
          _seletorLojaMarketplace(),
          Expanded(
            child: _verMarketplace
                ? _corpoMarketplace()
                : (RefreshIndicator(
              onRefresh: () async {
                await _loadSolicitacoes();
              },
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ResumoVendasLoja(cnpj: (user?.cnpj ?? '').replaceAll(RegExp(r'\D'), '')),
                    const SizedBox(height: 24),
                    
                    // Botão para solicitar relatório customizado
                    GestureDetector(
                      onTap: _openCalendar,
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: DnColors.surfaceRaised,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: DnColors.border),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.calendar_today, color: Colors.blue, size: 24),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Solicitar Relatório',
                                    style: TextStyle(
                                      color: DnColors.textPrimary,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  Text(
                                    'Escolha a data ou período para relatório personalizado',
                                    style: TextStyle(
                                      color: DnColors.textSecondary,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.arrow_forward_ios, color: DnColors.textSecondary, size: 16),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Lista de relatórios solicitados
                    if (_solicitacoesRelatorios.isNotEmpty) ...[
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: DnColors.surfaceRaised,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: DnColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.history, color: Colors.orange, size: 20),
                                const SizedBox(width: 8),
                                const Text(
                                  'Relatórios Solicitados',
                                  style: TextStyle(
                                    color: DnColors.textPrimary,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  '${_solicitacoesRelatorios.length}',
                                  style: const TextStyle(
                                    color: DnColors.textSecondary,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            ...(_solicitacoesRelatorios.take(3).map((solicitacao) {
                              final status = solicitacao['status'] as String;
                              final dataInicio = DateTime.parse(solicitacao['data_inicio']);
                              final dataFim = DateTime.parse(solicitacao['data_fim']);
                              final tipoPeriodo = solicitacao['tipo_periodo'] as String;
                              
                              Color statusColor;
                              IconData statusIcon;
                              
                              switch (status) {
                                case 'pendente':
                                  statusColor = Colors.orange;
                                  statusIcon = Icons.schedule;
                                  break;
                                case 'processando':
                                  statusColor = Colors.blue;
                                  statusIcon = Icons.refresh;
                                  break;
                                case 'concluido':
                                  statusColor = Colors.green;
                                  statusIcon = Icons.check_circle;
                                  break;
                                default:
                                  statusColor = Colors.red;
                                  statusIcon = Icons.error;
                              }

                              return Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: DnColors.surfaceRaised,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  children: [
                                    Icon(statusIcon, color: statusColor, size: 16),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            tipoPeriodo == 'dia_unico' 
                                                ? '${dataInicio.day}/${dataInicio.month}/${dataInicio.year}'
                                                : '${dataInicio.day}/${dataInicio.month} até ${dataFim.day}/${dataFim.month}',
                                            style: const TextStyle(
                                              color: DnColors.textPrimary,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                          Text(
                                            status.toUpperCase(),
                                            style: TextStyle(
                                              color: statusColor,
                                              fontSize: 10,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (status == 'concluido')
                                      const Icon(Icons.visibility, color: DnColors.textSecondary, size: 16),
                                  ],
                                ),
                              );
                            }).toList()),
                            if (_solicitacoesRelatorios.length > 3)
                              Container(
                                margin: const EdgeInsets.only(top: 8),
                                child: Text(
                                  'e mais ${_solicitacoesRelatorios.length - 3} solicitações...',
                                  style: const TextStyle(
                                    color: DnColors.textSecondary,
                                    fontSize: 10,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            )),
          ),
        ],
      ),
    );
  }

}
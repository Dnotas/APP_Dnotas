const express = require('express');
const cors = require('cors');
const https = require('https');
const fs = require('fs');
const path = require('path');
const { createClient } = require('@supabase/supabase-js');
const admin = require('firebase-admin');
const webhookRoutes = require('../routes/webhook');
const clientFiliaisRoutes = require('../routes/client-filiais');
const authAppRoutes = require('../routes/auth-app');
const chatRoutes = require('../routes/chat');
const adminRoutes = require('../routes/admin');
const funcionariosRoutes = require('../routes/funcionarios');
const { verificarFuncionario, filialDoFuncionario } = require('../middleware/verificarAdmin');
const { mascararCnpj } = require('./lib/cnpj');
require('dotenv').config();

const app = express();
const PORT = process.env.PORT || 9999;

// Inicializar Firebase Admin SDK com variáveis de ambiente
try {
  const serviceAccount = {
    type: "service_account",
    project_id: process.env.FIREBASE_PROJECT_ID || "dnotas-app",
    private_key_id: process.env.FIREBASE_PRIVATE_KEY_ID,
    private_key: process.env.FIREBASE_PRIVATE_KEY ? process.env.FIREBASE_PRIVATE_KEY.replace(/\\n/g, '\n') : null,
    client_email: process.env.FIREBASE_CLIENT_EMAIL,
    client_id: process.env.FIREBASE_CLIENT_ID,
    auth_uri: "https://accounts.google.com/o/oauth2/auth",
    token_uri: "https://oauth2.googleapis.com/token",
    auth_provider_x509_cert_url: "https://www.googleapis.com/oauth2/v1/certs",
    client_x509_cert_url: process.env.FIREBASE_CLIENT_CERT_URL,
    universe_domain: "googleapis.com"
  };

  if (serviceAccount.private_key && serviceAccount.client_email) {
    admin.initializeApp({
      credential: admin.credential.cert(serviceAccount),
      projectId: 'dnotas-app'
    });
    console.log('🔥 Firebase Admin SDK inicializado com sucesso');
  } else {
    console.log('⚠️ Firebase Admin SDK não inicializado - variáveis de ambiente não configuradas');
    console.log('ℹ️ Notificações push funcionarão em modo simulação');
  }
} catch (error) {
  console.error('❌ Erro ao inicializar Firebase Admin SDK:', error.message);
  console.log('ℹ️ Notificações push funcionarão em modo simulação');
}

// Configuração do Supabase
const supabaseUrl = process.env.SUPABASE_URL;
const supabaseKey = process.env.SUPABASE_ANON_KEY;
const supabase = createClient(supabaseUrl, supabaseKey);

// Middlewares
app.use(cors());
app.use(express.json());

// Servir arquivos estáticos do chat
app.use('/uploads', express.static(path.join(__dirname, '../uploads')));

// Rotas do webhook
app.use('/api/webhook', webhookRoutes);

// Rotas das filiais dos clientes
app.use('/api/client-filiais', clientFiliaisRoutes);

// Rotas de autenticação do app
app.use('/api/auth-app', authAppRoutes);

// Rotas do sistema de chat
app.use('/api/chat', chatRoutes);

// Rotas administrativas (criação/edição de funcionários, contagem de chamados)
app.use('/api/admin', adminRoutes);

// Rota de funcionários (hoje só o toggle de status online/offline do próprio
// atendente — o resto do antigo funcionarios.js foi substituído por
// routes/admin.js, que lida com login real via Supabase Auth)
app.use('/api/funcionarios', funcionariosRoutes);

// Middleware de log simples
app.use((req, res, next) => {
  console.log(`${new Date().toISOString()} - ${req.method} ${req.path}`);
  next();
});

// Rota de teste
app.get('/', (req, res) => {
  res.json({ 
    message: 'API DNOTAS - Vendas do Dia',
    status: 'online',
    timestamp: new Date().toISOString()
  });
});

// API para atualizar vendas do dia
app.post('/vendas_hoje', async (req, res) => {
  try {
    const {
      cnpj,
      credito = 0,
      debito = 0,
      pix = 0,
      vale = 0,
      dinheiro = 0,
      transferencia = 0,
      filial_id = null // opcional, sem valor padrão
    } = req.body;

    // Validação básica
    if (!cnpj) {
      return res.status(400).json({
        success: false,
        error: 'CNPJ é obrigatório'
      });
    }

    // Calcular total automaticamente
    const total_vendas = parseFloat(credito) + parseFloat(debito) + parseFloat(pix) + 
                        parseFloat(vale) + parseFloat(dinheiro) + parseFloat(transferencia);

    const hoje = new Date().toISOString().split('T')[0]; // YYYY-MM-DD

    // Primeiro, buscar se já existe um registro para hoje
    const { data: existingRecord, error: searchError } = await supabase
      .from('relatorios_vendas')
      .select('*')
      .eq('cliente_cnpj', cnpj)
      .eq('data_relatorio', hoje)
      .single();

    let result;

    if (existingRecord) {
      // Atualizar registro existente
      const { data, error } = await supabase
        .from('relatorios_vendas')
        .update({
          vendas_credito: credito,
          vendas_debito: debito,
          vendas_pix: pix,
          vendas_vale: vale,
          vendas_dinheiro: dinheiro,
          vendas_transferencia: transferencia,
          total_vendas: total_vendas,
          filial_id: filial_id,
          updated_at: new Date().toISOString()
        })
        .eq('cliente_cnpj', cnpj)
        .eq('data_relatorio', hoje)
        .select();

      if (error) {
        throw error;
      }
      result = data;
      console.log(`Vendas atualizadas para CNPJ: ${mascararCnpj(cnpj)}, Total: R$ ${total_vendas.toFixed(2)}`);
    } else {
      // Criar novo registro
      const { data, error } = await supabase
        .from('relatorios_vendas')
        .insert([{
          cliente_cnpj: cnpj,
          filial_id: filial_id,
          data_relatorio: hoje,
          vendas_credito: credito,
          vendas_debito: debito,
          vendas_pix: pix,
          vendas_vale: vale,
          vendas_dinheiro: dinheiro,
          vendas_transferencia: transferencia,
          total_vendas: total_vendas
        }])
        .select();

      if (error) {
        throw error;
      }
      result = data;
      console.log(`Novas vendas criadas para CNPJ: ${mascararCnpj(cnpj)}, Total: R$ ${total_vendas.toFixed(2)}`);
    }

    res.json({
      success: true,
      message: existingRecord ? 'Vendas atualizadas com sucesso' : 'Vendas registradas com sucesso',
      data: {
        cnpj: cnpj,
        data: hoje,
        vendas: {
          credito: parseFloat(credito),
          debito: parseFloat(debito),
          pix: parseFloat(pix),
          vale: parseFloat(vale),
          dinheiro: parseFloat(dinheiro),
          transferencia: parseFloat(transferencia),
          total: total_vendas
        },
        filial_id: filial_id
      }
    });

  } catch (error) {
    console.error('Erro ao processar vendas:', error);
    res.status(500).json({
      success: false,
      error: 'Erro interno do servidor'
    });
  }
});

// API para buscar vendas do dia (para o APP)
app.get('/api/relatorios/vendas/:cnpj', async (req, res) => {
  try {
    const { cnpj } = req.params;
    const { data: dataParam } = req.query;
    
    const dataConsulta = dataParam || new Date().toISOString().split('T')[0];

    const { data, error } = await supabase
      .from('relatorios_vendas')
      .select('*')
      .eq('cliente_cnpj', cnpj)
      .eq('data_relatorio', dataConsulta)
      .single();

    if (error && error.code !== 'PGRST116') { // PGRST116 = no rows returned
      throw error;
    }

    res.json({
      success: true,
      data: data || {
        vendas_credito: 0,
        vendas_debito: 0,
        vendas_pix: 0,
        vendas_vale: 0,
        vendas_dinheiro: 0,
        vendas_transferencia: 0,
        total_vendas: 0
      }
    });

  } catch (error) {
    console.error('Erro ao buscar vendas:', error);
    res.status(500).json({
      success: false,
      error: 'Erro interno do servidor'
    });
  }
});

// API para solicitar relatório customizado
app.post('/api/solicitacoes/relatorio', async (req, res) => {
  try {
    const {
      cliente_cnpj,
      data_inicio,
      data_fim,
      tipo_periodo,
      observacoes = null
    } = req.body;

    // Validação básica
    if (!cliente_cnpj || !data_inicio || !data_fim || !tipo_periodo) {
      return res.status(400).json({
        success: false,
        error: 'Dados obrigatórios não fornecidos'
      });
    }

    // filial_id vem do cadastro do cliente, nunca do corpo da requisição —
    // o app nunca mandou esse campo (sempre ficava null, escondendo toda
    // solicitação dos filtros por filial do SITE), e mesmo se mandasse não
    // dava pra confiar: deixaria qualquer um gravar a solicitação em
    // qualquer filial só trocando o valor.
    const { data: cliente } = await supabase
      .from('clientes')
      .select('filial_id')
      .eq('cnpj', cliente_cnpj)
      .maybeSingle();

    const { data, error } = await supabase
      .from('solicitacoes_relatorios')
      .insert([{
        cliente_cnpj,
        filial_id: cliente?.filial_id ?? null,
        data_inicio,
        data_fim,
        tipo_periodo,
        observacoes,
        status: 'pendente'
      }])
      .select();

    if (error) {
      throw error;
    }

    console.log(`Nova solicitação de relatório - CNPJ: ${mascararCnpj(cliente_cnpj)}, Período: ${data_inicio} a ${data_fim}`);

    res.json({
      success: true,
      message: 'Solicitação de relatório enviada com sucesso',
      data: data[0]
    });

  } catch (error) {
    console.error('Erro ao processar solicitação de relatório:', error);
    res.status(500).json({
      success: false,
      error: 'Erro interno do servidor'
    });
  }
});

// API para buscar solicitações de relatórios do cliente
app.get('/api/solicitacoes/relatorio/:cnpj', async (req, res) => {
  try {
    const { cnpj } = req.params;

    const { data, error } = await supabase
      .from('solicitacoes_relatorios')
      .select('*')
      .eq('cliente_cnpj', cnpj)
      .order('data_solicitacao', { ascending: false });

    if (error) {
      throw error;
    }

    res.json({
      success: true,
      data: data || []
    });

  } catch (error) {
    console.error('Erro ao buscar solicitações de relatórios:', error);
    res.status(500).json({
      success: false,
      error: 'Erro interno do servidor'
    });
  }
});

// API para buscar todas as solicitações pendentes (para o SITE). filial_id
// nunca vem de query param (dava pra qualquer um pedir a de outra filial) —
// vem só do funcionário autenticado; dono/super_admin continua vendo tudo.
app.get('/api/admin/solicitacoes/pendentes', verificarFuncionario, async (req, res) => {
  try {
    let query = supabase
      .from('solicitacoes_relatorios')
      .select('*')
      .in('status', ['pendente', 'processando'])
      .order('data_solicitacao', { ascending: true });

    if (req.funcionario.role !== 'super_admin') {
      query = query.eq('filial_id', filialDoFuncionario(req.funcionario));
    }

    const { data, error } = await query;

    if (error) {
      throw error;
    }

    res.json({
      success: true,
      data: data || []
    });

  } catch (error) {
    console.error('Erro ao buscar solicitações pendentes:', error);
    res.status(500).json({
      success: false,
      error: 'Erro interno do servidor'
    });
  }
});

// API para processar/preencher relatório (para o SITE)
app.post('/api/admin/relatorios/processar/:solicitacao_id', verificarFuncionario, async (req, res) => {
  try {
    const { solicitacao_id } = req.params;
    const {
      relatorios_dados // Array com os dados de cada dia
    } = req.body;

    // Primeiro, buscar a solicitação
    const { data: solicitacao, error: solicitacaoError } = await supabase
      .from('solicitacoes_relatorios')
      .select('*')
      .eq('id', solicitacao_id)
      .single();

    if (solicitacaoError || !solicitacao) {
      return res.status(404).json({
        success: false,
        error: 'Solicitação não encontrada'
      });
    }

    // Mesmo isolamento por filial do GET acima — sem isso, um funcionário
    // de qualquer filial conseguia processar (e ver os dados de vendas de)
    // uma solicitação de outra filial só sabendo o id.
    const podeAcessar = req.funcionario.role === 'super_admin'
      || solicitacao.filial_id === filialDoFuncionario(req.funcionario);
    if (!podeAcessar) {
      return res.status(404).json({
        success: false,
        error: 'Solicitação não encontrada'
      });
    }

    // processado_por vem do token, nunca do corpo — o corpo mandava
    // 'Sistema' fixo (TODO antigo nunca resolvido) e nada impedia mandar
    // qualquer outro nome.
    const processado_por = req.funcionario.nome;

    // Atualizar status da solicitação para 'processando'
    await supabase
      .from('solicitacoes_relatorios')
      .update({
        status: 'processando',
        processado_por: processado_por
      })
      .eq('id', solicitacao_id);

    // Inserir os relatórios processados
    const relatoriosParaInserir = relatorios_dados.map(relatorio => ({
      solicitacao_id: solicitacao_id,
      cliente_cnpj: solicitacao.cliente_cnpj,
      filial_id: solicitacao.filial_id,
      data_relatorio: relatorio.data_relatorio,
      vendas_credito: parseFloat(relatorio.vendas_credito || 0),
      vendas_debito: parseFloat(relatorio.vendas_debito || 0),
      vendas_pix: parseFloat(relatorio.vendas_pix || 0),
      vendas_vale: parseFloat(relatorio.vendas_vale || 0),
      vendas_dinheiro: parseFloat(relatorio.vendas_dinheiro || 0),
      vendas_transferencia: parseFloat(relatorio.vendas_transferencia || 0),
      total_vendas: parseFloat(relatorio.vendas_credito || 0) + 
                   parseFloat(relatorio.vendas_debito || 0) +
                   parseFloat(relatorio.vendas_pix || 0) +
                   parseFloat(relatorio.vendas_vale || 0) +
                   parseFloat(relatorio.vendas_dinheiro || 0) +
                   parseFloat(relatorio.vendas_transferencia || 0),
      observacoes: relatorio.observacoes
    }));

    const { error: insertError } = await supabase
      .from('relatorios_processados')
      .insert(relatoriosParaInserir);

    if (insertError) {
      throw insertError;
    }

    // Atualizar status da solicitação para 'concluido'
    await supabase
      .from('solicitacoes_relatorios')
      .update({
        status: 'concluido',
        data_processamento: new Date().toISOString()
      })
      .eq('id', solicitacao_id);

    console.log(`Relatório processado para solicitação ${solicitacao_id} por ${processado_por}`);

    // Enviar notificação push para o cliente
    try {
      const periodo = solicitacao.tipo_periodo === 'dia_unico' 
        ? new Date(solicitacao.data_inicio).toLocaleDateString('pt-BR')
        : `${new Date(solicitacao.data_inicio).toLocaleDateString('pt-BR')} a ${new Date(solicitacao.data_fim).toLocaleDateString('pt-BR')}`;

      await sendPushNotification(
        solicitacao.cliente_cnpj,
        '📊 Relatório Pronto!',
        `Seu relatório de vendas (${periodo}) está disponível para visualização.`,
        {
          tipo: 'relatorio_pronto',
          relatorio_id: solicitacao_id,
          periodo: periodo,
          screen: 'reports'
        }
      );
    } catch (notificationError) {
      console.error('Erro ao enviar notificação:', notificationError);
      // Não falhar a requisição se notificação der erro
    }

    res.json({
      success: true,
      message: 'Relatório processado com sucesso'
    });

  } catch (error) {
    console.error('Erro ao processar relatório:', error);
    res.status(500).json({
      success: false,
      error: 'Erro interno do servidor'
    });
  }
});

// API para buscar relatório processado
app.get('/api/relatorios/processado/:solicitacao_id', async (req, res) => {
  try {
    const { solicitacao_id } = req.params;

    const { data, error } = await supabase
      .from('relatorios_processados')
      .select('*')
      .eq('solicitacao_id', solicitacao_id)
      .order('data_relatorio', { ascending: true });

    if (error) {
      throw error;
    }

    res.json({
      success: true,
      data: data || []
    });

  } catch (error) {
    console.error('Erro ao buscar relatório processado:', error);
    res.status(500).json({
      success: false,
      error: 'Erro interno do servidor'
    });
  }
});

// ========================================
// ENDPOINTS FCM (FIREBASE CLOUD MESSAGING)
// ========================================

// Tabela de tokens FCM (em memória para simplificar, em produção usar banco)
const fcmTokens = new Map(); // CNPJ -> { token, platform, lastUpdate }

// Registrar token FCM
app.post('/api/fcm/register', async (req, res) => {
  try {
    const { cnpj, fcm_token, platform } = req.body;

    if (!cnpj || !fcm_token) {
      return res.status(400).json({
        success: false,
        error: 'CNPJ e FCM token são obrigatórios'
      });
    }

    fcmTokens.set(cnpj, {
      token: fcm_token,
      platform: platform || 'unknown',
      lastUpdate: new Date().toISOString()
    });

    // Persistir também em clientes.fcm_token — é de lá que o push do chat
    // (chatPush.js) lê o token; o Map acima é só cache em memória deste
    // processo e não é visto pelo chat.
    const cleanCnpj = cnpj.replace(/[^\d]/g, '');
    const { error: dbError } = await supabase
      .from('clientes')
      .update({ fcm_token })
      .eq('cnpj', cleanCnpj);

    if (dbError) {
      console.error('❌ Erro ao persistir token FCM em clientes.fcm_token:', dbError);
    }

    console.log(`📱 Token FCM registrado para CNPJ: ${mascararCnpj(cnpj)} (${platform})`);
    console.log(`🔥 Token: ${fcm_token.substring(0, 20)}...`);
    console.log(`📊 Total tokens registrados: ${fcmTokens.size}`);

    res.json({
      success: true,
      message: 'Token FCM registrado com sucesso'
    });

  } catch (error) {
    console.error('Erro ao registrar token FCM:', error);
    res.status(500).json({
      success: false,
      error: 'Erro interno do servidor'
    });
  }
});

// Função para enviar notificação push REAL usando Firebase Admin SDK
async function sendPushNotification(cnpj, title, body, data = {}) {
  try {
    console.log(`🚀 Tentando enviar notificação para CNPJ: ${mascararCnpj(cnpj)}`);
    console.log(`📋 Tokens disponíveis: ${Array.from(fcmTokens.keys()).map(mascararCnpj).join(', ')}`);
    
    const tokenInfo = fcmTokens.get(cnpj);
    
    if (!tokenInfo) {
      console.log(`❌ Token FCM não encontrado para CNPJ: ${mascararCnpj(cnpj)}`);
      console.log(`📊 Total tokens registrados: ${fcmTokens.size}`);
      return false;
    }
    
    console.log(`✅ Token encontrado para CNPJ: ${mascararCnpj(cnpj)}`);
    console.log(`🔥 Token: ${tokenInfo.token.substring(0, 20)}...`);

    // Converter data para strings (FCM exige)
    const stringData = {};
    Object.keys(data).forEach(key => {
      stringData[key] = String(data[key]);
    });

    // Preparar mensagem para Firebase Admin SDK
    const message = {
      notification: {
        title: title,
        body: body,
      },
      data: stringData,
      token: tokenInfo.token,
      android: {
        notification: {
          icon: 'ic_launcher',
          sound: 'default',
          clickAction: 'FLUTTER_NOTIFICATION_CLICK'
        }
      },
      apns: {
        payload: {
          aps: {
            sound: 'default',
            category: 'FLUTTER_NOTIFICATION_CLICK'
          }
        }
      }
    };

    // Enviar via Firebase Admin SDK
    const response = await admin.messaging().send(message);

    console.log(`✅ Notificação REAL enviada para ${mascararCnpj(cnpj)}:`);
    console.log(`   📱 Token: ${tokenInfo.token.substring(0, 20)}...`);
    console.log(`   📋 Título: ${title}`);
    console.log(`   💬 Mensagem: ${body}`);
    console.log(`   🎯 Message ID: ${response}`);
    
    return true;

  } catch (error) {
    console.error('❌ Erro ao enviar notificação:', error);
    console.error('❌ Detalhes:', error.message);
    return false;
  }
}

// Endpoint para testar notificação
app.post('/api/fcm/test', async (req, res) => {
  try {
    const { cnpj } = req.body;

    if (!cnpj) {
      return res.status(400).json({
        success: false,
        error: 'CNPJ é obrigatório'
      });
    }

    const sent = await sendPushNotification(
      cnpj,
      '🧪 Teste DNOTAS',
      'Esta é uma notificação de teste!',
      { tipo: 'teste', timestamp: new Date().toISOString() }
    );

    res.json({
      success: sent,
      message: sent ? 'Notificação de teste enviada' : 'Falha ao enviar notificação'
    });

  } catch (error) {
    console.error('Erro ao enviar notificação de teste:', error);
    res.status(500).json({
      success: false,
      error: 'Erro interno do servidor'
    });
  }
});

module.exports = app;

// Só sobe o servidor de verdade quando este arquivo é o entrypoint executado
// (`node src/server.js` / `npm start`), nunca quando é `require()`-ado — isso
// permite testar as rotas (supertest) sem ler certificado nenhum do disco nem
// abrir uma porta real.
if (require.main === module) {
  // Pasta onde os certificados ficam no servidor de produção (Linux). Pode
  // ser sobrescrita por variável de ambiente pra outros ambientes.
  const certPath = process.env.CERT_PATH || '/opt/certificadostone';

  const sslOptions = {
    key: fs.readFileSync(path.join(certPath, 'api.dnotas.com.br-key.pem')),
    cert: fs.readFileSync(path.join(certPath, 'api.dnotas.com.br-crt.pem')),
    ca: fs.readFileSync(path.join(certPath, 'api.dnotas.com.br-chain.pem'))
  };

  // Iniciar servidor HTTPS
  https.createServer(sslOptions, app).listen(PORT, () => {
    console.log(`🚀 Servidor rodando com HTTPS na porta ${PORT}`);
    console.log(`📊 API de Vendas disponível em: https://api.dnotas.com.br:${PORT}/vendas_hoje`);
    console.log(`📱 API para APP disponível em: https://api.dnotas.com.br:${PORT}/api/relatorios/vendas/:cnpj`);
    console.log(`📋 API de Solicitações disponível em: https://api.dnotas.com.br:${PORT}/api/solicitacoes/relatorio`);
    console.log(`👨‍💼 API Admin disponível em: https://api.dnotas.com.br:${PORT}/api/admin/solicitacoes/pendentes`);
    console.log(`🔒 Certificados SSL carregados de: ${certPath}`);
  });
}
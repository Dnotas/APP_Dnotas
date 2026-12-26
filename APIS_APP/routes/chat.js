const express = require('express');
const { createClient } = require('@supabase/supabase-js');
const admin = require('firebase-admin');
const multer = require('multer');
const path = require('path');
const fs = require('fs');
const crypto = require('crypto');
const { chatUploadFileFilter } = require('../services/chatFileFilter');
const { enviarPushNovaMensagem } = require('../services/chatPush');
const { obterSuperAdminDoToken, verificarFuncionario, filialDoFuncionario } = require('../middleware/verificarAdmin');
const { supabaseAdmin } = require('../config/supabaseAdmin');
const router = express.Router();

const supabaseUrl = process.env.SUPABASE_URL;
const supabaseKey = process.env.SUPABASE_ANON_KEY;
const supabase = createClient(supabaseUrl, supabaseKey);

// Usado depois de verificarFuncionario em rotas que agem sobre UMA conversa
// específica (assumir/finalizar) — confere que a conversa é da mesma filial
// do funcionário (dono/super_admin vê tudo, igual ao resto do sistema).
// Sem isso, qualquer funcionário de QUALQUER filial podia assumir/finalizar
// a conversa de outra filial só sabendo o conversa_id (achado em revisão de
// segurança depois do fix de identidade acima).
async function verificarAcessoConversa(req, res, next) {
  const { conversa_id } = req.params;

  const { data: conversa, error } = await supabaseAdmin
    .from('chat_conversations')
    .select('filial_id')
    .eq('id', conversa_id)
    .single();

  if (error || !conversa) {
    return res.status(404).json({ success: false, error: 'Conversa não encontrada' });
  }

  const podeAcessar = req.funcionario.role === 'super_admin' || conversa.filial_id === filialDoFuncionario(req.funcionario);

  if (!podeAcessar) {
    return res.status(404).json({ success: false, error: 'Conversa não encontrada' });
  }

  next();
}

// Configuração do multer para upload de arquivos
const storage = multer.diskStorage({
  destination: function (req, file, cb) {
    const uploadDir = 'uploads/chat';
    if (!fs.existsSync(uploadDir)) {
      fs.mkdirSync(uploadDir, { recursive: true });
    }
    cb(null, uploadDir);
  },
  filename: function (req, file, cb) {
    const uniqueSuffix = Date.now() + '-' + Math.round(Math.random() * 1E9);
    cb(null, file.fieldname + '-' + uniqueSuffix + path.extname(file.originalname));
  }
});

const upload = multer({
  storage: storage,
  limits: {
    fileSize: 10 * 1024 * 1024 // 10MB
  },
  fileFilter: chatUploadFileFilter
});

// ====================================
// ENDPOINTS PARA CLIENTES (APP)
// ====================================

// 1. INICIAR NOVA CONVERSA
router.post('/conversations/start', async (req, res) => {
  try {
    const { cliente_cnpj, titulo, descricao, nome_empresa, prioridade = 'normal' } = req.body;

    if (!cliente_cnpj || !titulo) {
      return res.status(400).json({
        success: false,
        error: 'CNPJ do cliente e título são obrigatórios'
      });
    }

    // Cliente já tem alguma conversa, mesmo finalizada? Reaproveita sempre a
    // mesma em vez de criar outra — um cliente só tem UM chat, igual
    // WhatsApp (um chegou a acumular 11 conversas antes desse fix). Reabrir
    // uma finalizada é seguro: enviar_mensagem_chat já reabre o status
    // sozinho quando o cliente manda mensagem nela (sql/15_fix_mensagem_
    // cliente_nao_atualiza_conversa.sql), então ela volta pra fila do
    // atendente normalmente.
    const { data: conversaExistente } = await supabase
      .from('chat_conversations')
      .select('id, status')
      .eq('cliente_cnpj', cliente_cnpj)
      .order('data_inicio', { ascending: false })
      .limit(1)
      .maybeSingle();

    if (conversaExistente) {
      return res.json({
        success: true,
        message: 'Conversa existente reaproveitada',
        data: {
          conversa_id: conversaExistente.id,
          cliente_cnpj,
          titulo,
          status: conversaExistente.status
        }
      });
    }

    // Verificar se cliente já existe na tabela legada `clientes`. Clientes
    // que só passaram pelo login do marketplace (NFE_MARKET) nunca ganham
    // uma linha aqui, então ausência de linha NÃO significa cliente inválido
    // — só ausência de inativação explícita (is_active = false) bloqueia.
    const { data: clienteExistente } = await supabase
      .from('clientes')
      .select('cnpj, nome_empresa, filial_id, is_active')
      .eq('cnpj', cliente_cnpj)
      .maybeSingle();

    if (clienteExistente && !clienteExistente.is_active) {
      return res.status(404).json({
        success: false,
        error: 'Cliente não encontrado ou inativo'
      });
    }

    let cliente = clienteExistente;

    if (!cliente) {
      // Cliente só cadastrado no marketplace: provisiona uma linha mínima
      // em `clientes`, associada à filial "matriz" (hoje a única filial em
      // uso), pra satisfazer a FK que `iniciar_conversa_suporte` exige.
      const { data: matriz } = await supabase
        .from('filiais')
        .select('id')
        .eq('codigo', 'matriz')
        .maybeSingle();

      // Senha aleatória e não-derivável do CNPJ — CNPJ é informação pública,
      // então usar os próprios dígitos como senha deixaria qualquer um logar
      // pelo login antigo (clientes/senha) só sabendo o CNPJ. Essa conta
      // nunca deveria logar por ali mesmo (só existe pra satisfazer a FK do
      // chat); a senha aleatória garante isso.
      const senhaInutilizavel = crypto.randomBytes(32).toString('hex');
      const { data: clienteProvisionado, error: provisionError } = await supabase
        .from('clientes')
        .insert({
          cnpj: cliente_cnpj,
          nome_empresa: nome_empresa || 'Cliente',
          filial_id: matriz?.id,
          is_active: true,
          senha: senhaInutilizavel,
        })
        .select('cnpj, nome_empresa, filial_id')
        .single();

      if (provisionError || !clienteProvisionado) {
        return res.status(500).json({
          success: false,
          error: 'Não foi possível registrar o cliente para iniciar o chat'
        });
      }

      cliente = clienteProvisionado;
    }

    // Criar nova conversa usando a função SQL
    const { data, error } = await supabase.rpc('iniciar_conversa_suporte', {
      p_cliente_cnpj: cliente_cnpj,
      p_titulo: titulo,
      p_descricao: descricao,
      p_prioridade: prioridade
    });

    if (error) {
      throw error;
    }

    console.log(`💬 Nova conversa iniciada - Cliente: ${cliente.nome} (${cliente_cnpj}), Título: ${titulo}`);

    res.json({
      success: true,
      message: 'Conversa iniciada com sucesso',
      data: {
        conversa_id: data,
        cliente_cnpj,
        titulo,
        status: 'aberto'
      }
    });

  } catch (error) {
    console.error('Erro ao iniciar conversa:', error);
    res.status(500).json({
      success: false,
      error: 'Erro interno do servidor',
      details: error.message
    });
  }
});

// 2. LISTAR CONVERSAS DO CLIENTE
router.get('/conversations/client/:cnpj', async (req, res) => {
  try {
    const { cnpj } = req.params;
    const { limite = 20, offset = 0 } = req.query;

    const { data, error } = await supabase.rpc('buscar_conversas_cliente', {
      p_cliente_cnpj: cnpj,
      p_limite: parseInt(limite),
      p_offset: parseInt(offset)
    });

    if (error) {
      throw error;
    }

    res.json({
      success: true,
      data: data || []
    });

  } catch (error) {
    console.error('Erro ao buscar conversas do cliente:', error);
    res.status(500).json({
      success: false,
      error: 'Erro interno do servidor',
      details: error.message
    });
  }
});

// 3. ENVIAR MENSAGEM (CLIENTE)
router.post('/messages/send', upload.single('arquivo'), async (req, res) => {
  try {
    const { conversa_id, cliente_cnpj, conteudo, tipo_conteudo = 'texto', responde_mensagem_id } = req.body;

    if (!conversa_id || !cliente_cnpj || !conteudo) {
      return res.status(400).json({
        success: false,
        error: 'Conversa ID, CNPJ e conteúdo são obrigatórios'
      });
    }

    // Buscar nome do cliente
    const { data: cliente, error: clienteError } = await supabase
      .from('clientes')
      .select('nome_empresa')
      .eq('cnpj', cliente_cnpj)
      .single();

    if (clienteError || !cliente) {
      return res.status(404).json({
        success: false,
        error: 'Cliente não encontrado'
      });
    }

    let arquivo_nome = null;
    let arquivo_url = null;
    let arquivo_tamanho = null;
    let arquivo_tipo = null;

    // Se há arquivo anexado
    if (req.file) {
      arquivo_nome = req.file.originalname;
      arquivo_url = `/uploads/chat/${req.file.filename}`;
      arquivo_tamanho = req.file.size;
      arquivo_tipo = req.file.mimetype;
    }

    // Enviar mensagem usando função SQL
    const { data, error } = await supabase.rpc('enviar_mensagem_chat', {
      p_conversa_id: conversa_id,
      p_remetente_tipo: 'cliente',
      p_remetente_id: cliente_cnpj,
      p_remetente_nome: cliente.nome_empresa,
      p_conteudo: conteudo,
      p_tipo_conteudo: tipo_conteudo,
      p_arquivo_nome: arquivo_nome,
      p_arquivo_url: arquivo_url,
      p_arquivo_tamanho: arquivo_tamanho,
      p_arquivo_tipo: arquivo_tipo,
      p_responde_mensagem_id: responde_mensagem_id || null
    });

    if (error) {
      throw error;
    }

    console.log(`📨 Mensagem enviada - Cliente: ${cliente.nome_empresa}, Conversa: ${conversa_id}`);

    // TODO: Enviar notificação em tempo real para funcionários

    res.json({
      success: true,
      message: 'Mensagem enviada com sucesso',
      data: {
        mensagem_id: data,
        arquivo_anexado: !!req.file
      }
    });

  } catch (error) {
    console.error('Erro ao enviar mensagem:', error);
    res.status(500).json({
      success: false,
      error: 'Erro interno do servidor',
      details: error.message
    });
  }
});

// 4. MARCAR MENSAGENS COMO LIDAS (CLIENTE)
router.post('/messages/read/:conversa_id', async (req, res) => {
  try {
    const { conversa_id } = req.params;

    const { data, error } = await supabase.rpc('marcar_mensagens_lidas', {
      p_conversa_id: conversa_id,
      p_tipo_usuario: 'cliente'
    });

    if (error) {
      throw error;
    }

    res.json({
      success: true,
      message: 'Mensagens marcadas como lidas',
      mensagens_marcadas: data
    });

  } catch (error) {
    console.error('Erro ao marcar mensagens como lidas:', error);
    res.status(500).json({
      success: false,
      error: 'Erro interno do servidor',
      details: error.message
    });
  }
});

// ====================================
// ENDPOINTS PARA FUNCIONÁRIOS (SITE)
// ====================================

// 5. LISTAR CONVERSAS PARA ATENDIMENTO
router.get('/conversations/attendance/:filial_id', async (req, res) => {
  try {
    const { filial_id } = req.params;
    const { funcionario_id, status, limite = 50, offset = 0 } = req.query;

    // "Ver todas as filiais" só vale pra quem o token prova ser super_admin —
    // sem token válido, o pedido cai de volta pro comportamento normal
    // (restrito à filial_id da URL), já que esta rota continua pública.
    let filialParaConsulta = filial_id;
    if (req.query.todas_filiais === 'true') {
      const authHeader = req.headers.authorization || '';
      const token = authHeader.startsWith('Bearer ') ? authHeader.slice(7) : null;
      const superAdmin = await obterSuperAdminDoToken(token);
      if (superAdmin) filialParaConsulta = null;
    }

    // buscar_conversas_atendimento só pode ser chamada com a service_role key
    // (ver sql/16_dono_todas_filiais_e_contagem_chamados.sql) — a anon key é
    // pública (vai no bundle do site) e, sem essa trava, qualquer um poderia
    // chamar a RPC direto via PostgREST com p_filial_id = null e pular por
    // completo a checagem de super_admin feita acima.
    const { data, error } = await supabaseAdmin.rpc('buscar_conversas_atendimento', {
      p_filial_id: filialParaConsulta,
      p_funcionario_id: funcionario_id || null,
      p_status: status || null,
      p_limite: parseInt(limite),
      p_offset: parseInt(offset)
    });

    if (error) {
      throw error;
    }

    res.json({
      success: true,
      data: data || []
    });

  } catch (error) {
    console.error('Erro ao buscar conversas para atendimento:', error);
    res.status(500).json({
      success: false,
      error: 'Erro interno do servidor',
      details: error.message
    });
  }
});

// 6. ASSUMIR ATENDIMENTO
router.post('/conversations/:conversa_id/assume', verificarFuncionario, verificarAcessoConversa, async (req, res) => {
  try {
    const { conversa_id } = req.params;

    // assumir_atendimento dá UPDATE em funcionarios (contador de conversas
    // ativas) por dentro — desde que a escrita em funcionarios foi travada
    // pra só o backend (sql/16_dono_todas_filiais_e_contagem_chamados.sql),
    // chamar essa RPC com a chave anon quebra com "permission denied for
    // table funcionarios" (achado testando o botão Assumir ao vivo).
    //
    // A identidade vem do token (verificarFuncionario), não mais do corpo
    // da requisição: com a RPC rodando via service_role (ignora toda
    // permissão do banco), confiar no funcionario_id enviado pelo cliente
    // deixava qualquer um — sem estar logado — se passar por qualquer
    // funcionário (achado em revisão de segurança).
    const { data, error } = await supabaseAdmin.rpc('assumir_atendimento', {
      p_conversa_id: conversa_id,
      p_funcionario_id: req.funcionario.id,
      p_funcionario_nome: req.funcionario.nome
    });

    if (error) {
      throw error;
    }

    if (data) {
      console.log(`👤 ${req.funcionario.nome} assumiu atendimento da conversa ${conversa_id}`);
      
      res.json({
        success: true,
        message: 'Atendimento assumido com sucesso'
      });
    } else {
      res.status(409).json({
        success: false,
        error: 'Conversa não disponível para assumir'
      });
    }

  } catch (error) {
    console.error('Erro ao assumir atendimento:', error);
    res.status(500).json({
      success: false,
      error: 'Erro interno do servidor',
      details: error.message
    });
  }
});

// 7. ENVIAR MENSAGEM (FUNCIONÁRIO)
router.post('/messages/send-staff', upload.single('arquivo'), async (req, res) => {
  try {
    const { conversa_id, funcionario_id, funcionario_nome, conteudo, tipo_conteudo = 'texto', responde_mensagem_id } = req.body;

    if (!conversa_id || !funcionario_id || !funcionario_nome || !conteudo) {
      return res.status(400).json({
        success: false,
        error: 'Todos os campos são obrigatórios'
      });
    }

    let arquivo_nome = null;
    let arquivo_url = null;
    let arquivo_tamanho = null;
    let arquivo_tipo = null;

    // Se há arquivo anexado
    if (req.file) {
      arquivo_nome = req.file.originalname;
      arquivo_url = `/uploads/chat/${req.file.filename}`;
      arquivo_tamanho = req.file.size;
      arquivo_tipo = req.file.mimetype;
    }

    // Enviar mensagem usando função SQL
    const { data, error } = await supabase.rpc('enviar_mensagem_chat', {
      p_conversa_id: conversa_id,
      p_remetente_tipo: 'funcionario',
      p_remetente_id: funcionario_id,
      p_remetente_nome: funcionario_nome,
      p_conteudo: conteudo,
      p_tipo_conteudo: tipo_conteudo,
      p_arquivo_nome: arquivo_nome,
      p_arquivo_url: arquivo_url,
      p_arquivo_tamanho: arquivo_tamanho,
      p_arquivo_tipo: arquivo_tipo,
      p_responde_mensagem_id: responde_mensagem_id || null
    });

    if (error) {
      throw error;
    }

    console.log(`📨 Mensagem enviada - Funcionário: ${funcionario_nome}, Conversa: ${conversa_id}`);

    // Notifica o cliente via push (FCM) para o caso do app dele estar fechado
    // ou em segundo plano. Fire-and-forget: nunca deve atrasar nem derrubar a
    // resposta do envio da mensagem.
    (async () => {
      const { data: conversa, error: conversaError } = await supabase
        .from('chat_conversations')
        .select('cliente_cnpj')
        .eq('id', conversa_id)
        .single();

      if (!conversaError && conversa && conversa.cliente_cnpj) {
        await enviarPushNovaMensagem(supabase, admin, {
          cnpjDestino: conversa.cliente_cnpj,
          remetenteNome: funcionario_nome,
          conteudo,
          conversaId: conversa_id
        });
      }
    })().catch(() => {});

    res.json({
      success: true,
      message: 'Mensagem enviada com sucesso',
      data: {
        mensagem_id: data,
        arquivo_anexado: !!req.file
      }
    });

  } catch (error) {
    console.error('Erro ao enviar mensagem do funcionário:', error);
    res.status(500).json({
      success: false,
      error: 'Erro interno do servidor',
      details: error.message
    });
  }
});

// 8. MARCAR MENSAGENS COMO LIDAS (FUNCIONÁRIO)
router.post('/messages/read-staff/:conversa_id', async (req, res) => {
  try {
    const { conversa_id } = req.params;

    const { data, error } = await supabase.rpc('marcar_mensagens_lidas', {
      p_conversa_id: conversa_id,
      p_tipo_usuario: 'funcionario'
    });

    if (error) {
      throw error;
    }

    res.json({
      success: true,
      message: 'Mensagens marcadas como lidas',
      mensagens_marcadas: data
    });

  } catch (error) {
    console.error('Erro ao marcar mensagens como lidas:', error);
    res.status(500).json({
      success: false,
      error: 'Erro interno do servidor',
      details: error.message
    });
  }
});

// 9. FINALIZAR CONVERSA
router.post('/conversations/:conversa_id/finalize', verificarFuncionario, verificarAcessoConversa, async (req, res) => {
  try {
    const { conversa_id } = req.params;
    const { mensagem_final } = req.body;

    // Mesmo motivo do assumir_atendimento acima: finalizar_conversa também
    // dá UPDATE em funcionarios por dentro. Identidade vem do token
    // (verificarFuncionario), não do corpo — mesmo motivo do assume.
    const { data, error } = await supabaseAdmin.rpc('finalizar_conversa', {
      p_conversa_id: conversa_id,
      p_funcionario_id: req.funcionario.id,
      p_mensagem_final: mensagem_final || null
    });

    if (error) {
      throw error;
    }

    if (data) {
      console.log(`✅ Conversa ${conversa_id} finalizada pelo funcionário ${req.funcionario.id}`);
      
      res.json({
        success: true,
        message: 'Conversa finalizada com sucesso'
      });
    } else {
      res.status(403).json({
        success: false,
        error: 'Funcionário não autorizado a finalizar esta conversa'
      });
    }

  } catch (error) {
    console.error('Erro ao finalizar conversa:', error);
    res.status(500).json({
      success: false,
      error: 'Erro interno do servidor',
      details: error.message
    });
  }
});

// ====================================
// ENDPOINTS COMUNS
// ====================================

// 10. BUSCAR MENSAGENS DE UMA CONVERSA
router.get('/messages/:conversa_id', async (req, res) => {
  try {
    const { conversa_id } = req.params;
    const { limite = 100, offset = 0 } = req.query;

    const { data, error } = await supabase.rpc('buscar_mensagens_conversa', {
      p_conversa_id: conversa_id,
      p_limite: parseInt(limite),
      p_offset: parseInt(offset)
    });

    if (error) {
      throw error;
    }

    res.json({
      success: true,
      data: data || []
    });

  } catch (error) {
    console.error('Erro ao buscar mensagens:', error);
    res.status(500).json({
      success: false,
      error: 'Erro interno do servidor',
      details: error.message
    });
  }
});

// 11. BUSCAR DETALHES DE UMA CONVERSA
router.get('/conversations/:conversa_id/details', async (req, res) => {
  try {
    const { conversa_id } = req.params;

    const { data, error } = await supabase
      .from('v_chat_conversations_full')
      .select('*')
      .eq('id', conversa_id)
      .single();

    if (error) {
      throw error;
    }

    res.json({
      success: true,
      data: data
    });

  } catch (error) {
    console.error('Erro ao buscar detalhes da conversa:', error);
    res.status(500).json({
      success: false,
      error: 'Erro interno do servidor',
      details: error.message
    });
  }
});

// ====================================
// ENDPOINTS DE GESTÃO (FUNCIONÁRIOS)
// ====================================

// 12. LISTAR TEMPLATES DE MENSAGENS
router.get('/templates/:filial_id', async (req, res) => {
  try {
    const { filial_id } = req.params;
    const { funcionario_id, categoria } = req.query;

    let query = supabase
      .from('chat_templates')
      .select('*')
      .eq('filial_id', filial_id)
      .eq('ativo', true);

    if (funcionario_id) {
      query = query.or(`funcionario_id.is.null,funcionario_id.eq.${funcionario_id}`);
    } else {
      query = query.is('funcionario_id', null);
    }

    if (categoria) {
      query = query.eq('categoria', categoria);
    }

    const { data, error } = await query.order('categoria', { ascending: true });

    if (error) {
      throw error;
    }

    res.json({
      success: true,
      data: data || []
    });

  } catch (error) {
    console.error('Erro ao buscar templates:', error);
    res.status(500).json({
      success: false,
      error: 'Erro interno do servidor',
      details: error.message
    });
  }
});

// 13. ESTATÍSTICAS DO FUNCIONÁRIO
router.get('/stats/employee/:funcionario_id', async (req, res) => {
  try {
    const { funcionario_id } = req.params;
    const { data_inicio, data_fim } = req.query;

    const { data, error } = await supabase.rpc('obter_stats_funcionario', {
      p_funcionario_id: funcionario_id,
      p_data_inicio: data_inicio || null,
      p_data_fim: data_fim || null
    });

    if (error) {
      throw error;
    }

    res.json({
      success: true,
      data: data[0] || {}
    });

  } catch (error) {
    console.error('Erro ao buscar estatísticas do funcionário:', error);
    res.status(500).json({
      success: false,
      error: 'Erro interno do servidor',
      details: error.message
    });
  }
});

// 14. DOWNLOAD DE ARQUIVO
router.get('/files/:filename', (req, res) => {
  try {
    const { filename } = req.params;
    const filePath = path.join(__dirname, '../uploads/chat', filename);

    if (!fs.existsSync(filePath)) {
      return res.status(404).json({
        success: false,
        error: 'Arquivo não encontrado'
      });
    }

    res.download(filePath);

  } catch (error) {
    console.error('Erro ao fazer download do arquivo:', error);
    res.status(500).json({
      success: false,
      error: 'Erro interno do servidor',
      details: error.message
    });
  }
});

// ====================================
// MIDDLEWARE DE TRATAMENTO DE ERROS
// ====================================

router.use((error, req, res, next) => {
  if (error instanceof multer.MulterError) {
    if (error.code === 'LIMIT_FILE_SIZE') {
      return res.status(413).json({
        success: false,
        error: 'Arquivo muito grande. Tamanho máximo: 10MB'
      });
    }
  }
  
  console.error('Erro no middleware de chat:', error);
  res.status(500).json({
    success: false,
    error: 'Erro interno do servidor',
    details: error.message
  });
});

module.exports = router;
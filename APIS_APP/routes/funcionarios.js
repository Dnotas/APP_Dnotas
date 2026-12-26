const express = require('express');
const { supabaseAdmin } = require('../config/supabaseAdmin');
const router = express.Router();

// Liga/desliga o próprio status de atendimento (Online/Offline no topo do
// chat) — cada funcionário mexe só no próprio, não é uma ação administrativa
// (não precisa do middleware verificarAdmin usado em routes/admin.js) e
// segue o mesmo nível de autenticação do resto do domínio de chat/atendimento
// (sem auth, decisão já tomada e mantida nesta sessão). O UPDATE em si usa
// supabaseAdmin porque funcionarios só aceita escrita via service_role (ver
// sql/16_dono_todas_filiais_e_contagem_chamados.sql).
router.post('/:funcionario_id/toggle-status', async (req, res) => {
  try {
    const { funcionario_id } = req.params;
    const { atendimento_ativo } = req.body;

    const { data, error } = await supabaseAdmin
      .from('funcionarios')
      .update({ atendimento_ativo })
      .eq('id', funcionario_id)
      .eq('ativo', true)
      .select('nome, atendimento_ativo')
      .single();

    if (error || !data) {
      return res.status(404).json({ success: false, error: 'Funcionário não encontrado' });
    }

    res.json({
      success: true,
      message: `Status alterado para ${atendimento_ativo ? 'ONLINE' : 'OFFLINE'}`,
      data
    });
  } catch (error) {
    console.error('Erro ao alterar status de atendimento:', error);
    res.status(500).json({ success: false, error: 'Erro interno do servidor' });
  }
});

module.exports = router;

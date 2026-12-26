const express = require('express');
const crypto = require('crypto');
const { supabase } = require('../config/supabase');
const { supabaseAdmin } = require('../config/supabaseAdmin');
const { verificarAdmin } = require('../middleware/verificarAdmin');

const router = express.Router();

const ROLES_VALIDOS = ['super_admin', 'admin', 'manager', 'operator'];

// Só o dono (super_admin) pode criar/editar outro super_admin, ou mexer em
// funcionário de uma organização que não é a dele — um admin comum só
// gerencia gente da própria organização e nunca consegue se promover a si
// mesmo nem a terceiros para dono.
function podeGerenciar(quemPede, organizacaoAlvo, roleAlvo) {
    if (quemPede.role === 'super_admin') return true;
    if (roleAlvo === 'super_admin') return false;
    return quemPede.organizacao_id === organizacaoAlvo;
}

// POST /api/admin/funcionarios — cria o funcionário de verdade: usuário real
// no Supabase Auth (precisa da service_role key) + a linha em funcionarios.
router.post('/funcionarios', verificarAdmin, async (req, res) => {
    try {
        const { nome, email, senha, cargo, organizacao_id, role } = req.body;

        if (!nome || !email || !senha || !organizacao_id || !role) {
            return res.status(400).json({ success: false, error: 'nome, email, senha, organizacao_id e role são obrigatórios' });
        }

        if (!ROLES_VALIDOS.includes(role)) {
            return res.status(400).json({ success: false, error: 'role inválida' });
        }

        if (!podeGerenciar(req.funcionario, organizacao_id, role)) {
            return res.status(403).json({ success: false, error: 'Sem permissão para criar funcionário com esses dados' });
        }

        const { data: authData, error: authError } = await supabaseAdmin.auth.admin.createUser({
            email,
            password: senha,
            email_confirm: true
        });

        if (authError || !authData?.user) {
            return res.status(400).json({ success: false, error: authError?.message || 'Erro ao criar usuário de autenticação' });
        }

        // INSERT/UPDATE em funcionarios só é permitido pra service_role (ver
        // sql/16_dono_todas_filiais_e_contagem_chamados.sql) — com a anon
        // key, qualquer um poderia escrever direto via PostgREST e se
        // promover a super_admin, pulando a checagem de podeGerenciar acima.
        const { data: funcionario, error: funcionarioError } = await supabaseAdmin
            .from('funcionarios')
            .insert({
                // funcionarios.id não tem DEFAULT no banco — sem isso, o insert
                // falha sempre com "null value in column id" (achado criando o
                // primeiro funcionário real por essa rota).
                id: crypto.randomUUID(),
                nome,
                email,
                cargo: cargo || null,
                organizacao_id,
                role,
                ativo: true,
                auth_user_id: authData.user.id
            })
            .select('id, nome, email, cargo, role, ativo, ultimo_login, organizacao_id, created_at')
            .single();

        if (funcionarioError) {
            // O usuário de auth já foi criado — sem isso removido, uma falha aqui deixaria
            // uma conta órfã que nunca aparece em funcionarios (não consegue logar, mas o
            // e-mail fica "usado" para sempre no Supabase Auth).
            await supabaseAdmin.auth.admin.deleteUser(authData.user.id);
            return res.status(400).json({ success: false, error: funcionarioError.message });
        }

        res.json({ success: true, data: funcionario });
    } catch (error) {
        console.error('Erro ao criar funcionário:', error);
        res.status(500).json({ success: false, error: 'Erro interno do servidor' });
    }
});

// PATCH /api/admin/funcionarios/:id — usado hoje pra ativar/desativar e
// editar nome/email/cargo/role. Não mexe em senha nem no Supabase Auth.
router.patch('/funcionarios/:id', verificarAdmin, async (req, res) => {
    try {
        const { id } = req.params;
        const { nome, email, cargo, role, ativo } = req.body;

        const { data: alvo, error: alvoError } = await supabase
            .from('funcionarios')
            .select('id, role, organizacao_id')
            .eq('id', id)
            .single();

        if (alvoError || !alvo) {
            return res.status(404).json({ success: false, error: 'Funcionário não encontrado' });
        }

        const roleNova = role ?? alvo.role;
        if (!podeGerenciar(req.funcionario, alvo.organizacao_id, alvo.role) || !podeGerenciar(req.funcionario, alvo.organizacao_id, roleNova)) {
            return res.status(403).json({ success: false, error: 'Sem permissão para alterar esse funcionário' });
        }

        if (role && !ROLES_VALIDOS.includes(role)) {
            return res.status(400).json({ success: false, error: 'role inválida' });
        }

        const updates = {};
        if (nome !== undefined) updates.nome = nome;
        if (email !== undefined) updates.email = email;
        if (cargo !== undefined) updates.cargo = cargo;
        if (role !== undefined) updates.role = role;
        if (ativo !== undefined) updates.ativo = ativo;

        const { data: funcionario, error: updateError } = await supabaseAdmin
            .from('funcionarios')
            .update(updates)
            .eq('id', id)
            .select('id, nome, email, cargo, role, ativo, ultimo_login, organizacao_id, created_at')
            .single();

        if (updateError) {
            return res.status(400).json({ success: false, error: updateError.message });
        }

        res.json({ success: true, data: funcionario });
    } catch (error) {
        console.error('Erro ao atualizar funcionário:', error);
        res.status(500).json({ success: false, error: 'Erro interno do servidor' });
    }
});

// POST /api/admin/funcionarios/marcar-login — toca ultimo_login do próprio
// funcionário logo após o login no site. Não usa verificarAdmin porque
// qualquer role (operator incluso) precisa poder tocar o próprio login;
// só confere que o Bearer token é uma sessão Supabase Auth válida e ligada
// a um funcionário ativo. UPDATE em funcionarios só é permitido pra
// service_role (sql/16_dono_todas_filiais_e_contagem_chamados.sql) — direto
// com a anon key (como o SITE fazia antes) sempre voltava 403 (achado
// testando login ao vivo com uma conta nova).
router.post('/funcionarios/marcar-login', async (req, res) => {
    try {
        const authHeader = req.headers.authorization || '';
        const token = authHeader.startsWith('Bearer ') ? authHeader.slice(7) : null;

        if (!token) {
            return res.status(401).json({ success: false, error: 'Token de autenticação ausente' });
        }

        const { data: userData, error: userError } = await supabase.auth.getUser(token);
        if (userError || !userData?.user) {
            return res.status(401).json({ success: false, error: 'Token inválido ou expirado' });
        }

        const { error: updateError } = await supabaseAdmin
            .from('funcionarios')
            .update({ ultimo_login: new Date().toISOString() })
            .eq('auth_user_id', userData.user.id)
            .eq('ativo', true);

        if (updateError) throw updateError;

        res.json({ success: true });
    } catch (error) {
        console.error('Erro ao marcar último login:', error);
        res.status(500).json({ success: false, error: 'Erro interno do servidor' });
    }
});

// GET /api/admin/funcionarios/contagem-chamados?organizacao_id=...&todas_filiais=true
// todas_filiais só tem efeito de verdade pra quem é super_admin — pra
// qualquer outro admin, a contagem fica restrita à própria organização mesmo
// que o parâmetro venha true.
router.get('/funcionarios/contagem-chamados', verificarAdmin, async (req, res) => {
    try {
        const { organizacao_id } = req.query;
        const todasFiliaisPedido = req.query.todas_filiais === 'true';
        const todasFiliais = todasFiliaisPedido && req.funcionario.role === 'super_admin';

        if (!organizacao_id) {
            return res.status(400).json({ success: false, error: 'organizacao_id é obrigatório' });
        }

        if (!todasFiliais && !podeGerenciar(req.funcionario, organizacao_id, 'operator')) {
            return res.status(403).json({ success: false, error: 'Sem permissão para ver essa organização' });
        }

        // Só pode ser chamada com a service_role key (ver
        // sql/16_dono_todas_filiais_e_contagem_chamados.sql) — a anon key é
        // pública e, sem essa trava, daria pra pedir p_todas_filiais = true
        // direto via PostgREST sem nunca passar pela checagem acima.
        const { data, error } = await supabaseAdmin.rpc('contar_chamados_por_funcionario', {
            p_organizacao_id: organizacao_id,
            p_todas_filiais: todasFiliais
        });

        if (error) throw error;

        const contagem = {};
        for (const linha of data || []) {
            contagem[linha.funcionario_id] = {
                em_andamento: Number(linha.em_andamento) || 0,
                finalizados: Number(linha.finalizados) || 0
            };
        }

        res.json({ success: true, contagem });
    } catch (error) {
        console.error('Erro ao contar chamados por funcionário:', error);
        res.status(500).json({ success: false, error: 'Erro interno do servidor' });
    }
});

module.exports = router;

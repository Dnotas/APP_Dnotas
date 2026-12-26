const { supabase } = require('../config/supabase');

// Confere o Bearer token (sessão real do Supabase Auth) e carrega o
// funcionário correspondente via funcionarios.auth_user_id. Só deixa passar
// quem tem role admin ou super_admin e está ativo — usado nas rotas que
// conseguem criar/alterar outros funcionários (poder sensível).
async function verificarAdmin(req, res, next) {
    const authHeader = req.headers.authorization || '';
    const token = authHeader.startsWith('Bearer ') ? authHeader.slice(7) : null;

    if (!token) {
        return res.status(401).json({ success: false, error: 'Token de autenticação ausente' });
    }

    const { data: userData, error: userError } = await supabase.auth.getUser(token);
    if (userError || !userData?.user) {
        return res.status(401).json({ success: false, error: 'Token inválido ou expirado' });
    }

    const { data: funcionario, error: funcionarioError } = await supabase
        .from('funcionarios')
        .select('id, nome, email, role, ativo, organizacao_id')
        .eq('auth_user_id', userData.user.id)
        .eq('ativo', true)
        .single();

    if (funcionarioError || !funcionario) {
        return res.status(403).json({ success: false, error: 'Funcionário não encontrado ou inativo' });
    }

    if (!['admin', 'super_admin'].includes(funcionario.role)) {
        return res.status(403).json({ success: false, error: 'Acesso restrito a administradores' });
    }

    req.funcionario = funcionario;
    next();
}

// Versão "silenciosa": nunca responde com erro, só devolve o funcionário se
// o token for válido e pertencer a um super_admin ativo, ou null em qualquer
// outro caso. Usada em rotas que continuam públicas por padrão (ex.: a fila
// de atendimento) e só ligam um comportamento extra quando quem pediu
// comprovadamente é o dono.
async function obterSuperAdminDoToken(token) {
    if (!token) return null;

    const { data: userData, error: userError } = await supabase.auth.getUser(token);
    if (userError || !userData?.user) return null;

    const { data: funcionario, error: funcionarioError } = await supabase
        .from('funcionarios')
        .select('id, nome, email, role, ativo, organizacao_id')
        .eq('auth_user_id', userData.user.id)
        .eq('ativo', true)
        .eq('role', 'super_admin')
        .single();

    if (funcionarioError || !funcionario) return null;
    return funcionario;
}

module.exports = { verificarAdmin, obterSuperAdminDoToken };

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

// Confere o Bearer token igual verificarAdmin, mas sem exigir role
// admin/super_admin — usado em rotas que qualquer funcionário ativo pode
// chamar (ex.: assumir/finalizar o próprio atendimento). Sem isso, rotas
// que viraram service_role (bypassa toda permissão do banco) confiavam
// cegamente no funcionario_id enviado no corpo da requisição — qualquer um,
// sem estar logado, conseguia se passar por qualquer funcionário (achado em
// revisão de segurança depois de trocar assumir_atendimento/
// finalizar_conversa pra supabaseAdmin).
async function verificarFuncionario(req, res, next) {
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

    req.funcionario = funcionario;
    next();
}

// Matriz não tem organizacao_id em formato de UUID (é a string 'matriz-master',
// o id de verdade da única linha hoje em `organizacoes`) — mas colunas de
// filial_id em outras tabelas (chat_conversations, solicitacoes_relatorios)
// referenciam `filiais`, uma tabela DIFERENTE cuja linha da matriz tem este
// UUID fixo. As duas tabelas hoje têm só essa linha cada (matriz), e este é
// o mapeamento manual entre as duas usado em todo o backend.
const MATRIZ_FILIAL_ID = '11111111-1111-1111-1111-111111111111';

function filialDoFuncionario(funcionario) {
    return funcionario.organizacao_id === 'matriz-master' ? MATRIZ_FILIAL_ID : funcionario.organizacao_id;
}

module.exports = { verificarAdmin, obterSuperAdminDoToken, verificarFuncionario, MATRIZ_FILIAL_ID, filialDoFuncionario };

-- Dono (super_admin da matriz) precisa ver atendimento de todas as filiais,
-- e a tela de Funcionários precisa mostrar quantos chamados cada funcionário
-- tem em andamento/finalizados. Rodar direto no SQL Editor do Supabase.

-- 1. buscar_conversas_atendimento: p_filial_id agora aceita NULL = todas as
-- filiais (o backend só manda NULL depois de confirmar que quem pediu é um
-- super_admin de verdade via token; aqui a função só recebe o valor já
-- decidido).
CREATE OR REPLACE FUNCTION buscar_conversas_atendimento(
    p_filial_id VARCHAR,
    p_funcionario_id VARCHAR DEFAULT NULL,
    p_status VARCHAR(20) DEFAULT NULL,
    p_limite INTEGER DEFAULT 50,
    p_offset INTEGER DEFAULT 0
) RETURNS TABLE (
    id UUID,
    cliente_cnpj VARCHAR(14),
    cliente_nome VARCHAR(100),
    titulo VARCHAR(200),
    status VARCHAR(20),
    prioridade VARCHAR(10),
    atendente_nome VARCHAR(100),
    ultima_mensagem_em TIMESTAMP WITH TIME ZONE,
    mensagens_nao_lidas INTEGER,
    ultima_mensagem TEXT,
    total_mensagens BIGINT,
    created_at TIMESTAMP WITH TIME ZONE
) AS $$
BEGIN
    RETURN QUERY
    SELECT
        c.id,
        c.cliente_cnpj,
        cl.nome_empresa as cliente_nome,
        c.titulo,
        c.status,
        c.prioridade,
        c.atendente_nome,
        c.ultima_mensagem_em,
        c.mensagens_nao_lidas_atendente as mensagens_nao_lidas,
        (SELECT m.conteudo FROM chat_messages m WHERE m.conversa_id = c.id ORDER BY m.created_at DESC LIMIT 1) as ultima_mensagem,
        (SELECT COUNT(*) FROM chat_messages WHERE conversa_id = c.id) as total_mensagens,
        c.created_at
    FROM chat_conversations c
    JOIN clientes cl ON c.cliente_cnpj = cl.cnpj
    WHERE (p_filial_id IS NULL OR c.filial_id = p_filial_id)
    AND (p_funcionario_id IS NULL OR c.atendente_id = p_funcionario_id OR c.atendente_id IS NULL)
    AND (p_status IS NULL OR c.status = p_status)
    ORDER BY
        CASE WHEN c.status = 'aberto' THEN 1
             WHEN c.status = 'em_atendimento' THEN 2
             ELSE 3 END,
        CASE WHEN c.prioridade = 'urgente' THEN 1
             WHEN c.prioridade = 'alta' THEN 2
             WHEN c.prioridade = 'normal' THEN 3
             ELSE 4 END,
        c.ultima_mensagem_em DESC
    LIMIT p_limite
    OFFSET p_offset;
END;
$$ LANGUAGE plpgsql;

-- 2. contar_chamados_por_funcionario: conta chamados em andamento (em
-- atendimento ou aguardando o cliente responder) e finalizados, por
-- funcionário. p_todas_filiais = true ignora p_organizacao_id e traz todos
-- os funcionários de todas as organizações (só pra quem o backend já
-- confirmou ser super_admin).
CREATE OR REPLACE FUNCTION contar_chamados_por_funcionario(
    p_organizacao_id VARCHAR,
    p_todas_filiais BOOLEAN DEFAULT FALSE
) RETURNS TABLE (
    funcionario_id VARCHAR,
    em_andamento BIGINT,
    finalizados BIGINT
) AS $$
BEGIN
    RETURN QUERY
    SELECT
        f.id::VARCHAR AS funcionario_id,
        COUNT(*) FILTER (WHERE c.status IN ('em_atendimento', 'aguardando_cliente')) AS em_andamento,
        COUNT(*) FILTER (WHERE c.status = 'finalizado') AS finalizados
    FROM funcionarios f
    LEFT JOIN chat_conversations c ON c.atendente_id = f.id::VARCHAR
    WHERE (p_todas_filiais OR f.organizacao_id = p_organizacao_id)
    GROUP BY f.id;
END;
$$ LANGUAGE plpgsql;

-- 3. As duas funções acima só podem ser chamadas pelo backend (service_role).
-- Sem isso, qualquer um com a anon key do projeto (que já é pública, vai no
-- bundle do site) conseguiria chamar a RPC direto via PostgREST e pedir
-- p_filial_id/p_todas_filiais = NULL/true por conta própria, pulando por
-- completo a checagem de super_admin que o backend faz antes de decidir
-- esses valores. buscar_conversas_atendimento já existia sem essa trava —
-- mas antes só dava pra ver uma filial de cada vez; agora que ela aceita
-- "todas as filiais", o mesmo buraco vira uma fuga de dados bem maior.
REVOKE EXECUTE ON FUNCTION buscar_conversas_atendimento(VARCHAR, VARCHAR, VARCHAR, INTEGER, INTEGER) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION buscar_conversas_atendimento(VARCHAR, VARCHAR, VARCHAR, INTEGER, INTEGER) TO service_role;

REVOKE EXECUTE ON FUNCTION contar_chamados_por_funcionario(VARCHAR, BOOLEAN) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION contar_chamados_por_funcionario(VARCHAR, BOOLEAN) TO service_role;

-- 4. Mesmo motivo, agora na tabela funcionarios: INSERT/UPDATE/DELETE
-- direto nela só pelo backend (service_role). Sem isso, qualquer um com a
-- anon key consegue chamar o PostgREST direto (ex.: PATCH .../funcionarios
-- ?id=eq.<qualquer-id> com {"role": "super_admin"}) e se promover a dono,
-- pulando por completo o middleware verificarAdmin e a checagem de
-- escalada de privilégio que o backend faz em routes/admin.js. SELECT
-- continua liberado (login e a lista de funcionários leem a tabela direto
-- do site). Como consequência, o site para de conseguir atualizar
-- funcionarios.ultimo_login direto no login (routes de organizacoes.ts) —
-- é só um timestamp cosmético, não crítico, e a tentativa já falhava em
-- silêncio (o código nunca conferia o erro dessa chamada específica).
REVOKE INSERT, UPDATE, DELETE ON funcionarios FROM anon, authenticated;

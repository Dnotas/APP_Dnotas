-- ====================================
-- CORREÇÃO: mensagem do cliente não atualizava a conversa
-- ====================================
-- Bug: enviar_mensagem_chat só atualizava chat_conversations quando quem
-- mandava a mensagem era 'funcionario' — mensagem de 'cliente' era inserida
-- em chat_messages, mas a conversa ficava "parada": status não reabria se
-- estava 'finalizado'/'aguardando_cliente', mensagens_nao_lidas_atendente
-- nunca incrementava, ultima_mensagem_em nunca atualizava. Resultado: uma
-- resposta do cliente numa conversa finalizada some da fila de atendimento;
-- numa conversa em andamento, não ganha nenhum destaque/badge.
--
-- Também corrigido: marcar_mensagens_lidas nunca zerava os contadores
-- mensagens_nao_lidas_atendente/mensagens_nao_lidas_cliente em
-- chat_conversations (só marcava flags por mensagem em chat_messages) — sem
-- isso, o contador novo ficaria preso incrementando pra sempre.

CREATE OR REPLACE FUNCTION enviar_mensagem_chat(
    p_conversa_id UUID,
    p_remetente_tipo VARCHAR(20),
    p_remetente_id VARCHAR(50),
    p_remetente_nome VARCHAR(100),
    p_conteudo TEXT,
    p_tipo_conteudo VARCHAR(20) DEFAULT 'texto',
    p_arquivo_nome VARCHAR(255) DEFAULT NULL,
    p_arquivo_url TEXT DEFAULT NULL,
    p_arquivo_tamanho INTEGER DEFAULT NULL,
    p_arquivo_tipo VARCHAR(100) DEFAULT NULL
) RETURNS UUID AS $$
DECLARE
    v_mensagem_id UUID;
BEGIN
    -- Inserir mensagem
    INSERT INTO chat_messages (
        conversa_id,
        remetente_tipo,
        remetente_id,
        remetente_nome,
        conteudo,
        tipo_conteudo,
        arquivo_nome,
        arquivo_url,
        arquivo_tamanho,
        arquivo_tipo,
        lida_cliente,
        lida_atendente
    ) VALUES (
        p_conversa_id,
        p_remetente_tipo,
        p_remetente_id,
        p_remetente_nome,
        p_conteudo,
        p_tipo_conteudo,
        p_arquivo_nome,
        p_arquivo_url,
        p_arquivo_tamanho,
        p_arquivo_tipo,
        CASE WHEN p_remetente_tipo = 'cliente' THEN true ELSE false END,
        CASE WHEN p_remetente_tipo = 'funcionario' THEN true ELSE false END
    ) RETURNING id INTO v_mensagem_id;

    -- Se funcionário enviou, atualizar status da conversa para "em_atendimento"
    IF p_remetente_tipo = 'funcionario' THEN
        UPDATE chat_conversations
        SET
            status = CASE WHEN status = 'aberto' THEN 'em_atendimento' ELSE status END,
            data_ultimo_atendimento = CURRENT_TIMESTAMP,
            atendente_id = CASE WHEN atendente_id IS NULL THEN p_remetente_id ELSE atendente_id END,
            atendente_nome = CASE WHEN atendente_nome IS NULL THEN p_remetente_nome ELSE atendente_nome END,
            ultima_mensagem_em = CURRENT_TIMESTAMP,
            mensagens_nao_lidas_cliente = mensagens_nao_lidas_cliente + 1
        WHERE id = p_conversa_id;

    -- Se cliente enviou: reabre a conversa se estava finalizada/aguardando
    -- resposta do cliente, soma 1 na contagem de não lidas do atendente, e
    -- atualiza a data da última mensagem (pra ela subir na lista).
    ELSIF p_remetente_tipo = 'cliente' THEN
        UPDATE chat_conversations
        SET
            status = CASE
                WHEN status IN ('finalizado', 'aguardando_cliente') THEN
                    CASE WHEN atendente_id IS NOT NULL THEN 'em_atendimento' ELSE 'aberto' END
                ELSE status
            END,
            ultima_mensagem_em = CURRENT_TIMESTAMP,
            mensagens_nao_lidas_atendente = mensagens_nao_lidas_atendente + 1
        WHERE id = p_conversa_id;
    END IF;

    RETURN v_mensagem_id;
END;
$$ LANGUAGE plpgsql;

-- Zera o contador de não lidas do lado correspondente ao marcar como lida.
CREATE OR REPLACE FUNCTION marcar_mensagens_lidas(
    p_conversa_id UUID,
    p_tipo_usuario VARCHAR(20) -- 'cliente' ou 'funcionario'
) RETURNS INTEGER AS $$
DECLARE
    v_count INTEGER;
BEGIN
    IF p_tipo_usuario = 'cliente' THEN
        UPDATE chat_messages
        SET
            lida_cliente = true,
            data_leitura_cliente = CURRENT_TIMESTAMP
        WHERE conversa_id = p_conversa_id
        AND lida_cliente = false
        AND remetente_tipo != 'cliente';

        GET DIAGNOSTICS v_count = ROW_COUNT;

        UPDATE chat_conversations
        SET mensagens_nao_lidas_cliente = 0
        WHERE id = p_conversa_id;

    ELSIF p_tipo_usuario = 'funcionario' THEN
        UPDATE chat_messages
        SET
            lida_atendente = true,
            data_leitura_atendente = CURRENT_TIMESTAMP
        WHERE conversa_id = p_conversa_id
        AND lida_atendente = false
        AND remetente_tipo = 'cliente';

        GET DIAGNOSTICS v_count = ROW_COUNT;

        UPDATE chat_conversations
        SET mensagens_nao_lidas_atendente = 0
        WHERE id = p_conversa_id;
    END IF;

    RETURN v_count;
END;
$$ LANGUAGE plpgsql;

-- Backfill: conversas existentes com mensagem recente do cliente que a
-- função antiga nunca reabriu/sinalizou. Reabre o que estiver
-- finalizado/aguardando_cliente com a última mensagem vinda do cliente, e
-- recalcula mensagens_nao_lidas_atendente a partir de chat_messages (fonte
-- de verdade: lida_atendente = false e remetente_tipo = 'cliente').
UPDATE chat_conversations c
SET
    status = CASE
        WHEN c.status IN ('finalizado', 'aguardando_cliente')
             AND EXISTS (
                 SELECT 1 FROM chat_messages m
                 WHERE m.conversa_id = c.id AND m.remetente_tipo = 'cliente' AND m.lida_atendente = false
             )
        THEN CASE WHEN c.atendente_id IS NOT NULL THEN 'em_atendimento' ELSE 'aberto' END
        ELSE c.status
    END,
    mensagens_nao_lidas_atendente = (
        SELECT COUNT(*) FROM chat_messages m
        WHERE m.conversa_id = c.id AND m.remetente_tipo = 'cliente' AND m.lida_atendente = false
    );

DO $$
BEGIN
    RAISE NOTICE 'Correção aplicada em %: mensagem do cliente agora atualiza a conversa', CURRENT_TIMESTAMP;
END $$;

import { computed, reactive } from 'vue';
import type { RealtimeChannel, SupabaseClient } from '@supabase/supabase-js';
import { useChatRealtime } from './useChatRealtime';
import * as chatApiReal from '../services/chatApi';
import { useNotifications } from './useNotifications';

type ChatApiDep = { buscarConversasAtendimento: (filialId: string) => Promise<any> };
type NotificationsDep = {
  showNotification: (data: { title: string; body: string }) => unknown;
  checkSupport?: () => void;
  requestPermission?: () => Promise<boolean>;
};

interface Deps {
  chatApi?: ChatApiDep;
  notifications?: NotificationsDep;
}

/**
 * Atendimento global: mantém a contagem de conversas 'aberto' (aguardando um
 * atendente) da filial e dispara notificação quando uma conversa passa a estar
 * aberta. Usado pelo layout, então vale em qualquer tela do site.
 */
export function useAtendimentoGlobal(cliente: SupabaseClient, filialId: string, deps: Deps = {}) {
  const chatApi: ChatApiDep = deps.chatApi ?? chatApiReal;
  const notifications: NotificationsDep = deps.notifications ?? useNotifications();
  const realtime = useChatRealtime(cliente);

  // id -> { status, naoLidas } conhecido de cada conversa da filial
  const conversas = reactive(new Map<string, { status: string; naoLidas: number }>());
  const aguardandoCount = computed(
    () => [...conversas.values()].filter((info) => info.status === 'aberto').length,
  );

  let canal: RealtimeChannel | null = null;
  // Incrementado a cada iniciar()/encerrar(): descarta respostas assíncronas de
  // uma sessão já encerrada, evitando canal órfão.
  let geracao = 0;

  function processarMudanca(linha: any) {
    if (!linha?.id) return;
    const anterior = conversas.get(linha.id);
    const novo = linha.status as string;
    // Realtime entrega a linha crua da tabela chat_conversations: o campo de
    // não lidas do atendente é mensagens_nao_lidas_atendente (ver mesmo
    // mapeamento em ChatView.vue/normalizarConversaRealtime).
    const naoLidas = (linha.mensagens_nao_lidas_atendente as number) ?? 0;
    conversas.set(linha.id, { status: novo, naoLidas });

    // Notifica na transição para 'aberto': conversa nova ou que voltou de outro status
    if (novo === 'aberto' && anterior?.status !== 'aberto') {
      notifications.showNotification({
        title: 'Novo atendimento aguardando',
        body: 'Um cliente está aguardando atendimento.',
      });
      return;
    }

    // Notifica quando o cliente responde numa conversa já conhecida (aumento
    // de não lidas do atendente), mesmo fora da tela de chat.
    if (anterior !== undefined && naoLidas > anterior.naoLidas) {
      notifications.showNotification({
        title: 'Cliente respondeu',
        body: 'Há uma nova mensagem aguardando resposta.',
      });
    }
  }

  async function iniciar(): Promise<void> {
    encerrar();
    if (!filialId) return;

    const minhaGeracao = ++geracao;
    notifications.checkSupport?.();
    await notifications.requestPermission?.();

    try {
      const resposta = await chatApi.buscarConversasAtendimento(filialId);
      if (minhaGeracao !== geracao) return;
      if (resposta?.success && Array.isArray(resposta.data)) {
        conversas.clear();
        for (const conversa of resposta.data) {
          // A API REST/RPC apelida a coluna pra mensagens_nao_lidas; o
          // Realtime (processarMudanca) entrega a linha crua, com o nome
          // original mensagens_nao_lidas_atendente. Aceita os dois.
          conversas.set(conversa.id, {
            status: conversa.status,
            naoLidas: conversa.mensagens_nao_lidas_atendente ?? conversa.mensagens_nao_lidas ?? 0,
          });
        }
      }
    } catch (erro) {
      console.error('Falha ao carregar atendimentos', erro);
    }

    if (minhaGeracao !== geracao) return;
    canal = realtime.ouvirConversas('filial_id', filialId, processarMudanca);
  }

  function encerrar(): void {
    geracao++;
    if (canal) {
      realtime.encerrar(canal);
      canal = null;
    }
  }

  return { aguardandoCount, iniciar, encerrar };
}

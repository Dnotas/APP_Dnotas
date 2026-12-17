import type { RealtimeChannel, SupabaseClient } from '@supabase/supabase-js';

export function useChatRealtime(cliente: SupabaseClient) {
  function ouvirMensagens(conversaId: string, aoInserir: (linha: any) => void): RealtimeChannel {
    const canal = cliente.channel(`chat:${conversaId}`);
    canal.on(
      'postgres_changes',
      { event: 'INSERT', schema: 'public', table: 'chat_messages', filter: `conversa_id=eq.${conversaId}` },
      (payload: any) => aoInserir(payload.new),
    );
    canal.subscribe();
    return canal;
  }

  function ouvirConversas(
    coluna: string,
    valor: string,
    aoMudar: (linha: any) => void,
    idConsumidor = '',
  ): RealtimeChannel {
    // idConsumidor diferencia o tópico do canal entre consumidores que
    // escutam a mesma coluna/valor (ex.: AppLayout/useAtendimentoGlobal e
    // ChatView) — eles compartilham o mesmo SupabaseClient (singleton em
    // supabaseRealtime.ts), e dois `.channel()` com o MESMO tópico no mesmo
    // cliente disputam o mesmo canal Realtime: se o segundo `.on()` chega
    // enquanto o canal ainda está entrando (joining), o servidor vê um
    // número de bindings diferente do esperado e o canal quebra
    // ("mismatch between server and client bindings"), derrubando o
    // Realtime dos dois consumidores. O filtro da query continua baseado
    // só em coluna/valor — idConsumidor só muda o nome do tópico.
    const canal = cliente.channel(`chat:conversas:${coluna}:${valor}${idConsumidor ? ':' + idConsumidor : ''}`);
    canal.on(
      'postgres_changes',
      { event: '*', schema: 'public', table: 'chat_conversations', filter: `${coluna}=eq.${valor}` },
      (payload: any) => aoMudar(payload.new),
    );
    canal.subscribe();
    return canal;
  }

  function encerrar(canal: RealtimeChannel): void {
    cliente.removeChannel(canal);
  }

  return { ouvirMensagens, ouvirConversas, encerrar };
}

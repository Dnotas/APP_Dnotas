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

  function ouvirConversas(coluna: string, valor: string, aoMudar: (linha: any) => void): RealtimeChannel {
    const canal = cliente.channel(`chat:conversas:${coluna}:${valor}`);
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

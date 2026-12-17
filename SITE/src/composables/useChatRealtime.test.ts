import { describe, it, expect, vi } from 'vitest';
import { useChatRealtime } from './useChatRealtime';

describe('useChatRealtime', () => {
  it('ouvirMensagens assina o canal filtrado por conversa_id', () => {
    const canalFalso = { on: vi.fn().mockReturnThis(), subscribe: vi.fn().mockReturnThis() };
    const clienteFalso = { channel: vi.fn(() => canalFalso) } as any;
    const { ouvirMensagens } = useChatRealtime(clienteFalso);
    const cb = vi.fn();
    ouvirMensagens('conv-1', cb);
    expect(clienteFalso.channel).toHaveBeenCalledWith('chat:conv-1');
    expect(canalFalso.on).toHaveBeenCalledWith(
      'postgres_changes',
      expect.objectContaining({ event: 'INSERT', table: 'chat_messages', filter: 'conversa_id=eq.conv-1' }),
      expect.any(Function),
    );
  });

  it('ouvirConversas assina o canal filtrado pela coluna/valor informados', () => {
    const canalFalso = { on: vi.fn().mockReturnThis(), subscribe: vi.fn().mockReturnThis() };
    const clienteFalso = { channel: vi.fn(() => canalFalso) } as any;
    const { ouvirConversas } = useChatRealtime(clienteFalso);
    const cb = vi.fn();
    ouvirConversas('filial_id', 'f1', cb);
    expect(clienteFalso.channel).toHaveBeenCalledWith('chat:conversas:filial_id:f1');
    expect(canalFalso.on).toHaveBeenCalledWith(
      'postgres_changes',
      expect.objectContaining({ event: '*', table: 'chat_conversations', filter: 'filial_id=eq.f1' }),
      expect.any(Function),
    );
  });

  it('ouvirConversas com idConsumidor usa um tópico de canal distinto (mesmo filtro)', () => {
    const canalFalso = { on: vi.fn().mockReturnThis(), subscribe: vi.fn().mockReturnThis() };
    const clienteFalso = { channel: vi.fn(() => canalFalso) } as any;
    const { ouvirConversas } = useChatRealtime(clienteFalso);
    const cb = vi.fn();
    ouvirConversas('filial_id', 'f1', cb, 'global');
    expect(clienteFalso.channel).toHaveBeenCalledWith('chat:conversas:filial_id:f1:global');
    expect(canalFalso.on).toHaveBeenCalledWith(
      'postgres_changes',
      expect.objectContaining({ event: '*', table: 'chat_conversations', filter: 'filial_id=eq.f1' }),
      expect.any(Function),
    );
  });

  it('encerrar remove o canal do cliente', () => {
    const canalFalso = { on: vi.fn().mockReturnThis(), subscribe: vi.fn().mockReturnThis() };
    const removeChannel = vi.fn();
    const clienteFalso = { channel: vi.fn(() => canalFalso), removeChannel } as any;
    const { ouvirMensagens, encerrar } = useChatRealtime(clienteFalso);
    const canal = ouvirMensagens('conv-1', vi.fn());
    encerrar(canal);
    expect(removeChannel).toHaveBeenCalledWith(canal);
  });
});

import { describe, it, expect, vi, beforeEach, type Mock } from 'vitest';
import { useAtendimentoGlobal } from './useAtendimentoGlobal';

// Mesmo padrão de fake de canal/cliente de useChatRealtime.test.ts
function criarClienteFake() {
  const canal = { on: vi.fn().mockReturnThis(), subscribe: vi.fn().mockReturnThis() };
  return {
    canal,
    cliente: {
      channel: vi.fn(() => canal),
      removeChannel: vi.fn(),
    } as any,
  };
}

// Captura o callback registrado em canal.on(...) e simula um evento Realtime
// (o payload do Supabase traz a linha em `new`, como useChatRealtime espera)
function dispararRealtime(canal: { on: any }, linha: any) {
  const callback = canal.on.mock.calls[0][2] as (payload: any) => void;
  callback({ new: linha });
}

describe('useAtendimentoGlobal', () => {
  let fake: ReturnType<typeof criarClienteFake>;
  let chatApiMock: { buscarConversasAtendimento: Mock<[string], Promise<any>> };
  let notificationsFake: { showNotification: ReturnType<typeof vi.fn> };

  beforeEach(() => {
    fake = criarClienteFake();
    chatApiMock = {
      buscarConversasAtendimento: vi.fn<[string], Promise<any>>().mockResolvedValue({
        success: true,
        data: [
          { id: '1', status: 'aberto' },
          { id: '2', status: 'em_atendimento' },
        ],
      }),
    };
    notificationsFake = { showNotification: vi.fn() };
  });

  it('carrega a contagem inicial de conversas aguardando ao iniciar', async () => {
    const { aguardandoCount, iniciar } = useAtendimentoGlobal(fake.cliente, 'filial-1', {
      chatApi: chatApiMock,
      notifications: notificationsFake,
    });
    await iniciar();
    expect(chatApiMock.buscarConversasAtendimento).toHaveBeenCalledWith('filial-1');
    expect(aguardandoCount.value).toBe(1);
  });

  it('incrementa a contagem e dispara notificação quando chega conversa nova em aberto', async () => {
    const { aguardandoCount, iniciar } = useAtendimentoGlobal(fake.cliente, 'filial-1', {
      chatApi: chatApiMock,
      notifications: notificationsFake,
    });
    await iniciar();
    dispararRealtime(fake.canal, { id: '3', status: 'aberto' });
    expect(aguardandoCount.value).toBe(2);
    expect(notificationsFake.showNotification).toHaveBeenCalled();
  });

  it('não dispara notificação quando a conversa muda para em_atendimento (foi assumida)', async () => {
    const { aguardandoCount, iniciar } = useAtendimentoGlobal(fake.cliente, 'filial-1', {
      chatApi: chatApiMock,
      notifications: notificationsFake,
    });
    await iniciar();
    dispararRealtime(fake.canal, { id: '1', status: 'em_atendimento' });
    expect(aguardandoCount.value).toBe(0);
    expect(notificationsFake.showNotification).not.toHaveBeenCalled();
  });

  it('dispara notificação quando cliente responde e conversa volta de aguardando_cliente para aberto', async () => {
    chatApiMock.buscarConversasAtendimento.mockResolvedValue({
      success: true,
      data: [{ id: '9', status: 'aguardando_cliente' }],
    });
    const { aguardandoCount, iniciar } = useAtendimentoGlobal(fake.cliente, 'filial-1', {
      chatApi: chatApiMock,
      notifications: notificationsFake,
    });
    await iniciar();
    expect(aguardandoCount.value).toBe(0);
    dispararRealtime(fake.canal, { id: '9', status: 'aberto' });
    expect(aguardandoCount.value).toBe(1);
    expect(notificationsFake.showNotification).toHaveBeenCalledOnce();
  });

  it('não notifica quando uma conversa já aberta recebe nova atualização com o mesmo status', async () => {
    const { iniciar } = useAtendimentoGlobal(fake.cliente, 'filial-1', {
      chatApi: chatApiMock,
      notifications: notificationsFake,
    });
    await iniciar();
    dispararRealtime(fake.canal, { id: '1', status: 'aberto' });
    expect(notificationsFake.showNotification).not.toHaveBeenCalled();
  });

  it('encerra o canal Realtime ao chamar encerrar()', async () => {
    const { iniciar, encerrar } = useAtendimentoGlobal(fake.cliente, 'filial-1', {
      chatApi: chatApiMock,
      notifications: notificationsFake,
    });
    await iniciar();
    encerrar();
    expect(fake.cliente.removeChannel).toHaveBeenCalledOnce();
    expect(fake.cliente.removeChannel).toHaveBeenCalledWith(fake.canal);
  });

  it('solicita permissão de notificação do navegador ao iniciar', async () => {
    const requestPermission = vi.fn().mockResolvedValue(true);
    const { iniciar } = useAtendimentoGlobal(fake.cliente, 'filial-1', {
      chatApi: chatApiMock,
      notifications: { ...notificationsFake, requestPermission },
    });
    await iniciar();
    expect(requestPermission).toHaveBeenCalledOnce();
  });

  it('não quebra quando filialId é vazio', async () => {
    const { aguardandoCount, iniciar } = useAtendimentoGlobal(fake.cliente, '', {
      chatApi: chatApiMock,
      notifications: notificationsFake,
    });
    await expect(iniciar()).resolves.toBeUndefined();
    expect(chatApiMock.buscarConversasAtendimento).not.toHaveBeenCalled();
    expect(fake.cliente.channel).not.toHaveBeenCalled();
    expect(aguardandoCount.value).toBe(0);
  });

  it('dispara notificação quando o cliente responde (mensagens_nao_lidas_atendente aumenta numa conversa já conhecida)', async () => {
    chatApiMock.buscarConversasAtendimento.mockResolvedValue({
      success: true,
      data: [{ id: '5', status: 'em_atendimento', mensagens_nao_lidas_atendente: 0 }],
    });
    const { iniciar } = useAtendimentoGlobal(fake.cliente, 'filial-1', {
      chatApi: chatApiMock,
      notifications: notificationsFake,
    });
    await iniciar();
    expect(notificationsFake.showNotification).not.toHaveBeenCalled();

    dispararRealtime(fake.canal, { id: '5', status: 'em_atendimento', mensagens_nao_lidas_atendente: 1 });
    expect(notificationsFake.showNotification).toHaveBeenCalledOnce();

    dispararRealtime(fake.canal, { id: '5', status: 'em_atendimento', mensagens_nao_lidas_atendente: 2 });
    expect(notificationsFake.showNotification).toHaveBeenCalledTimes(2);
  });

  it('não dispara notificação na carga inicial mesmo com não lidas > 0', async () => {
    chatApiMock.buscarConversasAtendimento.mockResolvedValue({
      success: true,
      data: [{ id: '6', status: 'em_atendimento', mensagens_nao_lidas_atendente: 4 }],
    });
    const { iniciar } = useAtendimentoGlobal(fake.cliente, 'filial-1', {
      chatApi: chatApiMock,
      notifications: notificationsFake,
    });
    await iniciar();
    expect(notificationsFake.showNotification).not.toHaveBeenCalled();
  });

  it('não quebra quando a chamada inicial falha', async () => {
    chatApiMock.buscarConversasAtendimento.mockRejectedValue(new Error('rede'));
    const { aguardandoCount, iniciar } = useAtendimentoGlobal(fake.cliente, 'filial-1', {
      chatApi: chatApiMock,
      notifications: notificationsFake,
    });
    await expect(iniciar()).resolves.toBeUndefined();
    expect(aguardandoCount.value).toBe(0);
  });

  it('não quebra quando requestPermission rejeita (canal Realtime ainda é inscrito)', async () => {
    const requestPermission = vi.fn().mockRejectedValue(new Error('permissão negada'));
    const { aguardandoCount, iniciar } = useAtendimentoGlobal(fake.cliente, 'filial-1', {
      chatApi: chatApiMock,
      notifications: { ...notificationsFake, requestPermission },
    });
    await expect(iniciar()).resolves.toBeUndefined();
    expect(aguardandoCount.value).toBe(1);
    expect(fake.cliente.channel).toHaveBeenCalled();
  });

  it('pausarNotificacaoResposta() suprime a notificação de "cliente respondeu" mas não a de conversa nova em aberto', async () => {
    chatApiMock.buscarConversasAtendimento.mockResolvedValue({
      success: true,
      data: [{ id: '5', status: 'em_atendimento', mensagens_nao_lidas_atendente: 0 }],
    });
    const { iniciar, pausarNotificacaoResposta, retomarNotificacaoResposta } = useAtendimentoGlobal(
      fake.cliente,
      'filial-1',
      { chatApi: chatApiMock, notifications: notificationsFake },
    );
    await iniciar();
    pausarNotificacaoResposta();

    // Conversa já conhecida com não lidas aumentando: pausado, não notifica.
    dispararRealtime(fake.canal, { id: '5', status: 'em_atendimento', mensagens_nao_lidas_atendente: 1 });
    expect(notificationsFake.showNotification).not.toHaveBeenCalled();

    // Conversa nova entrando em 'aberto': continua notificando mesmo pausado.
    dispararRealtime(fake.canal, { id: '7', status: 'aberto' });
    expect(notificationsFake.showNotification).toHaveBeenCalledOnce();

    // retomarNotificacaoResposta() volta a notificar resposta de cliente.
    retomarNotificacaoResposta();
    dispararRealtime(fake.canal, { id: '5', status: 'em_atendimento', mensagens_nao_lidas_atendente: 2 });
    expect(notificationsFake.showNotification).toHaveBeenCalledTimes(2);
  });
});

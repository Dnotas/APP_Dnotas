import { describe, it, expect, vi, beforeEach } from 'vitest';
import { mount, flushPromises } from '@vue/test-utils';
import { createTestingPinia } from '@pinia/testing';
import ChatView from './ChatView.vue';

vi.mock('@/composables/useChatRealtime', () => {
  let callbackConversas: any;
  const callbacksMensagens: Record<string, any> = {};
  return {
    useChatRealtime: () => ({
      ouvirConversas: (_c: string, _v: string, cb: any) => {
        callbackConversas = cb;
        return { id: 'canal-conversas' };
      },
      ouvirMensagens: (conversaId: string, cb: any) => {
        callbacksMensagens[conversaId] = cb;
        return { id: `canal-${conversaId}` };
      },
      encerrar: vi.fn(),
    }),
    __dispararConversa: (linha: any) => callbackConversas?.(linha),
    __dispararMensagem: (conversaId: string, linha: any) => callbacksMensagens[conversaId]?.(linha),
  };
});

vi.mock('@/services/chatApi', () => ({
  buscarConversasAtendimento: vi.fn().mockResolvedValue({ success: true, data: [] }),
  buscarMensagens: vi.fn().mockResolvedValue({ success: true, data: [] }),
  enviarMensagemFuncionario: vi.fn().mockResolvedValue({ success: true }),
  assumirAtendimento: vi.fn().mockResolvedValue({ success: true }),
  finalizarConversa: vi.fn().mockResolvedValue({ success: true }),
  marcarComoLida: vi.fn().mockResolvedValue({ success: true }),
}));

describe('ChatView', () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  it('conversa nova emitida pelo Realtime aparece na fila sem refresh', async () => {
    const wrapper = mount(ChatView, { global: { plugins: [createTestingPinia()] } });
    await wrapper.vm.$nextTick();
    const { __dispararConversa } = await import('@/composables/useChatRealtime') as any;
    __dispararConversa({ id: 'c1', titulo: 'Suporte', cliente_nome: 'Cliente X', status: 'aberto', mensagens_nao_lidas: 1 });
    await wrapper.vm.$nextTick();
    expect(wrapper.text()).toContain('Suporte');
  });

  it('conversa some da lista de disponiveis quando outro funcionario assume (via realtime)', async () => {
    const wrapper = mount(ChatView, { global: { plugins: [createTestingPinia()] } });
    const { __dispararConversa } = await import('@/composables/useChatRealtime') as any;
    __dispararConversa({ id: 'c1', titulo: 'Suporte', status: 'aberto' });
    await wrapper.vm.$nextTick();
    expect(wrapper.text()).toContain('Assumir');

    __dispararConversa({ id: 'c1', titulo: 'Suporte', status: 'em_atendimento', atendente_nome: 'Outro Funcionário' });
    await wrapper.vm.$nextTick();
    expect(wrapper.text()).not.toContain('Assumir');
  });

  it('nao marca como assumida na lista quando o backend recusa (outro funcionario ja levou na frente)', async () => {
    const chatApi: any = await import('@/services/chatApi');
    chatApi.assumirAtendimento.mockResolvedValueOnce({ success: false, error: 'Conversa não disponível para assumir' });

    const wrapper = mount(ChatView, { global: { plugins: [createTestingPinia()] } });
    const { __dispararConversa } = await import('@/composables/useChatRealtime') as any;
    __dispararConversa({ id: 'c1', titulo: 'Suporte', status: 'aberto' });
    await wrapper.vm.$nextTick();

    const botaoAssumir = wrapper.findAll('button').find((b) => b.text() === 'Assumir');
    await botaoAssumir!.trigger('click');
    await flushPromises();

    expect(wrapper.text()).toContain('Assumir');
  });

  it('nao esconde o composer quando o backend recusa finalizar (funcionario nao autorizado)', async () => {
    const chatApi: any = await import('@/services/chatApi');
    chatApi.finalizarConversa.mockResolvedValueOnce({ success: false, error: 'Funcionário não autorizado a finalizar esta conversa' });

    const wrapper = mount(ChatView, { global: { plugins: [createTestingPinia()] } });
    const { __dispararConversa } = await import('@/composables/useChatRealtime') as any;
    __dispararConversa({ id: 'c1', titulo: 'Suporte', status: 'em_atendimento', atendente_nome: 'Eu' });
    await wrapper.vm.$nextTick();

    await wrapper.find('.cursor-pointer').trigger('click');
    await flushPromises();

    const botaoFinalizar = wrapper.findAll('button').find((b) => b.text().includes('Finalizar'));
    await botaoFinalizar!.trigger('click');
    await flushPromises();

    expect(wrapper.find('textarea').exists()).toBe(true);
  });

  it('mapeia mensagens_nao_lidas_atendente (nome real da coluna no banco) pro badge de nao lidas', async () => {
    const wrapper = mount(ChatView, { global: { plugins: [createTestingPinia()] } });
    const { __dispararConversa } = await import('@/composables/useChatRealtime') as any;
    __dispararConversa({ id: 'c1', titulo: 'Suporte', cliente_nome: 'Cliente X', status: 'aberto', mensagens_nao_lidas_atendente: 3 });
    await wrapper.vm.$nextTick();
    expect(wrapper.text()).toContain('3');
  });

  it('nao perde uma mensagem que chegou via realtime quando um envio dispara reload da conversa', async () => {
    const chatApi: any = await import('@/services/chatApi');
    chatApi.buscarMensagens.mockResolvedValue({
      success: true,
      data: [{ id: 'm1', remetente_tipo: 'funcionario', conteudo: 'oi', created_at: new Date().toISOString() }],
    });

    const wrapper = mount(ChatView, { global: { plugins: [createTestingPinia()] } });
    const { __dispararConversa, __dispararMensagem } = await import('@/composables/useChatRealtime') as any;
    __dispararConversa({ id: 'c1', titulo: 'Suporte', status: 'em_atendimento', atendente_nome: 'Eu' });
    await wrapper.vm.$nextTick();

    await wrapper.find('.cursor-pointer').trigger('click');
    await flushPromises();

    __dispararMensagem('c1', { id: 'm2', remetente_tipo: 'cliente', conteudo: 'chegou via realtime', created_at: new Date().toISOString() });
    await wrapper.vm.$nextTick();

    await wrapper.find('textarea').setValue('nova mensagem');
    await wrapper.find('form').trigger('submit.prevent');
    await flushPromises();

    expect(wrapper.text()).toContain('chegou via realtime');
  });
});

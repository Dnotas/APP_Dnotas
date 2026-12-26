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

  it('mantém a conversa recebida via realtime quando o refresh automático que a segue falha (ex.: erro 500 do backend)', async () => {
    // Com organizacao_id setado, filialId fica truthy e carregarTemplates()
    // dispara um fetch() global de verdade (não passa pelo mock de chatApi) —
    // sem isso o teste tentaria uma chamada de rede real e nunca chegaria a
    // registrar o canal do Realtime a tempo.
    const fetchOriginal = global.fetch;
    global.fetch = vi.fn().mockResolvedValue({ ok: true, json: async () => ({ success: true, data: [] }) }) as any;

    const wrapper = mount(ChatView, {
      global: {
        plugins: [
          createTestingPinia({
            initialState: { auth: { user: { id: 'f1', organizacao_id: 'matriz-master' }, token: 'tok' } },
          }),
        ],
      },
    });
    await flushPromises();

    const chatApi: any = await import('@/services/chatApi');
    chatApi.buscarConversasAtendimento.mockResolvedValueOnce({
      success: false,
      error: 'Erro interno do servidor',
      details: 'permission denied for function buscar_conversas_atendimento',
    });

    const { __dispararConversa } = await import('@/composables/useChatRealtime') as any;
    __dispararConversa({ id: 'c1', titulo: 'Suporte', cliente_nome: 'Cliente X', status: 'aberto', mensagens_nao_lidas: 1 });
    await flushPromises();

    expect(wrapper.text()).toContain('Suporte');

    global.fetch = fetchOriginal;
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

    // tela começa na aba Aguardando; uma conversa em_atendimento só aparece
    // na aba Atendendo
    const abaAtendendo = wrapper.findAll('[role="tab"]').find((t) => t.text().includes('Atendendo'));
    await abaAtendendo!.trigger('click');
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

    // tela começa na aba Aguardando; uma conversa em_atendimento só aparece
    // na aba Atendendo
    const abaAtendendo = wrapper.findAll('[role="tab"]').find((t) => t.text().includes('Atendendo'));
    await abaAtendendo!.trigger('click');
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

  it('mostra as abas Aguardando e Atendendo, e o botão de Finalizados, cada um com sua contagem', async () => {
    const wrapper = mount(ChatView, { global: { plugins: [createTestingPinia()] } });
    const { __dispararConversa } = await import('@/composables/useChatRealtime') as any;
    __dispararConversa({ id: 'c1', titulo: 'Suporte 1', status: 'aberto' });
    __dispararConversa({ id: 'c2', titulo: 'Suporte 2', status: 'aberto' });
    __dispararConversa({ id: 'c3', titulo: 'Suporte 3', status: 'em_atendimento', atendente_nome: 'Eu' });
    __dispararConversa({ id: 'c4', titulo: 'Suporte 4', status: 'finalizado' });
    await wrapper.vm.$nextTick();

    expect(wrapper.text()).toContain('Aguardando');
    expect(wrapper.text()).toContain('Atendendo');
    expect(wrapper.text()).toContain('2');

    const botaoFinalizados = wrapper.find('button[title="Finalizados"]');
    expect(botaoFinalizados.exists()).toBe(true);
    expect(botaoFinalizados.text()).toContain('1');
  });

  it('clicar no botão de Finalizados mostra só as conversas finalizadas', async () => {
    const wrapper = mount(ChatView, { global: { plugins: [createTestingPinia()] } });
    const { __dispararConversa } = await import('@/composables/useChatRealtime') as any;
    __dispararConversa({ id: 'c1', titulo: 'Conversa Aberta', status: 'aberto' });
    __dispararConversa({ id: 'c2', titulo: 'Conversa Finalizada', status: 'finalizado' });
    await wrapper.vm.$nextTick();

    await wrapper.find('button[title="Finalizados"]').trigger('click');
    await wrapper.vm.$nextTick();

    expect(wrapper.text()).toContain('Conversa Finalizada');
    expect(wrapper.text()).not.toContain('Conversa Aberta');
  });

  it('clicar na aba Atendendo mostra só as conversas em_atendimento', async () => {
    const wrapper = mount(ChatView, { global: { plugins: [createTestingPinia()] } });
    const { __dispararConversa } = await import('@/composables/useChatRealtime') as any;
    __dispararConversa({ id: 'c1', titulo: 'Conversa Aberta', status: 'aberto' });
    __dispararConversa({ id: 'c2', titulo: 'Conversa Atendendo', status: 'em_atendimento', atendente_nome: 'Eu' });
    __dispararConversa({ id: 'c3', titulo: 'Conversa Finalizada', status: 'finalizado' });
    await wrapper.vm.$nextTick();

    const abaAtendendo = wrapper.findAll('[role="tab"]').find((t) => t.text().includes('Atendendo'));
    await abaAtendendo!.trigger('click');
    await wrapper.vm.$nextTick();

    expect(wrapper.text()).toContain('Conversa Atendendo');
    expect(wrapper.text()).not.toContain('Conversa Aberta');
    expect(wrapper.text()).not.toContain('Conversa Finalizada');
  });

  it('o filtro "Fila" mostra só as conversas da prioridade selecionada', async () => {
    const wrapper = mount(ChatView, { global: { plugins: [createTestingPinia()] } });
    const { __dispararConversa } = await import('@/composables/useChatRealtime') as any;
    __dispararConversa({ id: 'c1', titulo: 'Conversa Normal', status: 'aberto', prioridade: 'normal' });
    __dispararConversa({ id: 'c2', titulo: 'Conversa Urgente', status: 'aberto', prioridade: 'urgente' });
    await wrapper.vm.$nextTick();

    await wrapper.find('select').setValue('urgente');
    await wrapper.vm.$nextTick();

    expect(wrapper.text()).toContain('Conversa Urgente');
    expect(wrapper.text()).not.toContain('Conversa Normal');
  });

  it('pausa a notificação de "cliente respondeu" do atendimento global ao montar e retoma ao desmontar', async () => {
    const pausarNotificacaoResposta = vi.fn();
    const retomarNotificacaoResposta = vi.fn();
    const wrapper = mount(ChatView, {
      global: {
        plugins: [createTestingPinia()],
        provide: { atendimentoGlobal: { pausarNotificacaoResposta, retomarNotificacaoResposta } },
      },
    });
    await wrapper.vm.$nextTick();
    expect(pausarNotificacaoResposta).toHaveBeenCalledOnce();
    expect(retomarNotificacaoResposta).not.toHaveBeenCalled();

    wrapper.unmount();
    expect(retomarNotificacaoResposta).toHaveBeenCalledOnce();
  });

  it('não quebra quando montado sem AppLayout real (sem atendimentoGlobal injetado)', async () => {
    // ChatView.test.ts conta com o stub global de AppLayout (ver
    // src/test/setup.ts), então aqui não há provide('atendimentoGlobal', ...)
    // nenhum — confirma o fallback seguro do inject com default null.
    const wrapper = mount(ChatView, { global: { plugins: [createTestingPinia()] } });
    await expect(wrapper.vm.$nextTick()).resolves.toBeUndefined();
    wrapper.unmount();
  });

  it('a aba Atendendo também mostra conversas aguardando_cliente', async () => {
    const wrapper = mount(ChatView, { global: { plugins: [createTestingPinia()] } });
    const { __dispararConversa } = await import('@/composables/useChatRealtime') as any;
    __dispararConversa({ id: 'c1', titulo: 'Conversa Aberta', status: 'aberto' });
    __dispararConversa({ id: 'c2', titulo: 'Conversa Aguardando Cliente', status: 'aguardando_cliente', atendente_nome: 'Eu' });
    await wrapper.vm.$nextTick();

    // a aba Atendendo já conta aguardando_cliente antes mesmo de ser clicada
    const abaAtendendo = wrapper.findAll('[role="tab"]').find((t) => t.text().includes('Atendendo'));
    expect(abaAtendendo!.text()).toContain('1');

    await abaAtendendo!.trigger('click');
    await wrapper.vm.$nextTick();

    expect(wrapper.text()).toContain('Conversa Aguardando Cliente');
    expect(wrapper.text()).not.toContain('Conversa Aberta');
  });

  it('mostra Online de cara quando o funcionário logado já está ativo no banco', async () => {
    const wrapper = mount(ChatView, {
      global: {
        plugins: [
          createTestingPinia({
            initialState: { auth: { user: { id: 'f1', atendimento_ativo: true }, token: 'tok' } },
          }),
        ],
      },
    });
    await wrapper.vm.$nextTick();

    expect(wrapper.text()).toContain('Online');
    expect(wrapper.text()).not.toContain('Offline');
  });

  it('mostra Offline quando o funcionário logado está inativo no banco', async () => {
    const wrapper = mount(ChatView, {
      global: {
        plugins: [
          createTestingPinia({
            initialState: { auth: { user: { id: 'f1', atendimento_ativo: false }, token: 'tok' } },
          }),
        ],
      },
    });
    await wrapper.vm.$nextTick();

    expect(wrapper.text()).toContain('Offline');
  });
});

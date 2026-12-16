import { describe, it, expect, vi } from 'vitest';
import { mount } from '@vue/test-utils';
import { createTestingPinia } from '@pinia/testing';
import ChatView from './ChatView.vue';

vi.mock('@/composables/useChatRealtime', () => {
  let callbackConversas: any;
  return {
    useChatRealtime: () => ({
      ouvirConversas: (_c: string, _v: string, cb: any) => { callbackConversas = cb; },
      ouvirMensagens: vi.fn(),
      encerrar: vi.fn(),
    }),
    __dispararConversa: (linha: any) => callbackConversas?.(linha),
  };
});

describe('ChatView', () => {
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
});

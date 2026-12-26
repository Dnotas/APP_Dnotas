import { describe, it, expect, vi, beforeEach } from 'vitest';
import { mount, flushPromises } from '@vue/test-utils';
import { createTestingPinia } from '@pinia/testing';
import { defineComponent, provide, computed, h, ref } from 'vue';
import DashboardView from './DashboardView.vue';

const aguardandoRef = ref(2);

// O AppLayout real provê a contagem (via provide) e já tem a própria assinatura
// Realtime. Aqui ele é trocado por um stub que provê a mesma chave, para testar
// só o que o DashboardView faz com o valor injetado.
const AppLayoutStub = defineComponent({
  setup(_props, { slots }) {
    provide('atendimentoGlobal', {
      aguardandoCount: computed(() => aguardandoRef.value),
    });
    return () => h('div', slots.default?.());
  },
});

vi.mock('@/services/organizacoes', async (importOriginal) => {
  const original: any = await importOriginal();
  return {
    ...original,
    organizacoesService: {
      ...original.organizacoesService,
      getFiliais: vi.fn().mockResolvedValue({
        success: true,
        filiais: [{ id: 'filial-x', nome: 'Filial X', ativo: true }],
      }),
    },
  };
});

const RouterLinkStub = {
  props: ['to'],
  template: '<a :href="to"><slot /></a>',
};

function montar(user: Record<string, unknown> | null) {
  return mount(DashboardView, {
    global: {
      plugins: [
        createTestingPinia({
          createSpy: vi.fn,
          initialState: { auth: { user } },
        }),
      ],
      stubs: { 'router-link': RouterLinkStub, AppLayout: AppLayoutStub },
    },
  });
}

const MATRIZ_ADMIN = { nome: 'Admin Matriz', organizacao_id: 'matriz-master', role: 'admin' };

describe('DashboardView', () => {
  beforeEach(() => {
    vi.clearAllMocks();
    aguardandoRef.value = 2;
  });

  it('mostra a seção "Gestão de Filiais" quando o usuário é admin da matriz', async () => {
    const wrapper = montar(MATRIZ_ADMIN);
    await flushPromises();
    expect(wrapper.text()).toContain('Gestão de Franquias');
  });

  it('não mostra a seção "Gestão de Filiais" para funcionário de filial comum', async () => {
    const wrapper = montar({ nome: 'Operador Filial', organizacao_id: 'filial-x', role: 'operator' });
    await flushPromises();
    expect(wrapper.text()).not.toContain('Gestão de Franquias');
  });

  it('não mostra a seção "Gestão de Filiais" para operador da matriz (role não admin)', async () => {
    const wrapper = montar({ nome: 'Operador Matriz', organizacao_id: 'matriz-master', role: 'operator' });
    await flushPromises();
    expect(wrapper.text()).not.toContain('Gestão de Franquias');
  });

  it('não reimplementa cadastro de cliente ou funcionário (sem formulário de criação na própria tela)', async () => {
    const wrapper = montar(MATRIZ_ADMIN);
    await flushPromises();
    expect(wrapper.find('form').exists()).toBe(false);
  });

  it('card de atendimentos aguardando mostra a contagem injetada pelo layout', async () => {
    const wrapper = montar(MATRIZ_ADMIN);
    await flushPromises();
    expect(wrapper.text()).toMatch(/2\s*Atendimentos aguardando/);
  });

  it('card reage quando a contagem injetada muda', async () => {
    const wrapper = montar(MATRIZ_ADMIN);
    await flushPromises();
    aguardandoRef.value = 5;
    await wrapper.vm.$nextTick();
    expect(wrapper.text()).toMatch(/5\s*Atendimentos aguardando/);
  });
});

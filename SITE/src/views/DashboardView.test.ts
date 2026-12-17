import { describe, it, expect, vi, beforeEach } from 'vitest';
import { mount, flushPromises } from '@vue/test-utils';
import { createTestingPinia } from '@pinia/testing';
import { ref } from 'vue';
import DashboardView from './DashboardView.vue';

const aguardandoCountRef = ref(2);

vi.mock('@/composables/useAtendimentoGlobal', () => ({
  useAtendimentoGlobal: () => ({
    aguardandoCount: aguardandoCountRef,
    iniciar: vi.fn(),
    encerrar: vi.fn(),
  }),
}));

vi.mock('@/services/supabaseRealtime', () => ({
  criarClienteRealtime: () => ({}),
}));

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

vi.mock('vue-router', () => ({
  useRouter: () => ({ push: vi.fn() }),
  useRoute: () => ({ name: 'dashboard', path: '/dashboard' }),
}));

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
      stubs: { 'router-link': RouterLinkStub },
    },
  });
}

describe('DashboardView', () => {
  beforeEach(() => {
    vi.clearAllMocks();
    aguardandoCountRef.value = 2;
  });

  it('mostra a seção "Gestão de Filiais" quando o usuário é admin da matriz', async () => {
    const wrapper = montar({
      nome: 'Admin Matriz',
      organizacao_id: 'matriz-master',
      role: 'admin',
    });
    await flushPromises();
    expect(wrapper.text()).toContain('Gestão de Filiais');
  });

  it('não mostra a seção "Gestão de Filiais" para funcionário de filial comum', async () => {
    const wrapper = montar({
      nome: 'Operador Filial',
      organizacao_id: 'filial-x',
      role: 'operator',
    });
    await flushPromises();
    expect(wrapper.text()).not.toContain('Gestão de Filiais');
  });

  it('não reimplementa cadastro de cliente ou funcionário (sem formulário de criação na própria tela)', async () => {
    const wrapper = montar({
      nome: 'Admin Matriz',
      organizacao_id: 'matriz-master',
      role: 'admin',
    });
    await flushPromises();
    expect(wrapper.find('form').exists()).toBe(false);
  });
});

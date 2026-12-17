import { describe, it, expect, vi, beforeEach } from 'vitest';
import { mount, flushPromises } from '@vue/test-utils';
import { createTestingPinia } from '@pinia/testing';
import DashboardView from './DashboardView.vue';

// Realtime fake: cada channel() cria um canal novo e guarda os callbacks de `on`
const canais: { on: ReturnType<typeof vi.fn>; subscribe: ReturnType<typeof vi.fn> }[] = [];
const clienteFake = {
  channel: vi.fn(() => {
    const canal = { on: vi.fn().mockReturnThis(), subscribe: vi.fn().mockReturnThis() };
    canais.push(canal);
    return canal;
  }),
  removeChannel: vi.fn(),
};

vi.mock('@/services/supabaseRealtime', () => ({
  criarClienteRealtime: () => clienteFake,
}));

// Só as bordas externas do composable são mockadas (não o composable em si)
vi.mock('@/services/chatApi', () => ({
  buscarConversasAtendimento: vi.fn().mockResolvedValue({
    success: true,
    data: [
      { id: '1', status: 'aberto' },
      { id: '2', status: 'aberto' },
      { id: '3', status: 'em_atendimento' },
    ],
  }),
}));

vi.mock('@/composables/useNotifications', () => ({
  useNotifications: () => ({ showNotification: vi.fn(), checkSupport: vi.fn() }),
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
    canais.length = 0;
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

  it('não mostra a seção "Gestão de Filiais" para operador da matriz (role não admin)', async () => {
    const wrapper = montar({
      nome: 'Operador Matriz',
      organizacao_id: 'matriz-master',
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

  it('card de atendimentos aguardando reflete a contagem real de conversas abertas (não é 0 fixo)', async () => {
    const wrapper = montar({
      nome: 'Admin Matriz',
      organizacao_id: 'matriz-master',
      role: 'admin',
    });
    await flushPromises();
    expect(wrapper.text()).toMatch(/2\s*Atendimentos aguardando/);
  });

  it('atualiza o card quando chega conversa nova em aberto pelo Realtime', async () => {
    const wrapper = montar({
      nome: 'Admin Matriz',
      organizacao_id: 'matriz-master',
      role: 'admin',
    });
    await flushPromises();
    expect(canais.length).toBeGreaterThan(0);

    for (const canal of canais) {
      const callback = canal.on.mock.calls[0][2] as (payload: any) => void;
      callback({ new: { id: '9', status: 'aberto' } });
    }
    await wrapper.vm.$nextTick();
    expect(wrapper.text()).toMatch(/3\s*Atendimentos aguardando/);
  });
});

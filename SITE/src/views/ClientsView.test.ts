import { describe, it, expect, vi, beforeEach } from 'vitest';
import { mount, flushPromises } from '@vue/test-utils';
import { defineComponent, h } from 'vue';
import ClientsView from './ClientsView.vue';

const AppLayoutStub = defineComponent({
  setup(_props, { slots }) {
    return () => h('div', slots.default?.());
  },
});

const getClients = vi.fn();

vi.mock('@/services/api', () => ({
  apiService: {
    getClients: (...args: unknown[]) => getClients(...args),
  },
}));

vi.mock('@/stores/auth', () => ({
  useAuthStore: () => ({ user: { filial_id: 'matriz' } }),
}));

const clientes = [
  {
    id: '1',
    cnpj: '11222333000181',
    nome_empresa: 'Padaria Central',
    email: 'central@padaria.com',
    filial_id: 'matriz',
    is_active: true,
    created_at: '2026-01-01T00:00:00Z',
  },
  {
    id: '2',
    cnpj: '44555666000177',
    nome_empresa: 'Mercado Sul',
    email: 'contato@mercadosul.com',
    filial_id: 'matriz',
    is_active: false,
    created_at: '2026-01-02T00:00:00Z',
  },
];

async function montar() {
  const wrapper = mount(ClientsView, {
    global: {
      stubs: { AppLayout: AppLayoutStub },
    },
  });
  await flushPromises();
  return wrapper;
}

describe('ClientsView', () => {
  beforeEach(() => {
    vi.clearAllMocks();
    getClients.mockResolvedValue(clientes);
  });

  it('busca os clientes da filial do usuário', async () => {
    await montar();
    expect(getClients).toHaveBeenCalledWith('matriz');
  });

  it('renderiza uma linha por cliente retornado pela API', async () => {
    const wrapper = await montar();

    expect(wrapper.text()).toContain('Padaria Central');
    expect(wrapper.text()).toContain('Mercado Sul');

    const botoesEditar = wrapper.findAll('button').filter((b) => b.text() === 'Editar');
    expect(botoesEditar).toHaveLength(2);
  });

  it('mostra o estado vazio quando não há clientes', async () => {
    getClients.mockResolvedValue([]);
    const wrapper = await montar();
    expect(wrapper.text()).toContain('Nenhum cliente cadastrado');
  });
});

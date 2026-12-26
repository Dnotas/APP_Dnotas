import { describe, it, expect, vi, beforeEach } from 'vitest';
import { mount } from '@vue/test-utils';
import { createTestingPinia } from '@pinia/testing';
import { ref } from 'vue';
import AppLayout from './AppLayout.vue';

const iniciarMock = vi.fn();
const encerrarMock = vi.fn();
const aguardandoCountRef = ref(3);

vi.mock('@/composables/useAtendimentoGlobal', () => ({
  useAtendimentoGlobal: () => ({
    aguardandoCount: aguardandoCountRef,
    iniciar: iniciarMock,
    encerrar: encerrarMock,
  }),
}));

vi.mock('@/services/supabaseRealtime', () => ({
  criarClienteRealtime: () => ({}),
}));

vi.mock('vue-router', () => ({
  useRouter: () => ({ push: vi.fn() }),
  useRoute: () => ({ name: 'dashboard', path: '/dashboard' }),
}));

const RouterLinkStub = {
  props: ['to'],
  template: '<a :href="to"><slot /></a>',
};

function montar(user: Record<string, unknown> | null) {
  return mount(AppLayout, {
    slots: { default: '<div>conteudo</div>' },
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

describe('AppLayout', () => {
  beforeEach(() => {
    vi.clearAllMocks();
    aguardandoCountRef.value = 3;
  });

  it('mostra o item "Atendimento" com a contagem real de aguardandoCount, não um valor fixo', async () => {
    const wrapper = montar({ nome: 'Ana Lima', organizacao_id: 'filial-x', role: 'operator' });
    expect(wrapper.text()).toContain('Atendimento');
    expect(wrapper.text()).toContain('3');

    aguardandoCountRef.value = 7;
    await wrapper.vm.$nextTick();
    expect(wrapper.text()).toContain('7');
    expect(wrapper.text()).not.toContain('3');
  });

  it('mostra os itens de admin (Filiais, Time) só quando organizacao_id é matriz-master e role é admin/super_admin', () => {
    const admin = montar({ nome: 'Admin', organizacao_id: 'matriz-master', role: 'admin' });
    expect(admin.text()).toContain('Gestão de Franquias');
    expect(admin.text()).toContain('Time');

    const superAdmin = montar({ nome: 'Admin', organizacao_id: 'matriz-master', role: 'super_admin' });
    expect(superAdmin.text()).toContain('Gestão de Franquias');

    const filial = montar({ nome: 'Op', organizacao_id: 'filial-x', role: 'admin' });
    expect(filial.text()).not.toContain('Gestão de Franquias');
    expect(filial.text()).not.toContain('Time');

    const operadorMatriz = montar({ nome: 'Op', organizacao_id: 'matriz-master', role: 'operator' });
    expect(operadorMatriz.text()).not.toContain('Gestão de Franquias');
  });

  it('chama iniciar() ao montar e encerrar() do composable de atendimento global ao desmontar', () => {
    const wrapper = montar({ nome: 'Ana', organizacao_id: 'filial-x', role: 'operator' });
    expect(iniciarMock).toHaveBeenCalledOnce();
    wrapper.unmount();
    expect(encerrarMock).toHaveBeenCalledOnce();
  });
});

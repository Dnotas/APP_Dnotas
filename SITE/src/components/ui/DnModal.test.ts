import { describe, it, expect } from 'vitest';
import { mount } from '@vue/test-utils';
import DnModal from './DnModal.vue';

describe('DnModal', () => {
  it('só renderiza o conteúdo quando modelValue é true', async () => {
    const wrapper = mount(DnModal, { props: { modelValue: false }, slots: { default: 'conteúdo' } });
    expect(wrapper.text()).not.toContain('conteúdo');
    await wrapper.setProps({ modelValue: true });
    expect(wrapper.text()).toContain('conteúdo');
  });

  it('renderiza o slot footer quando aberto', async () => {
    const wrapper = mount(DnModal, {
      props: { modelValue: true },
      slots: { default: 'conteúdo', footer: '<button>Confirmar</button>' },
    });
    expect(wrapper.text()).toContain('Confirmar');
  });

  it('emite update:modelValue false ao clicar no backdrop/fechar', async () => {
    const wrapper = mount(DnModal, { props: { modelValue: true }, slots: { default: 'conteúdo' } });
    await wrapper.find('[data-testid="dn-modal-close"]').trigger('click');
    expect(wrapper.emitted('update:modelValue')?.[0]).toEqual([false]);
  });
});

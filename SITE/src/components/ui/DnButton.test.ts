import { describe, it, expect } from 'vitest';
import { mount } from '@vue/test-utils';
import DnButton from './DnButton.vue';

describe('DnButton', () => {
  it('emite click quando clicado e não quando disabled', async () => {
    const wrapper = mount(DnButton, { props: { disabled: false }, slots: { default: 'Salvar' } });
    await wrapper.trigger('click');
    expect(wrapper.emitted('click')).toHaveLength(1);
    await wrapper.setProps({ disabled: true });
    await wrapper.trigger('click');
    expect(wrapper.emitted('click')).toHaveLength(1); // não aumenta
  });

  it('renderiza o slot default', () => {
    const wrapper = mount(DnButton, { slots: { default: 'Salvar' } });
    expect(wrapper.text()).toContain('Salvar');
  });

  it('aplica fundo sólido para variant primary (default)', () => {
    const wrapper = mount(DnButton, { slots: { default: 'Salvar' } });
    expect(wrapper.classes().join(' ')).toContain('dn-action');
  });

  it('aplica estilo distinto para variant danger', () => {
    const wrapper = mount(DnButton, { props: { variant: 'danger' }, slots: { default: 'Excluir' } });
    expect(wrapper.classes().join(' ')).toContain('danger');
  });

  it('desabilita o botão via atributo disabled quando prop disabled é true', () => {
    const wrapper = mount(DnButton, { props: { disabled: true }, slots: { default: 'Salvar' } });
    expect(wrapper.attributes('disabled')).toBeDefined();
  });
});

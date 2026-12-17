import { describe, it, expect } from 'vitest';
import { mount } from '@vue/test-utils';
import DnBadge from './DnBadge.vue';

describe('DnBadge', () => {
  it('aplica a classe de cor conforme o tone', () => {
    const wrapper = mount(DnBadge, { props: { tone: 'danger' }, slots: { default: 'Urgente' } });
    expect(wrapper.classes().join(' ')).toContain('danger');
  });

  it('renderiza o conteúdo do slot', () => {
    const wrapper = mount(DnBadge, { props: { tone: 'success' }, slots: { default: 'Pago' } });
    expect(wrapper.text()).toContain('Pago');
  });

  it('aplica classe neutra para tone neutral', () => {
    const wrapper = mount(DnBadge, { props: { tone: 'neutral' }, slots: { default: 'Pendente' } });
    expect(wrapper.classes().join(' ')).not.toContain('danger');
    expect(wrapper.classes().join(' ')).not.toContain('success');
    expect(wrapper.classes().join(' ')).not.toContain('warning');
  });
});

import { describe, it, expect } from 'vitest';
import { mount } from '@vue/test-utils';
import DnTabs from './DnTabs.vue';

describe('DnTabs', () => {
  it('emite update:modelValue com o value da aba clicada', async () => {
    const tabs = [
      { value: 'aberto', label: 'Aguardando' },
      { value: 'em_atendimento', label: 'Atendendo' },
    ];
    const wrapper = mount(DnTabs, { props: { tabs, modelValue: 'aberto' } });
    await wrapper.findAll('button')[1].trigger('click');
    expect(wrapper.emitted('update:modelValue')?.[0]).toEqual(['em_atendimento']);
  });

  it('exibe o count quando fornecido', () => {
    const tabs = [{ value: 'aberto', label: 'Aguardando', count: 3 }];
    const wrapper = mount(DnTabs, { props: { tabs, modelValue: 'aberto' } });
    expect(wrapper.text()).toContain('3');
  });

  it('marca a aba ativa conforme modelValue', () => {
    const tabs = [
      { value: 'aberto', label: 'Aguardando' },
      { value: 'fechado', label: 'Fechados' },
    ];
    const wrapper = mount(DnTabs, { props: { tabs, modelValue: 'fechado' } });
    const buttons = wrapper.findAll('button');
    expect(buttons[1].attributes('aria-selected')).toBe('true');
    expect(buttons[0].attributes('aria-selected')).toBe('false');
  });
});

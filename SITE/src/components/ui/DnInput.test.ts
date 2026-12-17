import { describe, it, expect } from 'vitest';
import { mount } from '@vue/test-utils';
import DnInput from './DnInput.vue';

describe('DnInput', () => {
  it('reflete e atualiza o v-model', async () => {
    const wrapper = mount(DnInput, { props: { modelValue: '' } });
    const input = wrapper.find('input');
    await input.setValue('oi');
    expect(wrapper.emitted('update:modelValue')?.[0]).toEqual(['oi']);
  });

  it('exibe o label quando fornecido', () => {
    const wrapper = mount(DnInput, { props: { modelValue: '', label: 'Nome' } });
    expect(wrapper.text()).toContain('Nome');
  });

  it('exibe a mensagem de erro quando fornecida', () => {
    const wrapper = mount(DnInput, { props: { modelValue: '', error: 'Campo obrigatório' } });
    expect(wrapper.text()).toContain('Campo obrigatório');
  });

  it('usa o type informado no input', () => {
    const wrapper = mount(DnInput, { props: { modelValue: '', type: 'password' } });
    expect(wrapper.find('input').attributes('type')).toBe('password');
  });
});

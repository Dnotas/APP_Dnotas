import { describe, it, expect } from 'vitest';
import { mount } from '@vue/test-utils';
import DnAvatar from './DnAvatar.vue';

describe('DnAvatar', () => {
  it('mostra as duas primeiras iniciais do nome em maiúsculo', () => {
    const wrapper = mount(DnAvatar, { props: { nome: 'joão silva' } });
    expect(wrapper.text()).toBe('JS');
  });

  it('mostra uma única inicial quando o nome tem só uma palavra', () => {
    const wrapper = mount(DnAvatar, { props: { nome: 'maria' } });
    expect(wrapper.text()).toBe('M');
  });

  it('lida com nome vazio sem quebrar', () => {
    const wrapper = mount(DnAvatar, { props: { nome: '' } });
    expect(wrapper.text()).toBe('');
  });
});
